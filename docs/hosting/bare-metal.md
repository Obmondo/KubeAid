# Bare metal

How to run KubeAid on servers you already have, in your own rack or rented, when nothing but SSH can reach them. For
Hetzner dedicated servers use [Hetzner bare metal](./cloud-providers.md#bare-metal-mode) instead, where ClusterAid
also installs the operating system.

ClusterAid has two ways to do it:

| | KubeOne | BYOH |
| --- | --- | --- |
| Status | Deprecated, still works | Experimental |
| How it installs | [KubeOne](https://github.com/kubermatic/kubeone) over SSH | An agent on each server, and Cluster API |
| Kubernetes | v1.35 and v1.36 | Versions Platform9 has a bundle for |
| Operating system | Linux with SSH as `root` | Ubuntu 22.04, 24.04 or 26.04 on amd64 |
| `cloud` section | `cloud.bare-metal` | `cloud.byoh` |

New features go to BYOH. Read
[BYOH provisioning](https://github.com/Obmondo/ClusterAid/blob/main/docs/architecture/byoh-provisioning.md) before you
choose it, and don't use it for production yet. The rest of this page is about KubeOne.

Neither gives you more servers by itself: there is no autoscaling.

## Server requirements

- SSH access as `root`, with a key.
- cgroup v2.
- A hostname in lowercase. If you change it with `hostnamectl`, change it in `/etc/hosts` as well.
- `socat`, `conntrack` and `pigz` installed.
- No Docker. Also remove Docker's APT source and key (`docker.sources` or `docker.list`, and `docker.asc`): KubeOne adds
  its own, and `apt` stops when the two disagree.
- A private address each node can reach the others on.
- One or three control-plane nodes. etcd needs an odd number.

## Create the cluster

Prepare your machine as in [Prerequisites](../getting-started/prerequisites.md), then:

```bash
clusteraid config generate      # choose bare metal
clusteraid config check
clusteraid cluster bootstrap

export KUBECONFIG=~/.config/clusteraid/<cluster>/kubeconfigs/main.yaml
kubectl get nodes
```

Then follow [Post-configuration](../getting-started/post-configuration.md). The cluster has one
StorageClass, `openebs-hostpath`. It isn't the default, so set `storageClassName: openebs-hostpath` in your claims. Each
volume is a directory on one server, and is lost with that server. For other storage, add
[zfs-localpv](../../argocd-helm-charts/zfs-localpv/) or [rook-ceph](../../argocd-helm-charts/rook-ceph/).

## Change it

| To | Do this |
| --- | --- |
| Add a worker | Add it to a node group in `general.yaml`, then `clusteraid cluster sync` |
| Change kubelet settings or labels | Edit `general.yaml`, then `clusteraid cluster sync` |
| Upgrade Kubernetes | Set `cluster.k8sVersion`, then `clusteraid cluster upgrade` |

[Upgrading a bare-metal cluster](https://github.com/Obmondo/ClusterAid/blob/main/docs/operations/upgrade-bare-metal.md)
has the checks each command makes, and what to watch for on a single-node cluster.

## Delete

`clusteraid cluster delete main` refuses KubeOne clusters and deletes nothing. Reset each server yourself:

> [!CAUTION]
> This removes Kubernetes and all etcd data from the server you run it on.

```bash
kubeadm reset -f
rm -rf /etc/kubernetes /var/lib/kubelet /var/lib/etcd /etc/cni/net.d
reboot
```

The reboot clears the network rules Cilium loaded.
