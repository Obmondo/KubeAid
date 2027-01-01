# Azure cloud controller manager

The [Azure cloud controller manager](https://github.com/kubernetes-sigs/cloud-provider-azure) sets the provider ID,
addresses and zone labels of nodes, and creates Azure load balancers for Services of type `LoadBalancer`.

ClusterAid installs it in `kube-system` on self-managed Azure clusters. AKS runs its own, so don't install it there.

ClusterAid writes the cluster name, which the controller uses for the Azure resources it creates. Set it yourself if you
install the chart another way:

```yaml
cloud-provider-azure:
  infra:
    clusterName: <cluster>
```
