# Backup exporter

The backup exporter looks in your backup buckets and tells Prometheus how old the newest backup of each database,
volume and Sealed Secrets key is. It alerts when a backup is missing or too old. It only reads: it doesn't take or
restore backups. For those, see [Backup and restore](../operations/backup-restore.md).

It reads buckets with the S3 API, on AWS or elsewhere. It can't read Azure Blob storage. There, look at the backup jobs
and the containers yourself.

It runs as its own Deployment, `kubeaid-backup-exporter`, and is off by default, because it needs credentials for each
bucket.

## Alerts

| Backup | Alert | Fires when |
| ------------- | ----- | ---------- |
| PostgreSQL | `PostgresBackupExporterJobFailed` | The exporter can't check a backup (`backup_exporter_postgres_error == 1`) for longer than one check interval plus 30 minutes |
| PostgreSQL | `PostgresLogicalBackupExceededRPO` | Latest logical backup age exceeds `max_rpo` |
| PostgreSQL | `PostgresCNPGWALBackupExceededRPO` | Latest CNPG WAL backup age exceeds `max_rpo` |
| PostgreSQL | `PostgresLogicalBackupMissing` | No logical backup has ever been recorded |
| PostgreSQL | `PostgresWALBackupMissing` | No WAL backup has ever been recorded |
| Velero | `VeleroBackupExporterJobFailed` | The exporter can't check a backup (`backup_exporter_velero_error == 1`) |
| Velero | `VeleroBackupExceededRPO` | One or more volumes have a latest backup older than `max_rpo` (one alert per cluster, the description lists each volume as `namespace/name` with its age) |
| Velero | `VeleroNoBackupSchedules` | Velero is not installed, or declares no `Schedule` resources, so no volume on the cluster is protected. One warning per cluster, after 24h |
| Velero | `VeleroBackupMissing` | One or more volumes have never had a backup recorded (one alert per cluster, the description lists each volume as `namespace/name`). Volumes in namespaces no schedule covers, and volumes younger than `max_rpo` still awaiting their first scheduled run, are excluded |
| Velero | `VeleroRepoMaintenanceFailing` | Maintenance of a Velero backup repository has failed for 6 hours without a successful run. A warning: backups go on, but old data isn't cleaned up |
| MongoDB | `MongoDBBackupExporterJobFailed` | The exporter can't check a backup (`backup_exporter_mongodb_error == 1`) |
| MongoDB | `MongoDBDumpBackupExceededRPO` | Latest dump backup age exceeds `max_rpo` |
| MongoDB | `MongoDBDumpBackupMissing` | No dump backup has ever been recorded |
| MariaDB | `MariaDBBackupExporterJobFailed` | The exporter can't check a backup (`backup_exporter_mariadb_error == 1`) |
| MariaDB | `MariaDBDumpBackupExceededRPO` | Latest dump backup age exceeds `max_rpo` |
| MariaDB | `MariaDBDumpBackupMissing` | No dump backup has ever been recorded |
| Sealed Secrets | `SealedSecretsBackupExporterJobFailed` | The exporter can't check a backup (`backup_exporter_sealedsecrets_error == 1`) |
| Sealed Secrets | `SealedSecretsKeyBackupExceededRPO` | Latest key backup age exceeds `max_rpo` |
| Sealed Secrets | `SealedSecretsKeyBackupMissing` | No key backup has ever been recorded |

`max_rpo` is the oldest a backup may be. It's 26 hours for every backup type, set it per type under `exporter`.

Alerts are `critical` and fire after 5 minutes, except where the table says otherwise. The severity and the wait can be
changed under `prometheusRule`.

Some things are left out on purpose, so they don't raise a "missing" alert:

- PostgreSQL clusters without a logical backup CronJob or a `ScheduledBackup`. A database that nobody set up a backup
  for stays silent.
- volumes in namespaces that no Velero schedule covers, and volumes that a Velero policy skips
- MariaDB `Backup` resources that are suspended (`spec.schedule.suspend: true`)

So no alert doesn't mean that everything is backed up. `clusteraid backup status` lists what the exporter
found for PostgreSQL and Velero.

## Install

How you install it depends on whether the cluster has Obmondo monitoring, and with it the application `kubeaid-agent`.

1. Create read-only credentials for each bucket, and seal one Secret per bucket. With `kubeaid-agent`, use its namespace,
   normally `obmondo`. Without it, use `monitoring`:

   | Used by | Keys in the Secret |
   | --- | --- |
   | `postgres`, `mongodb`, `mariadb`, `sealedSecrets` | `access-key-id`, `secret-access-key` |
   | `velero` | `access-key-id`, `secret-access-key`, `region`, `bucket` |

2. With `kubeaid-agent`, add this to `values-kubeaid-agent.yaml`, at the top level next to `appConfig`:

   ```yaml
   kubeaid-backup-exporter:
     enabled: true

     exporter:
       postgres:
         s3:
           secretName: backup-exporter-postgres
         wal:
           s3Region: eu-west-1
       velero:
         s3:
           url: https://s3.example.com
           secretName: backup-exporter-velero
       sealedSecrets:
         enabled: true
         s3:
           bucket: my-sealed-secrets-backups   # same as backup.s3Bucket in the sealed-secrets chart
           endpoint: https://s3.example.com    # same as backup.s3Endpoint
           secretName: backup-exporter-sealed-secrets

     prometheusRule:
       sealedSecrets:
         enabled: true
   ```

   Without `kubeaid-agent`, [add the chart](../../argocd-helm-charts/Readme.md#add-an-app) `kubeaid-backup-exporter` as
   an application of its own, in the namespace `monitoring`. Its values file is `values-kubeaid-backup-exporter.yaml`.
   There, leave out the first two lines above, and put `exporter` and `prometheusRule` at the top level.

3. Sync the `kubeaid-agent` or the `kubeaid-backup-exporter` application.

The PostgreSQL and Velero checks and their alerts are always on. The others have two switches, one for the check and one
for the alerts:

| Backup | Check, `exporter.<name>.enabled` | Alerts, `prometheusRule.<name>.enabled` |
| --- | --- | --- |
| MongoDB (`mongodb`) | off | off |
| MariaDB (`mariadb`) | off | off |
| Sealed Secrets (`sealedSecrets`) | on | off |

Set `exporter.sealedSecrets.enabled: false` if the cluster doesn't back up its keys. A wrong bucket or endpoint there
shows up as a missing backup.

For MongoDB and MariaDB you give only `s3.secretName`. The bucket and endpoint come from the backup CronJob or the
`Backup` resource. All settings are in the chart's
[values.yaml](../../argocd-helm-charts/kubeaid-backup-exporter/values.yaml).

## Check it works

```sh
# <namespace> is obmondo or monitoring, as in step 1
kubectl -n <namespace> get pods -l app.kubernetes.io/component=backup-exporter
kubectl -n <namespace> logs deploy/kubeaid-backup-exporter
clusteraid backup status
```

The [ClusterAid docs](https://github.com/Obmondo/ClusterAid/blob/main/docs/operations/backup-status.md) explain the
output. The chart also creates a ServiceMonitor, so in Prometheus `backup_exporter_velero_latest_backup_age` and
`postgres_latest_logical_backup_age` give the age in seconds. An age of 0 means that there is no backup.

The exporter checks once per `max_rpo` times `interval_rate`, about every 2.5 hours by default. A new backup can take
that long to show up.

## When an alert fires

1. Run `clusteraid backup status`. It names the resource and the method that should have made the backup.
   It only shows PostgreSQL and Velero. For the others, read the alert's labels and the exporter's log.
2. If it says `collector_error`, the exporter couldn't look. Check its log, credentials and bucket. The backups may be
   fine.
3. If it says `no_backup` or `exceeds_rpo`, look at the backup itself:

   ```sh
   kubectl get cronjobs,jobs -n <namespace>              # dumps, Sealed Secrets keys
   kubectl get backups.postgresql.cnpg.io -n <namespace> # physical PostgreSQL backups
   kubectl -n velero exec deploy/velero -- /velero backup get   # volumes
   ```
