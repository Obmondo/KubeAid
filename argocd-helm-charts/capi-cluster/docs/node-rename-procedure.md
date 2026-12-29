# Change the name of a node

Kubernetes can't rename a node. In a cluster managed by Cluster API you delete its Machine, and Cluster API creates the
node again under the new name.

> [!CAUTION]
> The server is reinstalled and its OS disk is wiped. Back up local data, such as ZFS LocalPV volumes, first.

## Where the name comes from

You can't choose a name per node. On Hetzner bare metal this chart sets the annotation
`capi.syself.com/constant-bare-metal-hostname`, and the node is then named `bm-<cluster-name>-<server-id>`. A server
that was installed before the cluster had this annotation gets that name at its next reinstall. On cloud providers the
name follows the Machine, which gets a new random suffix each time.

## Replace the node

> [!CAUTION]
> Never do this to the only control-plane node. It has the only copy of etcd, so the whole cluster is gone, and with it
> the Cluster API that should create the node again. Before you replace a control-plane node, have three of them, all
> `Ready`, and a recent [etcd snapshot](../../etcd-backup/README.md).

Do this for one node at a time.

1. Find the Machine that belongs to the node:

   ```sh
   kubectl -n capi-cluster get machines -o wide
   kubectl -n capi-cluster get hetznerbaremetalmachines
   ```

2. If the node holds Ceph OSDs, do steps 1 and 2 of
   [Storage steps](../../../docs/operations/hetzner-bare-metal-k8s-upgrade.md#storage-steps). Then tell Ceph not to move
   the data of the other OSDs while the server is away:

   ```sh
   kubectl -n rook-ceph exec -it deploy/rook-ceph-tools -- ceph osd set noout
   ```

3. Delete the Machine. Cluster API drains the node and then deletes the `HetznerBareMetalMachine` with it:

   ```sh
   kubectl -n capi-cluster delete machine <machine>
   ```

4. If the node held OSDs, stop the Rook operator as soon as that command returns. Otherwise Rook can create the new host
   in Ceph before you rename the old one, and then the rename fails:

   ```sh
   kubectl -n rook-ceph scale deploy/rook-ceph-operator --replicas=0
   ```

5. For a bare-metal worker, sync the `capi-cluster` Application. Argo CD creates the Machine again. Control-plane nodes
   and workers in the cloud are replaced without this step.

6. Wait until the new node is `Ready`. This takes 5 to 15 minutes, longer on servers that are slow to boot:

   ```sh
   kubectl -n capi-cluster get machines -w
   kubectl get nodes
   ```

Pods with a volume on the old node's disk, such as ZFS LocalPV, stay `Pending`, because the volume belongs to the old
name. Delete the claim and the pod, then restore the data from your backup.

## Point Rook Ceph to the new name

On bare metal the data disks keep their OSDs, unless `bareMetal.wipeDisks` is on. Rook ties each OSD to a node name, so
after the change the OSD pods of this server stay `Pending`.

> [!WARNING]
> The old name is in several places of each OSD Deployment. If you change only the node selector, the OSD puts itself
> back under the old host and Ceph moves its data. Follow the steps in this order.

1. Rename the host in the CRUSH map:

   ```sh
   kubectl -n rook-ceph exec -it deploy/rook-ceph-tools -- \
     ceph osd crush rename-bucket <old-node-name> <new-node-name>
   ```

2. Find the OSD Deployments that still select the old name:

   ```sh
   kubectl -n rook-ceph get deploy -l app=rook-ceph-osd \
     -o custom-columns='NAME:.metadata.name,NODE:.spec.template.spec.nodeSelector.kubernetes\.io/hostname'
   ```

3. Replace the old name everywhere in each of them. Read the diff before you run the last command:

   ```sh
   kubectl -n rook-ceph get deploy rook-ceph-osd-<id> -o yaml |
     sed 's/<old-node-name>/<new-node-name>/g' > osd-<id>.yaml
   kubectl diff -f osd-<id>.yaml
   kubectl replace -f osd-<id>.yaml
   ```

4. Check that the OSDs are `up` under the new name and that the old host is gone:

   ```sh
   kubectl -n rook-ceph exec -it deploy/rook-ceph-tools -- ceph osd tree
   ```

5. If your values list the storage nodes by name, change the name there and sync the `rook-ceph` Application. Then start
   the operator again. If a monitor ran on the old node, Rook replaces it after about 10 minutes.

   ```sh
   kubectl -n rook-ceph scale deploy/rook-ceph-operator --replicas=1
   ```

6. Finish with steps 3 and 4 of
   [Storage steps](../../../docs/operations/hetzner-bare-metal-k8s-upgrade.md#storage-steps). When `ceph status` shows
   every placement group as `active+clean`, let Ceph move data again:

   ```sh
   kubectl -n rook-ceph exec -it deploy/rook-ceph-tools -- ceph status
   kubectl -n rook-ceph exec -it deploy/rook-ceph-tools -- ceph osd unset noout
   ```
