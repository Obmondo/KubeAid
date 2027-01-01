# Roadmap

What is still open, and what we work on next. It changes as the project and its users do, and has no dates. For what
works today, see [Feature status](./docs/kubeaid/features-technical-details.md).

## Clusters

These are changes in [ClusterAid](https://github.com/Obmondo/ClusterAid), which has its own
[roadmap](https://github.com/Obmondo/ClusterAid/blob/main/ROADMAP.md). Its
[provider table](https://github.com/Obmondo/ClusterAid#supported-providers) shows what each command supports.

- Recover EKS and AKS clusters. Today you bootstrap again and restore from the Velero backup by hand.
- `cluster upgrade` and `cluster recover` on Hetzner.
- `cluster sync` for clusters built with Cluster API. Today it applies `general.yaml` changes only to bare metal and
  BYOH clusters.

## Moving and disconnected clusters

- Move apps, or a whole cluster, to another cluster while they keep running, for example with Cilium Cluster Mesh. That
  would also allow a major upgrade by building a second cluster and switching over.
- Install and run without internet access, with a copy of every container image in your own registry. Clusters that run
  Harbor can already pull images through it with the `kyverno` chart's proxy cache policy, but Harbor still fetches an
  image from the internet the first time.

## Take part

Missing something, or want to work on one of these? Open an [issue](https://github.com/Obmondo/KubeAid/issues).
[CONTRIBUTING.md](./CONTRIBUTING.md) explains how to send a change.
