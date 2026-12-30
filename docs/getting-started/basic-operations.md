# Basic operations

Day-to-day work on a running cluster: adding and changing apps, updating KubeAid, upgrading Kubernetes and the node
kernel, and deleting a cluster.

You work in two places. Apps and their settings change in your `kubeaid-config` repository, and Argo CD applies them
when you sync. Machines and the cluster itself change with `clusteraid` on your own computer.

## Check a cluster

```bash
clusteraid cluster status
```

It shows the nodes, the Argo CD apps, the certificates and the kubeconfig path. The `kubectl` commands are in
[Post-configuration](./post-configuration.md#step-1-check-the-cluster).

## Add an app

Most of the [charts in KubeAid](../../argocd-helm-charts/Readme.md#charts) are not installed until you add them. Each app
is two files in `kubeaid-config`: an Argo CD Application, and a values file with your settings. You merge them, sync
`root`, then sync the new app.

[Install an app from KubeAid](../../argocd-helm-charts/Readme.md#add-an-app) goes through it with a complete example.

### Change an app

Edit its values file, merge, then sync the app. Argo CD notices the change within a few minutes, or at once if you press
**Refresh**, but it doesn't apply it: every app except `secrets` waits for you to sync.

Don't change resources with `kubectl edit`. The app becomes `OutOfSync` and the next sync puts back what is in Git. See
[GitOps drift detection](../kubeaid/gitops-drift-detection.md).

### Remove an app

> [!CAUTION]
> This deletes the app's data as well, if its volumes belong to the app. Take a backup first.

Delete the app in Argo CD with the **Foreground** option, which also deletes its resources. Then delete its two files
from `kubeaid-config` and merge, so that the next sync of `root` doesn't bring it back.

If you only delete the files and sync `root` with prune, the Application goes away but its resources stay in the
cluster.

## Update KubeAid

A cluster stays on one KubeAid release until you move it. If you run a mirror, bring the new tag into it first, as in
[Configure updates](./post-configuration.md#step-6-configure-updates).

> [!CAUTION]
> Syncing `capi-cluster` with a new KubeAid version always replaces every control-plane machine, one after another. On
> Hetzner bare metal and BYOH it reinstalls those servers. EKS and AKS are not affected.
>
> On a Hetzner cluster with one node and no load balancer, the new server has another public IP. Lower the TTL of the
> API's DNS record beforehand, and point it to the new server as soon as the new node is `Ready`. Not earlier: the node
> joins through the old address.

1. Read the notes of every [release](https://github.com/Obmondo/KubeAid/releases) between yours and the new one.
2. Set the new tag on the apps with the commands in
   [Update the KubeAid release of a cluster](../operations/update-kubeaid-argocd-apps.md#change-the-tag).
3. Set the same tag in two more places:

   - `global.kubeaid.version` in `k8s/<cluster>/argocd-apps/values-capi-cluster.yaml`, on clusters that have it
   - `forkURLs.kubeaid.version` in `general.yaml`. If you skip this, the next `cluster bootstrap` moves the cluster back
     to the old release, and replaces the control plane once more

4. Build the monitoring manifests again. They come from a build, not a chart, and it needs
   [Go, `jsonnet`, `gojsontoyaml` and `jq`](../kubeaid/prometheus-configuration.md#build-the-manifests). Set the
   `kubeaid.io/version` label in `argocd-apps/templates/kube-prometheus.yaml` to the new tag, then run this in a KubeAid
   checkout next to `kubeaid-config`:

   ```bash
   git fetch --tags origin
   ./build/kube-prometheus/build.sh ../kubeaid-config/k8s/<cluster>
   ```

5. Merge the pull request, sync `root`, then sync the apps one at a time after reading each diff. Leave out
   `capi-cluster`.
6. When the other apps are healthy, sync `capi-cluster`. On Hetzner bare metal, first do
   [Before the upgrade](../operations/hetzner-bare-metal-k8s-upgrade.md#before-the-upgrade), and follow that page for
   each server.
7. Wait until every node is `Ready`, and sync any app that became `OutOfSync`.

For a cluster other people depend on, plan a [service window](../operations/argocd-apps-service-window.md).

## Cluster upgrade

This is about the Kubernetes version. How you change it depends on the platform:

| Platform | How |
| --- | --- |
| AWS, self-managed | `clusteraid cluster upgrade` for the control plane, with a release newer than v0.35.0. Then the [workers in Git](#workers-on-self-managed-aws) |
| Azure, self-managed | `clusteraid cluster upgrade`, with a release newer than v0.35.0. See [the ClusterAid guide][cloud] |
| EKS and AKS | [In Git](#eks-and-aks) |
| Hetzner | `clusteraid cluster upgrade`. In progress: try it on a test cluster first |
| Hetzner bare metal | Prepare storage first, see [this guide](../operations/hetzner-bare-metal-k8s-upgrade.md) |
| Your own servers with KubeOne | `clusteraid cluster upgrade`, see [the ClusterAid guide][bm] |
| Your own servers with BYOH | `clusteraid cluster upgrade`, one server at a time |
| Local k0s | `clusteraid cluster upgrade`, in place |
| Local K3D | Delete the cluster and bootstrap it at the new version |

[cloud]: https://github.com/Obmondo/ClusterAid/blob/main/docs/operations/upgrade-cloud.md
[bm]: https://github.com/Obmondo/ClusterAid/blob/main/docs/operations/upgrade-bare-metal.md

### Before you upgrade

- Go up one minor version at a time.
- Read the [Kubernetes release notes](https://kubernetes.io/releases/) for APIs that are removed.
- Check that ClusterAid and your KubeAid release
  [support the version](https://github.com/Obmondo/ClusterAid/blob/main/docs/reference/kubernetes-version-support.md).
- Start from a healthy cluster: `clusteraid cluster status`, and `clusteraid backup status` if you have backups.
- Know which apps run only one pod. They are down while their node is replaced.
- ClusterAid logs in to Argo CD as `admin`, over TLS. If you changed the password, turned that user off or set
  `server.insecure`, read [Publish Argo CD](./post-configuration.md#publish-argo-cd) first.

### Run the upgrade

> [!WARNING]
> It starts without asking. On Cluster API clusters it replaces machines, it doesn't upgrade them in place, so
> anything stored only on a node's disk is lost. On AWS, Azure and Hetzner, every run replaces them again, even at the
> same version. Workers on self-managed AWS and on Hetzner dedicated servers are not upgraded. On a Hetzner cluster with
> one node, [the API's DNS record](#update-kubeaid) has to follow the new server.

Set `cluster.k8sVersion` in `general.yaml`. On AWS, first build
[machine images](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/aws.md#machine-images) for that version, and
set `ami.id` for the control plane and each node group. Then:

```bash
clusteraid config check
clusteraid cluster upgrade
```

### Workers on self-managed AWS

On self-managed AWS the command upgrades the control plane, and stops with an error at the first node group, after 30
minutes. Upgrade the workers in Git right after that. Until then, a new worker can get the control plane's image.

1. In `k8s/<cluster>/argocd-apps/values-capi-cluster.yaml`, set `ami.id` of each group under `aws.nodeGroups` to the new
   image for its machine type, and merge. The command has put the control plane's image there. By default that is an Arm
   image, and the workers are x86.
2. Delete the machine template of each group, because it can't be changed in place:

   ```bash
   kubectl delete awsmachinetemplates -n capi-cluster <cluster>-<group>
   ```

3. Read the diff of the `capi-cluster` app and sync it. That creates the templates again, and Cluster API replaces the
   workers.

### EKS and AKS

`clusteraid cluster upgrade` refuses these, because the cloud provider runs the control plane. Change the version in
Git:

1. Set `global.kubernetes.version` in `k8s/<cluster>/argocd-apps/values-capi-cluster.yaml` and merge it.
2. Read the diff of the `capi-cluster` app and sync it. Cluster API upgrades the control plane, then rolls the node
   groups.
3. Set `cluster.k8sVersion` in `general.yaml` to the same version.

### Upgrade the node kernel

`clusteraid cluster upgrade` does not touch the operating system packages of the nodes. On Azure, Hetzner
and KubeOne, kubelet, kubeadm and kubectl are held with `apt-mark hold`, so a package update leaves Kubernetes alone.
A new kernel only runs after a reboot. Update and reboot the nodes by hand, one node at a time. The
cordon, drain and uncordon steps are the same as in [Node reboot](../operations/node-reboot.md).

The steps below are for nodes managed with [LinuxAid](https://github.com/Obmondo/LinuxAid), where Puppet runs and
`linuxaid-cli` installs the updates. On other nodes, skip the Puppet and service window steps and run
`apt-get update && apt-get upgrade --with-new-pkgs` instead of `linuxaid-cli system-update`.

A kernel update keeps the Kubernetes version, so no server is reinstalled. If you also change the Kubernetes
version on Hetzner bare metal, follow
[Upgrade Kubernetes on Hetzner bare metal](../operations/hetzner-bare-metal-k8s-upgrade.md) instead: that
upgrade reinstalls every server and needs Ceph and ZFS LocalPV prepared first.

- Finish one node completely (back `Ready`, control plane healthy, storage clean) before starting the next.
- Do the node that holds the Failover IP / Floating IP last.
- Steps marked CP are for control-plane nodes only.

#### Pre-checks

1. Root SSH access to every node. Every step below runs on the nodes as `root`. Check all of them before you
   start:

   ```bash
   for ip in $(kubectl get nodes -o jsonpath='{range .items[*]}{.status.addresses[?(@.type=="ExternalIP")].address}{"\n"}{end}'); do
     printf '%s: ' "$ip"
     ssh -o BatchMode=yes -o ConnectTimeout=10 root@"$ip" 'id -u; uname -r' | paste -sd' ' || echo "SSH FAILED"
   done
   ```

   Expect: `0 <current kernel>` for every node. Fix any `SSH FAILED` before going on. You need SSH to reboot
   the node and to recover it if it does not come back.

2. kubectl does not depend on the node you drain. If you reach the API through the NetBird kube-API proxy, the
   drain can evict the proxy pods and cut off kubectl halfway. Keep a second way in, for example
   `/etc/kubernetes/admin.conf` on a control-plane node over SSH.

3. The cluster is healthy.

   ```bash
   kubectl get nodes
   kubectl get applications -n argocd
   kubectl -n capi-cluster get kubeadmcontrolplanes,machines
   ```

   Expect: all nodes `Ready`, all applications `Healthy`, all control-plane machines ready. With Rook Ceph, also
   every PG `active+clean`:

   ```bash
   kubectl -n rook-ceph exec deploy/rook-ceph-tools -- ceph pg stat
   ```

4. AppArmor sysctl. Ubuntu kernels from 7.0.0-41 (at least up to 7.0.0-44) deny signals inside containers
   while `kernel.apparmor_restrict_unprivileged_unconfined` is `1`
   ([containerd#14485](https://github.com/containerd/containerd/issues/14485)), which hangs CloudNativePG Postgres
   backends. Set it to `0` (for example in the `linuxaid-agents` hiera) before rebooting onto such a kernel:

   ```bash
   ssh root@$IP sysctl kernel.apparmor_restrict_unprivileged_unconfined
   ```

   Expect: `= 0`.

5. LinuxAid nodes: a service window is open for them in the Obmondo portal. Without it `linuxaid-cli
   system-update` stops with `exiting, service window is inactive`.

#### Per node

Set these once per node. Every command below uses them.

```bash
N=<node name>
IP=<node public IP>
```

1. Install the updates. Turn Puppet off so a regular run cannot start in the middle, then run the update
   without the automatic reboot (the node has not been drained yet):

   ```bash
   ssh root@$IP '/opt/puppetlabs/bin/puppet agent --disable "kernel upgrade"'
   ssh root@$IP '/opt/obmondo/bin/linuxaid-cli system-update --skip-openvox --no-reboot'
   ssh root@$IP 'uname -r; ls /boot | grep vmlinuz-'
   ```

   Expect: the update finishes with `service window is closed now for this respective node`, and the new kernel is
   in the `/boot` list (`uname -r` still shows the old one).

2. First node of the round, with Rook Ceph only: stop Ceph from rebalancing while nodes are down.

   ```bash
   kubectl -n rook-ceph exec deploy/rook-ceph-tools -- ceph osd set noout
   ```

3. Pause the MachineHealthChecks before any control-plane node and before any HCloud worker. Otherwise Cluster API
   deletes and rebuilds a node that is `NotReady` for longer than the timeout: 3 minutes on HCloud, 5 on AWS and 15 for
   a Hetzner bare-metal control plane.

   ```bash
   kubectl -n capi-cluster annotate mhc --all cluster.x-k8s.io/paused=
   ```

4. Drain the node. Check with a dry run first:

   ```bash
   kubectl drain $N --ignore-daemonsets --delete-emptydir-data --dry-run=server
   kubectl drain $N --ignore-daemonsets --delete-emptydir-data --timeout=15m
   ```

   If it waits forever on a PodDisruptionBudget (for example a single-instance CloudNativePG cluster), make sure
   that app can take the downtime first: switch the primary of a multi-instance cluster to another node, or put a
   single-instance cluster in maintenance mode (`spec.nodeMaintenanceWindow`). Then run the drain again.

   A CloudNativePG primary on the node shows up in the dry run like this:

   ```text
   error when evicting pods/"keycloak-pgsql-2" -n "keycloakx" (will retry after 5s): Cannot evict pod as it would
   violate the pod's disruption budget.
   ```

   For a cluster with two or more instances, find a replica that runs on another node and make it the primary:

   ```bash
   kubectl -n <namespace> patch clusters.postgresql.cnpg.io <cluster> --subresource=status --type merge \
     -p '{"status":{"targetPrimary":"<replica pod name>"}}'
   ```

   The primary stays on the instance you promoted. When you reach the node it runs on, switch again, and only
   after the instance on the node you just rebooted is back and ready.

5. CP: the Failover IP / Floating IP has moved off the node. Check in Hetzner Robot or with
   `hcloud floating-ip list` that it points to another server before you reboot.

6. Reboot the server.

   ```bash
   ssh root@$IP systemctl reboot
   kubectl get node $N -w
   ```

   Expect: `Ready` within about 10 minutes (stop the watch with Ctrl-C). If it is not, see below.

7. Check the kernel, turn Puppet on again, uncordon.

   ```bash
   ssh root@$IP 'uname -r; sysctl kernel.apparmor_restrict_unprivileged_unconfined'
   ssh root@$IP '/opt/puppetlabs/bin/puppet agent --enable'
   kubectl uncordon $N
   ```

   Expect: the new kernel and `= 0`.

8. Machines healthy, then unpause the MachineHealthChecks.

   ```bash
   kubectl -n capi-cluster get kubeadmcontrolplanes,machines
   kubectl -n capi-cluster annotate mhc --all cluster.x-k8s.io/paused-
   ```

   Expect: the machines ready, not only the node. A machine can still show `Ready: Unknown` for a few minutes after
   the node is `Ready`. Unpause only then.

9. Workloads and storage are back. Undo any CloudNativePG maintenance mode from step 4, then check:

   ```bash
   kubectl get pods -A --field-selector spec.nodeName=$N | grep -v -e Running -e Completed
   kubectl -n rook-ceph exec deploy/rook-ceph-tools -- ceph pg stat   # Rook Ceph only
   ```

   Expect: no pods stuck, every PG `active+clean`. Only then start the next node.

#### After the last node

```bash
kubectl -n rook-ceph exec deploy/rook-ceph-tools -- ceph osd unset noout   # Rook Ceph only
kubectl get nodes -o custom-columns=NAME:.metadata.name,KERNEL:.status.nodeInfo.kernelVersion
```

Expect: every node on the new kernel.

#### If a node is not back in 10 minutes

Keep the MachineHealthChecks paused and do not reboot any other control plane. etcd keeps working with 2 of 3
members, but not with 1.

1. `ping -c3 $IP` from your machine.
2. Open the server console: the HCloud Console for cloud servers, Hetzner Robot (KVM / hardware reset) for
   dedicated servers. If GRUB is waiting or the new kernel does not boot, boot the previous kernel from the GRUB
   menu.
3. Still down: open a ticket with the hosting provider.

## Delete a cluster

> [!CAUTION]
> This can't be undone, and the data in the cluster goes with it. Before you start, back up your databases and volumes,
> the [sealed-secrets keys](../../argocd-helm-charts/sealed-secrets/README.md#how-to-backup-and-restore-sealed-secrets),
> `general.yaml` and `secrets.yaml`.

| Cluster | Command |
| --- | --- |
| AWS, EKS, Azure, AKS, Hetzner, BYOH | `clusteraid cluster delete main` |
| Local K3D or k0s | `clusteraid cluster delete management` |
| Your own servers with KubeOne | None. See [Bare metal](../hosting/bare-metal.md#delete) |

Add `--cluster-name <cluster>` if you have more than one saved cluster. The command asks before it deletes anything.

On the clouds it needs the K3D management cluster on your machine. If you deleted that after bootstrap, create it again
first:

```bash
clusteraid devenv create
clusteraid cluster delete main
```

At the end it offers to delete the management cluster and the kubeconfig too.

### What is left, and what you still pay for

`clusteraid` doesn't delete everything. Check your provider's console afterwards.

| Provider | Left behind |
| --- | --- |
| AWS | EBS volumes, S3 backup buckets, disaster recovery IAM roles, and the CloudFormation stack `cluster-api-provider-aws-sigs-k8s-io`, which other clusters in the account share |
| Azure | The resource group named after the cluster, and role assignments on the subscription |
| Hetzner | The server `<cluster>-nat-gateway`, load balancers `clusteraid` or Traefik created, volumes, the Floating IP `<cluster>-coturn`, the vSwitch and SSH keys. Dedicated servers stay on your account until you cancel them |

To list the leftovers:

```bash
# AWS
aws ec2 describe-volumes --filters Name=status,Values=available --query 'Volumes[].[VolumeId,Size,CreateTime]' --output table
aws s3 ls

# Azure
az resource list --resource-group <cluster> -o table
az role assignment list --scope /subscriptions/<subscription-id> -o table

# Hetzner
hcloud server list
hcloud load-balancer list
hcloud volume list
hcloud floating-ip list
```

An available EBS volume may belong to something else, so check before you delete it. On Azure, remove the role
assignments of the deleted cluster's identities, or the next self-managed cluster in that tenant fails on them.

Last, remove the cluster's directory from `kubeaid-config`, its two deploy keys, and the local files:

```bash
# Holds general.yaml and secrets.yaml. Copy them first if you may want this cluster again
rm -r ~/.config/clusteraid/<cluster>
```

## Create it again

To get the old data back too, follow [The whole cluster is gone](../operations/backup-restore.md#the-whole-cluster-is-gone)
before you bootstrap.

You need `general.yaml` and `secrets.yaml`. Bootstrap kept a copy of `general.yaml` in `kubeaid-config`, as
`clusteraid.general.yaml` in the cluster's directory. If you removed that directory, take the file from the Git history:

```bash
# In your kubeaid-config checkout. The first line is the commit that removed the file
git log --oneline -- k8s/<cluster>/clusteraid.general.yaml

mkdir -p ~/.config/clusteraid/<cluster>/configs
git show <commit>^:k8s/<cluster>/clusteraid.general.yaml > ~/.config/clusteraid/<cluster>/configs/general.yaml
```

Add the two deploy keys to the repository again, put your saved secrets back, and bootstrap:

```bash
pass kubeaid/<cluster>/secrets.yaml > ~/.config/clusteraid/<cluster>/configs/secrets.yaml
chmod 600 ~/.config/clusteraid/<cluster>/configs/secrets.yaml

clusteraid config check
clusteraid cluster bootstrap --cluster-name <cluster>
```

The new cluster has new sealing keys. Your old sealed secrets work again after you
[restore the old keys](../troubleshooting.md#sealed-secrets-fail-to-decrypt-after-cluster-recreation).

> [!WARNING]
> `cluster bootstrap` writes the files it generates again from `general.yaml`, on a running cluster too. Changes you
> made by hand to those values files are lost, and on GitHub the pull request is merged for you. Apps you added yourself
> are not touched. Look at the merged pull request afterwards.

## ClusterAid commands

| Command | What it does |
| --- | --- |
| `clusteraid config generate` | Asks questions and writes `general.yaml` and `secrets.yaml` |
| `clusteraid config check` | Checks the config, Docker and the Git keys. Creates nothing |
| `clusteraid cluster bootstrap` | Creates the cluster, or continues a run that stopped |
| `clusteraid cluster status` | Shows nodes, apps, certificates and the kubeconfig path |
| `clusteraid cluster upgrade` | Upgrades Kubernetes and the machine images to what `general.yaml` says |
| `clusteraid cluster sync` | Applies `general.yaml` to a KubeOne or BYOH cluster without a version change |
| `clusteraid cluster test` | Runs Cilium's connectivity tests on a cloud or bare-metal cluster |
| `clusteraid cluster recover` | Rebuilds a lost cluster from backups. Needs a release newer than v0.35.0 |
| `clusteraid cluster delete main` | Deletes the cluster and its machines |
| `clusteraid cluster delete management` | Deletes the K3D cluster on your machine |
| `clusteraid backup status` | Shows the health of CloudNativePG and Velero backups |
| `clusteraid devenv create` | Creates only the K3D management cluster |

`clusteraid <command> --help` lists the flags. Each run writes a log to `~/.config/clusteraid/<cluster>/logs/`. To
follow the newest one:

```bash
tail -f "$(ls -t ~/.config/clusteraid/<cluster>/logs/* | head -1)"
```

## Clusters made with kubeaid-cli

ClusterAid is the new name of kubeaid-cli. It only looks for saved clusters in `~/.config/clusteraid/`, so copy your
old ones there once:

```bash
mkdir -p ~/.config/clusteraid
cp -an ~/.config/kubeaid-cli/. ~/.config/clusteraid/
```

The copy skips files that are already in the new folder. Keep the old folder, because a cluster's `general.yaml` can
point to SSH keys inside it. On macOS, use `~/Library/Application\ Support/` instead of `~/.config/` in both commands.

Before v0.31.8, kubeaid-cli kept a cluster's files in `outputs/configs/`, in the folder it was run from. Copy that
`general.yaml` and `secrets.yaml` to `~/.config/clusteraid/<cluster>/configs/`.
