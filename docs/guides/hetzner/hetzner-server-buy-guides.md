# Choosing Hetzner servers

What to order for a KubeAid cluster on Hetzner. Prices change, so check
[Hetzner Cloud](https://www.hetzner.com/cloud/), [dedicated servers](https://www.hetzner.com/dedicated-rootserver/) and
the [server auction](https://www.hetzner.com/sb/) for them.

## Choose a layout

| Layout | Choose it when |
| --- | --- |
| HCloud only | The load changes, or you want to start small. Workers are added and removed by themselves |
| Hybrid | You need a lot of CPU, memory or disk for the money, all the time. The usual choice for production |
| Bare metal only | You want no cloud servers in the cluster. You add and remove servers yourself |

In a hybrid cluster the control plane runs on small HCloud servers and the workload on dedicated ones. That way you
don't pay for a dedicated server that does little.

| Layout | Control plane | Workers |
| --- | --- | --- |
| HCloud, test | 1 HCloud server | 1 or more HCloud servers |
| HCloud, production | 3 HCloud servers | 3 or more HCloud servers |
| Hybrid, production | 3 HCloud servers | 3 or more dedicated servers |
| Bare metal, test | 1 dedicated server | 1 dedicated server |
| Bare metal, production | 3 dedicated servers | 3 or more dedicated servers |

The control plane needs an odd number. With three, the cluster survives the loss of one. With one, the Kubernetes API is
down while that server is down.

Order at least three dedicated workers if your apps need storage: Rook Ceph is only installed from three up.

## HCloud servers

- Control plane: `cax21` (Arm, 4 vCPU, 8 GB) is ClusterAid's default.
- Workers: anything that fits your apps. `cax41` (Arm, 16 vCPU, 32 GB) is a good size for general use. Check that your
  own container images are built for arm64, or choose an x86 type.
- Not every type is sold in every location, and the Arm types (`cax`) can be sold out everywhere. Before you bootstrap,
  check the control-plane type and
  [set the worker type](../../getting-started/pre-configuration.md#hetzner). If `cax21` isn't available, use an x86 type
  such as `cpx32` for the control plane too, in `cloud.hetzner.controlPlane.hcloud.machineType`.

`hcloud server-type list` shows every type. `hcloud server-type describe <type>` shows for each location if it is
`Available` now.

An HCloud server can have at most 16 volumes. If you run many small databases, choose more small workers over a few
large ones. A volume can only be attached to a server in the same location. Storage on dedicated servers, from Ceph or
local disks, doesn't have the limit of 16.

## Dedicated servers

Every server needs at least two disks of 512 GB or more. KubeAid mirrors the operating system (80 GB) and a ZFS pool
(220 GB) over the two fastest, and gives the rest to Ceph.
With a 5 Gbit/s network card or faster, ZFS goes on the two slowest instead. From the start, Ceph uses at most two NVMe
and two SATA disks of a server. See [how disks are used](../../hosting/cloud-providers.md#bare-metal-mode).

| Role | Memory | Disks |
| --- | --- | --- |
| Worker | 64 GB | 2 x 1 TB NVMe |
| Control plane | 8 GB or more | 2 x 512 GB |
| Backup server, outside the cluster | 32 GB | 4 x 10 TB enterprise HDD |

- Buy from the auction to save money. The disks there are used, and some fail the check before the install. See
  [hardware failures](./hetzner-hardware-failures.md).
- Choose ECC memory for servers that hold data.
- Put servers with the same role in the same country but in different datacenters, so that one datacenter failure
  doesn't take all of them.
- Keep backups on a server that isn't part of the cluster.
- Don't run public services on control-plane nodes. If you have to run some apps there, give the servers the memory and
  disks of a worker.

### Network

A 1 Gbit/s card is enough for most clusters. If you use Ceph a lot, a 10 Gbit/s card in each worker makes copying data
between them faster. You don't need a 10 Gbit/s uplink for that. The uplink is a separate product, and only matters for
traffic to the internet.

## Before you bootstrap

- Dedicated servers show as ready in [Robot](https://robot.hetzner.com).
- They boot in UEFI mode. Newer models do. On one from before 2021, start the rescue system and check that
  `/sys/firmware/efi` exists.
- There is nothing on their disks you want. They are erased.
- You have the ID of each server, and a private IP address picked for it.
- For three dedicated control-plane servers, you ordered a
  [Failover IP](https://docs.hetzner.com/robot/dedicated-server/ip/failover/).

Then continue with [Prerequisites](../../getting-started/prerequisites.md#hetzner).
