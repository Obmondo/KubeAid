# Back up and restore MariaDB

How to back up a MariaDB that the [mariadb-operator](./README.md) runs, check the backup, and restore it.

A `Backup` resource makes the operator run `mariadb-dump`, compress the dump, upload it to S3 and delete dumps older
than the retention. This is a logical backup, not a volume snapshot, so you can restore it into a new MariaDB in another
namespace.

The examples use the namespace `example-app` and the instance `example-mariadb`.

## Before you start

You need a bucket, and a Secret with its credentials in the namespace of the MariaDB. Secrets belong to one namespace, so
each application needs its own copy, as a SealedSecret in kubeaid-config. It has two keys:

```text
AWS_ACCESS_KEY_ID
AWS_SECRET_ACCESS_KEY
```

Bucket, region, endpoint and folder go in the `Backup`, not in the Secret.

- Each MariaDB needs its own folder, the `prefix`. `kubeaid-addons` sets it to
  `mariadb/<namespace>/<instanceName>/logical_backups`. Without `kubeaid-addons`, set it yourself. If two share a folder,
  their dumps are mixed, the retention of one deletes the other's, and a restore can pick the wrong one.
- Write the endpoint without `https://`. With it, the job fails. TLS is a separate setting.

## Set up the backup

### With kubeaid-addons

For applications whose chart includes [`kubeaid-addons`](../kubeaid-addons/README.md).

> [!CAUTION]
> If the MariaDB exists already, add only the `backup` part to its values, and keep `instanceName` as it is. Another
> name creates a second, empty MariaDB, and a sync with prune deletes the real one.

```yaml
global:
  mariadb:
    enabled: true                 # false if this chart doesn't create the MariaDB
    instanceName: example-mariadb
    storage:
      size: 10Gi                  # needed when enabled is true
    backup:
      enabled: true
      schedule: "30 1 * * *"
      databases:                  # leave out for all databases
        - example_database
      maxRetention: 168h          # 720h by default
      s3:
        bucket: example-backups
        endpoint: s3.example.com
        region: example-region
        credentialsSecret: s3-backup-credentials
```

This creates the `Backup` `example-mariadb-backup`. All settings are in
[MariaDB instances](../kubeaid-addons/charts/mariadb/README.md).

### Without kubeaid-addons

Add the `Backup` next to the application that owns the MariaDB, so both live and die together:

```yaml
apiVersion: k8s.mariadb.com/v1alpha1
kind: Backup
metadata:
  name: example-mariadb-backup
  namespace: example-app
spec:
  mariaDbRef:
    name: example-mariadb
  schedule:
    cron: "30 1 * * *"            # leave out schedule for a single backup
  databases:
    - example_database
  compression: gzip
  maxRetention: 168h
  storage:
    s3:
      bucket: example-backups
      endpoint: s3.example.com
      region: example-region
      prefix: mariadb/example-app/example-mariadb/logical_backups
      accessKeyIdSecretKeyRef:
        name: s3-backup-credentials
        key: AWS_ACCESS_KEY_ID
      secretAccessKeySecretKeyRef:
        name: s3-backup-credentials
        key: AWS_SECRET_ACCESS_KEY
      tls:
        enabled: true
```

The dump is written to the node's disk before it is uploaded. For a database that doesn't fit there, set
`stagingStorage` to a volume claim.

## Run and check a backup

The instance must be ready first:

```sh
kubectl -n example-app get mariadbs.k8s.mariadb.com example-mariadb
```

A scheduled `Backup` becomes a CronJob with the same name. Start it now instead of waiting:

```sh
kubectl -n example-app create job --from=cronjob/example-mariadb-backup example-mariadb-backup-manual
kubectl -n example-app logs -f job/example-mariadb-backup-manual --all-containers
kubectl -n example-app get backups.k8s.mariadb.com example-mariadb-backup
```

Use the full name `backups.k8s.mariadb.com`. Other operators have a `backup` resource too.

Then look in the bucket:

```sh
export AWS_ACCESS_KEY_ID="$(
  kubectl -n example-app get secret s3-backup-credentials \
    -o jsonpath='{.data.AWS_ACCESS_KEY_ID}' | base64 -d
)"
export AWS_SECRET_ACCESS_KEY="$(
  kubectl -n example-app get secret s3-backup-credentials \
    -o jsonpath='{.data.AWS_SECRET_ACCESS_KEY}' | base64 -d
)"

aws --endpoint-url https://s3.example.com s3 ls \
  s3://example-backups/mariadb/example-app/example-mariadb/logical_backups/

unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY
```

The file name has the time of the backup in it, `backup.<timestamp>...`, for example `2026-12-19T01:30:00Z`.

## Test a restore

Restore into a new MariaDB in a scratch namespace. This is also the safe first step of a real restore: check the data
there before you touch the live database.

For a full test with checksums, failover and replica recovery, see the
[disaster-recovery test](./examples/dr-test/README.md).

> [!CAUTION]
> A `Restore` starts as soon as you create it, and the dump replaces tables that exist in the target. Check `namespace`
> and `mariaDbRef` before you apply one. Never point a test at the application's own MariaDB.

1. Create the namespace and copy the Secret into it:

   ```sh
   kubectl create namespace example-mariadb-restore-test

   kubectl -n example-mariadb-restore-test create secret generic \
     s3-backup-credentials \
     --from-literal=AWS_ACCESS_KEY_ID="$(
       kubectl -n example-app get secret s3-backup-credentials \
         -o jsonpath='{.data.AWS_ACCESS_KEY_ID}' | base64 -d
     )" \
     --from-literal=AWS_SECRET_ACCESS_KEY="$(
       kubectl -n example-app get secret s3-backup-credentials \
         -o jsonpath='{.data.AWS_SECRET_ACCESS_KEY}' | base64 -d
     )"
   ```

2. Create a MariaDB of the same version as the original, with enough storage for the data, and an empty database:

   ```yaml
   apiVersion: k8s.mariadb.com/v1alpha1
   kind: MariaDB
   metadata:
     name: restore-example-mariadb
     namespace: example-mariadb-restore-test
   spec:
     image: docker-registry1.mariadb.com/library/mariadb:11.8.2
     rootPasswordSecretKeyRef:
       name: restore-example-mariadb
       key: root-password
       generate: true
     storage:
       size: 5Gi
       storageClassName: "<storage-class>"
   ---
   apiVersion: k8s.mariadb.com/v1alpha1
   kind: Database
   metadata:
     name: example-database
     namespace: example-mariadb-restore-test
   spec:
     mariaDbRef:
       name: restore-example-mariadb
     name: example_database
   ```

   ```sh
   kubectl -n example-mariadb-restore-test get mariadbs.k8s.mariadb.com,databases.k8s.mariadb.com
   ```

   Go on when both are ready.

3. Create the `Restore`. It reads from S3 directly. `backupRef` doesn't work here, because the `Backup` is in another
   namespace.

   ```yaml
   apiVersion: k8s.mariadb.com/v1alpha1
   kind: Restore
   metadata:
     name: restore-example-mariadb-backup
     namespace: example-mariadb-restore-test
   spec:
     mariaDbRef:
       name: restore-example-mariadb
     database: example_database
     targetRecoveryTime: "<timestamp>"   # the newest backup from this time or before. Leave out for the latest
     s3:
       bucket: example-backups
       endpoint: s3.example.com
       region: example-region
       prefix: mariadb/example-app/example-mariadb/logical_backups
       accessKeyIdSecretKeyRef:
         name: s3-backup-credentials
         key: AWS_ACCESS_KEY_ID
       secretAccessKeySecretKeyRef:
         name: s3-backup-credentials
         key: AWS_SECRET_ACCESS_KEY
       tls:
         enabled: true
   ```

4. Follow it:

   ```sh
   kubectl -n example-mariadb-restore-test get restores.k8s.mariadb.com
   kubectl -n example-mariadb-restore-test describe restores.k8s.mariadb.com restore-example-mariadb-backup
   kubectl -n example-mariadb-restore-test logs job/restore-example-mariadb-backup --all-containers
   ```

5. Check the data. Compare the tables and some row counts with the original:

   ```sh
   ROOT_PASSWORD="$(
     kubectl -n example-mariadb-restore-test get secret restore-example-mariadb \
       -o jsonpath='{.data.root-password}' | base64 -d
   )"

   kubectl -n example-mariadb-restore-test exec restore-example-mariadb-0 -- \
     mariadb -uroot -p"${ROOT_PASSWORD}" \
     -e "SELECT table_name, table_rows FROM information_schema.tables WHERE table_schema='example_database';"

   unset ROOT_PASSWORD
   ```

   `table_rows` is an estimate. Use `SELECT COUNT(*)` on the tables that matter.

6. Remove the scratch namespace:

   ```sh
   kubectl delete namespace example-mariadb-restore-test
   ```

## Restore all databases

Leave out `spec.database` to restore everything in the dump. A dump of all databases also has the `mysql` system
database with the old users and passwords. The target must then have the same root password as the original. If not, the
operator's probes fail after the restore and the pods restart over and over.

## Point-in-time recovery

A `Restore` brings back the state at the time of a dump. To go to any moment in between, the operator has
`PointInTimeRecovery`: it takes a physical backup and replays archived binary logs. It has to be set up before you need
it, and only works with replication. KubeAid has no values for it. See the
[upstream guide](https://github.com/mariadb-operator/mariadb-operator/blob/main/docs/pitr.md).

## Troubleshooting

| Problem | Fix |
|---|---|
| The backup job can't find the TLS or root Secret of the MariaDB | Create the `Backup` in the same namespace as the MariaDB |
| The upload fails with an endpoint error | Remove `https://` from `endpoint` |
| The restore fails with `Unknown database` | Create the `Database` first, or leave out `spec.database` to restore the whole dump |
| The job is done but the file isn't in the bucket | Check bucket, prefix, region and endpoint in the `Backup`. The Secret only holds the credentials |
