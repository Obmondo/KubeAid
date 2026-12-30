# Reboot a node

Use this to reboot one node of a running cluster on purpose, for example to fix a hung node or change its hardware.
For a kernel update, follow [Upgrade the Node Kernel](../getting-started/basic-operations.md#upgrade-the-node-kernel),
which adds the package steps. If the server will stay down for longer, for example for a new disk, see
[Replace a failed disk](./fixing-a-k8s-node-disk.md).

Reboot one node at a time, and only start the next when the first is completely back.

## What can go wrong

- Volumes on the node's own disks (ZFS LocalPV, local-path) can't move. Their pods are down until the node is back.
- `--delete-emptydir-data` deletes the `emptyDir` data of every pod on the node.
- An application with one replica is down while its pod moves.
- On Cluster API clusters, a MachineHealthCheck replaces a node that stays `NotReady` too long, 3 to 15 minutes in
  KubeAid's Hetzner chart. On bare metal that means the server is reinstalled. Pause the checks before the reboot.
- With three control-plane nodes, etcd survives the loss of one. Never start while another one is down. On a cluster
  with one control-plane node, the Kubernetes API is down during the reboot.

## Before

1. Check that every node is `Ready` and, with Rook Ceph, that the cluster is `HEALTH_OK`:

   ```sh
   kubectl get nodes
   kubectl -n rook-ceph exec deploy/rook-ceph-tools -- ceph status
   ```

2. Make sure you can reach the server without Kubernetes: over SSH, and through the provider's console if it doesn't
   come back. If your own `kubectl` access runs through pods on this node, such as the NetBird proxy, have a second way
   in.

3. Cluster API clusters: pause the MachineHealthChecks.

   ```sh
   kubectl -n capi-cluster annotate mhc --all cluster.x-k8s.io/paused=
   ```

4. Rook Ceph on this node: stop Ceph from rebalancing while the node is away.

   ```sh
   kubectl -n rook-ceph exec deploy/rook-ceph-tools -- ceph osd set noout
   ```

## Drain and reboot

1. See what the drain would evict, then run it:

   ```sh
   kubectl drain <node-name> --ignore-daemonsets --delete-emptydir-data --dry-run=server
   kubectl drain <node-name> --ignore-daemonsets --delete-emptydir-data --timeout=15m
   ```

   The drain also cordons the node, so no new pods land on it. DaemonSet pods and the control plane's static pods stay.
   If the drain waits on a PodDisruptionBudget, the
   [kernel upgrade steps](../getting-started/basic-operations.md#per-node) say what to do for PostgreSQL.

2. Control-plane servers on Hetzner bare metal: check that the Failover IP points to another server. The drain moves it,
   which takes about two minutes, and `kubectl` can hang meanwhile:

   ```sh
   kubectl -n kube-system logs deploy/hetzner-robot-failover --tail=5
   ```

   The last line must say that the Failover IP was updated, or that it already points to the node this Pod runs on.

3. Reboot the server over SSH, or from the provider's console:

   ```sh
   ssh root@<node-ip> systemctl reboot
   ```

4. Wait until the node is `Ready,SchedulingDisabled` (stop the watch with Ctrl+C):

   ```sh
   kubectl get node <node-name> -w
   ```

## After

1. Let pods run on the node again:

   ```sh
   kubectl uncordon <node-name>
   ```

2. Undo what you paused. Wait with `noout` until all Ceph placement groups are `active+clean`, and with the health
   checks until all Machines are ready:

   ```sh
   kubectl -n rook-ceph exec deploy/rook-ceph-tools -- ceph pg stat
   kubectl -n rook-ceph exec deploy/rook-ceph-tools -- ceph osd unset noout

   kubectl -n capi-cluster get machines
   kubectl -n capi-cluster annotate mhc --all cluster.x-k8s.io/paused-
   ```

3. Check for pods that didn't come back:

   ```sh
   kubectl get pods -A | grep -vE '([0-9]+)/\1 +Running|Completed'
   ```

If you change your mind after the drain, `kubectl uncordon` is enough to go back. If the node isn't back after 10
minutes, see [If a node is not back in 10 minutes](../getting-started/basic-operations.md#if-a-node-is-not-back-in-10-minutes),
and don't reboot another control-plane node meanwhile.
