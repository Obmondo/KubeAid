# Migrating PostgreSQL from the Zalando operator to CloudNativePG

This guide moves a database from the [Zalando Postgres operator](../postgres-operator/README.md) to
[CloudNativePG](./readme.md) (CNPG) with a dump that goes straight from the old pod to the new cluster. It uses
SonarQube as the example. For another application, change the names and the connection settings.

We moved for three reasons: CNPG has no Patroni or Spilo to run next to PostgreSQL, KubeAid's charts now only need one
operator, and its backups include the WAL files, so you can restore to any point in time and not only to the last dump.

The application is down while the data is copied, 10 to 15 minutes in this case. The old database stays in place until
the last step, so you can go back.

## What changes

| | Zalando | CNPG |
|---|---|---|
| Resource | `postgresql/<name>-pgsql` | `Cluster/<name>-pgsql` |
| First pod | `<name>-pgsql-0` | `<name>-pgsql-1` |
| Volume claim | `pgdata-<name>-pgsql-0` | `<name>-pgsql-1` |
| Primary service | `<name>-pgsql` | `<name>-pgsql-rw` |
| Replica service | `<name>-pgsql-repl` | `<name>-pgsql-ro` |
| Password Secret | `<user>.<name>-pgsql.credentials.postgresql.acid.zalan.do` | `<name>-pgsql-app` |
| Keys in the Secret | `username`, `password` | Also `dbname`, `host`, `port`, `uri` and `jdbc-uri` |
| Image | Spilo, with Patroni for failover | Plain PostgreSQL, the operator does the failover |
| Backups in KubeAid | Logical dumps to S3 | Base backups and WAL files with the Barman Cloud plugin |
| Login on the socket | `psql -U <user>` | Only `psql -U postgres`. For the application user add `-h localhost` and a password |
| Root filesystem | Writable | Read-only. `/tmp` is not writable, use `/run` |

## Before you start

- The [cloudnative-pg](./readme.md) chart is installed and healthy.
- A bucket for the backups exists, with its credentials in the application's namespace. See
  [Physical backups](./readme.md#physical-backups-with-kubeaid-addons).
- You know which PostgreSQL major versions the application supports. A dump from PostgreSQL 14 restores into 17 without
  an upgrade of the old cluster first.
- You have a recent backup of the old database.
- The Zalando cluster runs one instance. With more, its second pod is `<name>-pgsql-1`, the same name CNPG wants for its
  first pod. Set `numberOfInstances: 1` in the `postgresql` resource, and wait until only `<name>-pgsql-0` is left.
- Auto-sync is off for the application in Argo CD.

> [!CAUTION]
> Current KubeAid charts no longer render the Zalando `postgresql` resource. As soon as you switch to them, Argo CD wants
> to prune it, and pruning it deletes the old database. Keep **Prune** off in every sync until the last step.

## Step 1: Change the values

KubeAid charts that need PostgreSQL create the CNPG cluster through
[`kubeaid-addons`](../kubeaid-addons/README.md). In the values file of the SonarQube app in kubeaid-config:

```yaml
sonarqube:
  jdbcOverwrite:
    enabled: true
    jdbcSecretName: sonarqube-pgsql-app
    jdbcSecretPasswordKey: password
    jdbcUrl: "jdbc:postgresql://sonarqube-pgsql-rw/sonarqube?socketTimeout=1500"
    jdbcUsername: sonarqube

global:
  postgresql:
    enabled: true
    instanceName: sonarqube
    database: sonarqube
    owner: sonarqube
    imageName: ghcr.io/cloudnative-pg/postgresql:17.11-system-trixie
    size: 8Gi
    revision: 0
    backups:
      enabled: true
      provider: aws
      destinationPath: s3://<bucket>/cnpg/<namespace>/sonarqube
      schedule: "0 0 0 * * *"
      retentionPolicy: 30d
      aws:
        enableKube2IAMIntegration: true
```

`instanceName`, `database` and `owner` are the ones from the chart's own `values.yaml`. For another application, take
them from its chart, and leave out what it doesn't set. Don't change them later: another `instanceName` creates a second
`Cluster`, and a sync with prune deletes the real one.

Always set `imageName`. Without it the operator picks its newest PostgreSQL, which the application may not support yet.
SonarQube 26.12 supports 15 to 18, and the operator picks 19.

These are the old and new connection settings, for the way back:

| Setting | Zalando | CNPG |
|---|---|---|
| `jdbcSecretName` | `sonarqube.sonarqube-pgsql.credentials.postgresql.acid.zalan.do` | `sonarqube-pgsql-app` |
| `jdbcUrl` | `jdbc:postgresql://sonarqube-pgsql/sonarqube?socketTimeout=1500` | `jdbc:postgresql://sonarqube-pgsql-rw/sonarqube?socketTimeout=1500` |

Commit and push, but don't sync the whole app.

## Step 2: Create the CNPG cluster

The application keeps running on the old database.

In Argo CD, open the SonarQube app, click **Sync**, choose none, and select only the `Cluster`, the `ObjectStore`
and the `ScheduledBackup`. Leave **Prune** off. Don't sync the StatefulSet or the ConfigMaps yet.

```shell
# "Cluster in healthy state"
kubectl get clusters.postgresql.cnpg.io sonarqube-pgsql -n sonarqube

# sonarqube-pgsql-1 is Running
kubectl get pods -n sonarqube -l cnpg.io/cluster=sonarqube-pgsql

# sonarqube-pgsql-rw, -ro and -r exist
kubectl get svc -n sonarqube | grep pgsql

kubectl get secret sonarqube-pgsql-app -n sonarqube
```

## Step 3: Copy the data

The downtime starts here.

```shell
# Stop SonarQube, so nothing writes to the old database
kubectl scale statefulset sonarqube-sonarqube -n sonarqube --replicas=0
kubectl wait --for=delete pod/sonarqube-sonarqube-0 -n sonarqube --timeout=120s

# Note the size and the row counts of the old database
kubectl exec -n sonarqube sonarqube-pgsql-0 -- \
  psql -U sonarqube -d sonarqube -c "
  SELECT pg_size_pretty(pg_database_size('sonarqube'));
  SELECT count(*) FROM information_schema.tables WHERE table_schema='public';
  SELECT 'projects' as tbl, count(*) FROM projects
  UNION ALL SELECT 'users', count(*) FROM users
  UNION ALL SELECT 'issues', count(*) FROM issues
  UNION ALL SELECT 'rules', count(*) FROM rules
  UNION ALL SELECT 'components', count(*) FROM components;"

CNPG_PASS=$(kubectl get secret sonarqube-pgsql-app -n sonarqube \
  -o jsonpath='{.data.password}' | base64 -d)

# Check that the old pod can reach the new cluster
kubectl exec -n sonarqube sonarqube-pgsql-0 -- \
  bash -c "PGPASSWORD='${CNPG_PASS}' psql \
    -h sonarqube-pgsql-rw.sonarqube.svc \
    -U sonarqube -d sonarqube -c 'SELECT 1'"
```

> [!WARNING]
> The next command drops the tables it finds in the target database before it restores them. Check that `-h` is the
> CNPG service (`-rw`) and not the old one.

```shell
kubectl exec -n sonarqube sonarqube-pgsql-0 -- \
  bash -c "set -o pipefail; export PGPASSWORD='${CNPG_PASS}' && \
    pg_dump -U sonarqube -d sonarqube --clean --if-exists | \
    psql -h sonarqube-pgsql-rw.sonarqube.svc -U sonarqube -d sonarqube"
```

- `export` makes the password available to both sides of the pipe. `PGPASSWORD=... pg_dump | psql` would only set it for
  `pg_dump`.
- `set -o pipefail` makes the command fail when `pg_dump` fails. `psql` still returns 0 after an SQL error, so the exit
  code alone doesn't prove that the copy is good.
- Errors about Spilo's own objects are expected: `role "admin" does not exist`,
  `extension "pg_stat_kcache" is not available`, and the schemas `metric_helpers` and `user_management`. SonarQube uses
  none of them. Look into any other error.

Compare with the old database:

```shell
kubectl exec -n sonarqube sonarqube-pgsql-1 -c postgres -- \
  psql -U postgres -d sonarqube -c "
  SELECT pg_size_pretty(pg_database_size('sonarqube'));
  SELECT count(*) as table_count
    FROM information_schema.tables WHERE table_schema = 'public';
  SELECT 'projects' as tbl, count(*) FROM projects
  UNION ALL SELECT 'users', count(*) FROM users
  UNION ALL SELECT 'issues', count(*) FROM issues
  UNION ALL SELECT 'rules', count(*) FROM rules
  UNION ALL SELECT 'components', count(*) FROM components;"
```

The row counts must be the same. The table count can be about four lower, because Spilo adds the views
`pg_stat_kcache`, `pg_stat_kcache_detail`, `pg_stat_statements` and `pg_stat_statements_info`. The size can differ by
about 10%.

If something is wrong, stop here and [go back](#go-back).

## Step 4: Switch the application

Sync the rest of the app in Argo CD, still with **Prune** off. This changes the JDBC settings and starts SonarQube.

```shell
kubectl get pods -n sonarqube -l app=sonarqube -w

# "SonarQube is operational", and no "Cannot connect to database"
kubectl logs -n sonarqube sonarqube-sonarqube-0 --tail=50

# {"status":"UP"}
curl -s https://<sonarqube-host>/api/system/status
```

If the new chart also brings a newer SonarQube, the log says:

```text
The Database needs to be manually upgraded
```

Open `https://<sonarqube-host>/setup` and approve the upgrade. Until you do, SonarQube stays on its maintenance page.

## Step 5: Check

```shell
# The first backup has completed
kubectl get scheduledbackups.postgresql.cnpg.io,backups.postgresql.cnpg.io -n sonarqube

# WAL files are archived, and failed_count doesn't grow
kubectl exec -n sonarqube sonarqube-pgsql-1 -c postgres -- \
  psql -U postgres -d sonarqube -c "SELECT * FROM pg_stat_archiver;"

# SonarQube is connected to the new database
kubectl exec -n sonarqube sonarqube-pgsql-1 -c postgres -- \
  psql -U postgres -d sonarqube -c \
  "SELECT client_addr, usename, datname, state FROM pg_stat_activity WHERE datname='sonarqube';"
```

The chart doesn't take a backup right after the cluster is created. [Start one](./readme.md#triggering-backups-immediately).

- [ ] Login works, and all projects are there with their history and quality gates
- [ ] Row counts are the same as in the old database
- [ ] The first base backup has completed and WAL files are archived
- [ ] No database errors in the SonarQube log

## Step 6: Remove the old database

> [!CAUTION]
> This deletes the old data. Wait 24 to 48 hours, and only do it when CNPG backups complete.

Sync the app with **Prune** on, or delete the resource yourself, then delete the volume claim if it is still there:

```shell
kubectl delete postgresql sonarqube-pgsql -n sonarqube
kubectl delete pvc pgdata-sonarqube-pgsql-0 -n sonarqube
```

Turn auto-sync on again if the app had it.

## Go back

Before step 4, SonarQube still points at the old database. Start it again:

```shell
kubectl scale statefulset sonarqube-sonarqube -n sonarqube --replicas=1
```

After step 4, change the JDBC settings back to the Zalando values, sync the app with **Prune** off, and delete the
SonarQube pod so that it reconnects. Everything written since the switch is only in the CNPG database and is lost this
way. This works until the `postgresql` resource is deleted.

## Don't copy the dump through your machine

We tried other ways to move a 5.4 MB dump file, and each of them cut it short without an error:

| Method | Arrived |
|---|---|
| `kubectl cp` | 704 KB |
| `kubectl exec -- cat > file` | 1.2 MB |
| Two `kubectl exec` in a pipe | 1.8 MB |

The pipe in step 3 stays inside the cluster. If you must copy a file, compare checksums on both sides.

## References

- [CNPG backups](https://cloudnative-pg.io/docs/current/backup/)
- [`pg_dump`](https://www.postgresql.org/docs/current/app-pgdump.html)
- [SonarQube database requirements](https://docs.sonarsource.com/sonarqube-community-build/server-installation/installing-the-database)
