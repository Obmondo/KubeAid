# Postgres operator (Zalando)

[Zalando's postgres-operator](https://github.com/zalando/postgres-operator) runs PostgreSQL clusters with failover and
backups. KubeAid keeps it for clusters that already use it. For a new database, use
[`cloudnative-pg`](../cloudnative-pg/readme.md), which is what ClusterAid uses for its own databases.

To move a database over, follow [From Zalando to CloudNativePG](../cloudnative-pg/zalando-to-cnpg-migration.md).

## Configuration

A database cluster is a `postgresql` resource, see [this example](./examples/postgres-cluster.yaml). Operator values go
under the key `postgres-operator`. There is an [example for AWS](./examples/aws.yaml) with an IAM role, a WAL bucket and
load balancers.

`networkpolicies: true` adds Calico policies that close the operator's namespace. They need that namespace in the
top-level value `namespace`. Leave them off on a cluster with Cilium.

### WAL archive to your own S3 storage

1. Create the bucket and an access key for it.

2. Set the bucket in the values. The chart writes them to the ConfigMap `postgres-pod-env`, and
   `pod_environment_configmap` tells the operator to use it for all clusters:

   ```yaml
   s3:
     endpoint: https://s3.example.com
     bucket: my-postgres-backups
     access_key_id: my-access-key

   postgres-operator:
     configKubernetes:
       pod_environment_configmap: <operator-namespace>/postgres-pod-env
   ```

   The region is always `eu-west-1`. If your storage refuses that, set `AWS_REGION` next to the secret key in step 4.

3. Put the secret key in a Secret in the namespace of the database:

   ```sh
   kubectl create secret generic <cluster>-postgres-pod-env -n <namespace> --dry-run=client \
     --from-literal=AWS_SECRET_ACCESS_KEY=<secret-key> -o yaml \
     | kubeseal --controller-namespace sealed-secrets --controller-name sealed-secrets-controller -o yaml \
     > <cluster>-postgres-pod-env.yaml
   ```

4. Use it in the `postgresql` resource:

   ```yaml
   spec:
     env:
       - name: AWS_SECRET_ACCESS_KEY
         valueFrom:
           secretKeyRef:
             name: <cluster>-postgres-pod-env
             key: AWS_SECRET_ACCESS_KEY
   ```

5. The pods restart. If one doesn't, restart the replica yourself.

This makes a base backup each day at 10:02 UTC and keeps the last five.

## Backup

### WAL archive

Run these in the database pod. The first lists the base backups, the second makes one now:

```sh
su - postgres
envdir "/run/etc/wal-e.d/env" wal-g backup-list
envdir "/run/etc/wal-e.d/env" /scripts/postgres_backup.sh "/home/postgres/pgdata/pgroot/data"
```

### Logical backup

The operator can make a dump of all databases with `pg_dumpall` for clusters with `enableLogicalBackup: true`, see the
[operator docs](https://postgres-operator.readthedocs.io/en/latest/administrator/#logical-backups). Set the bucket
first, the default is only a placeholder:

```yaml
postgres-operator:
  configLogicalBackup:
    logical_backup_s3_bucket: my-postgres-backups
    logical_backup_s3_endpoint: https://s3.example.com
    logical_backup_s3_region: eu-west-1
    logical_backup_cronjob_environment_secret: <secret>   # AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY
```

There is also a [CronJob template](./examples/backup-template/postgresql-logical-backup.yaml) to copy into a chart. It is
written for a CloudNativePG cluster of Mattermost, so change the names.

## Restore logical dump made by postgres-operator

`pg_dumpall` writes the roles and all databases into one file. You usually want one database out of it.

> [!CAUTION]
> Don't load the whole file into a running cluster. It writes into every database that it finds there, and gives all
> roles their old passwords. Take out one database as shown here, and stop the app first.

1. Download the dump from the bucket. The name is a timestamp, `<timestamp>.sql.gz`.

2. Take out the database you need. `grep` lists all of them:

   ```shell
   gunzip <timestamp>.sql.gz
   grep '^-- Database "' <timestamp>.sql
   sed -n '/^-- Database "mydb" dump$/,/^-- PostgreSQL database dump complete$/p' <timestamp>.sql > mydb.sql
   ```

3. `mydb.sql` creates the database itself. If `mydb` exists, rename it first, so you still have it:

   ```shell
   kubectl exec -it -n <namespace> <cluster>-0 -- su postgres -c psql
   ```

   ```sql
   ALTER DATABASE mydb RENAME TO mydb_old;
   ```

4. Load the dump. `kubectl cp` can cut a file short without an error, so compare the checksums first:

   ```shell
   sha256sum mydb.sql
   kubectl cp mydb.sql <namespace>/<cluster>-0:/home/postgres/pgdata/mydb.sql
   kubectl exec -n <namespace> <cluster>-0 -- sha256sum /home/postgres/pgdata/mydb.sql
   kubectl exec -it -n <namespace> <cluster>-0 -- su postgres -c \
     'psql -v ON_ERROR_STOP=1 -f /home/postgres/pgdata/mydb.sql'
   ```

   If `mydb` exists, `psql` stops before it changes anything. The operator creates the databases in `spec.databases`
   again when they are missing. If that happened, drop the empty `mydb` and load the dump again.

   The roles in the dump must exist. The operator creates the ones in `spec.users`.

5. Check the data, start the app, and delete `mydb.sql` from the pod. Drop `mydb_old` when you no longer need it.

## Restore Postgres DB using WALG from s3

This starts a cluster from the WAL archive, at a point in time that you choose.

> [!CAUTION]
> For a restore under the same name you have to delete the cluster first. Keep its volume until the restore is checked:
> set the PV to `Retain`, or restore under another name.

1. List the backups in a running pod, and check that one is older than the time you want:

   ```shell
   envdir "/run/etc/wal-e.d/env" wal-g backup-list
   ```

   If the cluster is gone, list the bucket. Every complete backup has a file that ends in `_backup_stop_sentinel.json`,
   with the time it finished:

   ```shell
   aws s3 ls --endpoint-url https://s3.example.com \
     s3://my-postgres-backups/spilo/keycloakx-pgsql/wal/16/basebackups_005/
   ```

   Don't start an empty cluster under the old name to look. Within a minute it writes its own backup into the same
   folder, which a restore can then pick, and it overwrites WAL files of the old cluster.

   The path is for a bucket from the `s3` values. If you set the operator's `wal_s3_bucket` instead, the UID of the old
   `postgresql` resource comes after the cluster name, and the restore needs it as `clone.uid`.

2. Keep the old volumes, then delete the old cluster:

   ```shell
   kubectl get pvc -n <namespace> | grep keycloakx-pgsql
   kubectl patch pv <pv-name> -p '{"spec":{"persistentVolumeReclaimPolicy":"Retain"}}'
   kubectl delete postgresql keycloakx-pgsql -n keycloakx
   ```

   Check that the PVCs are gone too. If one is left, the new cluster starts with the old data and restores nothing.

3. Create the cluster with a `clone` section. `timestamp` needs a time zone. The `CLONE_` variables are the ones of the
   source:

   ```yaml
   apiVersion: acid.zalan.do/v1
   kind: postgresql
   metadata:
     name: keycloakx-pgsql
     namespace: keycloakx
     labels:
       velero.io/exclude-from-backup: "true"
   spec:
     teamId: keycloakx
     numberOfInstances: 1
     postgresql:
       version: "16"          # the version of the source
     volume:
       size: 8Gi
     users:
       keycloakx:
         - superuser
     databases:
       keycloakx: keycloakx
     enableMasterLoadBalancer: false
     clone:
       cluster: keycloakx-pgsql       # the same name as above restores in place
       timestamp: "2026-02-07T10:02:12+00:00"
     env:
       - name: AWS_SECRET_ACCESS_KEY
         valueFrom:
           secretKeyRef:
             name: keycloakx-pgsql-postgres-pod-env
             key: AWS_SECRET_ACCESS_KEY
       - name: CLONE_AWS_SECRET_ACCESS_KEY
         valueFrom:
           secretKeyRef:
             name: keycloakx-pgsql-postgres-pod-env
             key: AWS_SECRET_ACCESS_KEY
       - name: CLONE_AWS_ACCESS_KEY_ID
         value: my-access-key
       - name: CLONE_AWS_ENDPOINT
         value: https://s3.example.com
       - name: CLONE_AWS_REGION
         value: eu-west-1
       - name: CLONE_METHOD
         value: CLONE_WITH_WALG
       - name: CLONE_USE_WALG_RESTORE
         value: "true"
       - name: CLONE_SCOPE
         value: keycloakx-pgsql
       - name: CLONE_WAL_S3_BUCKET
         value: my-postgres-backups
       - name: CLONE_WAL_BUCKET_SCOPE_SUFFIX
         value: ""
       - name: CLONE_TARGET_TIME
         value: "2026-02-07T10:02:12+00:00"
   ```

4. Follow the restore with `kubectl logs -f keycloakx-pgsql-0 -n keycloakx`, then check the data.

5. Remove `clone` and the `CLONE_` variables from the manifest in Git, and delete the old PVs when you no longer need
   them.

## Restore Postgres DB from an old volume

Use this if there is no backup, but the volume still exists. It copies the data directory to your machine, starts
PostgreSQL on the copy, and makes a dump.

1. Keep the volume. Do this before anything else:

   ```shell
   kubectl patch pv <pv-name> -p '{"spec":{"persistentVolumeReclaimPolicy":"Retain"}}'
   ```

   If its PVC is gone, the PV is `Released`. Remove the old claim with
   `kubectl patch pv <pv-name> --type json -p '[{"op":"remove","path":"/spec/claimRef"}]'`, and create a PVC with
   `volumeName: <pv-name>`.

2. Check that no database pod uses the volume, then mount it in a test pod:

   ```yaml
   apiVersion: v1
   kind: Pod
   metadata:
     name: pgdata-copy
     namespace: mattermost
   spec:
     containers:
       - name: ubuntu
         image: docker.io/ubuntu:noble
         command: ["/bin/sleep", "7d"]
         volumeMounts:
           - mountPath: /var/tmp
             name: pgdata
     volumes:
       - name: pgdata
         persistentVolumeClaim:
           claimName: pgdata-mattermost-pgsql-1
   ```

3. Copy the data directory to your machine, and work only on this copy:

   ```shell
   kubectl exec -n mattermost pgdata-copy -- du -sh /var/tmp/pgroot
   kubectl cp mattermost/pgdata-copy:/var/tmp/pgroot ./pgroot
   du -sh ./pgroot
   ```

4. In `pgroot/data/postgresql.conf`, comment out what only exists in the operator's image, and change the paths:

   ```text
   #extwlist.custom_path
   #extwlist.extensions
   shared_preload_libraries = 'pg_stat_statements'
   hba_file = '/var/lib/postgresql/data/pg_hba.conf'
   ident_file = '/var/lib/postgresql/data/pg_ident.conf'
   #recovery_target = ''
   #recovery_target_lsn = ''
   #recovery_target_name = ''
   #recovery_target_time = ''
   #recovery_target_timeline = 'latest'
   #recovery_target_xid = ''
   #restore_command = 'envdir "/run/etc/wal-e.d/env" timeout "0" /scripts/restore_command.sh "%f" "%p"'
   ```

5. The configuration wants a TLS certificate. Make a temporary one:

   ```shell
   openssl req -new -newkey rsa:2048 -sha256 -days 365 -nodes -x509 -subj /CN=localhost \
     -keyout pgroot/data/server.key -out pgroot/data/server.crt
   sudo chown -R 999:999 pgroot/data
   sudo chmod 600 pgroot/data/server.key
   ```

6. Start PostgreSQL with the version in `pgroot/data/PG_VERSION`, and make the dump:

   ```shell
   docker run -d --name postgres -e POSTGRES_PASSWORD=<password> -e PGDATA=/var/lib/postgresql/data \
     -v "$PWD/pgroot/data:/var/lib/postgresql/data" postgres:<version> \
     -c ssl=on -c ssl_cert_file=/var/lib/postgresql/data/server.crt \
     -c ssl_key_file=/var/lib/postgresql/data/server.key
   docker logs postgres
   docker exec postgres pg_dump --create -U mattermost mattermost > backup.sql
   ```

7. Look into `backup.sql` before you go on. The last comment in it must be `PostgreSQL database dump complete`.

8. Stop the app. Then rename the old database and load the dump, as in
   [steps 3 to 5 of the logical restore](#restore-logical-dump-made-by-postgres-operator).

## Troubleshooting

### `No space left on device`

The volume is full if PostgreSQL logs `could not write lock file "postmaster.pid": No space left on device`, or if you
get the alert that the PersistentVolume is filling up.
[Increase the volume size](https://postgres-operator.readthedocs.io/en/latest/user/#increase-volume-size) in the
`postgresql` resource.

### Argo CD shows the CRDs as out of sync

Kubernetes fills in `caBundle` and `status` in the CRDs. Ignore them in the Application:

```yaml
spec:
  ignoreDifferences:
    - group: apiextensions.k8s.io
      kind: CustomResourceDefinition
      jsonPointers:
        - /spec/conversion/webhook/clientConfig/caBundle
        - /status
```

[`examples/argocd-application-ignore-drift.yaml`](./examples/argocd-application-ignore-drift.yaml) is a full Application.
