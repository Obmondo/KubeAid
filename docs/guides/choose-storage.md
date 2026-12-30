# Choose your storage

Every app that keeps data asks for a volume through a StorageClass. This page helps you pick the right one. The reasons
behind the choices are in [Cluster design](../cluster-design.md#storage).

## Quick answer

| Your cluster | Use |
| --- | --- |
| AWS, Azure or Hetzner Cloud | The provider's volumes |
| Bare metal, three or more storage nodes | [Rook Ceph](../../argocd-helm-charts/rook-ceph/README.md) |
| Bare metal, one or two nodes | [ZFS LocalPV](../../argocd-helm-charts/zfs-localpv/README.md) on a mirrored pool, and good backups |
| A database that keeps its own replicas on different nodes | Local volumes, ZFS LocalPV or [LocalPV](../../argocd-helm-charts/localpv-provisioner/README.md) |
| Testing on one machine | What the local cluster comes with |

## Compare them

| Storage | If the node is lost | If one disk fails | Snapshots | Pods on several nodes |
| --- | --- | --- | --- | --- |
| [AWS EBS](../../argocd-helm-charts/aws-ebs-csi-driver/README.md) | Moves to another node in the same zone | The provider handles it | Yes | No |
| [AWS EFS](../../argocd-helm-charts/aws-efs-csi-driver/README.md) | Still there | The provider handles it | No | Yes |
| [Azure Disk](../../argocd-helm-charts/azuredisk-csi-driver/README.md) | Moves to another node, in the same zone if the disk is zonal | The provider handles it | Yes | No |
| [Hetzner Cloud volumes](../../argocd-helm-charts/hcloud-csi-driver/README.md) | Moves to another node in the same location | The provider handles it | No | No |
| [Rook Ceph](../../argocd-helm-charts/rook-ceph/README.md) block | Moves to another node, three copies | Other copies are used | Yes | No |
| Rook Ceph filesystem | Still there, three copies | Other copies are used | Yes | Yes |
| [ZFS LocalPV](../../argocd-helm-charts/zfs-localpv/README.md) | Gone, or unavailable until the node is back | Survives in a mirrored pool | Yes | No |
| [LocalPV](../../argocd-helm-charts/localpv-provisioner/README.md) | Gone, or unavailable until the node is back | Gone, unless the disks are mirrored | No | No |

"Moves" is not instant. If a node dies without warning, its pods stay `Terminating` and keep their volumes until the
node is back or replaced, or until you mark it as out of service. See
[A database doesn't start after a node failure](../cluster-design.md#a-database-doesnt-start-after-a-node-failure).

"Yes" under snapshots also needs the [snapshot-controller](../../argocd-helm-charts/snapshot-controller/README.md) chart
and a VolumeSnapshotClass for the driver.

"No" under snapshots means that this storage can't take CSI snapshots, which
[Velero](../../argocd-helm-charts/velero/README.md) uses for volumes. Back up the data in another way there, for example
with a database dump.

> [!WARNING]
> Three copies are not a backup. A deleted volume is deleted from all of them. See
> [Backup and restore](../operations/backup-restore.md).

## Limits to know before you start

- A Hetzner Cloud server takes 16 volumes. AWS and Azure have limits too, which depend on the machine type.
  [Volume limits](../cluster-design.md#volume-limits) shows how to check yours.
- Rook Ceph needs three nodes with free disks or partitions, and memory and CPU on each of them.
- A pod with a local volume can only run on that volume's node. If the node is down, the pod doesn't start anywhere else.
- ZFS needs a pool on each node before you install it. The driver doesn't create one. Dedicated Hetzner servers set up
  by ClusterAid already have a mirrored pool with the name `primary`, so use that as the `poolName`.

## What your cluster has already

```bash
kubectl get storageclass
```

The class marked `(default)` is used when an app doesn't name one. ClusterAid doesn't install storage on every platform;
[Check storage](../getting-started/post-configuration.md#step-3-check-storage) has the list. If there is none,
[add the chart](../../argocd-helm-charts/Readme.md#add-an-app) you picked and read its README first.

On a Hetzner hybrid cluster with Rook Ceph, two classes are marked as default: `rook-ceph-block` and `hcloud-volumes`.
`hcloud-volumes` doesn't work on dedicated servers, so always name the class there.

A chart doesn't always bring a class. The AWS EBS and Azure Disk charts create none, and ZFS LocalPV only does with
`storageClass.enabled: true`. Their READMEs show how to add one.

> [!CAUTION]
> Without a `deviceFilter`, Rook Ceph takes every empty disk on every node.

## Test a class

Create a small volume and a pod that writes to it. Most classes wait for a pod before they create the volume, so the claim
alone can stay `Pending`.

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: storage-test
spec:
  accessModes: [ReadWriteOnce]
  storageClassName: <storage-class>
  resources:
    requests:
      storage: 1Gi
---
apiVersion: v1
kind: Pod
metadata:
  name: storage-test
spec:
  containers:
    - name: test
      image: busybox:1.37
      command: [sh, -c, "echo it works > /data/test && cat /data/test && sleep 3600"]
      volumeMounts:
        - name: data
          mountPath: /data
  volumes:
    - name: data
      persistentVolumeClaim:
        claimName: storage-test
```

```bash
kubectl apply -f storage-test.yaml
kubectl wait --for=condition=Ready pod/storage-test --timeout=3m
kubectl logs storage-test        # it works
kubectl delete -f storage-test.yaml
```

## Use it in an app

Set the class in the app's values. The key depends on the chart. For a PostgreSQL database from KubeAid:

```yaml
global:
  postgresql:
    storageClass: <storage-class>
```

Choose before the first sync. A volume can't change its class later: you have to create a new one and copy the data.
Growing a volume works if its class has `allowVolumeExpansion: true`, which `openebs-hostpath` from LocalPV doesn't.
Shrinking never does.
