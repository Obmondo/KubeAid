# Your first Kubernetes cluster with KubeAid

These pages take you from an empty machine to a Kubernetes cluster that Argo CD runs from your own Git repository. The
steps are the same on AWS, Azure, Hetzner, your own servers and your laptop; only the values in one config file differ.

If you have not used KubeAid before, build a local cluster first. It needs Docker and a GitHub account, and it costs
nothing. The [ClusterAid local guide](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/local-k3d.md) walks
through it with every question and answer.

## What you get

Every cluster starts with:

- [Argo CD](https://argo-cd.readthedocs.io/), which installs everything else from Git
- [Sealed Secrets](https://github.com/bitnami-labs/sealed-secrets), so secrets can be kept in Git encrypted
- cert-manager
- Prometheus, Alertmanager and Grafana, from [kube-prometheus](../kubeaid/prometheus-configuration.md)

Clusters on AWS, Azure and Hetzner also get [Cilium](https://cilium.io) as the network, without kube-proxy, and
[Cluster API](https://cluster-api.sigs.k8s.io), which manages the machines. Everything else in the
[chart catalogue](../../argocd-helm-charts/) is there to [add when you need it](./basic-operations.md#add-an-app).

## The steps

1. [Prerequisites](./prerequisites.md): tools, a Git repository for your configuration, and provider credentials.
2. [Pre-configuration](./pre-configuration.md): `clusteraid config generate` asks questions and writes the config.
3. [Installation](./installation.md): `clusteraid cluster bootstrap` builds the cluster.
4. [Post-configuration](./post-configuration.md): check it, open Argo CD and Grafana, and store your first secret.

After that, [Basic operations](./basic-operations.md) covers adding apps, updates, upgrades and deletion.

## Quick start

```bash
# Install the CLI
curl -fsSL https://raw.githubusercontent.com/Obmondo/ClusterAid/main/scripts/install.sh | sh

# Answer the questions. Writes general.yaml and secrets.yaml to ~/.config/clusteraid/<cluster>/configs/
clusteraid config generate

# Check the config, Docker and the Git keys. Creates nothing
clusteraid config check

# Build the cluster
clusteraid cluster bootstrap
```

A local cluster takes about 5 to 10 minutes. On other platforms, expect 20 to 30 minutes or more.

Bootstrap ends with the `export KUBECONFIG=...` line for your cluster. Run it, then:

```bash
kubectl get nodes
kubectl -n argocd get applications
```

## Choosing your platform

| Platform | Control plane | Scales nodes automatically | `clusteraid cluster upgrade` |
| --- | --- | --- | --- |
| AWS | EC2 instances | Yes | Control plane, with a release newer than v0.35.0. [Workers in Git](./basic-operations.md#workers-on-self-managed-aws) |
| AWS EKS | Managed by AWS | Yes | No, [change it in Git](./basic-operations.md#eks-and-aks) |
| Azure | Virtual machines | Yes | Yes, with a release newer than v0.35.0 |
| Azure AKS | Managed by Azure | Yes, by AKS | No, [change it in Git](./basic-operations.md#eks-and-aks) |
| Hetzner HCloud | HCloud servers | Yes | In progress, try it on a test cluster first |
| Hetzner bare metal | Dedicated servers | No | Control plane only |
| Hetzner hybrid | HCloud servers | HCloud workers only | Not the dedicated workers |
| Your own servers over SSH (KubeOne, deprecated) | Your servers | No | Yes |
| Your own servers with Cluster API (BYOH, experimental) | Your servers | No | Yes, one server at a time |
| Local K3D | A container on your machine | No | No, delete and rebuild |
| Local k0s | Your Linux machine | No | Yes, in place |

What each platform creates and needs is in [Cloud providers](../hosting/cloud-providers.md),
[Bare metal](../hosting/bare-metal.md) and [Single host](../hosting/single-host-k8s.md).

## More help

- [FAQ](../faq.md)
- [Troubleshooting](../troubleshooting.md) for a running cluster
- [ClusterAid troubleshooting](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/troubleshooting.md) for a
  bootstrap that fails
