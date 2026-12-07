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
- SSH access to your Git repositories — `kubeaid-cli` and ArgoCD use **SSH only** (PATs are not used): an operator SSH
  keypair (or `ssh-agent`) with write access, plus a read-only ArgoCD deploy key (see
  [Git Access (SSH-only)](../getting-started/prerequisites.md#git-access-ssh-only))
- [Docker](https://www.docker.com/products/docker-desktop/) running locally

### Server Requirements

Each server must meet these prerequisites:

| Requirement | Details |
| ------------- | --------- |
| **SSH Access** | KubeAid CLI must SSH as `root` user |
| **Hostname** | Must be lowercase (no uppercase letters in `/etc/hostname`) |
| **No Docker** | Docker must not be installed; remove Docker's APT source and keyring |
| **Packages** | `socat`, `conntrack`, `pigz` must be installed |

> **Important:** If you fixed an uppercase hostname with `hostnamectl`, also update `/etc/hosts` mappings for 127.0.0.1
  and the server's public/private IPs.

## Install KubeAid CLI

Run the official install script:

```bash
curl -fsSL https://raw.githubusercontent.com/Obmondo/kubeaid-cli/main/scripts/install.sh | sh
```

Or download and extract the release tarball directly (see
[Installing KubeAid CLI](../getting-started/installation.md#installing-kubeaid-cli) for `.deb`/`.rpm`/`.apk`
packages, Homebrew, and Nix):

```bash
OS=$([ "$(uname -s)" = "Linux" ] && echo "Linux" || echo "Darwin")
ARCH=$([ "$(uname -m)" = "x86_64" ] && echo "x86_64" || echo "arm64")

wget "https://github.com/Obmondo/kubeaid-cli/releases/latest/download/kubeaid-cli_${OS}_${ARCH}.tar.gz"
tar -xzf "kubeaid-cli_${OS}_${ARCH}.tar.gz" kubeaid-cli
sudo mv kubeaid-cli /usr/local/bin/kubeaid-cli
sudo chmod +x /usr/local/bin/kubeaid-cli
```

## Setup

```bash
# Generate configuration (interactive prompt; select bare-metal when asked for a provider)
kubeaid-cli config generate

# Edit ~/.config/kubeaid-cli/<cluster>/configs/general.yaml and secrets.yaml

# Bootstrap the cluster
kubeaid-cli cluster bootstrap --cluster-name <cluster>

# Access the cluster (on macOS, replace ~/.config with ~/Library/Application Support)
export KUBECONFIG=~/.config/kubeaid-cli/<cluster>/kubeconfigs/main.yaml
kubectl cluster-info
```

Logs are saved in `~/.config/kubeaid-cli/<cluster>/logs` (or `~/Library/Application Support/kubeaid-cli/<cluster>/logs`
on macOS). Access the ArgoCD and Grafana dashboards.

## Cleanup

```bash
kubeaid-cli cluster delete main --cluster-name <cluster>
kubeaid-cli cluster delete management --cluster-name <cluster>
```

## See Also

- [Cloud Providers](./cloud-providers.md) - API-managed cloud infrastructure
- [Single Host K8s](./single-host-k8s.md) - Local K3D for development
- [Hybrid Setup](./hybrid-setup.md) - Cilium Cluster Mesh for multi-cloud
