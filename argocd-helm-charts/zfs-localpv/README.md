# ZFS LocalPV

OpenEBS [ZFS LocalPV](https://github.com/openebs/zfs-localpv) creates volumes as datasets in a ZFS pool on the node. The
volumes are local to one node, like those of [`localpv-provisioner`](../localpv-provisioner/README.md), and they support
snapshots, clones, compression and a record size per volume.

Use it on bare-metal servers with a mirrored pool. The mirror protects against a failed disk, not against the loss of the
server.

## Install

Add the Application as described in [Applications](../Readme.md). ClusterAid doesn't install it. For the disk layout on
Hetzner servers, see [Cloud providers](../../docs/hosting/cloud-providers.md).

1. Create a pool on each node that should hold volumes. This one is named `nvmelocal`, and the disks are lost to it. List
   them with `lsblk` first:

   ```sh
   sudo zpool create -m /mnt/nvmelocal nvmelocal mirror /dev/nvme0n1 /dev/nvme1n1
   ```

2. Label those nodes. By default the driver runs only on nodes with this label:

   ```sh
   kubectl label node <node> disk=nvme
   ```

3. If you want snapshots, install [`snapshot-controller`](../snapshot-controller/README.md). It has the CRDs, and this
   chart doesn't install them.

## Configuration

```yaml
storageClass:
  enabled: true
  poolName: nvmelocal
```

| Key | Default | Meaning |
|---|---|---|
| `storageClass.enabled` | `false` | Create the StorageClass `zfs-localpv`. |
| `storageClass.poolName` | none | Name of the ZFS pool. Required when enabled. |
| `storageClass.shared` | `true` | Also create `zfs-localpv-shared`, for volumes that several pods on the same node mount. |
| `storageClass.reclaimPolicy` | `Delete` | What happens to a dataset when its claim is deleted. |
| `storageClass.volumeBindingMode` | `WaitForFirstConsumer` | Creates the volume on the node where the pod is scheduled. |

The two StorageClasses use a record size of 4k, without compression or deduplication. For other settings, create your own
StorageClass with the [upstream parameters](https://github.com/openebs/zfs-localpv/blob/develop/docs/storageclasses.md).

Upstream values go under `zfs-localpv:`. To run the driver on only some of the labelled nodes, add a second label to both
parts. It doesn't replace `disk: nvme`, because Helm merges the two, so the nodes need both labels:

```yaml
zfs-localpv:
  zfsNode:
    nodeSelector:
      filesystem: zfs
  zfsController:
    nodeSelector:
      filesystem: zfs
```

## Check it works

```sh
kubectl get storageclass
kubectl get zfsnodes -A
```

## Upgrade

### From a version with its own snapshot controller

Earlier versions installed the VolumeSnapshot CRDs and ran a `snapshot-controller` container in the controller pod. On a
cluster that ran those, roll out in this order:

1. Deploy the [`snapshot-controller`](../snapshot-controller/README.md) chart and sync it, so that its Application takes
   over the `snapshot.storage.k8s.io` CRDs.
2. Sync `zfs-localpv` without pruning, and check that the CRDs no longer show under it.

> [!CAUTION]
> Don't delete these CRDs. Every `VolumeSnapshot`, `VolumeSnapshotContent` and `VolumeSnapshotClass` goes with them.
> KubeAid's Argo CD doesn't prune CRDs, but an Argo CD that tracks resources by label can.

To keep the bundled controller instead, set `zfs-localpv.crds.csi.volumeSnapshots.enabled` and
`zfs-localpv.zfsController.snapshotController.enabled` to `true`, and don't run the `snapshot-controller` chart.

### From StorageClasses with immediate binding

The StorageClasses used to have `volumeBindingMode: Immediate`, which places the volume before the pod. A StatefulSet
with pod anti-affinity could then get the volumes of two replicas on the same node, and one replica stayed `Pending` for
good.

`volumeBindingMode` can't be changed in place, so the sync fails until the old StorageClasses are deleted:

```sh
kubectl delete storageclass zfs-localpv zfs-localpv-shared
```

Sync `zfs-localpv` right after that to create them again. In between, new claims stay `Pending`. Existing volumes aren't
affected. A volume that is already on the wrong node has to be recreated: delete its claim and its pod.

To keep the old behaviour, set `storageClass.volumeBindingMode: Immediate`.
