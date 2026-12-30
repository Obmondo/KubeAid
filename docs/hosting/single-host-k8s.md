# Single host

A whole KubeAid cluster on one machine, with Argo CD, Sealed Secrets, cert-manager and monitoring. There are two kinds:

| | Local K3D | Local k0s |
| --- | --- | --- |
| Runs | In Docker | As a service on the machine |
| Works on | Linux and macOS | Linux, amd64 and arm64 |
| Good for | Trying KubeAid, testing a change | A home server or Raspberry Pi you keep |
| Survives a reboot | When Docker starts it again | Yes |
| Kubernetes upgrade | Delete and rebuild | In place |
| Guide | [Local K3D cluster][k3d] | [Local k0s cluster][k0s] |

[k3d]: https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/local-k3d.md
[k0s]: https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/local-k0s.md

Both need about 4 GB of memory for the cluster. They use the network that comes with K3s and k0s, not Cilium, and there
is no Cluster API. `clusteraid cluster test` and `cluster recover` don't work on them.

## Create it

```bash
clusteraid config generate      # choose local-k3d or local-k0s
clusteraid cluster bootstrap

export KUBECONFIG=~/.config/clusteraid/<cluster>/kubeconfigs/management/host.yaml
kubectl get nodes
```

On macOS the kubeconfig is under `~/Library/Application Support/clusteraid/`.

The kubeconfig is in `management/` because for a local cluster the management cluster and your cluster are the same one.

Add `--skip-monitoring-setup` to `cluster bootstrap` to leave out Prometheus and Grafana on a small machine.

Then open Argo CD as in [Post-configuration](../getting-started/post-configuration.md#argo-cd).

## Delete it

```bash
clusteraid cluster delete management
```

It asks first. Your `kubeaid-config` repository and its deploy keys stay.

## For more than one machine

Workloads that must survive a broken machine need [a cloud](./cloud-providers.md) or
[several servers](./bare-metal.md).
