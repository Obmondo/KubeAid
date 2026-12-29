# MariaDB instances

Part of [kubeaid-addons](../../README.md).

`global.mariadb` creates a MariaDB through the `mariadb-operator`, with its databases, users, grants
and a scheduled backup to S3. More instances go in `global.mariadb.instances`. All options are in
[`values.yaml`](../../values.yaml).

```yaml
global:
  mariadb:
    enabled: true
    netpol: true
    instanceName: my-app-mariadb
    replicas: 2                       # > 1 turns on primary/replica replication
    image: docker-registry1.mariadb.com/library/mariadb:11.8.2
    storage:
      size: 50Gi
    databases:
      - name: app
    users:
      - name: app
        passwordSecretKeyRef:
          name: my-app-mariadb-app-password   # existing Secret, e.g. a SealedSecret
        databases: [app]                      # ALL PRIVILEGES on app.*
    backup:
      enabled: true
      schedule: "30 1 * * *"
      databases: [app]                # default: all, including the mysql system database
      # Extra mariadb-dump flags, passed as is. Here: back up only the
      # structure of a log table that a restore does not need.
      args:
        - --ignore-table-data=app.request_log
      s3:
        bucket: my-backups
        endpoint: s3.example.com
        region: eu-west-1
        credentialsSecret: my-app-mariadb-backup-s3   # AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY
    replication:
      replica:
        recovery:
          enabled: true               # rebuild broken replicas
    replicaBootstrap:
      enabled: true                   # new replicas start from a mariadb-backup copy
    clients:
      - selectorLabels:
          app.kubernetes.io/name: my-app
```

Good to know:

- **Each instance backs up to its own folder**, `mariadb/<namespace>/<instanceName>/logical_backups`. See
  [Backup folders](../../README.md#backup-folders).
- **Pin `image`.** Otherwise the operator picks its own default.
- **Removing a database, user or grant from the values never drops it** (`cleanupPolicy: Skip`): a
  removed user can still log in until you drop it in SQL. Resource names are `<instanceName>-<name>`.
- **Replicas clean up their binlogs.** With `replicas` > 1 the chart adds
  `binlog_expire_logs_seconds=604800` and `loose-slave_connections_needed_for_purge=0`. Without the
  second, MariaDB 11.4+ replicas keep every binlog until the disk is full.
- **Replica bootstrap.** With `replicaBootstrap.enabled`, a new replica starts from a copy of a ready
  replica (or of the primary) instead of an empty volume. With `replication.replica.recovery.enabled`
  broken replicas are rebuilt the same way. The copy is restored on another node, so its storage
  class must not be node-local (local-path, TopoLVM). The operator only does this once replication
  runs: create the instance with 2 or more replicas, as going from 1 to 2 later starts the new
  replica empty.
- **Some fields are fixed once created.** The operator rejects later changes to `storage.storageClass`,
  `backup.s3` (or `storage`) and `maxRetention`, `replicaBootstrap.size` and `storageClass`, user and
  grant `host`, and database `characterSet` and `collate`. Decide them up front.
- **Pick an `instanceName` no other pod uses as `app.kubernetes.io/instance`** (Helm sets that label
  to the release name). The operator's anti-affinity selects on it, so such pods can never share a
  node with the MariaDB pods.
- **Backup only.** `backup.enabled: true` with `enabled: false` backs up a MariaDB created elsewhere.
  So when you turn an instance off, turn its `backup` off too.
- **Network policies** (`global.netpol.enabled` and `netpol: true`). MariaDB accepts its own pods, the
  operator, its backup Jobs, the metrics exporter and `clients`. Backup Jobs may reach MariaDB, DNS
  and S3. The exporter itself gets no policy: under a namespace default-deny, allow it
  (`app.kubernetes.io/name: exporter`) to reach MariaDB and Prometheus to reach it. S3 is matched by DNS name (`toFQDNs`), which works for S3 outside the cluster only. Backup
  pods are labelled `app.kubernetes.io/name: mariadb-backup` and
  `app.kubernetes.io/part-of: <instanceName>`; give a restore Job (`Restore`, or `bootstrapFrom` on a
  new MariaDB) the same labels so it gets through.
