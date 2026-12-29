# Cluster Autoscaler

[Cluster Autoscaler](https://github.com/kubernetes/autoscaler/tree/master/cluster-autoscaler) adds worker nodes when pods
don't fit on the cluster, and removes nodes that stay underused.

## Install

ClusterAid installs it in the namespace `cluster-autoscaler` on self-managed AWS and Azure clusters, on EKS, and on
Hetzner clusters with Hetzner Cloud nodes. It scales the MachineDeployments of
[`capi-cluster`](../capi-cluster/README.md) through Cluster API, so it needs no cloud credentials of its own. AKS has its
own autoscaler, and bare metal has no servers to add.

You set the minimum and maximum size of each node group in the values of `capi-cluster`.

To scale AWS or Azure node groups directly, without Cluster API, the autoscaler needs its own cloud credentials. See the
[upstream chart's README](./charts/cluster-autoscaler/README.md) for the values.

## Configuration

Upstream values go under `cluster-autoscaler:`. ClusterAid writes the ones that connect it to Cluster API:

```yaml
cluster-autoscaler:
  cloudProvider: clusterapi
  clusterAPIMode: incluster-incluster
  autoDiscovery:
    clusterName: <cluster>
    namespace: capi-cluster
  extraArgs:
    clusterapi-cloud-config-authoritative: true
    cordon-node-before-terminating: true
```

When several node groups fit a pod, `extraArgs.expander` decides which one grows, for example `least-waste`.

The autoscaler should have the same minor version as Kubernetes. Upstream doesn't test other combinations. If the chart's
default is another version, set `cluster-autoscaler.image.tag`.

### Scale from zero

To grow a node group that has no nodes, the autoscaler reads the size of a future node from the machine template. That
needs extra permissions, which this chart adds when you turn on your cloud (`aws`, `azure` or `hcloud`):

```yaml
clusterAPIScaleFromZeroSupport:
  enabled: true
  hcloud: true
```

Add this to the values file yourself. ClusterAid writes the key `enableClusterAPIScaleFromZeroSupport`, which this chart
doesn't read.

Cluster API describes the rest in
[Autoscaling](https://cluster-api.sigs.k8s.io/user/guide/lifecycle/autoscaling).

### Network policies

`networkpolicies: true` adds Calico NetworkPolicies written for AWS with [`kube2iam`](../kube2iam/README.md). Leave it off
with Cilium.

## Troubleshooting

The autoscaler writes its view of every node group to a ConfigMap:

```sh
kubectl -n cluster-autoscaler get configmap cluster-autoscaler-status -o yaml
```

If nodes aren't added, check that the requests of the pending pod fit on a node of some group, and that no group is
already at its maximum.

If nodes aren't removed, one of these is usually the reason:

- the group is at its minimum
- the node has the annotation `cluster-autoscaler.kubernetes.io/scale-down-disabled`
- the node hasn't been unneeded for as long as `scale-down-unneeded-time` yet
- the cluster scaled up, or failed to scale down, a short time ago
- `scale-down-enabled` is `false`

The [FAQ](https://github.com/kubernetes/autoscaler/blob/master/cluster-autoscaler/FAQ.md) of the project covers the rest.
