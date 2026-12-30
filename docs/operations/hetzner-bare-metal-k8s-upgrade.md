# Upgrade Kubernetes on Hetzner bare metal

On Hetzner bare metal a Kubernetes upgrade reinstalls every server, and each server's storage is offline while
that happens. Prepare Ceph and ZFS LocalPV before each server goes. Otherwise a reinstall can lose data or stop
I/O across the cluster.

## What gets reinstalled

- Control plane: Cluster API replaces the control-plane servers one at a time, on every Kubernetes upgrade
  and on every new KubeAid version, which is part of the `KubeadmControlPlane`. It deletes the old Machine first
  and then installs the same server again, which often takes 30 to 60 minutes. Meanwhile the control plane runs on
  the remaining servers. This needs three control-plane servers. With fewer, Cluster API waits for a free extra
  server, and the upgrade doesn't start.
- Workers: each bare-metal worker is a standalone Machine named `<cluster>-<node-group>-<server-id>`. The
  upgrade changes its `version` field but never replaces the server, so you reinstall the workers yourself
  (see [Workers](#workers)). A kubelet may run up to three minor versions behind the API server; reinstall the
  workers before they get that far behind.

A reinstall affects a server's storage like this:

| On the server | After its reinstall |
| --- | --- |
| Ceph OSDs on the data disks (not listed in the host's `wwns`) | Come back, unless `bareMetal.wipeDisks: true` |
| Ceph OSDs on the OS disks (the host's `wwns`, usually device class `nvme`) | Usually come back, but not always: the install repartitions these disks |
| ZFS LocalPV volumes (the ZFS pool sits on the OS disks) | Lost |

When only three servers carry data disks, Ceph keeps all its copies on those three. Each reinstall then leaves
every placement group one copy short, and a second failure during the upgrade stops I/O. Nodes with RBD volumes
mounted can then hang until they are force-rebooted. Reinstall one server at a time and let Ceph recover in
between.

## Before the upgrade

You need `kubectl` access to the cluster, SSH access to the servers and access to the Hetzner Robot panel. Run the
`ceph` commands on this page in the toolbox:

```sh
kubectl -n rook-ceph exec -it deploy/rook-ceph-tools -- bash
```

> [!CAUTION]
> A reinstall erases the server's OS disks, with every ZFS LocalPV volume on them. Kubernetes can't be downgraded
> afterwards. Check that your [backups](./backup-restore.md) of databases and volumes are recent, and take an etcd
> snapshot, before you start.

1. Ceph is `HEALTH_OK` and every placement group is `active+clean` (`ceph status`).
2. Stop Ceph from marking a reinstalling server's OSDs out and rebalancing: `ceph osd set noout`.
3. Note which OSDs each server holds, and which of them are on its OS disks. `ceph osd tree` doesn't show the disk.
   This prints the server, the disk and its serial number for each OSD:

   ```bash
   ceph osd metadata | jq -r '.[] | "osd.\(.id) \(.hostname) \(.device_ids)"'
   ```

   The OS disks are the ones in the host's `wwns` in `argocd-apps/values-capi-cluster.yaml`. On the server,
   `lsblk -d -o NAME,WWN,SERIAL` shows the serial number of each WWN.

4. Hold every control-plane Machine, so Cluster API waits for you before it drains one:

   ```bash
   kubectl -n capi-cluster annotate machine <machine> \
     pre-drain.delete.hook.machine.cluster.x-k8s.io/storage-gate=<your-name>
   ```

Until you start the upgrade, you can still go back: remove the annotation from the Machines and run
`ceph osd unset noout`.

Then start the upgrade, either as described in
[Cluster Upgrade](../getting-started/basic-operations.md#cluster-upgrade) or by bumping `global.kubernetes.version`
in `argocd-apps/values-capi-cluster.yaml` and syncing the capi-cluster app.

Raise the startup timeout now, before you release the first Machine. The MachineHealthCheck gives a new Machine 3600
seconds, counted from its creation, to bring up a Ready node. If a slow server takes longer, it is reinstalled again.
Every full sync of the capi-cluster app sets the value back, so do this after the sync:

```bash
kubectl -n capi-cluster patch mhc <cluster>-control-plane-unhealthy-5m --type merge \
  -p '{"spec":{"checks":{"nodeStartupTimeoutSeconds":7200}}}'
```

> [!NOTE]
> A kernel update does not need any of this. It keeps the Kubernetes version, so no server is
> reinstalled: the nodes are updated with `linuxaid-cli` and rebooted one at a time. For a kernel update follow
> [Upgrade the Node Kernel](../getting-started/basic-operations.md#upgrade-the-node-kernel).

## Control plane

For each control-plane server, in the order Cluster API picks them:

1. `kubectl -n capi-cluster get machines` shows a Machine Deleting, waiting for the pre-drain hook.
2. Prepare its server: steps 1 and 2 of [Storage steps](#storage-steps).
3. Release the Machine:

   ```bash
   kubectl -n capi-cluster annotate machine <machine> \
     pre-drain.delete.hook.machine.cluster.x-k8s.io/storage-gate-
   ```

4. When the new node is Ready, finish with steps 3 and 4 of [Storage steps](#storage-steps).

## Workers

Once the control plane is done, for each worker server:

1. Prepare its server: steps 1 and 2 of [Storage steps](#storage-steps).
2. Delete its Machine: `kubectl -n capi-cluster delete machine <cluster>-<node-group>-<server-id>`. Cluster API
   drains the node and frees the server.
3. Sync the capi-cluster app. Argo CD creates the Machine again, and the same server is installed with the new
   version.
4. When the new node is Ready, finish with steps 3 and 4 of [Storage steps](#storage-steps).

## Storage steps

1. Move the data off the server's OS-disk OSDs, and wait until Ceph has copies elsewhere.

   Skip this if only three servers have OSDs and this one has none on data disks, which is normal for servers with two
   disks. The data then has nowhere to go, and `safe-to-destroy` never succeeds. The other two servers each keep a full
   copy. If you already ran `ceph osd out`, undo it with `ceph osd in <ids>`.

   ```bash
   ceph osd out <ids>
   ceph osd safe-to-destroy <ids>   # repeat until it reports them safe
   ```

2. Back up or move the ZFS LocalPV volumes you want to keep. Their PVs name the node under `spec.nodeAffinity`.
3. Check `ceph osd tree`. `purge` and `blkdiscard` below destroy data for good, so check the OSD ID and the partition
   twice:
   - Data-disk OSDs come back up by themselves.
   - OS-disk OSDs that came back up: `ceph osd in <ids>`.
   - OS-disk OSDs that stay down: `ceph osd purge <id> --yes-i-really-mean-it`, then delete the
     `rook-ceph-osd-<id>` deployment. Rook skips a partition that still carries the old OSD's label, so on the
     server run `wipefs -a <partition> && blkdiscard <partition>`, which erases every copy of the label. If it says
     `Device or resource busy`, the partition is in use and it is the wrong one. Then restart the operator so it
     prepares new OSDs: `kubectl -n rook-ceph rollout restart deploy/rook-ceph-operator`.
4. Wait until every placement group is `active+clean` again before the next server.

## After the upgrade

- `ceph osd unset noout`
- `kubectl -n capi-cluster get machines -o yaml | grep storage-gate` prints nothing. A Machine that still has the
  annotation can't be deleted later.
- Sync the capi-cluster app to restore the MachineHealthCheck timeout.
- `kubectl get nodes` shows the new version on every node. Check the nodes, not the Machines: a worker Machine
  shows the new version before its server is reinstalled.

## Pitfalls

- Don't pause the Cluster (`spec.paused`) while a Machine is between install and join. The bootstrap token
  lives 15 minutes and is refreshed only while Cluster API reconciles, so the join fails and the server is
  reinstalled.
- A node whose RBD I/O hangs can block systemd: PID 1 sits in `D` state (`ps -o stat= -p 1`), `sudo` hangs and
  pods stay Terminating. Only a forced reboot clears it: `sudo sh -c 'sync -f /; reboot -ff'`, or a hardware reset
  from the Robot panel.
- One Machine stuck in Deleting stops the upgrade. Cluster API replaces nothing else until it is gone.
