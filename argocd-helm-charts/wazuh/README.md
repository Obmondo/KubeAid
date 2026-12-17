# wazuh

Wazuh (SIEM/XDR): a manager cluster, an indexer, a dashboard and an agent DaemonSet, from the
upstream [morgoved/wazuh-helm](https://github.com/morgoved/wazuh-helm/tree/main/charts/wazuh)
chart 2.5.6 (Wazuh 4.14.11). Its values go under `wazuh:`.

The defaults run three indexers, one master and two worker managers with 50Gi volumes each, a
dashboard, and an agent on every node that reports on the node itself (see "Agents on the
nodes"); the subchart's own agent DaemonSet is off. The chart issues its certificates with
cert-manager, so
the cluster needs the KubeAid cert-manager Application. Upstream bundles cert-manager as an
optional subchart; `.helm-prune` removes it from the vendored copy, so leave
`wazuh.cert-manager.enabled` unset. Apart from that the chart is unchanged.

The wrapper's `values.yaml` raises the manager memory: 1Gi requests, 4Gi limit on the
master and 3Gi on the workers. On a manager's first start the vulnerability scanner
decompresses its CVE database (about 2.4G on disk), and under the upstream 1Gi limit the
master is OOMKilled in that step on every start.

## Credentials

The chart's default passwords and cluster key are public. Set your own before the first sync:

| Value | Secret keys |
|---|---|
| `wazuh.indexer.cred.existingSecret` | `INDEXER_USERNAME` (`admin`), `INDEXER_PASSWORD` |
| `wazuh.dashboard.cred.existingSecret` | `DASHBOARD_USERNAME`, `DASHBOARD_PASSWORD` |
| `wazuh.wazuh.apiCred.existingSecret` | `API_USERNAME`, `API_PASSWORD` |
| `wazuh.agent.apiCred.existingSecret` | `API_USERNAME`, `API_PASSWORD` |
| `wazuh.wazuh.authd.existingSecret` | `authd.pass` |
| `wazuh.wazuh.clusterKey.existingSecret` | `key` (`wazuh.wazuh.clusterKey.existingSecretKey`) |

The indexer's `internal_users.yml` takes its password hashes from the values, because the chart's
`lookup` of the existing Secret does not run under Argo CD. Set `wazuh.indexer.cred.passwordHash`
and `wazuh.dashboard.cred.passwordHash` to bcrypt hashes of the same passwords. You can instead
point `wazuh.indexer.config.internalUsersExistingSecret` at a Secret that holds your own
`internal_users.yml`. The default file also contains the upstream demo users.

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
which locks out the managers' Filebeat and indexer-connector, `kibanaserver` and the `admin` login.

## Wazuh API permissions

The dashboard calls the Wazuh API as its API user with `run_as`, on behalf of whoever is logged
in. What that person may see then comes from the API's own RBAC rules, which match the login
(`user_name`, and with SSO the `backend_roles` from `wazuh.dashboard.sso.oidc.config.rolesKey`)
to Wazuh roles. The defaults only map the user `admin` to `administrator`. Anyone else, the
`kibanaserver` service user and SSO users included, logs in fine but sees no agents.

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

## Agents on the nodes

The subchart's agent DaemonSet (`wazuh.agent`) reports on its own container, not on the node.
Wazuh reads the OS from `/etc/os-release` and the packages from `/var/lib/dpkg` and the rpm
database, always under `/`, so every node shows up with the agent image's OS (Debian) and
packages, and its vulnerability findings are those of the image. The host paths the subchart
mounts under `/host` are not read by the inventory.

The wrapper therefore turns the subchart's agent off (`wazuh.agent.enabled: false`) and runs
`hostAgent` instead, on by default. To go back to the container agent:

```yaml
wazuh:
  agent:
    enabled: true
hostAgent:
  enabled: false
```

Rendering fails when both are on, since both would enrol under the node's name.

Upgrading a cluster that ran the subchart's agent removes its DaemonSet (`<release>-agent`), its
Service and its ConfigMap. Sync with prune, or delete that DaemonSet by hand: left running, it
competes with the host agent for the node names.

The DaemonSet (`hostPID`, privileged) copies the agent from the image to `/var/ossec` on the
node and starts it with `nsenter` in the node's mount, UTS, IPC, network and PID namespaces.
It then sees what an agent installed from packages sees: the node's OS, packages, processes,
listening ports and files. It runs on every node, control planes included. The agent's
processes stay in the pod's cgroup, so `hostAgent.resources` limit them and deleting the pod
stops them. What it changes on the node:

- `/var/ossec`, with a `.kubeaid-host-agent` marker. The enrolment key, queues and logs stay
  across restarts and upgrades. A `/var/ossec` without the marker (an agent installed from
  packages) is left alone, and the pod fails.
- A `wazuh` system user and group, which the agent drops privileges to.

Removing the DaemonSet leaves both on the nodes: delete `/var/ossec` and the user by hand.

The agent enrols as `<wazuh.agent.namePrefix><node name>`, in group
`wazuh.agent.joinManager.wazuh.group`, with the authd password when `wazuh.wazuh.authd.enabled`.
On a cluster that ran the subchart's agent, its agents hold the node names. The manager hands a
name over once its old agent has been disconnected for
`wazuh.wazuh.authd.force.disconnectedTime` (1h by default); until then enrolment is refused and
retried. Delete the old agents (`DELETE /agents`) to switch at once. The agent talks to the
manager from the node's network namespace, so the script resolves the manager Services to their
addresses first, and a NetworkPolicy opens the master's enrolment port (1515) to node addresses.
Active response is off by default: a firewall-drop response on a cluster node can cut it off.

Configuration assessment (SCA) needs a policy for the node's distribution, and the agent image
only has the one for its own. `files/sca` adds the CIS policy for Ubuntu 26.04 from Wazuh 5.0.0
(GPLv2), converted with `files/sca/convert.sh` since no 4.14 release has one. To cover another
distribution, put its `.yml` from the
[Wazuh rule set](https://github.com/wazuh/wazuh/tree/main/ruleset/sca) there. Agents skip the
policies that do not match their node.

Rootcheck's defaults report a healthy node as compromised, so `hostAgent` narrows them:

- The hidden port check is off: it reports every NodePort that the CNI serves from eBPF.
- `/var/lib/containerd`, `/var/lib/kubelet` and `/run/containerd` are skipped, because files
  come and go there during a scan, and so is `/dev/termination-log`.
- The trojan check leaves out the tools that link to the Rust coreutils (Ubuntu 25.10 and
  later), whose binaries match its signatures. A tool that no longer links there is checked
  again from the agent's next start, and file integrity monitoring covers them all along.

`files/host-agent-ossec.conf` is the default `ossec.conf`, close to the packages' default for
Linux, with journald and `dpkg.log` collected. Replace it with `hostAgent.ossecConf`, or extend
it from the manager with a group `agent.conf`. Nodes need a regular userland (`useradd`, `tar`,
`find`); Ubuntu, Debian and RHEL-like nodes have it.

## Agents outside the cluster

Agents enrol on port 1515 (the master) and send events on 1514 (the workers). The manager
Services are ClusterIP, and each component has a deny-by-default NetworkPolicy. The master
accepts 1515 only from the dashboard and the subchart's agents, and from node addresses for
`hostAgent`, so external agents need the
Services exposed and an extra rule, for example
`wazuh.wazuh.master.networkPolicy.extraIngresses`.
