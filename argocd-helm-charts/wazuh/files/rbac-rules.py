#!/usr/bin/env python3
"""Reconcile Wazuh API RBAC rules with the chart's rbacRules value.

Each listed rule becomes RULE_PREFIX + name: it is created or updated, and linked to exactly
the listed roles. Rules with the prefix that are no longer listed are deleted. Rules without
the prefix (the Wazuh defaults, rules made in the dashboard) are left alone, with one
exception: Wazuh refuses two rules with the same definition (error 4005), so a rule that
already has a listed definition under another name is taken over and renamed instead.

Any change to Wazuh's security resources revokes every API token, including one issued in
the same second, so a 401 makes the client wait and authenticate again.

A manager that has just started can answer 5xx or time out (error 3021 "Timeout executing
API request") while it unpacks its CVE database, sometimes after it already stored the
change. Those errors, and connection errors, re-run the whole reconcile from a fresh read
until TIMEOUT_SECONDS runs out; each run only does what is still missing, so a change that
did go through is not repeated. Anything else (a bad entry, a 4xx) fails at once.

Environment: WAZUH_API_URL, API_USERNAME, API_PASSWORD, RULES_FILE (JSON list of
{name, rule, roles}), RULE_PREFIX (default kubeaid_), TIMEOUT_SECONDS (retry budget,
default 1200), DRY_RUN (1 prints the plan and changes nothing).
"""
import base64
import json
import os
import ssl
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

API_URL = os.environ["WAZUH_API_URL"].rstrip("/")
PREFIX = os.environ.get("RULE_PREFIX", "kubeaid_")
TIMEOUT_SECONDS = int(os.environ.get("TIMEOUT_SECONDS", "1200"))
DRY_RUN = os.environ.get("DRY_RUN", "") == "1"


class ApiError(Exception):
    pass


class RetryableError(ApiError):
    """The API is busy or unreachable: worth trying the whole reconcile again."""


class Api:
    def __init__(self):
        # The manager's API certificate is self-signed, as in the chart's ruleset-reload Job.
        self.context = ssl.create_default_context()
        self.context.check_hostname = False
        self.context.verify_mode = ssl.CERT_NONE
        creds = "{}:{}".format(os.environ["API_USERNAME"], os.environ["API_PASSWORD"])
        self.basic = "Basic " + base64.b64encode(creds.encode()).decode()
        self.token = None

    def _open(self, req):
        with urllib.request.urlopen(req, context=self.context, timeout=30) as resp:
            return resp.read()

    def authenticate(self):
        deadline = time.monotonic() + TIMEOUT_SECONDS
        while True:
            req = urllib.request.Request(API_URL + "/security/user/authenticate?raw=true", method="POST")
            req.add_header("Authorization", self.basic)
            try:
                self.token = self._open(req).decode().strip()
                return
            except (urllib.error.URLError, OSError) as e:
                if time.monotonic() > deadline:
                    raise ApiError("cannot authenticate to {}: {}".format(API_URL, e)) from e
                print("waiting for the Wazuh API: {}".format(e), flush=True)
                time.sleep(5)

    def call(self, method, path, params=None, body=None):
        url = API_URL + path
        if params:
            url += "?" + urllib.parse.urlencode(params)
        data = None if body is None else json.dumps(body).encode()
        for attempt in range(4):
            if self.token is None:
                self.authenticate()
            req = urllib.request.Request(url, data=data, method=method)
            req.add_header("Authorization", "Bearer " + self.token)
            if data is not None:
                req.add_header("Content-Type", "application/json")
            try:
                out = json.loads(self._open(req) or b"{}")
            except urllib.error.HTTPError as e:
                if e.code == 401 and attempt < 3:
                    # A security change revoked the token (one from the same second too).
                    self.token = None
                    time.sleep(2)
                    continue
                error = RetryableError if e.code >= 500 else ApiError
                raise error("{} {}: HTTP {} {}".format(
                    method, path, e.code, e.read().decode(errors="replace"))) from e
            except (urllib.error.URLError, OSError) as e:
                raise RetryableError("{} {}: {}".format(method, path, e)) from e
            payload = out.get("data") or {}
            if out.get("error", 0) != 0 or payload.get("total_failed_items", 0):
                raise ApiError("{} {}: {}".format(method, path, json.dumps(out)))
            return payload
        raise ApiError("{} {}: still unauthorized after re-authenticating".format(method, path))


def change(description, fn, *args, **kwargs):
    print(("would " if DRY_RUN else "") + description, flush=True)
    if DRY_RUN:
        return None
    return fn(*args, **kwargs)


def reconcile(api, wanted):
    roles = {r["name"]: r["id"] for r in api.call("GET", "/security/roles", {"limit": 500})["affected_items"]}
    existing = {r["name"]: r for r in api.call("GET", "/security/rules", {"limit": 500})["affected_items"]}

    def definition(rule):
        return json.dumps(rule, sort_keys=True)

    # Validate everything before the first change, so a bad entry changes nothing.
    wanted_names = set()
    wanted_definitions = set()
    for item in wanted:
        missing = [k for k in ("name", "rule", "roles") if not item.get(k)]
        if missing:
            raise ApiError("rbacRules entry {}: missing {}".format(json.dumps(item), missing))
        name = PREFIX + item["name"]
        if name in wanted_names:
            raise ApiError("rule {} is listed twice".format(name))
        if definition(item["rule"]) in wanted_definitions:
            raise ApiError("rule {}: another entry has the same definition".format(name))
        wanted_names.add(name)
        wanted_definitions.add(definition(item["rule"]))
        unknown = [r for r in item["roles"] if r not in roles]
        if unknown:
            raise ApiError("rule {}: unknown Wazuh roles {}".format(name, unknown))

    by_definition = {definition(r["rule"]): r for r in existing.values()}
    adopted = set()
    for item in wanted:
        name = PREFIX + item["name"]
        want_roles = {roles[r] for r in item["roles"]}

        current = existing.get(name)
        same = by_definition.get(definition(item["rule"]))
        if current is None and same is not None:
            # Wazuh allows one rule per definition: take the existing one over.
            change("adopt rule {} (id {}) as {}".format(same["name"], same["id"], name), api.call,
                   "PUT", "/security/rules/{}".format(same["id"]), body={"name": name})
            adopted.add(same["id"])
            current = dict(same, name=name)
        if current is None:
            created = change("create rule {}".format(name), api.call, "POST", "/security/rules",
                             body={"name": name, "rule": item["rule"]})
            rule_id = created["affected_items"][0]["id"] if created else "<new>"
            linked = set()
        else:
            rule_id = current["id"]
            linked = set(current.get("roles") or [])
            if current["rule"] != item["rule"]:
                change("update rule {} (id {})".format(name, rule_id), api.call, "PUT",
                       "/security/rules/{}".format(rule_id), body={"rule": item["rule"]})

        for role_id in sorted(want_roles - linked):
            change("link rule {} to role id {}".format(name, role_id), api.call, "POST",
                   "/security/roles/{}/rules".format(role_id), {"rule_ids": rule_id})
        for role_id in sorted(linked - want_roles):
            change("unlink rule {} from role id {}".format(name, role_id), api.call, "DELETE",
                   "/security/roles/{}/rules".format(role_id), {"rule_ids": rule_id})

    for name, rule in sorted(existing.items()):
        if name.startswith(PREFIX) and name not in wanted_names and rule["id"] not in adopted:
            change("delete rule {} (id {})".format(name, rule["id"]), api.call, "DELETE",
                   "/security/rules", {"rule_ids": rule["id"]})

    print("{} RBAC rules in sync".format(len(wanted)) if not DRY_RUN else "dry run done", flush=True)


def main():
    with open(os.environ["RULES_FILE"]) as f:
        wanted = json.load(f)
    api = Api()
    deadline = time.monotonic() + TIMEOUT_SECONDS
    delay = 10
    while True:
        try:
            reconcile(api, wanted)
            return
        except RetryableError as e:
            if time.monotonic() + delay > deadline:
                raise
            print("retrying in {}s: {}".format(delay, e), flush=True)
            time.sleep(delay)
            delay = min(delay * 2, 60)
            api.token = None


if __name__ == "__main__":
    try:
        main()
    except ApiError as e:
        print("error: {}".format(e), file=sys.stderr, flush=True)
        sys.exit(1)
