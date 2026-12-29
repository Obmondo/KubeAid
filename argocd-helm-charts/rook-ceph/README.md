# Rook Ceph

[Rook](https://rook.io/docs/rook/latest/) runs a [Ceph](https://docs.ceph.com/) storage cluster on the disks of your
nodes. It provides replicated block volumes, shared filesystems and S3-compatible object storage. Use it on bare metal
with at least three storage nodes.

The chart wraps three upstream charts: `rook-ceph` (the operator and CRDs), `rook-ceph-cluster` (the Ceph cluster, its
pools and StorageClasses) and `ceph-csi-drivers`.

## What KubeAid adds

- VolumeSnapshotClasses for block and filesystem volumes with the label Velero looks for.
- The Ceph toolbox, for running `ceph` commands.
- CephX key rotation is off and the cipher is pinned. Read [CephX keys](#cephx-keys) before you change either.
- Resource requests and limits for the Ceph daemons. `values.yaml` explains the ones that differ from upstream.

## Install

ClusterAid installs Rook Ceph on Hetzner bare-metal and hybrid clusters with three or more bare-metal worker hosts,
together with [`snapshot-controller`](../snapshot-controller/README.md). It writes:

- the block pool `replicapool` with the default StorageClass `rook-ceph-block`
- a device filter for the partition ClusterAid leaves free on each OS disk: `^(sd[ab]6|nvme[01]n1p6)$`
- a node affinity that keeps Ceph off HCloud nodes

To install it yourself, use the namespace `rook-ceph` and install `snapshot-controller` first, because the
VolumeSnapshotClasses need its CRDs. The default is three monitors on three different nodes.

> [!CAUTION]
> Without a device filter, Rook takes every empty disk on every node. Set `deviceFilter` before the first sync.

```yaml
rook-ceph-cluster:
  cephClusterSpec:
    storage:
      deviceFilter: '^sd[ab]4$'
```

The filter is a regular expression that is matched against device names. A partition has to exist already. Rook doesn't
create partitions.

## Storage classes

These come from the chart's defaults. On a ClusterAid cluster the first one is `rook-ceph-block`.

| StorageClass | Storage | Access |
|---|---|---|
| `ceph-block` | RBD block volumes, three copies | `ReadWriteOnce` |
| `ceph-filesystem` | CephFS, three copies | `ReadWriteMany` |
| `ceph-bucket` | S3 buckets, requested with an ObjectBucketClaim | S3 API |

## Check it works

```sh
kubectl -n rook-ceph get cephcluster
kubectl -n rook-ceph exec -it deploy/rook-ceph-tools -- ceph status
```

Both should say `HEALTH_OK`. If they don't, look at the pods first (`kubectl -n rook-ceph get pods`), then ask Ceph for
details:

```sh
kubectl -n rook-ceph exec -it deploy/rook-ceph-tools -- ceph health detail
```

If the toolbox pod doesn't run, use the
[Rook plugin for kubectl](https://github.com/rook/kubectl-rook-ceph): `kubectl rook-ceph ceph status`.

## Maintenance

- [Reboot a node](../../docs/operations/node-reboot.md)
- [Replace a disk](../../docs/operations/fixing-a-k8s-node-disk.md)
- [Upgrade Kubernetes on Hetzner bare metal](../../docs/operations/hetzner-bare-metal-k8s-upgrade.md), where each
  server is reinstalled

The chart runs Ceph 20 (Tentacle). A cluster still on Ceph 19 (Squid) must pin its version until you upgrade it:

```yaml
rook-ceph-cluster:
  cephImage:
    tag: v19.2.7
```

> [!CAUTION]
> Never set an older major version than the one that runs. Rook doesn't refuse it, and monitors of the older version
> can't read the newer on-disk format.

## CephX keys

CephX keys are what Ceph clients and daemons authenticate with.

### Why rotation is off

Rotating CephX keys can take every worker node down at once, so this chart ships with rotation disabled and one prior
key retained.

The cause is kernel mounts. `krbd` and `kcephfs` hold the key they mapped with and never pick up a new one. Once the
ticket expires and the prior key is gone, the mount fails authentication (`mauth authentication failed: -13`), `libceph`
retries forever, and every process that touches the volume blocks in uninterruptible D state. The node then goes
`NotReady` with `Ready=Unknown`, never `Ready=False`. SSH stops working, and nothing is logged because the kernel itself
is healthy. Processes stuck this way can't be killed, so RBD images stay mapped, `VolumeAttachment` objects never clear,
and rescheduled pods fail with Multi-Attach. Only a reboot clears it.

| Setting | Value | Set for | Why |
| --- | --- | --- | --- |
| `keyRotationPolicy` | `Disabled` | `csi`, `daemon`, `rbdMirrorPeer` | An upgrade must never rotate keys as a side effect. |
| `keyType` | `aes256k` | `csi`, `rbdMirrorPeer` | Ceph 20.2.4 flags the older `aes` cipher as insecure. Needs a [recent kernel](#keytype-needs-ubuntu-2604). |
| `keepPriorKeyCountMax` | `1` | `csi` | The old key stays valid while mounts move to the new one. |

Only `csi` has `keepPriorKeyCountMax` in the CephCluster CRD. If you set it under `daemon` or `rbdMirrorPeer`, the API
server drops it silently and the Argo CD Application stays `OutOfSync`. Those keys don't need it: only the `csi` keys
reach the kernel clients. Daemon keys are used by Ceph's own processes, and Rook restarts those as it rotates them.

### Rotate the keys

These steps rotate the CSI keys, the ones that kernel mounts use.

1. Check that the cluster keeps the old key. `status.cephx.csi.priorKeyCount` shows what Rook applied, whatever Git
   says:

   ```sh
   kubectl -n rook-ceph get cephcluster -o jsonpath='{.items[0].spec.security.cephx.csi}{"\n"}{.items[0].status.cephx.csi}{"\n"}'
   ```

   `keepPriorKeyCountMax` must be at least `1` before you go on. Without it, Rook deletes the old key at once and every
   mounted volume on every node hangs.
2. Set the policy to `KeyGeneration`, and `keyGeneration` to a number higher than the one in the status. Rook ignores
   `keyGeneration` while the policy is `Disabled`:

   ```yaml
   rook-ceph-cluster:
     cephClusterSpec:
       security:
         cephx:
           csi:
             keyRotationPolicy: KeyGeneration
             keyGeneration: 2
   ```

   With this policy, a `keyType` that differs from the one in the status changes the cipher too. If your nodes are older
   than Ubuntu 26.04, set [`keyType: aes`](#keytype-needs-ubuntu-2604) first.

   Sync, and wait until the status shows the new `keyGeneration`. Existing mounts keep working on the old key.
3. Cordon and reboot the workers one at a time. Wait for `active+clean` before the next one. Only a reboot moves a live
   kernel mount to the new key.
4. After every node has been rebooted, drop the old key with `keepPriorKeyCountMax: 0`, and sync. When the status no
   longer shows a prior key, remove that line and set the policy to `Disabled` again. Leave `keyGeneration` as it is.
   The API server refuses to lower or remove it.

> [!WARNING]
> Don't `kubectl drain` a node whose mounts already hang. The stuck process keeps the kernel from unmapping the RBD, so
> the `VolumeAttachment` never clears and the evicted pod fails with Multi-Attach on its new node, until the old node
> reboots anyway. Cordon the node and reboot it.

### `keyType` needs Ubuntu 26.04

`aes256k` requires Linux kernel 7.0 or newer, which means Ubuntu 26.04 and up. This applies to `csi.keyType` only,
because the kernel clients on every node that mounts a Ceph volume have to support the cipher. Keys under `daemon` and
`rbdMirrorPeer` are used only by Ceph's own processes.

On a cluster with older nodes, override the cipher and the list of ciphers the monitors accept. Always change the two
together, otherwise the monitors reject the cluster's own CSI keys:

```yaml
rook-ceph-cluster:
  cephClusterSpec:
    security:
      cephx:
        allowedCiphers:
          - aes
          - aes256k
        csi:
          keyType: aes
```

`aes` works on any kernel. In return, `ceph status` keeps showing warnings such as `AUTH_INSECURE_CLIENT_KEY_TYPE` and
`AUTH_INSECURE_KEYS_ALLOWED`.

If you later add a node older than Ubuntu 26.04 to an `aes256k` cluster, its mounts fail with no obvious explanation.

A new `keyType` has no effect while the policy is `Disabled`. With `KeyGeneration` it rotates the keys at once, even if
`keyGeneration` stays the same. Check that the deployed ceph-csi can use the new cipher before you do that. If it can't,
new attachments fail (`rados: ret=-22`) while the existing ones already hang, and rebooting doesn't help because the
replacement mount fails too.

### Check every key before you restrict ciphers

This chart sets `allowedCiphers: [aes256k]`. The monitors then lock out every client that still holds a key of another
cipher. If that includes a Ceph daemon or `client.admin`, Rook and the toolbox can't reach the cluster any more.

> [!CAUTION]
> Run this check before you upgrade an existing cluster to a chart version that has this default. One remaining `aes`
> key, even a retained older generation, is rejected as soon as the monitors pick up the setting.

`status.cephx` can't answer the question. A missing `keyType` there means that Rook never recorded one, not that the key
is insecure. Ask Ceph in the toolbox instead. The first command prints the cipher of every key. The monitors' own key
isn't in that list, so the second one prints its length:

```sh
ceph auth dump-keys -f json |
  jq -r '.data.secrets[] | "\(.auth.key.type_str) \(.entity.type_str).\(.entity.id)"' | sort
ceph auth get-key mon. | wc -c     # 60 for aes256k, 40 for aes
```

Older generations that `keepPriorKeyCountMax` retains show up as `<entity>.N`. They count too, because a mount may still
authenticate with one. If any key is `aes`, finish the migration first, or set `allowedCiphers: [aes, aes256k]` in the
cluster's values until you have.

### Get back in after a lockout

If Ceph rejects its own keys (`RADOS permission denied`), set these values and sync. The monitors then accept both
ciphers again:

```yaml
rook-ceph-cluster:
  cephClusterSpec:
    security:
      cephx:
        allowedCiphers:
          - aes
          - aes256k
        daemon:
          keyType: aes
```

When `ceph status` works again, remove `daemon.keyType`, and keep both ciphers until no `aes` key is left. This comes
from [Rook's docs](https://rook.io/docs/rook/latest/Storage-Configuration/Advanced/cephx-key-rotation/#fixing-cluster-unavailability-with-allowedciphers).

### Clear `AUTH_EMERGENCY_CIPHERS_SET`

Ceph 20.2.4 and later raise `AUTH_EMERGENCY_CIPHERS_SET` ("Monitors are configured to use emergency allowed ciphers")
when a monitor runs with `--mon-auth-emergency-allowed-ciphers` on its command line. Rook adds that flag to every
monitor when `security.cephx.daemon.keyType` is set, whatever `allowedCiphers` says. It is a bootstrap workaround, and
Rook's documentation says to remove `daemon.keyType` afterwards. `csi.keyType` and `rbdMirrorPeer.keyType` don't trigger
it.

Because it is a command-line argument, it isn't in `ceph config dump` and `ceph config rm` can't remove it. Here the
source is shown as `cmdline`:

```sh
ceph config show mon.<id> | grep -i ciph
```

To clear the warning, remove `daemon.keyType` from the cluster's values. Rook then sets `auth_allowed_ciphers` from
`allowedCiphers` once the monitors run, and restarts them one at a time to drop the flag. With
`keyRotationPolicy: Disabled`, removing `keyType` doesn't rotate any key.

If you maintain this chart: don't add a default for `daemon.keyType`. A cluster couldn't unset it again, because Helm
renders `keyType: null`, which the CephCluster CRD rejects.
