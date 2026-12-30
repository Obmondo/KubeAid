# Cloud providers

What ClusterAid builds on AWS, Azure and Hetzner, and what to know about each before you start. The steps are in
[Getting started](../getting-started/README.md), and every field is in the
[config reference](https://github.com/Obmondo/ClusterAid/blob/main/docs/reference/config-reference.md).

On all three, Cluster API creates and replaces the machines, and Cilium is the network, without kube-proxy. Hetzner
HCloud, AWS and Azure clusters add and remove workers by themselves, between the `minSize` and `maxSize` you set.

What stays behind after you delete a cluster, some of it billed, is in
[Delete a cluster](../getting-started/basic-operations.md#delete-a-cluster).

## AWS

`config generate` sets up a cluster in its own VPC (`10.14.0.0/22`). With the defaults you pay for:

- three `t4g.medium` control-plane nodes and three `c6i.xlarge` workers, growing to six
- a network load balancer for the Kubernetes API
- a NAT gateway with an Elastic IP in up to three availability zones
- a bastion host

A new AWS account may not have the vCPU or Elastic IP quota for that. Check Service Quotas first.

### AWS storage

A self-managed cluster has no StorageClass. Add the [aws-ebs-csi-driver](../../argocd-helm-charts/aws-ebs-csi-driver/)
chart before you run anything with a PersistentVolumeClaim.

### AWS EKS

Set `cloud.aws.eks: true` and AWS runs the control plane. The
[config example](../getting-started/pre-configuration.md#aws-eks-managed-control-plane) shows the fields.

EKS clusters come with the EBS driver and a `gp3` StorageClass, but the nodes may not create volumes until you allow it.
Do this once per AWS account, after the first bootstrap:

```bash
aws iam attach-role-policy \
  --role-name nodes.cluster-api-provider-aws.sigs.k8s.io \
  --policy-arn arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy
```

Until then, volumes stay `Pending`.

The AWS credentials from bootstrap stay in an EKS cluster, because Cluster API keeps using them. Don't use credentials
that expire, such as an SSO session.

### AWS backups

With a `cloud.disasterRecovery` section, bootstrap creates two S3 buckets and installs Velero. kube2iam gives Velero its
IAM role, so no AWS key is stored in the cluster for it.

The backup of the Sealed Secrets key needs its own access key, in `disasterRecovery.sealedSecretsBackups` in
`secrets.yaml`, and a ClusterAid release newer than v0.35.0. Without them it is off. Check for the CronJob:

```bash
kubectl get cronjobs -n sealed-secrets
```

To back up the data in your volumes too, add a `VolumeSnapshotClass`, as in the
[ClusterAid guide](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/aws.md#disaster-recovery).

EKS clusters get the same backups.

## Azure

Everything goes in one resource group, named after the cluster. Bootstrap uses [Crossplane](https://www.crossplane.io)
to create the resource group, a storage account and a managed identity, then Cluster API creates the network, load
balancer and virtual machines.

- The storage account name must be unique in all of Azure.
- One Azure tenant can hold one self-managed KubeAid cluster, because the IDs of its role assignments are fixed.
- The storage account has a public container with the cluster's token signing keys. They are public keys: Azure reads
  them to check tokens from the cluster.
- An Azure Bastion host is created and billed by the hour. No setting turns it off.

### Azure AKS

Set `cloud.azure.aks: true` and Azure runs the control plane. The
[config example](../getting-started/pre-configuration.md#azure-aks-managed-control-plane) shows the fields, and
[Prerequisites](../getting-started/prerequisites.md#azure) has the preview feature you have to turn on first. AKS
clusters need no storage account, SSH key or signing key.

### Azure backups

With a `cloud.disasterRecovery` section on a self-managed cluster, bootstrap creates the storage and installs Velero.
Keep the names `velero-backups` and `sealed-secrets-backups`: the containers are always created with those names.
To back up the data in your volumes too, add a `VolumeSnapshotClass`, as in the
[ClusterAid guide](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/azure.md#disaster-recovery).

## Hetzner

| Mode | Control plane | Workers | Adds workers by itself |
| --- | --- | --- | --- |
| `hcloud` | HCloud servers | HCloud servers | Yes |
| `bare-metal` | Dedicated servers | Dedicated servers | No |
| `hybrid` | HCloud servers | Dedicated servers, and HCloud groups if you want | Only the HCloud groups |

Pods reach each other over VXLAN in all three, so nothing has to be routed in Hetzner's network.

Not sure what to order? See the [server buying guide](../guides/hetzner/hetzner-server-buy-guides.md).

### HCloud mode

Choose a worker type that is sold in your region before you bootstrap. See
[Pre-configuration](../getting-started/pre-configuration.md#hetzner). The defaults are `cax21` control-plane servers in
`hel1` and three to six workers. A NAT gateway server and a load
balancer for the Kubernetes API come on top.

Hetzner's Arm types (`cax`) can be sold out. Check that `hcloud server-type describe cax21` says `Available: yes` for
your region. If not, set `cloud.hetzner.controlPlane.hcloud.machineType` to an x86 type too, for example `cpx32`.

An HCloud server can have at most
[16 volumes](https://docs.hetzner.com/cloud/volumes/faq/). A node with many small databases can run out of volumes while
it has CPU and memory left, and new pods then stay `Pending`.

#### VPN clusters

An HCloud cluster can run NetBird and Keycloak, so that people and other clusters reach your Kubernetes APIs through a
VPN. Choose a new VPN cluster in `config generate`. It needs a ClusterAid release newer than `v0.35.0`, and KubeAid
`42.0.0` or newer in `forkURLs.kubeaid.version`.

Choose three control-plane nodes if the VPN must survive a lost server. Bootstrap then turns off the public address of
the API once you enter the NetBird API key. A cluster with a single node has no load balancer: the API stays on the
node's public IP. You can't add the load balancer and the private network later, so such a cluster can't grow to three
control-plane nodes. If yours has one control-plane node and a load balancer for the API, see
[HA control plane](../operations/vpn-cluster-ha-control-plane.md). How the parts fit together is in the
[VPN cluster architecture](https://github.com/Obmondo/ClusterAid/blob/main/docs/architecture/hetzner-hcloud-vpn-cluster.md).

### Bare metal mode

> [!CAUTION]
> The servers are reinstalled. Everything on the disks in your config is lost.

Every server needs at least two disks. ClusterAid scans them, shows a plan and waits for `yes` before it writes:

| Use | Disks | Size |
| --- | --- | --- |
| Operating system, mirrored | The two fastest | 80 GB each |
| ZFS pool for containerd, logs and local volumes, mirrored | Two, often the same ones | 220 GB each |
| Ceph | What is left on `sda`, `sdb`, `nvme0n1` and `nvme1n1` | |

On a server with a 5 Gbit/s network card or faster, ZFS goes on the slowest two disks, so that Ceph gets the fast ones.
[Bare-metal provisioning](https://github.com/Obmondo/ClusterAid/blob/main/docs/architecture/bare-metal-provisioning.md)
has the full rules.

Rook Ceph is only installed with three or more dedicated workers. With fewer there is no StorageClass until you add a
storage driver.

On a server with more disks, ClusterAid partitions the others in the same way, but Ceph leaves them empty. To use them,
widen the filter in `argocd-apps/values-rook-ceph.yaml` and sync `rook-ceph`. This one takes four of each. Another
`cluster bootstrap` writes the file again, so put your filter back in its pull request.

```yaml
rook-ceph-cluster:
  cephClusterSpec:
    storage:
      deviceFilter: "^(sd[a-d]6|nvme[0-3]n1p6)$"
```

Old data can stop the install with a permanent error: an LVM volume on a disk for the operating system, a Linux system
on another disk, or a RAID over both kinds. The error names the disk. The server is in the rescue system then. If you
want nothing from that disk, log in and remove the signatures from the partition:

```bash
vgchange -an
mdadm --stop --scan
wipefs -a /dev/<partition>
```

Then clear the error, and the install is tried again. During a bootstrap, use the
[kubeconfig of the management cluster](../guides/hetzner/hetzner-hardware-failures.md#accepting-a-disk-you-have-judged-healthy):

```bash
kubectl -n capi-cluster annotate hetznerbaremetalhost <server-id> capi.syself.com/permanent-error-
```

`cloud.hetzner.bareMetal.wipeDisks: true` erases every disk on every server of the cluster instead. Set it back to
`false` after the first install: a later reinstall would erase the Ceph and ZFS data.

Some used servers fail the disk check. [Hardware failures](../guides/hetzner/hetzner-hardware-failures.md) explains what
to do.

For a control plane that survives a lost server you need three servers and a Hetzner
[Failover IP](https://docs.hetzner.com/robot/dedicated-server/ip/failover/) for the API.

### Hybrid mode

One cluster with an HCloud control plane and dedicated servers as workers. A vSwitch connects the two networks.

Hybrid clusters run Hetzner's cloud controller manager twice, because it can't manage HCloud routes and dedicated
servers in one process:

| Deployment | Does |
| --- | --- |
| `ccm-hcloud` | Load balancers, the HCloud network and the internal addresses of HCloud nodes |
| `ccm-hetzner` | Node objects of the dedicated servers, with provider IDs like `hrobot://1234567` |

`ccm-hetzner` runs only the `cloud-node` and `cloud-node-lifecycle` controllers, so the two don't both manage load
balancers. Without `ccm-hcloud` the control-plane nodes have no internal address, and adding a second control-plane node
gets stuck waiting for etcd. An `hcloud` cluster runs only `ccm-hcloud`, and a `bare-metal` cluster only `ccm-hetzner`.

This is one cluster. To connect several clusters, see [Cluster mesh](./hybrid-setup.md).

### Floating IPs

An HCloud Floating IP can give the control plane or an egress gateway a fixed address. The
[hcloud-fip-controller](../../argocd-helm-charts/hcloud-fip-controller/README.md) chart moves it to another node when
one fails. The nodes must be set up to accept the address, with netplan or cloud-init; the chart doesn't do that.

## Provider guides

- [Kubernetes version support](https://github.com/Obmondo/ClusterAid/blob/main/docs/reference/kubernetes-version-support.md)
- [Add a bare-metal worker](https://github.com/Obmondo/ClusterAid/blob/main/docs/operations/add-bare-metal-worker.md)
- [Rotate Hetzner credentials](../guides/hetzner/rotate-cloud-credentials.md)
- [ClusterAid troubleshooting](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/troubleshooting.md)
