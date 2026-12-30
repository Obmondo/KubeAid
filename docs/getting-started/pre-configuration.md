# Pre-configuration

You describe the cluster in two files. `clusteraid` writes both from your answers.

| File | Holds | Where it is kept |
| --- | --- | --- |
| `general.yaml` | Provider, machines, versions, Git repositories | Your machine. Bootstrap copies it to `kubeaid-config` |
| `secrets.yaml` | Cloud credentials and passwords | Your machine and your password manager. Never in Git |

## Install the CLI

```bash
curl -fsSL https://raw.githubusercontent.com/Obmondo/ClusterAid/main/scripts/install.sh | sh
clusteraid version
```

Other ways to install it are in [Installation](./installation.md#installing-clusteraid).

## Generate the config

```bash
clusteraid config generate
```

It asks which provider you use, then for what that provider needs, and for your `kubeaid-config` repository. The files
land here:

```text
~/.config/clusteraid/<cluster>/
├── configs/
│   ├── general.yaml
│   └── secrets.yaml
├── kubeconfigs/     # after bootstrap
└── logs/            # one file per run
```

On macOS the directory is `~/Library/Application Support/clusteraid/`. To keep the files somewhere else, add
`--configs-directory <dir>` here and to every later command.

With one saved cluster, later commands find it by themselves. With more than one, add `--cluster-name <cluster>`.

At the end it asks whether to bootstrap now. Choose "Later" to look at the files first.

## Review general.yaml

Every field is in the
[config reference](https://github.com/Obmondo/ClusterAid/blob/main/docs/reference/config-reference.md). The ClusterAid
guides for [AWS](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/aws.md),
[Azure](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/azure.md) and
[Hetzner](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/hetzner.md) have complete examples.

These are the fields to look at before a first bootstrap:

- `cluster.name` can't contain dots, and you can't change it later.
- `cluster.k8sVersion` must be a version ClusterAid supports for your provider. See
  [Kubernetes version support](https://github.com/Obmondo/ClusterAid/blob/main/docs/reference/kubernetes-version-support.md).
- `forkURLs.kubeaid.version` is the KubeAid release the cluster runs. Use a tag from the
  [releases page](https://github.com/Obmondo/KubeAid/releases).
- `cluster.acmeEmail` is your address for Let's Encrypt. With it, bootstrap sets up TLS certificates for the apps you
  publish. `config generate` asks for it only on VPN clusters, so add it yourself on others.
- The machine types and counts cost money. The defaults are three control-plane nodes on AWS and Azure.

The top of a generated file looks like this, without the less common fields:

```yaml
git:                                # the push key, used by clusteraid
  sshUsername: git
  useSSHAgent: false                # or true, without privateKeyFilePath
  privateKeyFilePath: /home/you/.ssh/my-cluster-push

forkURLs:
  kubeaid:
    url: https://github.com/Obmondo/KubeAid.git
    version: 42.0.0
  kubeaidConfig:
    url: git@github.com:<your-org>/kubeaid-config.git

cluster:
  name: my-cluster
  k8sVersion: v1.36.7
  argoCD:
    deployKeys:
      kubeaidConfig:                # the read-only key, used by Argo CD
        privateKeyFilePath: /home/you/.ssh/my-cluster-argocd
```

The `cloud` section has exactly one provider under it.

### AWS

`config generate` sets the region, the EC2 key pair, the control plane and one group of workers. A second group looks
like the first with another `name`:

```yaml
cloud:
  aws:
    region: eu-west-1
    sshKeyName: <key-pair>
    controlPlane:
      instanceType: t4g.medium
      replicas: 3
      ami:
        id: <arm64-ami-id>
    nodeGroups:
      - name: workers
        instanceType: c6i.xlarge
        sshKeyName: <key-pair>
        ami:
          id: <amd64-ami-id>
        rootVolumeSize: 35
        cpu: 4
        memory: 8
        minSize: 3
        maxSize: 6
```

Each AMI must have Kubernetes in it, at the version in `cluster.k8sVersion`, and fit the CPU architecture of the instance
type. `config generate` fills in plain Ubuntu images, so replace both IDs with the
[images you built](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/aws.md#machine-images).

You don't have to look up `cpu` and `memory`: `clusteraid` reads them from AWS and uses those, whatever the file says.

### AWS EKS (managed control plane)

```yaml
cloud:
  aws:
    region: eu-west-1
    eks: true
```

AWS runs the control plane and picks the node images. Leave `controlPlane`, `sshKeyName` and the AMI fields out.
At least one node group is required, in the same form as above but without `sshKeyName` and `ami`.

EKS and AKS clusters are upgraded [in Git](./basic-operations.md#eks-and-aks), not with `clusteraid cluster upgrade`.

### Azure

Self-managed clusters need the two RSA keys from [Prerequisites](./prerequisites.md#azure): `sshPublicKey` for the
virtual machines, and `workloadIdentity.openIDProviderSSHKeyPair` for the token signing key. `storageAccount` must be
unique in all of Azure, 3 to 24 lowercase letters and digits.

### Azure AKS (managed control plane)

```yaml
cloud:
  azure:
    aks: true
    tenantID: <tenant-id>
    subscriptionID: <subscription-id>
    location: westeurope
    nodeGroups:
      - name: default
        vmSize: Standard_F4s_v2
        diskSizeGB: 128
        cpu: 4
        memory: 8
        minSize: 3
        maxSize: 6
```

Leave out `controlPlane`, `sshPublicKey`, `canonicalUbuntuImage`, `storageAccount`, `workloadIdentity` and
`aadApplication`. Node group names become AKS agent pool names: 1 to 12 lowercase letters and digits, starting with a
letter. The first group is the pool AKS runs its own system pods on.

### Hetzner

`cloud.hetzner.mode` is `hcloud`, `bare-metal` or `hybrid`. Settings for dedicated servers go under
`cloud.hetzner.bareMetal`, in camel case. `cloud.bare-metal`, with a hyphen, is something else: your own servers, see
below.

Hetzner sells different server types in different locations, and a type can be sold out. So check both types before you
bootstrap. `hcloud server-type list` shows the types and where they are sold.

| Servers | Setting under `cloud.hetzner` | Type |
| --- | --- | --- |
| Control plane | `controlPlane.hcloud.machineType` | `cax21` by default, an Arm type. If it's sold out, use an x86 type such as `cpx32` |
| Workers | `nodeGroups.hcloud[].machineType` | One that is sold in your region, for example `cpx32` |

Keep HCloud servers in `fsn1`, `nbg1` or `hel1`. The private network is always created in the `eu-central` zone.

For dedicated servers, check each server ID and each disk WWN twice. Those disks are erased.

### Your own servers

`cloud.bare-metal` lists the address of each control-plane node and worker. Use private addresses (`10.0.0.0/8`,
`172.16.0.0/12` or `192.168.0.0/16`): the nodes talk to each other on them.

### Local

```yaml
cloud:
  local: {}
```

This gives a K3D cluster. For k0s, see the
[local k0s guide](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/local-k0s.md).

## Review secrets.yaml

`config generate` fills it in. It holds only what your provider needs:

```yaml
aws:
  accessKeyID: <access key ID>
  secretAccessKey: <secret access key>
  sessionToken: <session token>          # only with temporary credentials
```

```yaml
azure:
  clientID: <service principal client ID>
  clientSecret: <service principal secret>
```

```yaml
hetzner:
  apiToken: <hcloud token>
  robot:                                 # only for bare metal and hybrid
    user: <web service user>
    password: <web service password>
```

There are no Git credentials and no Argo CD password in it.

### Keycloak / NetBird / ACME (VPN-type clusters)

A Hetzner HCloud cluster with `cluster.type: vpn` runs NetBird and Keycloak, and you reach its API through the VPN. The
`keycloak`, `netbird` and `acme` keys hold their secrets. Values you leave empty are generated on the first run where
that is possible. The
[VPN cluster architecture](https://github.com/Obmondo/ClusterAid/blob/main/docs/architecture/hetzner-hcloud-vpn-cluster.md)
explains the parts.

It needs a ClusterAid release newer than `v0.35.0`, and KubeAid 42.0.0 or newer in `forkURLs.kubeaid.version`. You must
be able to add DNS records for its domains while bootstrap runs.

## Check and store

```bash
clusteraid config check
```

It checks the config, Docker, both Git keys and, on a cloud, that the machine types exist. It creates nothing. It
stops at the first mistake in the config, so run it again after each fix.

Then put `secrets.yaml` in your password manager. With [pass](https://www.passwordstore.org/):

```bash
pass insert -m kubeaid/<cluster>/secrets.yaml < ~/.config/clusteraid/<cluster>/configs/secrets.yaml
```

Next: [Installation](./installation.md).
