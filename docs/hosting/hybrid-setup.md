# Hybrid setup

"Hybrid" can mean two things here:

- One cluster with both HCloud and dedicated Hetzner servers. That is Hetzner's
  [hybrid mode](./cloud-providers.md#hybrid-mode), and `clusteraid` sets it up.
- Several clusters, on one provider or many, whose services can call each other. That is
  [Cilium Cluster Mesh](https://docs.cilium.io/en/stable/network/clustermesh/), and the rest of this page is about it.

## What Cluster Mesh gives you

It helps when you want the same service on two providers in case one fails, clusters close to users in different
regions, extra capacity at a cheaper provider, a link between your own servers and a cloud, or a gradual move from one
cluster to another.

- A Service with the same name and namespace in two clusters can send traffic to pods in both.
- Network policies can name pods in another cluster.
- Traffic between the clusters is not encrypted unless you turn on Cilium's
  [transparent encryption](https://docs.cilium.io/en/stable/security/network/encryption/).

## Check first

> [!WARNING]
> Clusters in a mesh must have different pod networks. ClusterAid gives every cluster the pod network `10.244.0.0/16`
> and has no setting to change it, so two clusters it created can't be meshed as they are.

Check yours:

```bash
kubectl get nodes -o jsonpath='{.items[*].spec.podCIDRs}'; echo
```

You also need:

- nodes that can reach each other's internal addresses between the clusters, over a VPN or private link
- a different Cilium cluster name and ID (1 to 255) for each cluster
- the same Cilium CA in both clusters
- Cilium versions that are at most one minor apart

## Turn it on

`cilium clustermesh enable` changes the cluster directly, and Argo CD would show it as drift and undo it on the next
sync. Set the values in Git instead, in `k8s/<cluster>/argocd-apps/values-cilium.yaml` of each cluster:

```yaml
cilium:
  cluster:
    name: cluster-one      # different in each cluster
    id: 1                  # different in each cluster
  clustermesh:
    useAPIServer: true
```

> [!CAUTION]
> If the cluster already runs workloads, you have to restart all of them after you change the ID. Do it on a new
> cluster, or in a service window.

Sync the `cilium` app in each cluster. How to share the CA and connect the clusters with Helm values is in
[Cilium's documentation](https://docs.cilium.io/en/stable/network/clustermesh/setup/). When it's done:

```bash
cilium clustermesh status --namespace cilium --context <cluster-one-context>
```
