# AWS cloud controller manager

The [AWS cloud controller manager](https://github.com/kubernetes/cloud-provider-aws) sets the provider ID, addresses and
zone labels of nodes, and creates AWS load balancers for Services of type `LoadBalancer`.

ClusterAid installs it in `kube-system` on self-managed AWS clusters. EKS runs its own, so don't install it there.

## Configuration

Upstream values go under `aws-cloud-controller-manager:`. KubeAid turns off cloud routes, because Cilium does the pod
networking. It also pins `image.tag`, so a chart update doesn't change the controller version.

ClusterAid also writes this value. Set it yourself if you install the chart another way:

```yaml
aws-cloud-controller-manager:
  hostNetworking: true
```

Without it the controller can't reach the EC2 metadata endpoint (`169.254.169.254`) after control-plane nodes are
replaced during a Kubernetes upgrade. It then fails with `EC2RoleRequestError: no EC2 instance role found`, although the
endpoint answers on the node itself.
