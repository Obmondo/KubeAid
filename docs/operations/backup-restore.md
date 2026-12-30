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
- By default Velero has no data of volumes on storage that can't take snapshots: Hetzner Cloud volumes,
  `openebs-hostpath`, the `local-path` class of K3s, and AWS EFS. Back up what is on them in another way, for example
  with a database dump. See the column "Snapshots" in [Choose your storage](../guides/choose-storage.md#compare-them).
- ClusterAid installs Velero on AWS and Azure only, and only with `cloud.disasterRecovery` in `general.yaml`. There you
  add a `VolumeSnapshotClass`, so that the volumes are in the backup. The ClusterAid guides for
  [AWS](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/aws.md#disaster-recovery) and
  [Azure](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/azure.md#disaster-recovery) show how.
  Everywhere else you have to add Velero yourself.
- Without the Sealed Secrets keys, nothing in the `sealed-secrets/` folder of kubeaid-config can be decrypted on a new
  cluster. You'd have to create every secret again.
- Don't put the backups on storage that runs in the same cluster.
- A backup you have never restored isn't proven. Restore each kind into a test namespace or cluster now and then. For
  clusters that run only on Hetzner Cloud servers, `clusteraid cluster recover --kind drill` does it for the PostgreSQL
  databases in a throwaway copy of the cluster, see
  [Recovery drill](https://github.com/Obmondo/ClusterAid/blob/main/docs/operations/recovery-drill.md). It needs the
  same releases as [a rebuild](#the-whole-cluster-is-gone).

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
kubectl -n velero exec deploy/velero -- /velero backup get
kubectl get backups.postgresql.cnpg.io -A
kubectl get cronjobs -A | grep -i backup
```

## Which restore do I need?

- One file, volume or namespace is gone, and the cluster runs: [Velero](../../argocd-helm-charts/velero/README.md#restoring-using-existing-backups).
- A database is lost or has bad data: the row for that database in the table above. For PostgreSQL (CloudNativePG),
  `clusteraid cluster recover --kind restore-in-place` can do the steps for you. It needs a ClusterAid release newer
  than `v0.35.0`.
- SealedSecrets no longer decrypt on a new cluster:
  [restore the keys](../../argocd-helm-charts/sealed-secrets/README.md#restore-the-keys).
- The control plane lost etcd's majority but the workers are fine:
  [etcd-backup](../../argocd-helm-charts/etcd-backup/README.md#restore-when-the-control-plane-is-lost). On Hetzner,
  `clusteraid cluster recover --kind control-plane` restores the etcd snapshot for you, see
  [Recover the control plane](https://github.com/Obmondo/ClusterAid/blob/main/docs/operations/recover-control-plane.md).
  It needs a ClusterAid release newer than `v0.35.0`. While etcd still has a majority, replace the failed node instead.
- The whole cluster is gone: build a new one, see below.

## The whole cluster is gone

On self-managed AWS and Azure clusters, `clusteraid cluster recover` rebuilds a cluster from kubeaid-config and the
backups. On Hetzner this is still in progress. It needs a ClusterAid release newer than `v0.35.0`, KubeAid 42.1.0 or
newer, and backups set up under `cloud.disasterRecovery` in `general.yaml`. Follow
[Rebuild a cluster from its backups](https://github.com/Obmondo/ClusterAid/blob/main/docs/operations/rebuild-a-cluster.md).

There are no tested steps for doing it by hand, or for clusters on your own servers. This order follows from what
`clusteraid cluster bootstrap` does.

> [!CAUTION]
> Bootstrap syncs every application it finds in kubeaid-config, and then takes the first backups. Do steps 2 to 4 before
> it. Otherwise your applications start with empty volumes and databases, and new backups can replace old ones.

1. Make sure the old cluster is really gone. Two clusters that write to the same buckets spoil the backups.
2. Copy the newest key backup out of the Sealed Secrets bucket, to a safe place. The file is named after the day,
   `<YYYYMMDD>.gz`, so the new cluster replaces it if you rebuild on the same day.
3. Keep the new backups apart from the old ones:
   - Sealed Secrets keys: create a new bucket, and set it in `general.yaml` as
     `cloud.disasterRecovery.sealedSecretsBackups.bucketName`. Up to ClusterAid `v0.36.0-rc.1` the setting is
     `cloud.disasterRecovery.sealedSecretsBackupsBucketName`, and the other name is ignored without an error.
   - PostgreSQL (CloudNativePG): keep the bucket, because the restore reads the old folder in it, and raise the number
     of the folder. For your own applications that is `global.postgresql.revision` in their values files. For Keycloak
     and NetBird on a VPN cluster it is `cloud.disasterRecovery.databaseBackups.revisions` in `general.yaml`, where a
     database that isn't listed uses 1.
4. In kubeaid-config, move the files of your own applications out of `k8s/<cluster>/argocd-apps/templates/`, and their
   folders out of `k8s/<cluster>/sealed-secrets/`. Keep them in a new folder, such as `k8s/<cluster>/restore-later/`,
   and merge. The `secrets` application can't sync a secret whose namespace doesn't exist yet, and bootstrap waits for
   it.
5. If `~/.config/clusteraid/<cluster>/kubeconfigs/` exists on your machine, move it away. ClusterAid looks for the old
   cluster with it. Then bootstrap from the same `general.yaml` and `secrets.yaml`.

   On a VPN cluster, first take `netbird.apiKey` out of `secrets.yaml` and keep it for step 7. When bootstrap asks for
   the key, choose "Skip". With a key, bootstrap ends by closing the public API, and the new NetBird doesn't know the
   old key or your devices yet, so you couldn't reach the cluster for the next steps.
6. [Restore the Sealed Secrets keys](../../argocd-helm-charts/sealed-secrets/README.md#restore-the-keys) from the file
   of step 2.
7. On a VPN cluster, bootstrap made empty databases for Keycloak and NetBird. Replace them with
   [the old ones](../../argocd-helm-charts/cloudnative-pg/readme.md#restore-a-physical-backup). The empty ones have
   used the folder from step 3, so raise the number once more. If the old backups are in `revision-1`:
   1. In `values-keycloakx.yaml` and `values-netbird.yaml`, set this for the restore:

      ```yaml
      global:
        postgresql:
          revision: 3
          recover:
            enabled: true
            revision: 1
      ```

   2. In `general.yaml`, set `keycloak` and `netbird` to 3 under `cloud.disasterRecovery.databaseBackups.revisions`.
   3. When both databases are restored, put `netbird.apiKey` back into `secrets.yaml` and run bootstrap again. It gives
      NetBird the password of its new database, and then closes the public API.
8. If you use Velero, put it back first, with a new bucket. Add the old bucket as a second `backupStorageLocation` with
   `accessMode: ReadOnly`. Velero can bring back only volumes whose
   [data is in the bucket](../../argocd-helm-charts/velero/README.md#keep-a-copy-of-the-volumes-in-the-bucket).
9. Put your other applications back one at a time. For each one:
   1. Create its namespace, move its folder back into `sealed-secrets/` and merge.
   2. Restore its volumes with Velero. Velero doesn't touch a volume claim that already exists.
   3. Set its database to
      [start from the backup](../../argocd-helm-charts/cloudnative-pg/readme.md#restore-a-physical-backup). A
      CloudNativePG cluster can only be restored when it's created.
   4. Move its file back into `argocd-apps/templates/`, merge, and sync `root` and then the application.
