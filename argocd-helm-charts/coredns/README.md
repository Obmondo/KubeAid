# CoreDNS custom zones

Sends DNS queries for zones you choose to your own DNS servers, for example a private zone that only an Azure DNS Private
Resolver knows. The chart doesn't install CoreDNS. It creates the ConfigMap `coredns-custom`, which the CoreDNS on AKS
reads. Azure manages that CoreDNS, so you can't change its main configuration, only add to it here.

On other clusters nothing reads that ConfigMap, unless you add an `import` for it to the CoreDNS configuration.

## Install

Add the Application as described in [Applications](../Readme.md), in the namespace `kube-system`, where CoreDNS runs.
ClusterAid doesn't install it.

## Configuration

```yaml
customDNS:
  enabled: true
  cache: 30
  dnsServers: >-
    10.0.0.4
    10.0.0.5
  domainList:
    - internal.example.com
    - example.net
```

| Key | Meaning |
|---|---|
| `enabled` | Create the ConfigMap. Default `false`. |
| `dnsServers` | Servers that get the queries. CoreDNS [picks one at random](https://coredns.io/plugins/forward/). |
| `domainList` | Zones to forward. |
| `cache` | Seconds to cache answers. Optional. |

CoreDNS doesn't pick up a change to this ConfigMap by itself. Restart it, as described in
[Customize CoreDNS on AKS](https://learn.microsoft.com/en-us/azure/aks/coredns-custom):

```sh
kubectl -n kube-system rollout restart deployment coredns
```
