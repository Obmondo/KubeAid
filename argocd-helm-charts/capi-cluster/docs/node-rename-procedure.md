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

Do this for one node at a time.

1. Find the Machine that belongs to the node:

   ```sh
   kubectl -n capi-cluster get machines -o wide
   kubectl -n capi-cluster get hetznerbaremetalmachines
   ```

2. If the node holds Ceph OSDs, prepare them as described under "Storage steps" in
   [Upgrade Kubernetes on Hetzner bare metal](../../../docs/operations/hetzner-bare-metal-k8s-upgrade.md).

3. Delete the Machine. Cluster API drains the node and then deletes the `HetznerBareMetalMachine` with it:

   ```sh
   kubectl -n capi-cluster delete machine <machine>
   ```

4. For a bare-metal worker, sync the `capi-cluster` Application. Argo CD creates the Machine again. Control-plane nodes
   and workers in the cloud are replaced without this step.

5. Wait until the new node is `Ready`. This takes 5 to 15 minutes, longer on servers that are slow to boot:

   ```sh
   kubectl -n capi-cluster get machines -w
   kubectl get nodes
   ```

## Point Rook Ceph to the new name

Rook ties each OSD to a node name, so after the change the OSD pods of this server stay down or `Pending`.

1. Rename the host in the CRUSH map. This keeps Ceph from moving all its data:

   ```sh
   kubectl -n rook-ceph exec -it deploy/rook-ceph-tools -- \
     ceph osd crush rename-bucket <old-node-name> <new-node-name>
   ```

2. Find the OSD deployments that still select the old name, and change it to the new one:

   ```sh
   kubectl -n rook-ceph get deploy -l app=rook-ceph-osd \
     -o custom-columns='NAME:.metadata.name,NODE:.spec.template.spec.nodeSelector.kubernetes\.io/hostname'
   kubectl -n rook-ceph edit deploy rook-ceph-osd-<id>
   ```

3. Check that the OSDs are back:

   ```sh
   kubectl -n rook-ceph exec -it deploy/rook-ceph-tools -- ceph osd tree
   kubectl -n rook-ceph exec -it deploy/rook-ceph-tools -- ceph health detail
   ```
