# Basic Operations

This guide covers the essential ClusterAid commands for managing your Kubernetes cluster.
All operations are **provider-agnostic** and work the same way regardless of your deployment platform.

> **Note:** All ClusterAid commands are run on your **local machine** (the same machine where you installed the CLI
> during the [installation step](./installation.md)). The CLI connects to your cluster remotely
> via kubeconfig or SSH.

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

## ClusterAid Command Reference

Here's a quick reference of the most common ClusterAid commands:

| Command | Description |
| --------- | ------------- |
| `clusteraid config generate` | Interactively generate `general.yaml` and `secrets.yaml` |
| `clusteraid cluster bootstrap` | Create and provision a new cluster |
| `clusteraid cluster upgrade` | Upgrade to the K8s version and machine images in `general.yaml` |
| `clusteraid cluster recover` | Recover a cluster from a disaster recovery backup |
| `clusteraid cluster sync` | Converge a bare-metal (KubeOne) cluster onto `general.yaml` |
| `clusteraid cluster test` | Verify a cluster was bootstrapped properly |
| `clusteraid cluster delete main` | Delete the main cluster |
| `clusteraid cluster delete management` | Delete the local management cluster |
| `clusteraid backup status` | Show backup health of the cluster (CNPG and Velero) |
| `clusteraid devenv create` | Create the local K3D management cluster on its own |
| `clusteraid version` | Show CLI version |
| `clusteraid --help` | Show help and available commands |

> **Note:** `cluster sync` only applies to the bare metal (KubeOne) provider - on the other providers, merged
> kubeaid-config changes get reconciled by ArgoCD.
>
> **Note:** ClusterAid does not have start/stop/pause/enable/disable commands. Cluster lifecycle is managed
> through `bootstrap`, `upgrade`, and `delete` operations. For workload management, use standard `kubectl` commands.

---

## Cluster Status

### Check Cluster Health

```bash
export KUBECONFIG=~/.config/clusteraid/<cluster>/kubeconfigs/main.yaml

# Verify cluster info
kubectl cluster-info

# Check all nodes are ready
kubectl get nodes

# Check all system pods are running
kubectl get pods -A
```

### Verify ArgoCD Applications

```bash
kubectl get applications -n argocd
```

All applications should show `Healthy` and `Synced` status.

---

## Cluster Upgrade

### Before Upgrading

1. **Backup important data** - Export any critical secrets or configurations
2. **Review changelogs** - Check for breaking changes in the new Kubernetes version
3. **Test in staging** - If possible, test the upgrade on a non-production cluster first
4. **Hetzner bare metal** - The upgrade reinstalls every server, so prepare Ceph and ZFS LocalPV first; see
   [Upgrade Kubernetes on Hetzner Bare Metal](../operations/hetzner-bare-metal-k8s-upgrade.md)

### Upgrade Command

To upgrade the Kubernetes version of your cluster, edit `cluster.k8sVersion` in your `general.yaml`, then run:

```bash
clusteraid cluster upgrade --cluster-name <cluster>
```

The command upgrades the cluster to the Kubernetes version (and machine images) declared in `general.yaml`. Its
only flag is `--skip-pr-workflow`, which pushes the resulting kubeaid-config changes directly to the default
branch instead of opening a PR.

> **Note:** Always review the [Kubernetes changelog](https://kubernetes.io/releases/) before upgrading.
>
> **EKS / AKS clusters:** `cluster upgrade` refuses to run - the managed control plane is upgraded the GitOps way.
> Bump `global.kubernetes.version` in `argocd-apps/values-capi-cluster.yaml` in your kubeaid-config repo and let
> ArgoCD sync; CAPA/CAPZ then upgrade the control plane and roll the node groups.

### Upgrade the Node Kernel

`clusteraid cluster upgrade` does not touch the operating system packages of the nodes. kubelet, kubeadm and
kubectl are held with `apt-mark hold`, so a package update leaves Kubernetes alone, but a new kernel only runs
after a reboot. Upgrade the kernel with `linuxaid-cli` on each node and reboot the nodes by hand, **one node at a
time**. The cordon, drain and uncordon steps are the same as in [Node Reboot](../operations/node-reboot.md).

A kernel update keeps the Kubernetes version, so no server is reinstalled. If you also change the Kubernetes
version on Hetzner bare metal, follow
[Upgrade Kubernetes on Hetzner Bare Metal](../operations/hetzner-bare-metal-k8s-upgrade.md) instead: that
upgrade reinstalls every server and needs Ceph and ZFS LocalPV prepared first.

- Finish one node completely (back `Ready`, control plane healthy, storage clean) before starting the next.
- Do the node that holds the Failover IP / Floating IP last.
- Steps marked **CP** are for control-plane nodes only.

#### Pre-checks

1. **Root SSH access to every node.** Every step below runs on the nodes as `root`. Check all of them before you
   start:

   ```bash
   for ip in $(kubectl get nodes -o jsonpath='{range .items[*]}{.status.addresses[?(@.type=="ExternalIP")].address}{"\n"}{end}'); do
     printf '%s: ' "$ip"
     ssh -o BatchMode=yes -o ConnectTimeout=10 root@"$ip" 'id -u; uname -r' | paste -sd' ' || echo "SSH FAILED"
   done
   ```

   Expect: `0 <current kernel>` for every node. Fix any `SSH FAILED` before going on - you need SSH to reboot the
   node and to recover it if it does not come back.

2. **kubectl does not depend on the node you drain.** If you reach the API through the NetBird kube-API proxy, the
   drain can evict the proxy pods and cut off kubectl halfway. Keep a second way in, for example
   `/etc/kubernetes/admin.conf` on a control-plane node over SSH.

3. **The cluster is healthy.**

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

4. **AppArmor sysctl.** Ubuntu kernels from 7.0.0-41 (at least up to 7.0.0-44) deny signals inside containers
   while `kernel.apparmor_restrict_unprivileged_unconfined` is `1`
   ([containerd#14485](https://github.com/containerd/containerd/issues/14485)), which hangs CloudNativePG Postgres
   backends. Set it to `0` (for example in the `linuxaid-agents` hiera) before rebooting onto such a kernel:

   ```bash
   ssh root@$IP sysctl kernel.apparmor_restrict_unprivileged_unconfined
   ```

   Expect: `= 0`.

5. **A service window is open** for the nodes in the Obmondo portal. Without it `linuxaid-cli system-update` stops
   with `exiting, service window is inactive`.

#### Per node

Set these once per node. Every command below uses them.

```bash
N=<node name>
IP=<node public IP>
```

1. **Install the updates.** Turn Puppet off so a regular run cannot start in the middle, then run the update
   without the automatic reboot (the node has not been drained yet):

   ```bash
   ssh root@$IP '/opt/puppetlabs/bin/puppet agent --disable "kernel upgrade"'
   ssh root@$IP '/opt/obmondo/bin/linuxaid-cli system-update --skip-openvox --no-reboot'
   ssh root@$IP 'uname -r; ls /boot | grep vmlinuz-'
   ```

   Expect: the update finishes with `service window is closed now for this respective node`, and the new kernel is
   in the `/boot` list (`uname -r` still shows the old one).

2. **First node of the round, with Rook Ceph only:** stop Ceph from rebalancing while nodes are down.

   ```bash
   kubectl -n rook-ceph exec deploy/rook-ceph-tools -- ceph osd set noout
   ```

3. **CP: pause the MachineHealthChecks.** Otherwise a control plane that is `NotReady` for longer than the
   health-check timeout (a few minutes) gets deleted and the server reinstalled.

   ```bash
   kubectl -n capi-cluster annotate mhc --all cluster.x-k8s.io/paused=
   ```

4. **Drain the node.** Check with a dry run first:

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

5. **CP: the Failover IP / Floating IP has moved off the node.** Check in Hetzner Robot or with
   `hcloud floating-ip list` that it points to another server before you reboot.

6. **Reboot the server.**

   ```bash
   ssh root@$IP systemctl reboot
   kubectl get node $N -w
   ```

   Expect: `Ready` within about 10 minutes (stop the watch with Ctrl-C). If it is not, see below.

7. **Check the kernel, turn Puppet on again, uncordon.**

   ```bash
   ssh root@$IP 'uname -r; sysctl kernel.apparmor_restrict_unprivileged_unconfined'
   ssh root@$IP '/opt/puppetlabs/bin/puppet agent --enable'
   kubectl uncordon $N
   ```

   Expect: the new kernel and `= 0`.

8. **CP: control plane healthy, then unpause the MachineHealthChecks.**

   ```bash
   kubectl -n capi-cluster get kubeadmcontrolplanes,machines
   kubectl -n capi-cluster annotate mhc --all cluster.x-k8s.io/paused-
   ```

   Expect: all control-plane **machines** ready, not only the node - a machine can still show `Ready: Unknown` for
   a few minutes after the node is `Ready`. Unpause only then.

9. **Workloads and storage are back.** Undo any CloudNativePG maintenance mode from step 4, then check:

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

Keep the MachineHealthChecks paused and do not reboot any other control plane - etcd keeps working with 2 of 3
members, but not with 1.

1. `ping -c3 $IP` from your machine.
2. Open the server console: the HCloud Console for cloud servers, Hetzner Robot (KVM / hardware reset) for
   dedicated servers. If GRUB is waiting or the new kernel does not boot, boot the previous kernel from the GRUB
   menu.
3. Still down: open a ticket with the hosting provider.

---

## Cluster Deletion and Cleanup

This section covers how to delete and clean up your KubeAid-managed Kubernetes cluster.

### Before You Begin

> **Warning:** Cluster deletion is **irreversible**. Ensure you have:
>
> - Backed up any important data (especially `general.yaml` if you want to recreate the cluster later)
> - Exported any sealed secrets you want to preserve
> - Saved your `secrets.yaml` in your password store

### Step 1: Delete the Main Cluster

```bash
clusteraid cluster delete main --cluster-name <cluster>
```

This command will:

- Drain and remove all worker nodes
- Delete the control plane
- Remove cloud resources (for cloud providers)

### Step 2: Delete the Management Cluster (ClusterAPI only)

> **Note:** This step only applies to **ClusterAPI-based installations** (AWS, Azure, Hetzner). If you used
> **KubeOne** for a bare metal (SSH-only) cluster, skip this step -
> there is no management cluster.

**What is the management cluster?**  
ClusterAPI uses a temporary local Kubernetes cluster (running in Docker via K3D) to orchestrate the provisioning
of your actual "main" cluster. This management cluster runs the ClusterAPI controllers
that create and manage your cloud infrastructure.

```bash
clusteraid cluster delete management --cluster-name <cluster>
```

This command removes the local management cluster used during bootstrapping.

### Complete Cleanup Command (ClusterAPI only)

For ClusterAPI-based installations, a single command cleanup:

```bash
clusteraid cluster delete main --cluster-name <cluster> && clusteraid cluster delete management --cluster-name <cluster>
```

### What Gets Deleted

```mermaid
---
title: What Gets Deleted
---
flowchart TB
    Start["Step 1:<br/>clusteraid cluster delete main"]
    
    Start --> MainCluster
    
    subgraph MainCluster["Your Main Cluster"]
        direction TB
        CP["❌ Control Plane<br/>Nodes"]
        Workers["❌ Worker<br/>Nodes"]
        Cloud["❌ Cloud<br/>Resources"]
        LB["❌ Load<br/>Balancers"]
        Volumes["❌ Volumes"]
        Network["❌ Network<br/>Resources"]
    end
    
    MainCluster --> Next["Step 2:<br/>clusteraid cluster delete management<br/>(ClusterAPI only)"]
    
    Next --> MgmtCluster
    
    subgraph MgmtCluster["Local Management Cluster"]
        direction TB
        CAPI["❌ ClusterAPI<br/>Controllers"]
        K3D["❌ K3D Container<br/>(in Docker)"]
        State["❌ Local State"]
    end
```

---

## Post-Deletion Cleanup

After cluster deletion, perform these additional cleanup steps to ensure no resources remain.

### Clean Up Local Files

```bash
# If you need to recreate this cluster at a later time, save general.yaml before deleting
# cp ~/.config/clusteraid/<cluster>/configs/general.yaml /path/to/safe/location/

# Remove the cluster's directory — configs, kubeconfigs and logs
# (keep it if you want to inspect the logs)
rm -rf ~/.config/clusteraid/<cluster>/

# Keep your secrets.yaml backup in password store!
```

### Provider-Specific Cleanup

#### AWS

After deletion, verify all AWS resources are cleaned up:

```bash
# Check for lingering resources
aws ec2 describe-instances --filters "Name=tag:kubernetes.io/cluster/<cluster-name>,Values=owned"
aws elb describe-load-balancers
aws ec2 describe-volumes --filters "Name=tag:kubernetes.io/cluster/<cluster-name>,Values=owned"
```

If resources remain, delete them manually through the AWS Console or CLI.

#### Azure

Verify resource group cleanup:

```bash
az group list --query "[?contains(name, '<cluster-name>')]"
```

If the resource group still exists, delete it:

```bash
az group delete --name <cluster-name>-rg --yes --no-wait
```

#### Hetzner HCloud

Verify servers are deleted:

```bash
hcloud server list
```

Check for lingering volumes:

```bash
hcloud volume list
```

#### Hetzner Bare Metal

For Hetzner Bare Metal, servers are not automatically wiped. You must manually:

1. Reset servers via the Hetzner Robot interface
2. Or reinstall the OS if you plan to reuse them

#### Bare Metal (SSH-only)

For SSH-only bare metal servers, the physical machines remain. To clean up:

1. SSH into each node
2. Run cleanup commands:

```bash
# On each node
kubeadm reset -f
rm -rf /etc/kubernetes /var/lib/kubelet /var/lib/etcd
iptables -F && iptables -X
ipvsadm --clear
```

#### Local K3D

Local K3D clusters are automatically cleaned up. Verify:

```bash
docker ps -a | grep k3d
k3d cluster list
```

---

## Recreating a Cluster

To create a new cluster with the same configuration:

1. Retrieve your `general.yaml` (which you saved in your kubeaid-config repo during [pre-configuration](./pre-configuration.md),
   right?)
2. Retrieve your `secrets.yaml` from your password store
3. Follow the [Pre-Configuration](./pre-configuration.md) and [Installation](./installation.md) guides

```bash
# Place the retrieved files where the CLI looks for them by default
mkdir -p ~/.config/clusteraid/<cluster>/configs
cp general.yaml ~/.config/clusteraid/<cluster>/configs/
# Retrieve secrets from password store (example using pass)
pass kubeaid/my-cluster/secrets.yaml > ~/.config/clusteraid/<cluster>/configs/secrets.yaml

# Bootstrap the cluster
clusteraid cluster bootstrap --cluster-name <cluster>
```

---

## Troubleshooting

### Common Issues

| Issue | Cause | Solution |
| ------- | ------- | ---------- |
| CLI command not found | CLI not installed or not in PATH | Re-run the [CLI installation](./installation.md#installing-clusteraid) |
| Delete hangs | Resources stuck or network issues | Check cloud provider console for stuck resources |
| Management cluster already deleted | Running delete twice | This is safe to ignore |
| Kubeconfig not found | Wrong path or cluster not created | Verify `~/.config/clusteraid/<cluster>/kubeconfigs/main.yaml` exists |

### Viewing Logs

```bash
# List operation logs (one timestamped file per run)
ls ~/.config/clusteraid/<cluster>/logs/

# Follow the latest log in real-time
tail -f "~/.config/clusteraid/<cluster>/logs/$(ls -t ~/.config/clusteraid/<cluster>/logs | head -1)"
```

### Getting Help

```bash
# Show all available commands
clusteraid --help

# Show help for a specific command
clusteraid cluster --help
clusteraid config --help
```
