# Bare Metal (On-Premises)

The bare-metal provider provisions a KubeAid-managed Kubernetes cluster across your own Linux servers using **SSH-based
access**. There is no cloud API host management-you manage the server lifecycle yourself.

> Uses [Kubermatic KubeOne](https://github.com/kubermatic/kubeone) under the hood for SSH-only access platforms without
  API host management support.

This page covers generic SSH-only bare metal. Hetzner Bare Metal is provisioned differently, via
[ClusterAPI/CAPH](./cloud-providers.md#bare-metal-mode) instead of KubeOne - see [Cloud Providers](./cloud-providers.md).

## Features

- [Cilium](https://cilium.io) CNI in [kube-proxyless mode](https://cilium.io/use-cases/kube-proxy/)
- Node-groups with labels and taints propagation
- GitOps with [ArgoCD](https://argoproj.github.io/cd/) and [Sealed
  Secrets](https://github.com/bitnami-labs/sealed-secrets)
- Monitoring with [KubePrometheus](https://prometheus-operator.dev)

## Prerequisites

### Common Requirements

- Fork the [KubeAid Config](https://github.com/Obmondo/kubeaid-config) repository
- Git provider credentials (e.g., [GitHub
  PAT](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens#creating-a-fine-grained-personal-access-token)
  with write access)
- [Docker](https://www.docker.com/products/docker-desktop/) running locally

### Server Requirements

Each server must meet these prerequisites:

| Requirement | Details |
| ------------- | --------- |
| **SSH Access** | ClusterAid must SSH as `root` user |
| **Hostname** | Must be lowercase (no uppercase letters in `/etc/hostname`) |
| **No Docker** | Docker must not be installed; remove Docker's APT source and keyring |
| **Packages** | `socat`, `conntrack`, `pigz` must be installed |

> **Important:** If you fixed an uppercase hostname with `hostnamectl`, also update `/etc/hosts` mappings for 127.0.0.1
  and the server's public/private IPs.

## Install ClusterAid

```bash
CLUSTERAID_VERSION=$(curl -s "https://api.github.com/repos/Obmondo/ClusterAid/releases/latest" | jq -r .tag_name)
OS=$([ "$(uname -s)" = "Linux" ] && echo "linux" || echo "darwin")
CPU_ARCHITECTURE=$([ "$(uname -m)" = "x86_64" ] && echo "amd64" || echo "arm64")

wget "https://github.com/Obmondo/ClusterAid/releases/download/${CLUSTERAID_VERSION}/clusteraid-${CLUSTERAID_VERSION}-${OS}-${CPU_ARCHITECTURE}"
sudo mv clusteraid-${CLUSTERAID_VERSION}-${OS}-${CPU_ARCHITECTURE} /usr/local/bin/clusteraid
sudo chmod +x /usr/local/bin/clusteraid
```

## Setup

```bash
# Generate configuration (interactive prompt; select bare-metal when asked for a provider)
clusteraid config generate

# Edit ~/.config/clusteraid/<cluster>/configs/general.yaml and secrets.yaml

# Bootstrap the cluster
clusteraid cluster bootstrap --cluster-name <cluster>

# Access the cluster
export KUBECONFIG=~/.config/clusteraid/<cluster>/kubeconfigs/main.yaml
kubectl cluster-info
```

Logs are saved in `~/.config/clusteraid/<cluster>/logs`. Access the ArgoCD and Grafana dashboards.

## Cleanup

```bash
clusteraid cluster delete main --cluster-name <cluster>
clusteraid cluster delete management --cluster-name <cluster>
```

## See Also

- [Cloud Providers](./cloud-providers.md) - API-managed cloud infrastructure
- [Single Host K8s](./single-host-k8s.md) - Local K3D for development
- [Hybrid Setup](./hybrid-setup.md) - Cilium Cluster Mesh for multi-cloud
