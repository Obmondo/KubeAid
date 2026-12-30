# Cluster design

How we lay out Kubernetes clusters, and why: the control plane, storage, databases and memory settings. Read it before
you write a cluster's `general.yaml`. The settings themselves are in the
[ClusterAid configuration reference](https://github.com/Obmondo/ClusterAid/blob/main/docs/reference/config-reference.md).

## Recommendations

| Topic | Production | Test cluster |
| ----- | ---------- | ------------ |
| Control plane | 3 nodes that run nothing else | 1 node |
| Workers | 3 or more | 1 or more |
| Storage, cloud servers | The provider's volumes | The same |
| Storage, bare metal | Rook Ceph, or local disks for databases that replicate | Local disks |
| PostgreSQL on volumes that can move to another node | 1 instance, plus backups | 1 instance |
| PostgreSQL on local disks | 2 or more instances, plus backups | 1 instance |

A production cluster on bare metal or on a mix of cloud and bare metal then looks like this:

```mermaid
flowchart LR
  subgraph cp["Control plane, 3 small nodes, tainted"]
    etcd["etcd, API server,<br/>scheduler, controllers"]:::cli
  end
  subgraph workers["Workers, 3 or more"]
    apps["Apps"]
    db["PostgreSQL<br/>1 instance"]
    ceph[("Rook Ceph<br/>3 copies of the data")]:::good
  end
  bucket[("Backups, outside<br/>the cluster")]:::repo

  etcd -->|"schedules Pods"| workers
  apps --> ceph
  db --> ceph
  db -->|"backup"| bucket
  class cp,workers group

  classDef cli fill:#eef2ff,stroke:#6366f1,stroke-width:2px,color:#1e1b4b
  classDef repo fill:#fffbeb,stroke:#d97706,color:#451a03
  classDef good fill:#f0fdf4,stroke:#16a34a,stroke-width:2px,color:#052e16
  classDef group fill:transparent,stroke:#94a3b8
  classDef default fill:#ffffff,stroke:#94a3b8,color:#0f172a
```

## Control plane

Use three nodes. etcd needs a majority, so three nodes survive the loss of one. Two are no better than one.

### Keep workloads off it

Workloads on control plane nodes cause problems that look random:

- A Pod that uses too much memory can get etcd or the API server killed.
- A busy CPU makes the scheduler and the controllers slow.
- Disk writes from workloads slow down etcd, and with it every `kubectl` command and deployment.
- A Pod that breaks out of its container is on the machine that holds etcd, with every Secret of the cluster.

We have seen this happen. The workers were full because of a volume limit, the control plane had no taint, and the Pods
that went there caused out-of-memory kills and an unstable cluster.

Kubeadm, which Cluster API uses, sets the `node-role.kubernetes.io/control-plane:NoSchedule` taint. Check that nobody
removed it:

```bash
kubectl get nodes -l node-role.kubernetes.io/control-plane \
  -o custom-columns=NAME:.metadata.name,TAINTS:.spec.taints
```

Put it back:

```bash
kubectl taint nodes <node> node-role.kubernetes.io/control-plane:NoSchedule --overwrite
```

Pods that already run there stay until you delete them. On a cluster with a single node, leave the taint off, or nothing
can run. EKS and AKS don't show you their control plane nodes.

### Arm servers

We use small Arm servers for the control plane. They are fast enough for it, and ClusterAid suggests Arm types for the
control plane on AWS and Hetzner Cloud. Compare the price with x86 servers of the same size, and check that your region
has the type in stock.

Workers can be x86. DaemonSets such as Cilium run on both kinds of node, so their images must exist for both. Check your
own images before you use Arm for workers.

## Storage

Use the cloud provider's volumes in a cloud, and Rook Ceph on bare metal. Databases that replicate themselves can use
local disks. [Choose your storage](./guides/choose-storage.md) compares the options and shows how to test one.

### Few options on purpose

For storage that survives the loss of a node, we support the cloud provider's volumes and Ceph, and nothing else. Every
extra option gives more combinations that can fail in production. Ceph is old, widely used and proven on large
installations. When something breaks, a small stack that we know well is easier to repair.

### Volume limits

Hetzner Cloud allows [16 volumes per server](https://docs.hetzner.com/cloud/volumes/faq/). It is a limit of the
platform, so the driver can't work around it. Small databases use up the slots quickly. An Odoo installation with one
volume and two PostgreSQL instances needs three, so five installations take 15 slots, and that is without monitoring and
logs.

AWS and Azure have limits as well. On many AWS instance types, volumes share a limit of 28 with network interfaces. See
[EBS volume limits](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/volume_limits.html) and the maximum data disks
of your [Azure VM size](https://learn.microsoft.com/en-us/azure/virtual-machines/sizes/overview).

To see how close each node is:

```bash
kubectl get csinode -o custom-columns='NODE:.metadata.name,LIMIT:.spec.drivers[*].allocatable.count'
kubectl get volumeattachments -o custom-columns='NODE:.spec.nodeName' --no-headers | sort | uniq -c
```

If you reach the limit:

1. Run one instance of each database that is on cloud volumes.
2. Add workers. More small ones give you more slots than a few large ones.
3. Move to bare metal with Ceph.

As a rule of thumb, plan for Ceph from the start if you expect more than ten apps that store data.

## Databases

Replicate the data in one place, either in the storage or in the database.

| Storage | PostgreSQL instances | If a node fails |
| ------- | -------------------- | --------------- |
| Hetzner, AWS EBS and Azure volumes, Ceph | 1 | The database can start on another node with the same volume, but not at once |
| Local disks | 2 or more | A replica on another node takes over |

With a cloud volume or Ceph, a second instance uses another volume slot and as much CPU and memory again, and gives you
little: if the node fails, the database can start on another node with the same volume.

That is not instant. If a node dies without warning, the database Pod stays `Terminating` and keeps its volume until the
node is back or replaced. Cluster API replaces HCloud workers that are `NotReady` for 3 minutes. It doesn't replace
workers on dedicated servers or on self-managed AWS and Azure. There the database is down until you
[mark the node as out of service](#a-database-doesnt-start-after-a-node-failure). Run a second instance if you can't
accept that. A second instance also makes sense if you need it to spread many read queries. None of our own workloads is
large enough for that.

With local disks the database has to keep the copy itself. Use two or more instances on different nodes.

A replica is not a backup. It copies a wrong `DELETE` within a second. Set up [backups](./operations/backup-restore.md)
in both cases.

### PostgreSQL settings

Charts that need PostgreSQL create a CloudNativePG cluster from `global.postgresql`. In the app's values file:

```yaml
global:
  postgresql:
    instances: 1                    # 2 or more on local disks
    size: 10Gi
    storageClass: rook-ceph-block   # a class from `kubectl get storageclass`
```

Some charts have two instances by default, so check the chart's `values.yaml`. More settings are in
[kubeaid-addons](../argocd-helm-charts/kubeaid-addons/README.md).

## Memory and CPU

To fit more on a node, lower the requests and leave the memory limits alone.

| Setting | What it does | Lower it? |
| ------- | ------------ | --------- |
| Memory request | Reserves memory when the Pod is scheduled | Yes, down to what the app normally uses |
| Memory limit | The container is killed when it uses more | No |
| CPU request | Reserves CPU, and sets the share when the node is busy | Yes, carefully |
| CPU limit | Slows the container down when it uses more | Only if you accept a slower app |

```yaml
resources:
  requests:
    cpu: 100m
    memory: 256Mi   # what it normally uses
  limits:
    memory: 512Mi   # what it uses at its peak, with some room
```

If the requests are far below what the Pods really use, the node itself runs out of memory. Look at the real use first:

```bash
kubectl top nodes
kubectl top pods -A --sort-by=memory
```

Find containers that were killed for using too much:

```bash
kubectl get pods -A -o json | jq -r '
  .items[]
  | select(any(.status.containerStatuses[]?; .lastState.terminated.reason == "OOMKilled"))
  | "\(.metadata.namespace)/\(.metadata.name)"'
```

## Hetzner

Hetzner Cloud is cheap and quick to set up. The volume limit makes it a poor fit for many stateful apps, and we
sometimes see its API time out, which delays attaching volumes. We use it for test clusters, small production clusters
and control planes.

For larger production clusters we recommend Hetzner's dedicated servers as workers, with Ceph on their NVMe disks and
the control plane on small cloud servers. Ceph copies all data between the nodes. With a lot of writes, a 10 Gbit/s
network card in each worker makes that faster and shortens recovery after a disk failure.

[Choosing Hetzner servers](./guides/hetzner/hetzner-server-buy-guides.md) says which ones to order.

## Troubleshooting

### Pods run on the control plane nodes

The taint is missing. [Put it back](#keep-workloads-off-it), then delete the Pods so that they move to a worker.

### A Pod stays Pending with "exceed max volume count"

The full message is `node(s) exceed max volume count`: every node that fits has no volume slot left. See
[Volume limits](#volume-limits).

### A database doesn't start after a node failure

If its volume is on a local disk, the Pod can only run on the node that has the disk. Bring the node back, or restore
the database from a [backup](./operations/backup-restore.md). To avoid it, run two or more instances on local disks.

If the volume can move, the failed node still holds it. The old Pod stays `Terminating`. For a StatefulSet or a
PostgreSQL cluster no new Pod starts. A Deployment starts one, but `kubectl describe pod` shows `Multi-Attach error` for
it. That doesn't end by itself while the node is down. If the node won't be back soon, mark it as out of service:

> [!CAUTION]
> Switch the server off first, in the provider's console, and check that it is off. If the old database still runs, two
> servers write to the same volume and destroy the data.

```bash
kubectl taint nodes <node> node.kubernetes.io/out-of-service=nodeshutdown:NoExecute
```

Kubernetes then deletes the Pods of that node and frees their volumes, and the database starts on another node. Remove
the taint only after the server has started again:

```bash
kubectl taint nodes <node> node.kubernetes.io/out-of-service=nodeshutdown:NoExecute-
```

See [Non-graceful node shutdown](https://kubernetes.io/docs/concepts/cluster-administration/node-shutdown/#non-graceful-node-shutdown)
in the Kubernetes documentation.
