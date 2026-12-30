# Prerequisites

What to have ready before you generate a config. For a local cluster you only need the tools and a Git repository.

## Choose your deployment

| You want to | Use | You need |
| --- | --- | --- |
| Try KubeAid, or test a change | Local K3D | Docker on Linux or macOS |
| Run a home server or a single Linux machine | Local k0s | A 64-bit Linux machine and sudo |
| Run production workloads | AWS, Azure or Hetzner | An account and its credentials |
| Use servers you already have | [Bare metal](../hosting/bare-metal.md) | Linux servers you can reach over SSH as `root` |

The [platform table](./README.md#choosing-your-platform) compares them, including which ones can be upgraded today.

## Common dependencies

On the machine you run `clusteraid` from:

- Linux or macOS, on x86_64 or arm64. On Windows, use WSL2.
- [Docker](https://docs.docker.com/get-docker/), running, on cgroup v2. A local cluster needs about 4 GB of memory for
  Docker; for Azure, use a machine with 16 GB of RAM.
- [kubectl](https://kubernetes.io/docs/tasks/tools/).

For later:

- [kubeseal](https://github.com/bitnami-labs/sealed-secrets#kubeseal), to encrypt secrets for the cluster.
- [yq](https://github.com/mikefarah/yq) version 4, for the KubeAid update command.
- [cilium-cli](https://github.com/cilium/cilium-cli), only for `clusteraid cluster test`.
- [NetBird](https://docs.netbird.io/get-started/install), only to reach a cluster behind a NetBird VPN.

Helm, K3D, clusterctl, KubeOne and k0sctl are built into `clusteraid`. You don't install them, and there is no
Terraform.

## Machine sizes

Cluster nodes run Linux, on amd64 or arm64. ClusterAid's defaults on AWS, Azure and Hetzner Cloud are small:
control-plane nodes with 4 to 8 GB of memory, and workers with 4 vCPU and 8 GB. That is enough to start with. For
production we recommend workers with at least 4 cores, 16 GB of memory and 100 GB of disk.

## Git repositories

You need one repository of your own, usually called `kubeaid-config`. It holds the configuration of your clusters, and
Argo CD installs what is in it. Create it empty and private. On GitHub, `clusteraid config generate` can create it for
you.

`clusteraid` fills it with one directory per cluster:

```text
kubeaid-config/
└── k8s/
    └── <cluster>/
        ├── argocd-apps/
        │   ├── templates/                 # one Argo CD Application per app
        │   ├── values-argocd.yaml         # your settings for each app
        │   ├── values-cert-manager.yaml
        │   └── ...
        ├── sealed-secrets/<namespace>/    # encrypted secrets
        ├── kube-prometheus/               # built monitoring manifests
        └── <cluster>-vars.jsonnet         # monitoring settings
```

The charts themselves come from the [KubeAid repository](https://github.com/Obmondo/KubeAid). By default your clusters
read it from GitHub over HTTPS, at a release tag you choose, so you don't have to fork it. For production you can mirror
it to your own Git server, so that your clusters keep working when GitHub is down and nothing reaches them before it is
in your copy. Don't commit to the mirror's `master` branch: updates arrive there, and your settings belong in
`kubeaid-config`.

To use a mirror, set `forkURLs.kubeaid.url` in `general.yaml` to its URL. The mirror needs the
[release tags](./post-configuration.md#step-6-configure-updates) too. If the URL is an SSH URL, Argo CD needs a second
read-only deploy key, for the mirror. Set its file as `cluster.argoCD.deployKeys.kubeaid.privateKeyFilePath`.

## Git access (SSH only)

`kubeaid-config` is reached over SSH with two keys. Personal access tokens are not used.

| Key | Used by | Access |
| --- | --- | --- |
| Push key | `clusteraid` on your machine | Read and write |
| Argo CD deploy key | Argo CD in the cluster | Read only |

`clusteraid config generate` creates both. On GitHub it logs you in with a code and adds them to the repository. On
other Git servers you add the two public keys it prints. The push key can also come from your SSH agent, which you need
for a key with a passphrase or on a hardware token. See
[Git and SSH keys](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/git-ssh-keys.md).

## AWS

- Credentials of an administrator of the account. Bootstrap creates a CloudFormation stack with IAM roles, a VPC, load
  balancers and EC2 instances. Use a profile in `~/.aws`, or export `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY`.
- `AWS_REGION`, or the region of your profile, set to the region the cluster will run in.
- An [EC2 key pair](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/aws.md#ec2-key-pair) in the region
  you use. For EKS its name has to be `default`.
- For self-managed clusters, two [machine images](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/aws.md#machine-images)
  with Kubernetes in them, one for the control plane and one for the workers. You build them yourself.

## Azure

- A [service principal](https://learn.microsoft.com/en-us/entra/identity-platform/quickstart-register-app) with the
  Contributor role on the subscription. Self-managed clusters also need it to assign roles, so give it Owner or User
  Access Administrator as well. Its secret expires after one year, so note the date.
- For self-managed clusters, a tenant without another self-managed KubeAid cluster.
- For self-managed clusters, two RSA key pairs. ClusterAid doesn't take ed25519 for either.

  ```bash
  # Logs in to the virtual machines
  ssh-keygen -t rsa -b 4096 -f ~/.ssh/azure-vm

  # Signs the cluster's ServiceAccount tokens
  ssh-keygen -t rsa -b 4096 -f ~/.ssh/azure-oidc-issuer -N ""
  ```

- For AKS clusters, a preview feature on the subscription, because Cilium replaces kube-proxy:

  ```bash
  az feature register --namespace Microsoft.ContainerService --name KubeProxyConfigurationPreview
  # Wait until this prints Registered
  az feature show --namespace Microsoft.ContainerService --name KubeProxyConfigurationPreview \
    --query properties.state -o tsv
  az provider register --namespace Microsoft.ContainerService
  ```

## Hetzner

- An HCloud API token with read and write access, in every mode. Create it in the Hetzner Console, in the project the
  cluster will use, under **Security > API tokens**.
- An SSH key pair. HCloud and Robot each refuse a public key they already have under another name. Bare metal and hybrid
  clusters need it as a file without a passphrase, not in an SSH agent.
- For bare metal and hybrid clusters, a Robot web service user (**Settings > Web service and app settings** in
  [Robot](https://robot.hetzner.com)), and servers with at least two disks that boot in UEFI mode. The
  [server buying guide](../guides/hetzner/hetzner-server-buy-guides.md) has sizes.

> [!CAUTION]
> Installing on a dedicated server erases its disks. Check that a server holds nothing you want before you put it in the
> config.

## Your own servers

See [Bare metal](../hosting/bare-metal.md#server-requirements).

Next: [Pre-configuration](./pre-configuration.md).
