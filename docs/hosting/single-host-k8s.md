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
- [GitHub PAT](https://github.com/settings/tokens) with write access
- [Docker](https://www.docker.com/products/docker-desktop/) running locally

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
# Generate configuration (interactive prompt; select local when asked for a provider)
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
clusteraid cluster delete management --cluster-name <cluster>
```

## See Also

- [Cloud Providers](./cloud-providers.md) - API-managed cloud infrastructure with HA
- [Bare Metal](./bare-metal.md) - On-premises multi-node clusters
- [Hybrid Setup](./hybrid-setup.md) - Cilium Cluster Mesh for multi-cloud
