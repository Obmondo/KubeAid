# LocalPV provisioner

OpenEBS [Dynamic LocalPV](https://github.com/openebs/dynamic-localpv-provisioner) creates volumes as directories on the
disk of the node. It needs no storage hardware and no preparation, which makes it the simplest storage for bare metal and
single-node clusters.

> [!CAUTION]
> The data exists on one node only. If the node or its disk is lost, so is the volume. Use it for applications that
> replicate their data themselves, or use [`rook-ceph`](../rook-ceph/README.md).

## Install

ClusterAid installs it in the namespace `localpv-provisioner` on bare-metal clusters, on clusters built from existing
hosts (BYOH), and on local k0s clusters.

## Use it

The StorageClass is `openebs-hostpath`. A volume is created on the node where its pod is scheduled, and the pod stays on
that node from then on. The directories are in `/var/openebs/local`.

Only on local k0s clusters does ClusterAid make it the default class. To do that elsewhere:

```yaml
localpv-provisioner:
  hostpathClass:
    isDefaultClass: true
```

[`zfs-localpv`](../zfs-localpv/README.md) is the alternative for nodes with a ZFS pool. It adds snapshots.
