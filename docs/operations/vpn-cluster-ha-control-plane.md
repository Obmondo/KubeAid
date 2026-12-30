# Make a VPN cluster highly available: from one to three control-plane nodes

This is how we moved a KubeAid VPN cluster (NetBird and Keycloak) from one control-plane node to three on Hetzner
Cloud, with Cluster API. In our case, one cpx32 (amd64) became three cax21 (arm64), and
logins and the VPN kept working during the move.

Use it when the VPN cluster has one control-plane node and you want it to survive the loss of a node. You need
`kubectl`, `clusterctl` and `hcloud`, write access to kubeaid-config, access to the Hetzner Cloud project and to the
DNS zone.

You pay for three servers and a Floating IP. `hcloud server-type describe <type>` shows the prices. Check in the Hetzner
Cloud Console that your location has the server type in stock, because Arm types (`cax`) often aren't. If you change to
Arm too, check first that every image the cluster runs has an arm64 build.

## Check that this page fits your cluster

> [!CAUTION]
> Use this page only if the cluster has a load balancer for the Kubernetes API. Without one, the API's DNS name points
> at the only server, and this page replaces that server.

The load balancer has the name of the cluster:

```sh
hcloud load-balancer describe <cluster-name>
```

It needs a service on port 6443 and a label selector target
`caph-cluster-<cluster-name>=owned,machine_type=control_plane`. That is how new control-plane nodes get their traffic.

A cluster that ClusterAid v0.29.5 or newer created with one control-plane node and no workers doesn't have it. Its
`values-capi-cluster.yaml` says `type: public` under `hetzner.network`. Cluster API can't add the load balancer or the
private network later. For such a cluster, create a
[new VPN cluster](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/hetzner.md#vpn-clusters) with three
control-plane nodes, and [restore](backup-restore.md) the NetBird and Keycloak databases there.

> [!WARNING]
> The old node, with the only copy of etcd on it, gets replaced. Don't skip the backups in step 1 or the delete
> protection in step 3, and don't sync the `capi-cluster` app before step 5.

![The VPN cluster after the move](../images/vpn-cluster-ha-after-the-move.svg)

## Running it as a 3-node cluster

Everything except STUN/TURN works over the private network:

- Web and relay: Traefik's load balancer reaches the nodes over the private network.
- API and kubectl: the private API load balancer, plus kubectl over the NetBird mesh.
- A node fails: Cluster API replaces it. If the API's name has the load balancer's public address, turn that on until
  the new node is `Ready`, as in [step 5](#5-roll-the-control-plane), because the node joins through that name. It
  comes up without the control-plane taint; see [Taints](#6-taints).

STUN/TURN is the only thing that needs a public IP. The nodes get a public network as well, and STUN/TURN moves to a
Floating IP that hcloud-fip-controller keeps on a healthy node; see [step 2](#2-get-everything-into-git) and
[Finish](#8-finish).

## 1. Back up everything

1. Check that all backups are running, especially Keycloak's and NetBird's.
2. Export the Keycloak realm from the UI as well: **Realm settings > Action > Partial export**, with groups,
   roles and clients included. The export has no users and masks the secrets, so it doesn't replace the database backup.
3. Trigger the database backups once more by hand, and check that both dumps reach the bucket. The CronJobs are called
   `netbird-pgsql-logical-backup` and `keycloak-pgsql-logical-backup`, if `logicalbackup` is on for both databases:

   ```sh
   kubectl -n netbird create job --from=cronjob/netbird-pgsql-logical-backup pre-cp-move
   kubectl -n keycloakx create job --from=cronjob/keycloak-pgsql-logical-backup pre-cp-move
   kubectl get jobs -n netbird; kubectl get jobs -n keycloakx
   ```

4. Back up the Sealed Secrets keys. Without them, nothing in `sealed-secrets/` can be decrypted on a rebuilt cluster.
   The file is itself a secret, so store it somewhere safe.

   ```sh
   kubectl -n sealed-secrets get secret -l sealedsecrets.bitnami.com/sealed-secrets-key -o yaml > sealed-secrets-keys.yaml
   ```

5. Take an etcd snapshot. It's written to the node's `/var/lib/etcd`.

   ```sh
   kubectl -n kube-system exec etcd-<control-plane-node> -- etcdctl \
     --endpoints=https://127.0.0.1:2379 --cacert=/etc/kubernetes/pki/etcd/ca.crt \
     --cert=/etc/kubernetes/pki/etcd/server.crt --key=/etc/kubernetes/pki/etcd/server.key \
     snapshot save /var/lib/etcd/pre-cp-move.db
   ```

   Then scp it to your machine. The node is the one being replaced, so the snapshot can't stay there:

   ```sh
   scp root@<node-ip>:/var/lib/etcd/pre-cp-move.db .
   ```

6. Back up the Cluster API objects. They're needed to repair or rebuild the control plane.

   ```sh
   kubectl -n capi-cluster get clusters.cluster.x-k8s.io,kubeadmcontrolplanes,machines,hcloudmachines,hcloudmachinetemplates,hetznerclusters -o yaml > capi-backup-$(date +%F).yaml
   ```

## 2. Get everything into git

Check every app's diff in Argo CD first: everything has to be in git before the move.

Create the Floating IP for STUN/TURN, in one of the control plane's regions. Keep the name, ClusterAid looks for it:

```sh
hcloud floating-ip create --type ipv4 --home-location <region> --name <cluster-name>-coturn --enable-protection delete
```

Then raise these PRs:

1. Update the cluster to the latest KubeAid release.
2. Run Coturn as a DaemonSet. That is the default in current KubeAid releases, so only check that your values don't
   change it.
3. The control-plane change in `values-capi-cluster.yaml`: the new machine type, three replicas, the Floating IP, and
   the SSH keys of everyone who needs to reach the nodes. Nodes only get the address and the users when they're
   created, so both have to be in this PR; adding them later starts another roll.

   ```yaml
   global:
     additionalUsers:
       - name: <user>
         sshPublicKey: ssh-ed25519 AAAA... <user>
   hetzner:
     controlPlane:
       hcloud:
         machineType: cax21
         replicas: 3
         floatingIPs:
           - 192.0.2.50      # the Floating IP
   ```

4. The same change in the cluster's `general.yaml`. ClusterAid writes the values files from it, so with the old values
   the next `clusteraid cluster bootstrap` would undo the move:

   ```yaml
   cluster:
     additionalUsers:
       - name: <user>
         sshPublicKey: ssh-ed25519 AAAA... <user>
   cloud:
     hetzner:
       controlPlane:
         hcloud:
           machineType: cax21
           replicas: 3
   ```

5. Add [hcloud-fip-controller](../../argocd-helm-charts/hcloud-fip-controller/README.md) in `kube-system`. It keeps the
   Floating IP on a healthy node. Its README has the values, with the same address, and the Secret with a Hetzner Cloud
   API token of this project.

If the cluster has workers too, keep hcloud-fip-controller and Coturn on the control-plane nodes, because only those
have the address. Set `nodeSelector` to `node-role.kubernetes.io/control-plane: ""`, and `tolerations` for the taint
of the same name, under `hcloud-fip-controller` and under `coturn.deployment`.

## 3. Protect what has to survive

Turn on Hetzner delete protection for the old server, the volumes behind its PVCs, and its public IP. Do it in the
Hetzner Cloud Console, or with these commands:

```sh
hcloud server enable-protection <old-server> delete rebuild
hcloud volume enable-protection <volume> delete        # each PVC's volume
hcloud primary-ip enable-protection <public-ip> delete
```

Put both Postgres clusters in maintenance mode, so the single-instance databases don't block the old node's drain:

```sh
kubectl -n netbird patch clusters.postgresql.cnpg.io netbird-pgsql --type merge -p '{"spec":{"nodeMaintenanceWindow":{"inProgress":true,"reusePVC":true}}}'
kubectl -n keycloakx patch clusters.postgresql.cnpg.io keycloak-pgsql --type merge -p '{"spec":{"nodeMaintenanceWindow":{"inProgress":true,"reusePVC":true}}}'
```

## 4. Sync everything except capi-cluster

Merge the PRs and sync all apps except `capi-cluster`. Any sync of `capi-cluster` starts the roll.

## 5. Roll the control plane

New nodes join through the API's DNS name, so it must lead to an address they can reach. After a bootstrap, the load
balancer has only its private address. Compare the two:

```sh
dig +short <api-name>
hcloud load-balancer describe <cluster-name>
```

If the name still has the public address, turn that on until the three nodes are `Ready`. The API is then open to the
internet:

```sh
hcloud load-balancer enable-public-interface <cluster-name>
```

The machine template is immutable and keeps its name, so the machine type can't change in place. Pause Cluster API,
delete the template, sync `capi-cluster`, check, then unpause:

```sh
# the cluster's name in Cluster API
CLUSTER=<cluster-name>

# pause
kubectl -n capi-cluster patch clusters.cluster.x-k8s.io $CLUSTER --type merge -p '{"spec":{"paused":true}}'

# delete the template, then sync capi-cluster in Argo CD (UI, or: argocd app sync capi-cluster)
kubectl -n capi-cluster delete hcloudmachinetemplates $CLUSTER-control-plane

# check: still paused, template has the new machine type, 3 replicas.
# Check in Argo CD first: the live Cluster, HCloudMachineTemplate and KubeadmControlPlane in the capi-cluster app.
# Fall back to these commands if that isn't possible:
kubectl -n capi-cluster get clusters.cluster.x-k8s.io $CLUSTER -o jsonpath='{.spec.paused}{"\n"}'
kubectl -n capi-cluster get hcloudmachinetemplates $CLUSTER-control-plane -o jsonpath='{.spec.template.spec.type}{"\n"}'
kubectl -n capi-cluster get kubeadmcontrolplanes $CLUSTER-control-plane -o jsonpath='{.spec.replicas}{"\n"}'

# unpause and watch the new nodes join
kubectl -n capi-cluster patch clusters.cluster.x-k8s.io $CLUSTER --type merge -p '{"spec":{"paused":false}}'
kubectl -n capi-cluster get machines -w

# in another terminal, and only if no new machine appears
clusterctl alpha rollout restart kubeadmcontrolplane/$CLUSTER-control-plane -n capi-cluster
```

Until you unpause, nothing has been replaced and you can still go back: revert the change in kubeaid-config, delete the
template again and sync `capi-cluster`, then unpause. After that, the way back is the backups from step 1.

## 6. Taints

Control-plane nodes usually come up with the `NoSchedule` taint. KubeAid's template now leaves it off on a VPN
cluster that only has control-plane nodes. If a node comes up tainted anyway, remove the taint as it joins, and
[open an issue](https://github.com/Obmondo/KubeAid/issues) so the template gets fixed:

```sh
kubectl taint node <node> node-role.kubernetes.io/control-plane:NoSchedule-
```

## 7. Watch the new nodes

Check that the new nodes come up with the right machine type and architecture:

```sh
kubectl get nodes -L node.kubernetes.io/instance-type,kubernetes.io/arch
kubectl -n capi-cluster get machines
```

To debug a node that doesn't come up or join, SSH into it as root and check cloud-init's logs. Use the cluster's own SSH
key, `cloud.hetzner.sshKeyPair` in `general.yaml`: the users from `global.additionalUsers` have no `sudo`.

```sh
ssh root@<node-ip>
cloud-init status --long
less /var/log/cloud-init.log          # what cloud-init did
less /var/log/cloud-init-output.log   # output of kubeadm and the bootstrap commands
```

## 8. Finish

Once the new nodes are healthy:

1. Move STUN/TURN to the Floating IP. Until the DNS change has spread, peers that can't connect directly use NetBird's
   relay on port 443.

   1. Check that the Floating IP is on one of the new servers: `hcloud floating-ip describe <cluster-name>-coturn`.
   2. Let Coturn listen on this address, in `values-netbird.yaml`. Otherwise it answers from the node's own address, and
      clients drop the reply.

      ```yaml
      coturn:
        coturn:
          listeningIP: 192.0.2.50
      ```

   3. Point the STUN/TURN DNS records at the Floating IP. Then sync `netbird` and restart Coturn:

      ```sh
      kubectl -n netbird rollout restart daemonset netbird-coturn
      ```

   A later `clusteraid cluster bootstrap` writes `values-netbird.yaml` again. After it, put `listeningIP` back and
   remove `extraTurnserverConfiguration`, which replaces the chart's list of networks that TURN may not reach. Then
   merge, sync `netbird` and restart Coturn again.
2. If you turned on the load balancer's public interface, turn it off:

   ```sh
   hcloud load-balancer disable-public-interface <cluster-name>
   ```

3. Turn off Postgres maintenance mode:

   ```sh
   kubectl -n netbird patch clusters.postgresql.cnpg.io netbird-pgsql --type json -p '[{"op":"remove","path":"/spec/nodeMaintenanceWindow"}]'
   kubectl -n keycloakx patch clusters.postgresql.cnpg.io keycloak-pgsql --type json -p '[{"op":"remove","path":"/spec/nodeMaintenanceWindow"}]'
   ```

4. Remove delete protection from the old server, the volumes and the IP:

   ```sh
   hcloud server disable-protection <old-server> delete rebuild
   hcloud volume disable-protection <volume> delete
   hcloud primary-ip disable-protection <public-ip> delete
   ```

5. Drain and remove the old node. Cluster API drains it, and with the protection off it deletes the server. If it
   doesn't:

   ```sh
   kubectl drain <old-node> --ignore-daemonsets --delete-emptydir-data
   kubectl -n capi-cluster delete machine <old-machine>
   ```

6. Sync `kube-prometheus`, so the alerts are back.
7. Check the result:

   ```sh
   kubectl get nodes
   kubectl -n kube-system get pods -l component=etcd
   kubectl get clusters.postgresql.cnpg.io -A
   ```

   You should see three `Ready` control-plane nodes, three running etcd pods and two healthy databases. Then log in to
   Keycloak and connect a NetBird client from outside the network, once directly and once through TURN.
