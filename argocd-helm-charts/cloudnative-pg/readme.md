# CloudNativePG

[CloudNativePG](https://cloudnative-pg.io) (CNPG) is an operator that runs PostgreSQL clusters from a `Cluster` custom
resource: provisioning, failover, rolling updates, backups with WAL archiving, and point-in-time recovery.

This chart installs the operator and the
[Barman Cloud plugin](https://cloudnative-pg.io/plugin-barman-cloud/), which writes the backups to S3 or Azure Blob
Storage. It does not create any database. Applications create their own: most KubeAid charts do it through
[`kubeaid-addons`](../kubeaid-addons/README.md), under `global.postgresql`.

## Install

[Add the Argo CD app](../Readme.md). ClusterAid does this for you and uses the namespace `cnpg-operator`.

- [cert-manager](../cert-manager/README.md) must run first. The plugin uses it for its own self-signed certificates.
- The CRDs are large, so sync with `ServerSideApply=true`.
- `kubeaid-addons` network policies expect the operator in the namespace `cloudnative-pg`. If it runs elsewhere, set
  `global.postgresql.cnpg.namespace` in the values of each app that turns on `global.postgresql.netpol`.

Check that the operator and the plugin run:

```bash
kubectl -n cnpg-operator get pods
```

## What KubeAid changes

| Value | Set to | Why |
|---|---|---|
| `cloudnative-pg.config.data.INHERITED_ANNOTATIONS` | `iam.amazonaws.com/role,velero.io/exclude-from-backup` | The operator copies these annotations from the `Cluster` to its pods, so a kube2iam role and the Velero exclusion reach them |
| `cloudnative-pg.monitoring.podMonitorEnabled` | `true` | Prometheus scrapes the operator |
| `plugin-barman-cloud.certificate.renewBefore` | `720h` | cert-manager renews the plugin's certificates 30 days before they expire. The upstream default, 15 days, is later than the alert that fires at 21 days |
| `cloudnative-pg.monitoring.prometheusRule` | off | KubeAid's own [backup alerts](#backup-alerts) |

## PostgreSQL image and minor version upgrades

Upgrading this chart (the operator) does not upgrade PostgreSQL in existing clusters. You have to bump the PostgreSQL
image yourself.

- If a `Cluster` has no `imageName` (and no `imageCatalogRef`), the operator writes its default image into
  `spec.imageName` when the `Cluster` is created. From then on the image is stored in the `Cluster` and is never
  replaced. See [`cluster_defaults.go`](https://github.com/cloudnative-pg/cloudnative-pg/blob/main/api/v1/cluster_defaults.go)
  and `POSTGRES_IMAGE_NAME` in the [operator configuration](https://cloudnative-pg.io/docs/current/operator_conf/).
- An operator upgrade can restart the pods to swap in the new instance manager
  ([rolling updates](https://cloudnative-pg.io/docs/current/rolling_update/)). The PostgreSQL version stays the same.
- A minor upgrade happens when the image in the `Cluster` changes. CNPG then updates one instance at a time, the
  primary last.

So a cluster created a while ago keeps the PostgreSQL minor it was born with, and its image collects unpatched CVEs.
Example: on an operator whose default was `18.6`, clusters created in June and October were still on `18.3` and `18.4`.

The default image can also move to a new major version in an operator release (1.31 went to PostgreSQL 19). If the
application only supports certain majors, or you take logical backups with a fixed `pgversion`, set `imageName` before
you create the cluster.

See what each cluster runs:

```bash
kubectl get clusters.postgresql.cnpg.io -A \
  -o custom-columns='NS:.metadata.namespace,NAME:.metadata.name,CREATED:.metadata.creationTimestamp,IMAGE:.spec.imageName'
```

To upgrade a minor version, pin the image in the values of the app that owns the `Cluster`. For clusters created by
`kubeaid-addons` that is `global.postgresql.imageName`:

```yaml
global:
  postgresql:
    imageName: ghcr.io/cloudnative-pg/postgresql:18.7-system-trixie
```

Keep the same major version and the same image flavour (`-system-trixie`, ...) as the running cluster. A major version
change (for example 17 to 18) is a different, offline procedure: read the
[major upgrade docs](https://cloudnative-pg.io/docs/current/postgres_upgrades/) and take a backup first.

Instead of pinning every cluster you can use an
[image catalog](https://cloudnative-pg.io/docs/current/image_catalog/): the `Cluster` names a major version in a
`ClusterImageCatalog`, and bumping the catalog rolls every cluster on that major. KubeAid does not ship a catalog yet.

## Backup and recovery

Two kinds of backup exist, and they complement each other:

| | Physical backup | Logical backup |
|---|---|---|
| What | Base backups plus every WAL file, by the Barman Cloud plugin | A dump of the database, by a CronJob |
| Restores to | Any point in time in the retention window | The moment of the dump |
| Restores into | A new `Cluster` of the same PostgreSQL major version | A running `Cluster` |
| Turn on with | `global.postgresql.backups` | `global.postgresql.logicalbackup` |

> [!WARNING]
> `spec.backup.barmanObjectStore` in a `Cluster` is the old, built-in way to do physical backups. CNPG 1.31 is the last
> release that has it and 1.32 removes it. Move clusters that still use it to the plugin
> ([migration steps](https://cloudnative-pg.io/plugin-barman-cloud/docs/migration/)) before the operator reaches 1.32.
> Find them with:
>
> ```bash
> kubectl get clusters.postgresql.cnpg.io -A \
>   -o custom-columns='NS:.metadata.namespace,NAME:.metadata.name,OLD:.spec.backup.barmanObjectStore.destinationPath'
> ```

### Physical backups with kubeaid-addons

For S3 and S3-compatible stores. In the values of the app that owns the database:

```yaml
global:
  postgresql:
    revision: 0               # backups go to <destinationPath>/revision-0
    backups:
      enabled: true
      cloud: aws
      destinationPath: s3://my-bucket/cnpg/<namespace>/<instanceName>
      endpointURL: https://s3.example.com   # leave out for AWS
      schedule: "0 0 0 * * *"               # six fields, the first is seconds
      retentionPolicy: 30d
      aws:
        enableKube2IAMIntegration: false    # true takes the credentials from the pod's IAM role
```

Set all of these. `kubeaid-addons` has no defaults for `revision`, `schedule`, `retentionPolicy` and
`aws.enableKube2IAMIntegration`; some application charts do.

> [!CAUTION]
> Don't change `global.postgresql.instanceName`. The app's chart sets it, and it is part of the database's name: with
> `nextcloud`, the `Cluster` is called `nextcloud-pgsql`. Another name creates a second, empty database, and the backups
> cover only that one. A sync with prune then deletes the real one. Before you sync, check in the app's diff that no
> `Cluster` is added or removed.

With `enableKube2IAMIntegration: false`, create the Secret `<instanceName>-pgsql-backup-creds` in the app's namespace,
with the keys `ACCESS_KEY_ID` and `ACCESS_SECRET_KEY`. For Nextcloud that is `nextcloud-pgsql-backup-creds`. With `true`,
name the role in `global.postgresql.annotations`, as `iam.amazonaws.com/role`.

The store must accept server-side encryption: `kubeaid-addons` always uploads WAL files with `AES256`.

Give every database its own `destinationPath`. Two databases in one folder would both write to `revision-0`. Don't change
it for a running database: a restore no longer looks in the old folder. See
[Backup folders](../kubeaid-addons/README.md#backup-folders).

The chart renders an `ObjectStore` (`<instanceName>-pgsql-backups`), a `ScheduledBackup` (`<instanceName>-pgsql`) and
the plugin entry in the `Cluster`.

### Physical backups without kubeaid-addons

Create an `ObjectStore` in the namespace of the `Cluster`:

```yaml
apiVersion: barmancloud.cnpg.io/v1
kind: ObjectStore
metadata:
  name: my-app-pgsql-backups
spec:
  retentionPolicy: 30d
  configuration:
    destinationPath: s3://my-bucket/cnpg/<namespace>/my-app
    endpointURL: https://s3.example.com
    s3Credentials:
      accessKeyId:
        name: my-app-pgsql-backup-creds
        key: ACCESS_KEY_ID
      secretAccessKey:
        name: my-app-pgsql-backup-creds
        key: ACCESS_SECRET_KEY
    wal:
      compression: gzip
```

Point the `Cluster` at it:

```yaml
spec:
  plugins:
    - name: barman-cloud.cloudnative-pg.io
      isWALArchiver: true
      parameters:
        barmanObjectName: my-app-pgsql-backups
        serverName: revision-0
```

And schedule the base backups:

```yaml
apiVersion: postgresql.cnpg.io/v1
kind: ScheduledBackup
metadata:
  name: my-app-pgsql
spec:
  cluster:
    name: my-app-pgsql
  schedule: "0 0 0 * * *"
  immediate: true   # take the first backup now
  backupOwnerReference: self
  method: plugin
  pluginConfiguration:
    name: barman-cloud.cloudnative-pg.io
```

On EKS you can use an IAM role instead of keys. Replace the two key references with `inheritFromIAMRole: true` and
annotate the service account in the `Cluster`:

```yaml
spec:
  serviceAccountTemplate:
    metadata:
      annotations:
        eks.amazonaws.com/role-arn: arn:aws:iam::<account-id>:role/<role>
```

For Azure Blob Storage, use this `configuration`. `kubeaid-addons` can't render Azure credentials for physical backups,
so there you have to add the `ObjectStore` yourself.

```yaml
  configuration:
    destinationPath: https://<storage-account>.blob.core.windows.net/<container>/cnpg/<namespace>/my-app
    azureCredentials:
      storageAccount:
        name: azure-creds
        key: AZURE_STORAGE_ACCOUNT
      storageKey:
        name: azure-creds
        key: AZURE_STORAGE_KEY
    wal:
      compression: gzip
```

A connection string, a SAS token and a managed identity work too, see
[object store providers](https://cloudnative-pg.io/plugin-barman-cloud/docs/object_stores/). That page also has the fix
for S3-compatible stores that fail with `x-amz-content-sha256`.

### Check the backups

```bash
kubectl -n <namespace> get backups.postgresql.cnpg.io
kubectl -n <namespace> exec <cluster>-1 -c postgres -- psql -U postgres -c 'SELECT * FROM pg_stat_archiver;'
```

A backup is good when its phase is `completed`. `last_archived_time` should move forward, at least every five minutes
on a database that is written to, and `failed_count` should not grow. In the bucket, `revision-0/` holds `base/` and `wals/`.

A backup you have never restored is not proven. [cnpg-drill](https://github.com/danielgaskins/cnpg-drill) is a
third-party script for a restore test with the plugin. Run it in a separate test cluster with its own database and
backup, and check the restored data and the cleanup before you use it with production data.

### Triggering backups immediately

A `ScheduledBackup` can't be triggered by hand. Create a one-off `Backup`:

```yaml
apiVersion: postgresql.cnpg.io/v1
kind: Backup
metadata:
  name: my-app-manual-1
  namespace: <namespace>
spec:
  cluster:
    name: my-app-pgsql
  method: plugin
  pluginConfiguration:
    name: barman-cloud.cloudnative-pg.io
```

### Restore a physical backup

CNPG does not restore into a running cluster. It creates a new `Cluster` from the backup, and it reads the `bootstrap`
section only at that moment. So:

- the recovery settings must be there the first time the `Cluster` is applied. You can't start an empty database and
  turn on recovery later.
- the PostgreSQL major version must be the same as in the backup.
- the new cluster needs a new backup folder. If the folder already has WAL files, the cluster stops with
  `WAL archive check failed ... Expected empty archive`. In `kubeaid-addons` you get a new folder by raising
  `revision`.

> [!CAUTION]
> Restoring under the same name means deleting the old `Cluster`, which deletes its volumes too. Before you do, check
> that the bucket has a base backup and WAL files for the time you want. If the old volumes still have data you may need,
> restore under another name in a test namespace first.

With `kubeaid-addons`:

1. Turn off auto-sync for the app and scale the application down, so nothing writes to the database.
2. Commit the recovery settings. Here the backups are in `revision-0`, and the restored cluster writes to `revision-1`:

   ```yaml
   global:
     postgresql:
       imageName: ghcr.io/cloudnative-pg/postgresql:18.7-system-trixie  # same major as the backup
       revision: 1
       recover:
         enabled: true
         revision: 0
         # targetTime: "2026-12-23T10:00:00Z"   # leave out to replay everything
   ```

   `database` and `owner` must be the same as in the old cluster.

3. If the old `Cluster` still exists, delete it:

   ```bash
   kubectl -n <namespace> delete clusters.postgresql.cnpg.io my-app-pgsql
   ```

4. In Argo CD, sync only the `Cluster`, the `ObjectStore` and the `ScheduledBackup`. If the namespace is gone too,
   restore the backup credentials Secret first.
5. Follow the restore. It runs in an init container of the first pod:

   ```bash
   kubectl -n <namespace> get clusters.postgresql.cnpg.io my-app-pgsql -w
   kubectl -n <namespace> logs -f my-app-pgsql-1 -c bootstrap-instance
   ```

   Operators older than 1.31 use a separate job instead. Its pod has `full-recovery` in its name.

6. When the cluster is `Cluster in healthy state`, check the data, then sync the rest of the app. The operator creates
   a new password in `my-app-pgsql-app`, unless you use `existingSecret`, so restart pods that still have the old one.
7. [Take a backup now](#triggering-backups-immediately). The new folder is empty until the next scheduled one.

You can leave `recover` in the values: CNPG ignores it for a cluster that exists. For the next restore, raise both
revisions.

Without `kubeaid-addons`, this is the manifest. It uses the `ObjectStore` from above and a new `serverName`:

```yaml
apiVersion: postgresql.cnpg.io/v1
kind: Cluster
metadata:
  name: my-app-pgsql
spec:
  imageName: ghcr.io/cloudnative-pg/postgresql:18.7-system-trixie  # same major as the backup
  instances: 2
  storage:
    size: 20Gi                 # at least as large as the original
  bootstrap:
    recovery:
      source: old-cluster
      database: my-app         # as in the original database
      owner: my-app
  externalClusters:
    - name: old-cluster
      plugin:
        name: barman-cloud.cloudnative-pg.io
        parameters:
          barmanObjectName: my-app-pgsql-backups
          serverName: revision-0   # read from here
  plugins:
    - name: barman-cloud.cloudnative-pg.io
      isWALArchiver: true
      parameters:
        barmanObjectName: my-app-pgsql-backups
        serverName: revision-1     # write to here
```

If the original cluster never set `serverName`, its folder is the name of the old `Cluster`.

[`examples/pg-restore.yaml`](./examples/pg-restore.yaml) shows the same restore with the old `barmanObjectStore`
syntax. Use it only with an operator older than 1.32 and backups you haven't moved to the plugin.

To rebuild a whole cluster, databases included, see
[recovering a cluster](https://github.com/Obmondo/ClusterAid/blob/main/docs/operations/rebuild-a-cluster.md) in ClusterAid.

### Logical backups

```yaml
global:
  postgresql:
    logicalbackup:
      enabled: true
      schedule: "30 0 * * *"        # a CronJob schedule: five fields
      pgversion: "18"               # the PostgreSQL major of the cluster
      provider: s3                  # or az
      s3bucket: my-bucket
      s3endpoint: https://s3.example.com
      s3region: eu-west-1
      retention: "30 days"
```

- The job runs `pg_dump` for `database`, as `owner`. The app's chart sets both, and `instanceName`. Don't change them:
  the `Cluster` was created with these names.
- To dump every database and the roles with `pg_dumpall`, the job needs a superuser. Set
  `global.postgresql.enableSuperuserAccess: true`, and under `logicalbackup` set `user: postgres` and
  `secretName: <instanceName>-pgsql-superuser`. Leave `usePgDump` out: `true` brings back `pg_dump`.
- Always set `pgversion`. It defaults to 16, and `pg_dump` refuses to dump a server newer than itself. Without it, every
  dump of a newer cluster fails, for example on PostgreSQL 19, the operator's default.
- For `s3`, put `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY` in the Secret `<instanceName>-postgres-pod-env`, or set
  `enableKube2IAMIntegration: true` and give the role in `podAnnotations`.
- For `az`, put `LOGICAL_BACKUP_AZURE_STORAGE_ACCOUNT_KEY` in the same Secret and set `storeageaccount` (the key is
  spelled that way) and `azurecontainer`. `retention` only works for S3.
- The dumps go to `<bucket>/cnpg/<namespace>/<instanceName>/logical_backups/`. Leave `s3bucketscopesuffix` out: it
  changes that folder. If your values still set it, see
  [how to move to the new folders](../kubeaid-addons/README.md#upgrading-from-a-chart-older-than-190). On Azure the blob
  name starts with the container name too: `<container>/cnpg/...` inside `<container>`.

Run one now:

```bash
kubectl -n <namespace> create job --from=cronjob/<instanceName>-pgsql-logical-backup manual-dump
```

[`examples/backup-template/postgresql-logical-backup.yaml`](./examples/backup-template/postgresql-logical-backup.yaml)
is a copy of the CronJob for charts that don't use `kubeaid-addons`. If a dump fails with `out of shared memory`, see
the [FAQ](./FAQ.md).

### Restore a logical backup

> [!WARNING]
> Scale the application down first. What it writes during the restore is lost, and the database can't be renamed while
> the application is connected.

Here the database and its owner are both called `my-app`, and `instanceName` is `my-app`.

1. Download the dump. The number in the file name is the time of the dump, `date -d @<timestamp>` makes it readable:

   ```bash
   FOLDER=s3://my-bucket/cnpg/<namespace>/my-app/logical_backups
   aws s3 ls --endpoint-url https://s3.example.com "$FOLDER/"
   aws s3 cp --endpoint-url https://s3.example.com "$FOLDER/<timestamp>.dump.gz" .
   ```

2. Find the primary pod, and rename the current database. You keep it until the restore is checked:

   ```bash
   kubectl -n <namespace> get clusters.postgresql.cnpg.io my-app-pgsql -o jsonpath='{.status.currentPrimary}{"\n"}'
   kubectl -n <namespace> exec <primary-pod> -c postgres -- \
     psql -U postgres -c 'ALTER DATABASE "my-app" RENAME TO "my-app-old"'
   ```

3. Load the dump, as `postgres` inside the pod. That user is a superuser and needs no password there. The `cat` in these
   commands keeps `kubectl` from hanging after an error.

   A file that ends in `.dump.gz` was made by `pg_dump`:

   ```bash
   gunzip -c <timestamp>.dump.gz > backup.dump
   kubectl -n <namespace> exec <primary-pod> -c postgres -- \
     psql -U postgres -c 'CREATE DATABASE "my-app" OWNER "my-app" TEMPLATE template0'
   kubectl -n <namespace> exec -i <primary-pod> -c postgres -- \
     sh -c 'pg_restore -U postgres -d my-app || { cat > /dev/null; exit 1; }' < backup.dump
   ```

   A file that ends in `.sql.gz` was made by `pg_dumpall`. Take only your database out of it. That part creates the
   database itself:

   ```bash
   gunzip -c <timestamp>.sql.gz > backup.sql
   sed -n '/^-- Database "my-app" dump$/,/^-- PostgreSQL database dump complete$/p' backup.sql > my-app.sql
   echo "SELECT 'restore complete';" >> my-app.sql
   kubectl -n <namespace> exec -i <primary-pod> -c postgres -- \
     sh -c 'psql -U postgres -v ON_ERROR_STOP=1 || { cat > /dev/null; exit 1; }' < my-app.sql
   ```

   The output must end with `restore complete`. If it stops with `role "<role>" does not exist`, create that role, drop
   the new `my-app` database and load the file again. All roles are at the top of `backup.sql`.

4. Check the data, for example the row counts against `my-app-old`, and start the application. Drop `my-app-old` when
   you no longer need it.

> [!CAUTION]
> Don't load a whole `pg_dumpall` file into a new cluster. It sets every role back to its old password, `postgres` and
> the application's user too, so they no longer match the Secrets.

[`bin/restore.sh`](./bin/restore.sh) loads the whole file over the network. After it has set the old password for
`postgres`, it has to log in again, so it only works in the cluster that the dump came from. Use it after step 2, with
`enableSuperuserAccess: true`, `postgres` as the database and the user, and the password from the Secret
`my-app-pgsql-superuser`. Read its output to the end: the exit code can be 0 when statements or the download failed.

## Backup alerts

```yaml
cloudnative-pg:
  monitoring:
    prometheusRule:
      enabled: true
      labels: {}                        # extra labels, if your Prometheus selects rules by label
      alertLabels: {}                   # extra labels on every alert
      backupMaxAgeSeconds: 86400        # 24 hours
      walArchiveMaxAgeSeconds: 300      # 5 minutes
      firstRecoverabilityPointMaxAgeSeconds: 2592000  # 30 days
```

ClusterAid turns them on.

| Alert | Severity | Fires when |
|---|---|---|
| `CNPGClusterNoRecentBackup` | critical | The last good base backup is older than `backupMaxAgeSeconds`, or there is none |
| `CNPGClusterWALArchivingStale` | warning | WAL files wait to be archived and none was archived for `walArchiveMaxAgeSeconds` |
| `CNPGClusterWALArchivingFailing` | warning | The count of failed archive attempts goes up |
| `CNPGClusterLowRecoverability` | warning | The oldest point you can restore to is older than `firstRecoverabilityPointMaxAgeSeconds`, so old backups are not being removed |

- Backups run once a day, so with `backupMaxAgeSeconds: 86400` a backup that takes a few minutes longer than the day
  before can fire the first alert. Raise it a little, for example to 90000.
- Barman keeps one base backup from before the retention window, so the oldest restore point is always a bit older than
  `retentionPolicy`. With `30d`, set `firstRecoverabilityPointMaxAgeSeconds` to more than 30 days, for example 2764800
  (32 days), or the last alert never clears.
- `CNPGClusterNoRecentBackup` and `CNPGClusterLowRecoverability` read the plugin's metrics
  (`barman_cloud_cloudnative_pg_io_*`). Clusters that back up with the old `barmanObjectStore` don't have them, so
  those two alerts stay silent there. The WAL alerts work for both.

## More

- [Migrating from the Zalando operator](./zalando-to-cnpg-migration.md)
- [FAQ](./FAQ.md)
- [CNPG documentation](https://cloudnative-pg.io/docs/current/), and its
  [`cnpg` plugin for kubectl](https://cloudnative-pg.io/docs/current/kubectl-plugin/)
- [Major PostgreSQL upgrades with CNPG](https://www.enterprisedb.com/blog/current-state-major-postgresql-upgrades-cloudnativepg-kubernetes)
