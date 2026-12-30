# Backup and restore

KubeAid has no single backup for a whole cluster. Volumes, databases, Sealed Secrets keys and etcd are each backed up
by their own chart, to object storage. This page shows which chart covers what, where the restore steps are, and what
isn't covered.

## What backs up what

| Data | Backed up by | On by default? | Restore steps |
| --- | --- | --- | --- |
| Applications and their settings | Your kubeaid-config repository | Yes, it's in Git | Argo CD installs them again |
| Kubernetes objects and volumes | [Velero](../../argocd-helm-charts/velero/README.md) | Once Velero is installed | [Restore with Velero](../../argocd-helm-charts/velero/README.md#restoring-using-existing-backups) |
| PostgreSQL (CloudNativePG) | Physical backups and nightly dumps, set in the application's values | Off in most charts | [Physical](../../argocd-helm-charts/cloudnative-pg/readme.md#restore-a-physical-backup), [dump](../../argocd-helm-charts/cloudnative-pg/readme.md#restore-a-logical-backup) |
| PostgreSQL (Zalando operator, older clusters) | [postgres-operator](../../argocd-helm-charts/postgres-operator/README.md#backup) | No | [Restore a dump](../../argocd-helm-charts/postgres-operator/README.md#restore-logical-dump-made-by-postgres-operator) |
| MariaDB | `Backup` resources, `global.mariadb.backup` in [kubeaid-addons](../../argocd-helm-charts/kubeaid-addons/charts/mariadb/README.md) | No | [Restore into another namespace](../../argocd-helm-charts/mariadb-operator/backup-process.md#test-a-restore) |
| MongoDB | CronJob with `mongodump`, `global.mongodb.logicalbackup` in [kubeaid-addons](../../argocd-helm-charts/kubeaid-addons/charts/mongodb/README.md) | No | [Restore a dump](../../argocd-helm-charts/mongodb-kubernetes/README.md#backup-and-restore) |
| OpenBao | [Raft snapshots](../../argocd-helm-charts/openbao/README.md#backup) | No | [Restore a snapshot](../../argocd-helm-charts/openbao/README.md#restore) |
| OpenSearch | [Snapshots to S3](../../argocd-helm-charts/opensearch/README.md) | No | In the same README |
| RabbitMQ | Its volume by Velero. Its definitions [by hand](../../argocd-helm-charts/rabbitmq-operator/README.md#backup) | Once Velero is installed | None written |
| Redis: `Redis` and `RedisCluster` | Nothing | | None |
| Redis: `RedisReplication`, such as `global.redis` | Its volume by Velero | Once Velero is installed | [Restore with Velero](../../argocd-helm-charts/velero/README.md#restoring-using-existing-backups) |
| Sealed Secrets keys | [CronJob](../../argocd-helm-charts/sealed-secrets/README.md#how-to-backup-and-restore-sealed-secrets) in the sealed-secrets chart | No | [Restore the keys](../../argocd-helm-charts/sealed-secrets/README.md#restore-the-keys) |
| etcd | [etcd-backup](../../argocd-helm-charts/etcd-backup/README.md) | No | [Restore a lost control plane](../../argocd-helm-charts/etcd-backup/README.md#restore-when-the-control-plane-is-lost), partly untested |
| `secrets.yaml` of ClusterAid | Nothing. Keep a copy in a password store | | |

## Gaps that lose data

> [!WARNING]
> Velero skips the volumes of PostgreSQL (CloudNativePG), MongoDB, OpenSearch and Redis, because a snapshot of a running
> database is a poor backup. If you don't turn on the database's own backup, it has none at all, and Velero won't tell
> you. For Redis there is no other backup. See
> [Volumes that Velero skips](../../argocd-helm-charts/velero/README.md#volumes-that-velero-skips).

- By default Velero makes volume snapshots and leaves them in the storage system that holds the volume. The bucket gets
  only the Kubernetes objects. With Rook Ceph, losing the Ceph cluster loses the volumes and their snapshots together.
  See [Keep a copy of the volumes in the bucket](../../argocd-helm-charts/velero/README.md#keep-a-copy-of-the-volumes-in-the-bucket).
- ClusterAid installs Velero on AWS and Azure only, and only with `cloud.disasterRecovery` in `general.yaml`. There you
  add a `VolumeSnapshotClass`, so that the volumes are in the backup. The ClusterAid guides for
  [AWS](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/aws.md#disaster-recovery) and
  [Azure](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/azure.md#disaster-recovery) show how.
  Everywhere else you have to add Velero yourself.
- Without the Sealed Secrets keys, nothing in the `sealed-secrets/` folder of kubeaid-config can be decrypted on a new
  cluster. You'd have to create every secret again.
- Don't put the backups on storage that runs in the same cluster.
- A backup you have never restored isn't proven. Restore each kind into a test namespace or cluster now and then.

## Check that backups arrive

The [backup exporter](../guides/backup-exporter.md) looks in the buckets and raises an alert when a backup is missing or
too old. With it installed, this shows the state of the PostgreSQL and Velero backups:

```sh
clusteraid backup status
```

The output is explained in the
[ClusterAid docs](https://github.com/Obmondo/ClusterAid/blob/main/docs/operations/backup-status.md). Without the
exporter, look at the jobs and the buckets yourself:

```sh
kubectl get backups.velero.io -n velero
kubectl get backups.postgresql.cnpg.io -A
kubectl get cronjobs -A | grep -i backup
```

## Which restore do I need?

- One file, volume or namespace is gone, and the cluster runs: [Velero](../../argocd-helm-charts/velero/README.md#restoring-using-existing-backups).
- A database is lost or has bad data: the row for that database in the table above.
- SealedSecrets no longer decrypt on a new cluster:
  [restore the keys](../../argocd-helm-charts/sealed-secrets/README.md#restore-the-keys).
- The control plane lost etcd's majority but the workers are fine:
  [etcd-backup](../../argocd-helm-charts/etcd-backup/README.md#restore-when-the-control-plane-is-lost). While etcd still
  has a majority, replace the failed node instead.
- The whole cluster is gone: build a new one, see below.

## The whole cluster is gone

On self-managed AWS and Azure clusters, `clusteraid cluster recover` rebuilds a cluster from kubeaid-config and the
backups. On Hetzner this is still in progress. It needs a ClusterAid release newer than `v0.35.0`. Follow
[Rebuild a cluster from its backups](https://github.com/Obmondo/ClusterAid/blob/main/docs/operations/rebuild-a-cluster.md).

There are no tested steps for doing it by hand, or for clusters on your own servers. The order that
follows from how the parts depend on each other is:

1. Make sure the old cluster is really gone. Two clusters that write to the same buckets spoil the backups.
2. Bootstrap a new cluster from the same `general.yaml` and `secrets.yaml`.
3. Restore the Sealed Secrets keys before you sync the `secrets` application.
4. Restore each volume before you sync the application that uses it. Velero doesn't touch a volume claim that already
   exists.
5. Bring up each database from its backup. A CloudNativePG cluster can only be restored when it's created.
6. Point the new cluster's backups to new folders, so the old ones stay readable.
