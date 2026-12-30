# Installation

`clusteraid cluster bootstrap` builds the cluster from the config you made in
[Pre-configuration](./pre-configuration.md). The command is the same for every provider.

## Installing ClusterAid

```bash
curl -fsSL https://raw.githubusercontent.com/Obmondo/ClusterAid/main/scripts/install.sh | sh
clusteraid version
```

The script works on Linux and macOS, x86_64 and arm64. It installs to `/usr/local/bin` and asks for `sudo` when it needs
it.

With Nix:

```bash
nix profile install github:Obmondo/clusteraid
```

The [releases page](https://github.com/Obmondo/ClusterAid/releases) has archives for Linux and macOS, and packages for
Debian and Ubuntu (`.deb`), Fedora and RHEL (`.rpm`), Alpine (`.apk`) and Arch Linux (`.pkg.tar.zst`), each for `amd64`
and `arm64`. On Debian or Ubuntu:

```bash
VERSION=v0.35.0
PACKAGE=clusteraid_${VERSION}_linux_$(dpkg --print-architecture).deb

curl -fsSLO "https://github.com/Obmondo/ClusterAid/releases/download/$VERSION/$PACKAGE"
sudo dpkg -i "$PACKAGE"
```

On Fedora or RHEL, download the `.rpm` with the same name and run `sudo rpm -i` on it.

To install an archive by hand and check its checksum, on Linux x86_64:

```bash
VERSION=v0.35.0
BASE=https://github.com/Obmondo/ClusterAid/releases/download/$VERSION

curl -fsSLO "$BASE/clusteraid_Linux_x86_64.tar.gz"
curl -fsSLO "$BASE/clusteraid_${VERSION#v}_checksums.txt"
sha256sum -c "clusteraid_${VERSION#v}_checksums.txt" --ignore-missing

tar -xzf clusteraid_Linux_x86_64.tar.gz clusteraid
sudo install clusteraid /usr/local/bin/
```

The other archives are `clusteraid_Linux_arm64`, `clusteraid_Darwin_x86_64` and `clusteraid_Darwin_arm64`.

## Bootstrap

Docker must be running. Check the config first, then build:

```bash
clusteraid config check
clusteraid cluster bootstrap
```

A local cluster takes about 5 to 10 minutes. On other platforms, expect 20 to 30 minutes or more.

Add `--cluster-name <cluster>` if you have more than one saved cluster, or `--configs-directory <dir>` if you keep the
config elsewhere.

> [!NOTE]
> On AWS, Azure and Hetzner this creates machines you pay for. [Cloud providers](../hosting/cloud-providers.md) lists
> what is created on each.

### The pull request

Bootstrap writes the cluster's configuration to `kubeaid-config` on a branch named `kubeaid-<cluster>-<timestamp>`.

- On GitHub it opens the pull request and merges it.
- On another Git server, or when GitHub needs a review, it shows a link and waits. Merge it with a merge commit, not a
  squash or rebase, and press ENTER.

It may do this more than once in a run.

On Hetzner dedicated servers, the end of the run asks whether to turn on the host firewall. If you say yes:

- Only the nodes can reach the Kubernetes API from then on. You need a VPN or an SSH tunnel. The prompt shows the
  command, and [Reach the API when it's closed][api-closed] explains it.
- ClusterAid turns the firewall on at once, and pushes the setting to a branch of its own. It doesn't merge that one.
  Merge its pull request yourself before you sync the `cilium` app, so that Git matches the cluster.

[api-closed]: https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/hetzner.md#reach-the-api-when-its-closed-to-the-internet

### What happens

On AWS, Azure and Hetzner:

```mermaid
flowchart LR
  cli["clusteraid<br/>on your machine"]:::cli -->|"1. pushes config"| repo["kubeaid-config"]:::repo
  cli -->|"2. starts"| mgmt["Temporary K3D cluster<br/>with Cluster API"]
  mgmt -->|"3. creates machines"| main["Your cluster"]:::good
  repo -->|"4. Argo CD installs apps"| main

  classDef cli fill:#eef2ff,stroke:#6366f1,stroke-width:2px,color:#1e1b4b
  classDef repo fill:#fffbeb,stroke:#d97706,color:#451a03
  classDef good fill:#f0fdf4,stroke:#16a34a,stroke-width:2px,color:#052e16
  classDef default fill:#ffffff,stroke:#94a3b8,color:#0f172a
```

Near the end, the Cluster API objects move from the K3D cluster into your cluster, which manages its own machines from
then on. This is called the pivot.

Your own servers with KubeOne need no K3D cluster: `clusteraid` installs Kubernetes on them over SSH. For a local
cluster, the K3D cluster is your cluster.

Some runs stop for your input:

- Dedicated Hetzner servers: it prints which disks it will erase and waits for `yes`.
- VPN clusters: it waits for DNS records and shows the address each one needs. It gives up after 10 minutes, and you can
  run it again.

The full log of each run is in `~/.config/clusteraid/<cluster>/logs/`.

### If it stops

Read the error, fix the cause and run the same command again. It continues with what is already there.

> [!CAUTION]
> Don't delete the K3D management cluster to start over on a cloud. Until the pivot is done, it holds the only record
> of the machines it created. If the run stopped during the pivot, follow
> [Recover from an unfinished clusterctl move](https://github.com/Obmondo/ClusterAid/blob/main/docs/operations/clusterctl-move-recovery.md).

Common causes:

| Message or symptom | Do this |
| --- | --- |
| Can't connect to Docker | Start Docker |
| `machine type "..." not found` | Choose a type Hetzner sells in your region. See [Pre-configuration](./pre-configuration.md#hetzner) |
| `Missing Region` on AWS | Export `AWS_REGION`, with the same region as in `general.yaml` |
| The deploy key can't read or push | Add it to the repository. See [Git and SSH keys][keys] |
| `CheckDisk failed` on a dedicated server | See [Hetzner hardware failures](../guides/hetzner/hetzner-hardware-failures.md) |

The [ClusterAid troubleshooting guide][trouble] lists many more.

[keys]: https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/git-ssh-keys.md
[trouble]: https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/troubleshooting.md

## Access the cluster

Bootstrap ends with the line that points `kubectl` at the new cluster. On Linux, for a cloud cluster:

```bash
export KUBECONFIG=~/.config/clusteraid/<cluster>/kubeconfigs/main.yaml
kubectl get nodes
```

Every node should be `Ready`.

On a local K3D or k0s cluster the file is `kubeconfigs/management/host.yaml`. On macOS the directory is
`~/Library/Application Support/clusteraid/`, so put quotes around the path. `clusteraid cluster status` prints the path
too.

On a VPN cluster with three control-plane nodes, bootstrap turns off the public API at the end. Follow the
[post-bootstrap guide](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/post-bootstrap.md) to join its NetBird
network.

Next: [Post-configuration](./post-configuration.md).
