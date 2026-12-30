# Replace a failed disk in a Kubernetes node

Use this when one disk of a ZFS mirror fails on a bare-metal node and the server has to go down to change it. The page
comes from replacing an NVMe disk in a control-plane node with three control-plane nodes and Rook Ceph. Skip the Ceph
steps if the cluster doesn't run it, and the etcd steps for a worker.

The plan is: move the work off the node, have the disk changed, rebuild the mirror, bring the node back.

## Find the failed disk

On the node:

```console
# zpool status
  pool: primary
 state: DEGRADED
status: One or more devices has been removed by the administrator.
        Sufficient replicas exist for the pool to continue functioning in a
        degraded state.
action: Online the device using 'zpool online' or replace the device with
        'zpool replace'.
config:

        NAME                                           STATE     READ WRITE CKSUM
        primary                                        DEGRADED     0     0     0
          mirror-0                                     DEGRADED     0     0     0
            nvme-SAMSUNG_MZVL2512HCJQ-00B00_<serial>   ONLINE       0     0     0
            nvme-SAMSUNG_MZVL2512HCJQ-00B00_<serial>   REMOVED      0     0     0
```

Write down the serial numbers of both the failed and the healthy disk, and what else is on them:

```sh
lsblk -o NAME,SIZE,TYPE,FSTYPE,MODEL,SERIAL,MOUNTPOINTS
cat /proc/mdstat
```

> [!WARNING]
> On Hetzner servers set up by ClusterAid, one disk can hold three things: the operating system on software RAID
> (partitions 1 to 3), the ZFS pool (partition 5) and a Ceph OSD (partition 6). On such a disk, never give the whole
> disk to `zpool replace`. Follow phase 2 in order: it says when to copy the partitions and rebuild the RAID.

## What you need

- SSH access to the node, and the provider's console in case it doesn't boot
- `kubectl` access that doesn't run through this node
- every other control-plane node healthy. With one of three down, etcd still works, but it can't lose another
- recent [backups](./backup-restore.md) of the volumes on the ZFS pool. Until the mirror is rebuilt, there is only one
  copy of them

## Phase 1: take the node down

### 1. Check etcd

```sh
kubectl -n kube-system get pods -l component=etcd -o wide

kubectl -n kube-system exec etcd-<healthy-node> -- etcdctl \
  --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key \
  endpoint health --cluster
```

Stop here if any member isn't healthy.

### 2. Check Ceph

```sh
kubectl -n rook-ceph exec deploy/rook-ceph-tools -- ceph status
kubectl -n rook-ceph exec deploy/rook-ceph-tools -- ceph health detail
kubectl -n rook-ceph exec deploy/rook-ceph-tools -- ceph osd tree
```

You want `HEALTH_OK`, or a warning you understand. Note which OSDs, monitors and metadata servers run on the node. The
pools must be able to lose the whole host.

### 3. Stop automatic repair

Cluster API replaces a node that stays `NotReady`, and on bare metal that reinstalls the server. Pause its health
checks:

```sh
kubectl -n capi-cluster annotate mhc --all cluster.x-k8s.io/paused=
```

Keep Ceph from [rebalancing](https://docs.ceph.com/en/latest/rados/troubleshooting/troubleshooting-osd/#stopping-without-rebalancing)
while the OSDs are away:

```sh
kubectl -n rook-ceph exec deploy/rook-ceph-tools -- ceph osd set noout
```

And check that Rook doesn't remove them. This must print `false` or nothing:

```sh
kubectl -n rook-ceph get cephcluster -o jsonpath='{.items[0].spec.removeOSDsIfOutAndSafeToRemove}'
```

### 4. Drain the node

`--delete-emptydir-data` deletes the `emptyDir` data of the pods on the node. See what would be evicted, then drain:

```sh
kubectl drain <node-name> --ignore-daemonsets --delete-emptydir-data --dry-run=server
kubectl drain <node-name> --ignore-daemonsets --delete-emptydir-data --grace-period=120 --timeout=10m
```

DaemonSet pods and static pods (etcd, the API server) stay, which is expected. If a PodDisruptionBudget blocks the
drain, see the [notes for PostgreSQL](../getting-started/basic-operations.md#per-node). Pods with volumes on the ZFS pool
stay `Pending` until the node is back.

If this is a control-plane server on Hetzner bare metal, check that the Failover IP points to another server. The drain
moves it, which takes about two minutes, and `kubectl` can hang meanwhile:

```sh
kubectl -n kube-system logs deploy/hetzner-robot-failover --tail=5
```

The last line must say that the Failover IP was updated, or that it already points to the node this Pod runs on.

To go back at this point, run `kubectl uncordon <node-name>` and undo step 3.

### 5. Shut the server down

```sh
ssh root@<node-ip> systemctl poweroff
```

The node becomes `NotReady,SchedulingDisabled`. etcd has one member less, and Ceph shows the node's OSDs as down, with
`noout` set and placement groups degraded but `active`. It stays like this until the node is back, so silence the
alerts for the node and Ceph.

Until then, don't reboot another control-plane node, don't restart other OSDs and don't change the Ceph configuration.

## Phase 2: change the disk

Give the provider the serial number of the failed disk, and of the disk that must stay.

When the server is reachable again:

### 1. Find the new disk by its serial number

```sh
lsblk -o NAME,SIZE,MODEL,SERIAL
```

`/dev/nvme0n1` and `/dev/nvme1n1` can swap names between boots, so don't trust them. The healthy disk has partitions,
the new one should be blank.

### 2. Wipe the new disk

> [!CAUTION]
> This erases the disk, and the other disk holds the only copy of the data. Compare the serial number again right before
> you run it. `Device or resource busy` means that the disk is in use, so it is the wrong one. Never add `-f` to get
> past that message.

```sh
wipefs -a /dev/<new-disk> && blkdiscard /dev/<new-disk>
```

It removes leftovers from an earlier use of the disk. On a hard disk, `blkdiscard` fails with
`Operation not supported`. That is fine.

In a rescue system the healthy disk may not be in use, and then nothing stops you from wiping it. Wipe the disk from the
normal operating system if the server still boots. If you used the rescue system, reboot into the normal one afterwards.

### 3. Rebuild the mirror

On a Hetzner server set up by ClusterAid, first follow
[Hetzner's guide](https://docs.hetzner.com/robot/dedicated-server/raid/exchanging-hard-disks-in-a-software-raid/) to copy
the partition table from the healthy disk to the new one, and to add partitions 1 to 3 to the RAID. Its boot loader step
is only for servers in legacy BIOS mode.
[With UEFI](https://docs.hetzner.com/robot/dedicated-server/operating-systems/uefi/) the boot files are on partition 1,
in the RAID. Then use partition 5 of the new disk here: `/dev/disk/by-id/<new-disk>-part5`.

`zpool status` may show the old disk as a long number. Use that number, and ignore the `was /dev/...` next to it. The
healthy disk can have that name now.

```sh
zpool status <pool>
ls -l /dev/disk/by-id/ | grep <new-serial>

zpool replace <pool> <old-disk-as-shown-by-zpool-status> /dev/disk/by-id/<new-disk-or-partition>

zpool status -v <pool>
```

The rebuild (`resilver`) runs in the background. Repeat the last command until the pool is `ONLINE` without errors.

## Phase 3: bring the node back

1. Check that etcd has all its members again, with the command from [Check etcd](#1-check-etcd).
2. Let pods run on the node:

   ```sh
   kubectl uncordon <node-name>
   ```

3. If the failed disk held a Ceph OSD, that OSD never comes back. Find the ID that is `down` on this node, and check
   that all others are `up`:

   ```sh
   kubectl -n rook-ceph exec deploy/rook-ceph-tools -- ceph osd tree
   ```

   Then remove it. When the operator restarts, Rook creates a new OSD on the empty partition 6 of the new disk. See
   [Remove an OSD](https://rook.io/docs/rook/latest/Storage-Configuration/Advanced/ceph-osd-mgmt/#remove-an-osd) in
   Rook's documentation.

   ```sh
   kubectl -n rook-ceph exec deploy/rook-ceph-tools -- ceph osd purge <id> --yes-i-really-mean-it
   kubectl -n rook-ceph delete deploy rook-ceph-osd-<id>
   kubectl -n rook-ceph rollout restart deploy/rook-ceph-operator
   ```

4. Wait for Ceph. All OSDs should be `up` and all placement groups `active+clean`. This can take three to four hours.

   ```sh
   kubectl -n rook-ceph exec deploy/rook-ceph-tools -- ceph status
   ```

5. Only then unset `noout`, and turn the health checks on again when every Machine is ready:

   ```sh
   kubectl -n rook-ceph exec deploy/rook-ceph-tools -- ceph osd unset noout
   kubectl -n capi-cluster get machines
   kubectl -n capi-cluster annotate mhc --all cluster.x-k8s.io/paused-
   ```

6. Check everything once more, and remove the alert silences:

   ```sh
   kubectl get nodes                                                 # all Ready, none SchedulingDisabled
   kubectl -n rook-ceph exec deploy/rook-ceph-tools -- ceph status   # HEALTH_OK
   ssh root@<node-ip> zpool status                                   # ONLINE, no errors
   kubectl get pods -A | grep -vE '([0-9]+)/\1 +Running|Completed'  # only the header
   ```
