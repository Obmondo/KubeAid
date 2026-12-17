# wazuh

Wazuh 5.0 (SIEM/XDR): a manager cluster, an indexer, a dashboard and an agent DaemonSet, from
chart 3.0.0 of [Obmondo/wazuh-helm](https://github.com/Obmondo/wazuh-helm/tree/main/charts/wazuh),
a fork of [morgoved/wazuh-helm](https://github.com/morgoved/wazuh-helm) that adds Wazuh 5.0. It is
vendored under `charts/wazuh` (`file://` dependency) until it is published. Its values go under
`wazuh:`.

The defaults run three indexers, one master and two worker managers with 50Gi volumes each, a
dashboard, and an agent on every node. The chart issues its certificates with cert-manager, so
the cluster needs the KubeAid cert-manager Application. The chart can bundle cert-manager as an
optional subchart; `.helm-prune` removes it from the vendored copy, so leave
`wazuh.cert-manager.enabled` unset.

The wrapper's `values.yaml` raises the manager memory: 1Gi requests, 4Gi limit on the
master and 3Gi on the workers. On a manager's first start the vulnerability scanner
decompresses its CVE database, and under 1Gi the master is OOMKilled in that step.

## Credentials

Wazuh 5.0 has no default credentials and the chart generates none: the first sync fails until
they are set. Every component reads them from one Secret, named by
`wazuh.credentials.existingSecret` (a SealedSecret, say), with these keys:

| Key | Account |
|---|---|
| `WAZUH_INDEXER_ADMIN_PASSWORD` | indexer `admin` |
| `WAZUH_INDEXER_KIBANASERVER_PASSWORD` | indexer `kibanaserver` (the dashboard) |
| `WAZUH_INDEXER_MANAGER_PASSWORD` | indexer `wazuh-manager` (the managers) |
| `WAZUH_MANAGER_API_PASSWORD` | Wazuh API superuser `wazuh` (also the `rbacRules` Job) |
| `WAZUH_MANAGER_WUI_PASSWORD` | Wazuh API `wazuh-internal-client` (the dashboard) |
| `WAZUH_ENROLLMENT_PASSWORD` | enrollment of 4.x agents on 1515 |
| `WAZUH_CLUSTER_KEY` | manager cluster key, exactly 32 characters from A-Z a-z 0-9 |

The API passwords need 12 to 64 characters with a letter and a digit. No bcrypt hashes: the
indexer digests its passwords itself. Each component keeps the values of its first start, so
change a credential of a running deployment with `/password-tool.sh` in the component and then
update the Secret. The template is `charts/wazuh/example/credentials-secret.yaml`.

## Dashboard

The ingress is off by default. Turn it on from the cluster's values:

```yaml
wazuh:
  dashboard:
    ingress:
      enabled: true
      className: traefik
      host: wazuh.example.com
      annotations:
        cert-manager.io/cluster-issuer: letsencrypt-prod
      tls:
        - hosts:
            - wazuh.example.com
          secretName: wazuh-tls
```

## Single sign-on

With `wazuh.dashboard.sso.oidc.enabled`, the wrapper also sets `wazuh.dashboard.sso.oidc.primary:
true`. Its only effect is `challenge: false` on the indexer's openid domain: a challenging openid
domain answers 401 to every request without a Bearer token before the password domain is tried,
which locks out the managers' indexer-connector, `kibanaserver` and the `admin` login.

## Wazuh API permissions

The dashboard calls the Wazuh API as `wazuh-internal-client` with `run_as`, on behalf of whoever
is logged in. What that person may see then comes from the API's own RBAC rules, which match the
login (`user_name`, and with SSO the `backend_roles` from
`wazuh.dashboard.sso.oidc.config.rolesKey`) to Wazuh roles. The defaults only map the user
`admin` to `administrator`. Anyone else, the `kibanaserver` service user and SSO users included,
logs in fine but sees no agents.

Upstream keeps these rules only in the manager's database. List them under `rbacRules` to keep
them in git:

```yaml
rbacRules:
  - name: wazuh_admins
    rule:
      FIND:
        backend_roles: wazuh-admins
    roles:
      - administrator
```

A PostSync Job then applies them through the API on every sync: it creates or updates each rule
as `kubeaid_<name>` (`rbacRulesJob.rulePrefix`), links it to exactly the listed roles, and
deletes `kubeaid_` rules that are no longer listed. Rules without the prefix, the defaults and
any made in the dashboard, are left alone. The one exception: Wazuh refuses two rules with the
same definition, so a rule that already holds a listed definition under another name (one made
by hand before, say) is taken over and renamed. Emptying the list removes the Job but not the
rules.

## Agents outside the cluster

5.0 agents enroll and report over HTTPS on 1517 (the workers); 4.x agents enroll on 1515 (the
master) and report on 1514. 5.0 agents enroll with a token minted through the API on the master,
as `wazuh` (`POST /agents/enrollment-tokens`): it names the address agents connect to, which must
be in the manager certificate (`wazuh.wazuh.manager.extraDnsNames`), expires, can be limited to
a number of uses and revoked. On the agent: `wazuh-agent-auth --token-file <file>`.

The manager Services are ClusterIP, and each component has a deny-by-default NetworkPolicy, so
external agents need the Services exposed and extra rules, for example
`wazuh.wazuh.master.networkPolicy.extraIngresses`.

The agent DaemonSet monitors the node (processes, packages, files, logs), but its network
interfaces and open ports are the pod's unless `wazuh.agent.hostNetwork: true`. Then the agents
reach the master's API (token minting) from node addresses: on Cilium, set
`agentHostNetworkCiliumPolicy.enabled: true` too, since an `ipBlock` does not match node
addresses with Cilium's default `policy-cidr-match-mode`.

Through a Traefik that already serves the cluster (and the mesh), set `agentsIngressRouteTCP`:
an `IngressRouteTCP` passes the TLS of `HostSNI(host)` on the Traefik entrypoint
`wazuh-agents` straight through to the workers' 1517, so agents see the manager certificate.
That Traefik needs the entrypoint (a `ports` entry on 1517, exposed on its Service), and the
host goes in `wazuh.wazuh.manager.extraDnsNames`:

```yaml
wazuh:
  wazuh:
    manager:
      extraDnsNames:
        - wazuh.example.com
agentsIngressRouteTCP:
  enabled: true
  host: wazuh.example.com
```

## Upgrading from Wazuh 4.x

A Wazuh 4.x deployment cannot be upgraded in place: the 5.0 manager does not start on 4.x
volumes. Install this version as a new Application in its own namespace and move the agents
over, following `charts/wazuh/UPGRADING.md` ("2.x → 3.0.0").
