# Tigera Operator

The [Tigera Operator](https://github.com/tigera/operator) installs and manages
[Calico](https://docs.tigera.io/calico/latest/about/).

New KubeAid clusters use [`cilium`](../cilium/README.md), and ClusterAid never installs this chart. It is kept up to date
for older clusters that were built with Calico.

## Configuration

Upstream values go under `tigera-operator:`. On a cluster with NetBird, keep Calico from using NetBird's network
interface:

```yaml
netbird:
  enabled: "true"
```

This creates a `BGPConfiguration` that ignores the interface `wt0`. It also turns on the node-to-node mesh, with AS number
64512. The value is a string, so keep the quotes.
