# Single Host Kubernetes

The local provider provisions a KubeAid-managed **K3D** cluster on your local machine for development and testing.

> [!CAUTION]
> The local provider does **not** support cluster upgrades or disaster recovery. Use for testing only.

## Features

- [Cilium](https://cilium.io) CNI in [kube-proxyless mode](https://cilium.io/use-cases/kube-proxy/)
- GitOps with [ArgoCD](https://argoproj.github.io/cd/) and [Sealed Secrets](https://github.com/bitnami-labs/sealed-secrets)
- Monitoring with [KubePrometheus](https://prometheus-operator.dev)
- Runs entirely in Docker containers

## Prerequisites

- Fork the [KubeAid Config](https://github.com/Obmondo/kubeaid-config) repository
- SSH access to your Git repositories — `kubeaid-cli` and ArgoCD use **SSH only** (PATs are not used): an operator SSH
  keypair (or `ssh-agent`) with write access, plus a read-only ArgoCD deploy key (see
  [Git Access (SSH-only)](../getting-started/prerequisites.md#git-access-ssh-only))
- [Docker](https://www.docker.com/products/docker-desktop/) running locally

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
# Generate configuration (interactive prompt; select local when asked for a provider)
kubeaid-cli config generate

# Edit ~/.config/kubeaid-cli/<cluster>/configs/general.yaml and secrets.yaml
# (on macOS, replace ~/.config with ~/Library/Application Support)

# Bootstrap the cluster
kubeaid-cli cluster bootstrap --cluster-name <cluster>

# Access the cluster (for local K3D, the K3D cluster is both management and workload cluster)
# On Linux (on macOS, replace ~/.config with ~/Library/Application Support):
export KUBECONFIG=~/.config/kubeaid-cli/<cluster>/kubeconfigs/management/host.yaml
kubectl cluster-info
```

Logs are saved in `~/.config/kubeaid-cli/<cluster>/logs` (or `~/Library/Application Support/kubeaid-cli/<cluster>/logs`
on macOS). Access the ArgoCD and Grafana dashboards.

## Cleanup

```bash
kubeaid-cli cluster delete management --cluster-name <cluster>
```

## See Also

- [Cloud Providers](./cloud-providers.md) - API-managed cloud infrastructure with HA
- [Bare Metal](./bare-metal.md) - On-premises multi-node clusters
- [Hybrid Setup](./hybrid-setup.md) - Cilium Cluster Mesh for multi-cloud
