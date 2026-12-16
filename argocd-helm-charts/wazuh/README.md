# wazuh

Wazuh (SIEM/XDR): a manager cluster, an indexer, a dashboard and an agent DaemonSet, from the
upstream [morgoved/wazuh-helm](https://github.com/morgoved/wazuh-helm/tree/main/charts/wazuh)
chart 2.5.6 (Wazuh 4.14.11). Its values go under `wazuh:`.

The defaults run three indexers, one master and two worker managers with 50Gi volumes each, a
dashboard, and an agent on every node. The chart issues its certificates with cert-manager, so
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

## Agents outside the cluster

Agents enrol on port 1515 (the master) and send events on 1514 (the workers). The manager
Services are ClusterIP, and each component has a deny-by-default NetworkPolicy. The master
accepts 1515 only from the dashboard and the in-cluster agents, so external agents need the
Services exposed and an extra rule, for example
`wazuh.wazuh.master.networkPolicy.extraIngresses`.
