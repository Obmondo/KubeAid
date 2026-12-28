# NetBird operator

The [NetBird operator](https://github.com/netbirdio/kubernetes-operator) connects a cluster to your
[NetBird](../netbird/) network. Private services and `kubectl` then work over the VPN.

## What KubeAid adds

- `networkRouter` and `networkResources`: reach Services in the cluster from the VPN
- `networkEgresses`: reach hosts on the VPN from pods
- `clusterProxy`: `kubectl` with your NetBird user and groups

All are off by default. The operator changes pods only in namespaces labelled `netbird.io/inject=true`.

## Install

[Add the Argo CD app](../Readme.md#add-an-app) in the namespace `netbird`, where ClusterAid installs it too.
cert-manager must be installed first. Create a Secret named `netbird-mgmt-api-key` in the same namespace, with your
NetBird API token in the key `NB_API_KEY`.

## Configuration

```yaml
netbird-operator:
  managementURL: https://netbird.example.com
clusterName: prod-example-com
networkRouter:
  enabled: true
  dnsZone: prod.mesh.example.com
networkResources:
  - name: traefik
    namespace: traefik
    service: traefik
clusterProxy:
  enabled: true
  rbac:
    - group: Developers
      clusterRole: view
```

Create the DNS zone in the NetBird dashboard first. `clusterName` must be unique in your NetBird account.

The chart creates two NetBird groups: `k8s-<clusterName>` for the Services and `k8s-<clusterName>-access` for users. In
the dashboard, add your users to the second one and create an access policy from it to the first. Without that policy
nobody reaches the Services.

`networkEgresses` needs `networkRouter.enabled: true`. The comments in [values.yaml](./values.yaml) describe the fields of
each list.

## Troubleshooting

See [Debugging NetBird cluster access](docs/netbird-debug.md).
