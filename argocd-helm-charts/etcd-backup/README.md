# etcd backup

Takes etcd snapshots on kubeadm control planes with stacked etcd (Cluster API clusters) and stores them in S3 or
any S3-compatible store. The chart runs `etcdbrctl snapshot` from
[gardener/etcd-backup-restore](https://github.com/gardener/etcd-backup-restore) as one pod on a control-plane node:
a full snapshot on a schedule, delta snapshots in between, and garbage collection of old snapshots. This chart is
written for KubeAid, because the upstream one runs its own etcd and doesn't fit kubeadm's. ClusterAid doesn't install it.

Velero and the database backups restore workloads into a rebuilt cluster. When the control plane loses etcd quorum
but the workers and their disks are fine, restoring etcd brings the cluster back as it was, with no data restore.
That needs etcd snapshots, and nothing else takes them.

## Install

Add the Application as described in [Applications](../Readme.md). It needs:

- Control-plane nodes set up by kubeadm, with etcd's certificates under `/etc/kubernetes/pki/etcd`. Not for
  managed control planes (EKS, AKS), where the provider runs etcd.
- A bucket for this cluster alone. A snapshot holds every Secret in the cluster, sealed-secrets keys included, so
  protect it like the sealed-secrets key bucket. The S3 keys need list, read, write and delete on the bucket, plus
  `GetBucketVersioning`.
- A Secret (default `etcd-backup-s3`) in the release namespace with the keys `accessKeyID`, `secretAccessKey` and
  `region` (S3-compatible stores need a region too). Optional keys: `s3ForcePathStyle` (`true` for most self-hosted
  stores), `trustedCaCert`, and `sseCustomerKey` with `sseCustomerAlgorithm` for server-side encryption with your
  own key. etcdbrctl reads each key verbatim as a file, so no value may end with a newline.
- A namespace that admits privileged pods: the pod uses the host network, mounts host files and runs as root to
  read the etcd client key.

## Configuration

```yaml
s3:
  bucket: demo-etcd-backups
  endpoint: https://s3.example.com
```

| Value | Default | Meaning |
|---|---|---|
| `s3.bucket` | `""` | Bucket for the snapshots. Required: without it the pod crashloops with "storage container name not specified". |
| `s3.prefix` | `etcd` | Snapshots go under `<prefix>/v2/`. |
| `s3.endpoint` | `""` | S3-compatible endpoint, e.g. `https://s3.example.com`. Empty means AWS S3. |
| `s3.secretName` | `etcd-backup-s3` | Secret with the S3 credentials. |
| `snapshot.fullSchedule` | `0 */1 * * *` | Cron schedule (UTC) for full snapshots. |
| `snapshot.deltaPeriod` | `60s` | Interval between delta snapshots: the most data a restore loses. |
| `snapshot.garbageCollection.policy` | `Exponential` | Hourly full snapshots for a day, daily for a week, weekly for four weeks. `LimitBased` keeps `maxBackups`. |
| `defragmentationSchedule` | `0 0 */3 * *` | When etcdbrctl defragments every member, followers first. |
| `etcd.endpoint`, `etcd.caFile`, `etcd.certFile`, `etcd.keyFile` | kubeadm paths | Local etcd member and the host's client certificate. |

## Things to know

- Keep one etcd history per prefix. etcdbrctl treats the snapshot with the highest revision as the newest, so a
  rebuilt cluster writing to the old prefix mixes two histories. Give a rebuilt cluster a new prefix.
- In a shared bucket, no prefix may start with another: etcdbrctl lists `<prefix>` without a trailing slash, so
  `demo` also reads, and garbage-collects, `demo-staging`.
- Snapshot mode serves no metrics. A failed snapshot exits the process, so a broken bucket or credential shows up
  as a crashlooping pod.
- Each full snapshot is staged in an emptyDir before upload; the node needs free disk for about twice the etcd
  database size.
- After renewing kubeadm certificates on the pod's node, delete the pod so it mounts the new client certificate.
- `etcdbrctl restore` always takes the newest full snapshot plus the deltas after it: it brings back the latest
  state, not the state before a bad change.

## Restore when the control plane is lost

Use this when etcd has lost quorum (for example two of three control-plane nodes are gone) and the workers and
their disks are fine. While quorum holds, replace the failed node instead: a restore rolls the whole cluster back
to the last snapshot. Steps marked (unverified) rely on kubeadm, containerd
or Cluster API behaviour that hasn't been tested with this chart yet.

The restore runs on one control-plane node that still has `/etc/kubernetes/pki` and the static pod manifests. A
brand-new node first needs the cluster's CA and service-account keys; they live in etcd as Cluster API Secrets and
are not covered here.

1. If the API still answers, scale this Deployment to 0 (pause Argo CD auto-sync for it first), so no snapshot of
   the broken etcd reaches the bucket.
2. On every surviving control-plane node, stop etcd and kube-apiserver (unverified: kubeadm layout):

   ```sh
   mkdir -p /root/manifests-off
   mv /etc/kubernetes/manifests/etcd.yaml /etc/kubernetes/manifests/kube-apiserver.yaml /root/manifests-off/
   ```

3. On the restore node, move the old data away. The restore needs an absent or empty data dir:

   ```sh
   mv /var/lib/etcd /var/lib/etcd.broken
   ```

4. Copy `etcdbrctl` out of the chart's image (unverified: `ctr` commands), and write each key of the S3 Secret as
   a file, without a trailing newline, into a root-only directory such as `/root/etcd-s3`:

   ```sh
   ctr image pull <image>:<tag>
   mkdir -p /mnt/etcdbr && ctr image mount <image>:<tag> /mnt/etcdbr
   cp /mnt/etcdbr/etcdbrctl /usr/local/bin/ && ctr image unmount /mnt/etcdbr
   ```

5. Restore the newest full snapshot plus every delta after it. Take `--name` and the peer URL from
   `/root/manifests-off/etcd.yaml`, and drop `--store-endpoint-override` for AWS S3:

   ```sh
   AWS_APPLICATION_CREDENTIALS=/root/etcd-s3 etcdbrctl restore \
     --data-dir=/var/lib/etcd \
     --restoration-temp-snapshots-dir=/var/lib/etcd-restore.tmp \
     --name=<node-name> \
     --initial-cluster=<node-name>=https://<node-ip>:2380 \
     --initial-advertise-peer-urls=https://<node-ip>:2380 \
     --storage-provider=S3 \
     --store-container=demo-etcd-backups \
     --store-prefix=etcd \
     --store-endpoint-override=https://s3.example.com
   ```

6. Put this node's manifests back and check etcd. It starts as a single-member cluster (unverified: etcd ignores
   its `--initial-cluster` flags once the data dir exists):

   ```sh
   mv /root/manifests-off/*.yaml /etc/kubernetes/manifests/
   curl --cacert /etc/kubernetes/pki/etcd/ca.crt --cert /etc/kubernetes/pki/etcd/healthcheck-client.crt \
     --key /etc/kubernetes/pki/etcd/healthcheck-client.key https://127.0.0.1:2379/health
   ```

7. Let Cluster API replace every other control-plane Machine. Their etcd data is stale, and each kubeadm join adds
   a fresh member (unverified: how KubeadmControlPlane handles members the restored etcd no longer lists).

## Further reading

- etcd-backup-restore: <https://github.com/gardener/etcd-backup-restore>
- Manual restoration: <https://github.com/gardener/etcd-backup-restore/blob/master/docs/operations/manual_restoration.md>
- Garbage collection: <https://github.com/gardener/etcd-backup-restore/blob/master/docs/usage/garbage_collection.md>
