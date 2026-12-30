# MariaDB disaster-recovery test

This procedure tests the backup and disaster recovery (DR) of a MariaDB instance that the
[mariadb-operator](../../README.md) manages. You do all steps by hand with `kubectl`.

The test makes a separate MariaDB instance in its own namespace. It fills the instance with known
data, makes a logical backup to S3, deletes the instance and its disks, restores the data from S3,
and compares checksums. Phase 1 uses one instance. Phase 2 uses two instances (primary and
replica) and adds failover, switchover, replica-recovery and failure tests.

For the basic `Backup` and `Restore` resources, see [backup-process.md](../../backup-process.md).

Tested with mariadb-operator 26.10.2 (KubeAid chart `mariadb-operator` 0.19.0) and MariaDB 11.8.2.

This test does not cover `clusteraid cluster recover`. The test applies its `Backup` and `Restore`
resources by hand, and `recover` finds the backups through the `Backup` resources in the cluster's
folder in kubeaid-config.

## 1. Contents

| Path | Contents |
|---|---|
| `sql/seed.sql` | Test data. The same `ROWS` value always gives the same data |
| `sql/checksum.sql` | Read-only checksum queries |
| `manifests/mariadb.yaml` | Test instance with one pod (Phase 1) |
| `manifests/mariadb-replication.yaml` | Test instance with a primary and a replica (Phase 2) |
| `manifests/physicalbackup-template.yaml` | PhysicalBackup template for replica bootstrap and recovery |
| `manifests/mariadb-bootstrap.yaml` | Instance that restores a dump from S3 when it is created |
| `manifests/databases.yaml` | `Database`, `User` and `Grant` resources for the test data |
| `manifests/backup.yaml` | On-demand `Backup` of the test databases to S3 |
| `manifests/backup-all-databases.yaml` | On-demand `Backup` of all databases to S3, also `mysql` |
| `manifests/restore.yaml` | `Restore` of all databases from S3 |
| `manifests/restore-database.yaml` | `Restore` of one database from S3 |
| `manifests/writer-pod.yaml` | Pod that writes to the primary 3 to 5 times each second |
| `manifests/s3-toolbox.yaml` | Pod with the `aws` CLI and `gzip`, to examine the dumps in S3 |

## 2. Safety rules

- Use a cluster and a namespace that hold no application data.
- Use an S3 prefix that only this test uses. A `Backup` deletes the old files under its prefix
  (`maxRetention`).
- Do not write to the S3 prefix of a production instance. Test 2.15 only reads from it.
- Do not drain or cordon nodes that run other workloads.
- If the bucket has no versioning or object lock, a deleted dump cannot be recovered.
- If an Argo CD application manages the test instance, turn off automated sync and self-heal for
  the test. The test deletes the `MariaDB` resource and its PVCs.

## 3. Prerequisites

- `bash`, `kubectl`, `jq`, `envsubst` (package `gettext`), `openssl` and `base64`.
- The mariadb-operator and its CRDs in the cluster.
- An S3 bucket, an access key and a secret key with read and write access to the test prefix.
- A storage class for the MariaDB disks.

## 4. Shell setup

Do this in each new terminal. Use `bash`. Run all commands from this folder.

Set the variables:

```bash
export CTX=<kube-context of the test cluster>
export NS=mariadb-drtest
export MDB=drtest-mariadb
export MARIADB_IMAGE=docker-registry1.mariadb.com/library/mariadb:11.8.2
export STORAGE_CLASS=<storage class>
export STORAGE_SIZE=10Gi
export MEMORY=2Gi
export BUFFER_POOL=1G
export SEMI_SYNC=false
export S3_BUCKET=<bucket>
export S3_ENDPOINT=<endpoint, without https://>
export S3_REGION=<region>
export S3_PREFIX="mariadb/$NS/$MDB/logical_backups"
export S3_SECRET=drtest-s3-credentials
export RUN="$HOME/drtest-runs/$(date -u +%Y%m%d-%H%M%S)"
mkdir -p "$RUN"
```

Set `SEMI_SYNC` to the `semiSyncEnabled` value of your production instances (section 9).

CAUTION: Each instance needs its own S3 folder. The dump file names do not include the instance
name. If two instances use the same folder, their dumps are mixed, and the retention of one
deletes the dumps of the other. `S3_PREFIX` uses the layout of
[Backup folders](../../../kubeaid-addons/README.md#backup-folders).

Then copy this block into the terminal. It defines the shell functions that the procedure uses.

```bash
render() {
  envsubst '${MDB} ${MARIADB_IMAGE} ${STORAGE_CLASS} ${STORAGE_SIZE} ${MEMORY} ${BUFFER_POOL} ${SEMI_SYNC} ${S3_BUCKET} ${S3_ENDPOINT} ${S3_REGION} ${S3_PREFIX} ${S3_SECRET} ${NAME} ${TIME} ${DB}' < "$1"
}

kx() {
  if [ -z "${CTX:-}" ]; then echo "ERROR: CTX is empty. Set the variables first." >&2; return 1; fi
  kubectl --context "$CTX" "$@"
}

kc() {
  if [ -z "${NS:-}" ]; then echo "ERROR: NS is empty. Set the variables first." >&2; return 1; fi
  kx -n "$NS" "$@"
}

primary() { kc get mariadbs.k8s.mariadb.com "$MDB" -o jsonpath='{.status.currentPrimary}'; }

replica() { [ "$(primary)" = "$MDB-0" ] && echo "$MDB-1" || echo "$MDB-0"; }

sqlp() {
  kc exec -i "$1" -c mariadb -- env DB="${2:-}" sh -c \
    'exec mariadb -uroot -p"$MARIADB_ROOT_PASSWORD" --batch --skip-column-names --init-command="SET time_zone=\"+00:00\"" $DB'
}

replica_status() {
  kc exec "$1" -c mariadb -- sh -c 'mariadb -uroot -p"$MARIADB_ROOT_PASSWORD" -e "SHOW REPLICA STATUS\G"' \
    | grep -E 'Slave_(IO|SQL)_Running:|Seconds_Behind_Master|Last_(IO|SQL)_Errno|Last_(IO|SQL)_Error:'
}

gtid_status() {
  kc exec "$1" -c mariadb -- sh -c 'mariadb -uroot -p"$MARIADB_ROOT_PASSWORD" -e "SELECT @@gtid_slave_pos, @@gtid_binlog_pos\G SHOW REPLICA STATUS\G"' \
    | grep -E 'gtid_|Running:|Last_SQL_Errno|Last_SQL_Error'
  kc exec "$1" -c mariadb -- sh -c 'mariadb-binlog --base64-output=decode-rows -v $(ls /var/lib/mysql/*-bin.[0-9]* | tail -1)' \
    | grep -E 'GTID [0-9]+-[0-9]+-[0-9]+|#Q>' | tail -20
}

dr_seed() {
  sed "s/__ROWS__/${1:-500000}/g" sql/seed.sql \
    | kc exec -i "$(primary)" -c mariadb -- sh -c 'exec mariadb -uroot -p"$MARIADB_ROOT_PASSWORD"'
}

dr_checksum() {
  local out=$1 pod=${2:-$(primary)} t
  t=$(mktemp -d)
  sed "s/__DBS__/'drtest_main','drtest_feed','drtest_sales','drtest_catalog'/g" sql/checksum.sql | sqlp "$pod" > "$t/meta"
  awk -F'\t' '$1=="gen"{print $4}' "$t/meta" | sqlp "$pod" > "$t/data"
  awk -F'\t' '$1=="schema"{printf "CHECKSUM TABLE `%s`.`%s` EXTENDED;\n",$2,$3}' "$t/meta" | sqlp "$pod" \
    | awk -F'\t' '{split($1,a,"."); printf "chk\t%s\t%s\t%s\n",a[1],a[2],$2}' > "$t/chk"
  echo "SELECT 'ledger','drtest_main','accounts',CONCAT(COUNT(*),':',SUM(balance)) FROM drtest_main.accounts;" | sqlp "$pod" > "$t/ledger"
  if [ ! -s "$t/data" ] || [ ! -s "$t/ledger" ]; then echo "FAIL: checksum on $pod did not complete"; rm -rf "$t"; return 1; fi
  { grep -v '^gen' "$t/meta"; cat "$t/data" "$t/chk" "$t/ledger"; } | LC_ALL=C sort > "$out"
  rm -rf "$t"
  awk -F'\t' '$1=="data"{n++; r+=$4} END{printf "%d tables, %d rows\n", n, r}' "$out"
}

dr_verify() {
  if [ ! -s "$1" ] || [ ! -s "$2" ]; then echo "FAIL: missing or empty manifest"; return 1; fi
  if diff <(grep -v '^chk' "$1") <(grep -v '^chk' "$2"); then echo "PASS: logical data identical"; else echo "FAIL: differences above"; fi
  grep '^ledger' "$2"
}

dr_backup() {
  NAME="$1" render "${2:-manifests/backup.yaml}" | kc create -f - || return 1
  kc wait --for=condition=Complete "backups.k8s.mariadb.com/$1" --timeout=30m
  kc get backups.k8s.mariadb.com "$1" -o jsonpath='{.status.conditions[?(@.type=="Complete")].reason}{"\n"}'
  date -u +%Y-%m-%dT%H:%M:%SZ | tee "$RUN/$1.time"
}

dr_restore() {
  local n f=manifests/restore.yaml
  n=drtest-restore-$(date -u +%H%M%S)
  [ -n "${2:-}" ] && f=manifests/restore-database.yaml
  NAME="$n" TIME="$1" DB="${2:-}" render "$f" | kc create -f - || return 1
  kc wait --for=condition=Complete "restores.k8s.mariadb.com/$n" --timeout="${WAIT:-30m}"
  kc get restores.k8s.mariadb.com "$n" -o jsonpath='{.status.conditions[?(@.type=="Complete")].reason}{"\n"}'
}

dr_destroy() {
  local pvcs pvs p
  pvcs=$(kc get pvc -o name | grep -E "/storage-$MDB-[0-9]+$")
  pvs=$(for p in $pvcs; do kc get "$p" -o jsonpath='{.spec.volumeName}{"\n"}'; done)
  kc delete backups.k8s.mariadb.com -l drtest/on-demand=true --ignore-not-found
  kc delete restores.k8s.mariadb.com -l drtest/restore=true --ignore-not-found
  kc delete mariadbs.k8s.mariadb.com "$MDB" --wait=true --timeout=10m
  kc wait --for=delete pod -l app.kubernetes.io/instance="$MDB" --timeout=10m
  kc delete $pvcs --wait=true --timeout=10m
  sleep 30
  for p in $pvs; do kx get pv "$p"; done
}

dr_accounts() {
  kc annotate databases.k8s.mariadb.com,users.k8s.mariadb.com,grants.k8s.mariadb.com --all \
    "drtest/force-reconcile=$(date -u +%Y%m%dT%H%M%SZ)" --overwrite
  sleep 30
  echo "SELECT user, host FROM mysql.user ORDER BY 1;" | sqlp "$(primary)"
}

dr_logins() {
  local svc=$MDB u opt pw
  [ "$(kc get mariadbs.k8s.mariadb.com "$MDB" -o jsonpath='{.spec.replicas}')" -gt 1 ] 2>/dev/null && svc=$MDB-primary
  for u in app ro; do
    opt=""; [ "$u" = ro ] && opt="--ssl --skip-ssl-verify-server-cert"
    pw=$(kc get secret "$MDB-$u-credentials" -o jsonpath='{.data.password}' | base64 -d)
    kc exec "$(primary)" -c mariadb -- env P="$pw" sh -c "mariadb -h $svc -u drtest-$u -p\"\$P\" $opt -N -e 'SELECT CURRENT_USER()'"
  done
}

dr_writer_report() {
  awk '{ if ($1=="ok") { if (last && $2-last > gap) { gap=$2-last; at=$3 } last=$2; ok++ } else err++ }
       END { printf "acked writes: %d  failed attempts: %d  longest gap: %.1fs (before %s)\n", ok, err, gap, at }' "$1"
  awk '$1=="ok"{print $3}' "$1" | sort > "$1.acked"
  echo "SELECT writer FROM drtest_main.heartbeat WHERE writer LIKE 'w%';" | sqlp "$(primary)" | sort > "$1.present"
  echo "acked but missing on the primary (lost writes): $(comm -23 "$1.acked" "$1.present" | wc -l)"
}

dr_toolbox() {
  kc delete pod drtest-s3-toolbox --ignore-not-found
  render manifests/s3-toolbox.yaml | kc create -f - || return 1
  kc wait --for=condition=Ready pod/drtest-s3-toolbox --timeout=5m
}

s3() { kc exec drtest-s3-toolbox -c aws -- env F="${F:-}" sh -c "$1"; }

tools() { kc exec drtest-s3-toolbox -c tools -- sh -c "$1"; }
```

| Function | Purpose |
|---|---|
| `render FILE` | Replaces the `${...}` variables in a manifest. Set `NAME`, `TIME` or `DB` in front of the call when the manifest needs them |
| `kx` | `kubectl` with the test context. Stops if `CTX` is empty |
| `kc` | `kx` with the test namespace. Stops if `CTX` or `NS` is empty |
| `primary`, `replica` | Name of the primary pod and of the replica pod |
| `sqlp POD [DB]` | Runs SQL from stdin on a pod as `root`, in UTC, tab-separated output |
| `replica_status POD` | Shows the replication threads, the lag and the errors of a replica |
| `gtid_status POD` | Shows the GTID positions, the replication state and the last binlog events of a pod |
| `dr_seed ROWS` | Loads the test data (section 6) |
| `dr_checksum FILE [POD]` | Writes a checksum manifest (section 7) |
| `dr_verify A B` | Compares two manifests and shows the ledger |
| `dr_backup NAME [FILE]` | Makes a backup to S3 from `manifests/backup.yaml` or FILE, shows the result reason, records the restore point. Stops if a `Backup` with this name exists |
| `dr_restore TIME [DB]` | Restores from S3 at a time, all databases or one database. Waits 30 minutes, or for the time in `WAIT` |
| `dr_destroy` | Deletes the `MariaDB` resource, its PVCs and the test `Backup` and `Restore` resources |
| `dr_accounts` | Makes the operator apply the `Database`, `User` and `Grant` resources again (finding A) |
| `dr_logins` | Logs in as `drtest-app` and `drtest-ro` with the passwords from their Secrets |
| `dr_writer_report FILE` | Analyses the log of the writer pod |
| `dr_toolbox` | Starts the S3 toolbox pod. Deletes the old one first |
| `s3 'SCRIPT'`, `tools 'SCRIPT'` | Run a script in the `aws` or `tools` container of the S3 toolbox pod |

CAUTION: The `aws` container has the S3 keys in its environment. Do not run `env`, `printenv` or
`set` in it.

NOTE: Always use the full resource names, for example `mariadbs.k8s.mariadb.com` and
`backups.k8s.mariadb.com`. Other operators in the cluster (for example CloudNativePG or Velero) can
use the same short names (`backup`, `restore`, `database`, `user`).

## 5. Setup

### 5.1 Make sure that you use the test cluster

```bash
kx config get-contexts "$CTX"
kx get nodes
kx get crd mariadbs.k8s.mariadb.com backups.k8s.mariadb.com restores.k8s.mariadb.com physicalbackups.k8s.mariadb.com
```

### 5.2 Make the namespace and the Secrets

```bash
kx create namespace "$NS"
```

Make the S3 Secret with the keys `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY`. To copy an
existing Secret from another namespace without showing the values, use this pipe. It removes the
owner reference, because the source Secret can belong to a SealedSecret:

```bash
kx -n <source namespace> get secret <source secret> -o json \
  | jq --arg ns "$NS" --arg n "$S3_SECRET" '{apiVersion:"v1", kind:"Secret", type:.type, data:.data, metadata:{name:$n, namespace:$ns}}' \
  | kc apply -f -
```

Make the passwords for the two test users:

```bash
kc create secret generic "$MDB-app-credentials" --from-literal=password="$(openssl rand -hex 24)"
kc create secret generic "$MDB-ro-credentials" --from-literal=password="$(openssl rand -hex 24)"
```

Do not put these Secrets in git.

### 5.3 Make the test instance (one pod)

```bash
render manifests/mariadb.yaml | kc apply -f -
kc wait --for=condition=Ready mariadbs.k8s.mariadb.com/$MDB --timeout=20m
render manifests/databases.yaml | kc apply -f -
sleep 30
kc get mariadbs.k8s.mariadb.com,databases.k8s.mariadb.com,users.k8s.mariadb.com,grants.k8s.mariadb.com
```

Result: all resources are `Ready`.

### 5.4 Start the S3 toolbox pod (when necessary)

Many steps examine the dumps in S3. Start the toolbox pod before these steps. It stops after
2 hours. Then run `dr_toolbox` again.

```bash
dr_toolbox
s3 'aws --endpoint-url "$E" s3 ls "$U/" --human-readable'
```

Variables in the `aws` container: `E` (endpoint URL), `B` (bucket), `PREFIX` (test prefix) and `U`
(`s3://` URL of the test prefix). The `tools` container has `gzip`, `zcat` and `grep`. Both
containers share the folder `/w`.

## 6. Seed the database

### 6.1 What the seed makes

`sql/seed.sql` deletes and makes the test tables, then fills them. The data is a function of the
row number only. Thus, a seed with the same `ROWS` value always gives the same data and the same
checksums.

| Table | Rows | Rows at `ROWS=500000` | Special content |
|---|---|---|---|
| `drtest_main.customers` | `ROWS` | 500,000 | utf8mb4 (emoji and accented letters), BLOB with NUL bytes, JSON, ENUM, BIT, DOUBLE, `DATETIME(6)`, NULLs, generated column, `AUTO_INCREMENT` gap |
| `drtest_main.orders` | 2 × `ROWS` | 1,000,000 | Foreign key to `customers`; a trigger sets `source` |
| `drtest_main.accounts` | 1,000 | 1,000 | Ledger: 1,000.00 each, `SUM(balance)` is always 1,000,000.00 |
| `drtest_main.heartbeat` | 0 | 0 | Rows from the writer pod |
| `drtest_feed.import_runs` | 5,000 | 5,000 | ENUM status |
| `drtest_feed.feed_items` | `ROWS` / 2 | 250,000 | Foreign key to `import_runs`, LONGTEXT JSON, `BINARY(20)` |
| `drtest_sales.deals` | 60,000 | 60,000 | Composite primary key |
| `drtest_sales.deal_lines` | 3 × deals | 180,000 | Composite foreign key, `ON DELETE CASCADE` |
| `drtest_catalog.products` | 50,000 | 50,000 | `TIMESTAMP(3)`, FLOAT |
| `drtest_catalog.legacy_aria` | 10,000 | 10,000 | Aria engine (not InnoDB) |
| **Total** | | **2,056,000** | |

Other objects: the view `drtest_main.v_customer_totals`, the procedure `drtest_main.transfer`, the
function `drtest_main.fn_vat`, the trigger `drtest_main.trg_orders_source` and the event
`drtest_main.ev_drtest_noop` (disabled).

### 6.2 Load the data

CAUTION: The seed deletes all data in the 4 test databases. Run it only on the primary. Never run
it on a replica.

```bash
P=$(primary); echo "$P"
date -u +%T
sed 's/__ROWS__/500000/g' sql/seed.sql \
  | kc exec -i "$P" -c mariadb -- sh -c 'exec mariadb -uroot -p"$MARIADB_ROOT_PASSWORD"'
date -u +%T
```

The function `dr_seed 500000` does the same.

### 6.3 Make sure that the data is correct

```bash
sqlp "$(primary)" <<'SQL'
SELECT 'drtest_main.customers', COUNT(*) FROM drtest_main.customers UNION ALL
SELECT 'drtest_main.orders', COUNT(*) FROM drtest_main.orders UNION ALL
SELECT 'drtest_main.accounts', COUNT(*) FROM drtest_main.accounts UNION ALL
SELECT 'drtest_main.heartbeat', COUNT(*) FROM drtest_main.heartbeat UNION ALL
SELECT 'drtest_feed.import_runs', COUNT(*) FROM drtest_feed.import_runs UNION ALL
SELECT 'drtest_feed.feed_items', COUNT(*) FROM drtest_feed.feed_items UNION ALL
SELECT 'drtest_sales.deals', COUNT(*) FROM drtest_sales.deals UNION ALL
SELECT 'drtest_sales.deal_lines', COUNT(*) FROM drtest_sales.deal_lines UNION ALL
SELECT 'drtest_catalog.products', COUNT(*) FROM drtest_catalog.products UNION ALL
SELECT 'drtest_catalog.legacy_aria', COUNT(*) FROM drtest_catalog.legacy_aria;
SELECT 'ledger', COUNT(*), SUM(balance) FROM drtest_main.accounts;
SQL
```

Result: the counts are the same as in the table in 6.1. The ledger line is `1000  1000000.00`.

## 7. Checksum and compare

`sql/checksum.sql` is read-only. You can run it on a replica. The function `dr_checksum` runs it in
two passes:

1. The first pass writes a hash of the structure of each table (`schema`: columns, indexes,
   foreign keys with their rules, and `CHECK` constraints), the `AUTO_INCREMENT` values and
   hashes of the views, routines, triggers and events. It also writes one SQL statement
   for each table (`gen`).
2. The second pass runs these statements. Each one writes the row count, `SUM(CRC32(row))` and the
   `BIT_XOR` of a 64-bit MD5 prefix of each row (`data`). A NULL is different from the text `NULL`.
3. The function adds `CHECKSUM TABLE ... EXTENDED` for each table (`chk`) and the ledger sum.

```bash
dr_checksum "$RUN/before.tsv"
dr_checksum "$RUN/replica.tsv" "$(replica)"
dr_verify "$RUN/before.tsv" "$RUN/after.tsv"
```

`dr_verify` results:

- `PASS: logical data identical` and `ledger ... 1000:1000000.00`: the test passed.
- A diff: the data, the structure, an `AUTO_INCREMENT` value or an object is different. The test
  failed.

`dr_verify` does not compare the `chk` lines, because `CHECKSUM TABLE` depends on the physical row
format. To see them, run `diff <(grep '^chk' A) <(grep '^chk' B)`.

## 8. Phase 1: one instance

Do the steps in sequence. Write down the time of each step.

### Step 1.1: Seed

```bash
dr_seed 500000
```

Do the check in 6.3.

### Step 1.2: Baseline checksum

```bash
dr_checksum "$RUN/before.tsv"
```

Result: `10 tables, 2056000 rows`.

### Step 1.3: Backup to S3

```bash
B=ondemand-$(date -u +%H%M%S)
NAME=$B render manifests/backup.yaml | kc create -f -
kc wait --for=condition=Complete backups.k8s.mariadb.com/$B --timeout=30m
kc get backups.k8s.mariadb.com $B -o jsonpath='{.status.conditions[?(@.type=="Complete")].reason}{"\n"}'
T=$(date -u +%Y-%m-%dT%H:%M:%SZ); echo "$T" | tee "$RUN/restore-point"
```

Result: the reason is `JobComplete`.

CAUTION: A failed backup also has `Complete=True`. Its reason is `JobFailed` (finding H). Always
examine the reason.

`$T` is the restore point. A restore uses the newest dump at or before this time.

NOTE: `manifests/backup.yaml` lists the test databases, thus the dump has no `mysql` database. A
`Backup` without `databases` dumps all databases, also `mysql` with the users and the root
password. Restore such a dump one database at a time (step 1.10). Or set `ignoreGlobalPriv: true`
on the `Backup`: then the dump has no `mysql.global_priv`, the table with the users and their
passwords. Without Galera, the default is `false`.

### Step 1.4: Examine the dump in S3

```bash
dr_toolbox
s3 'aws --endpoint-url "$E" s3 ls "$U/" --human-readable'
F=$(s3 'aws --endpoint-url "$E" s3 ls "$U/" | sort | tail -1 | tr -s " " | cut -d" " -f4'); echo "$F"
s3 'aws --endpoint-url "$E" s3 cp "$U/$F" /w/dump.gz --only-show-errors'
tools 'gzip -t /w/dump.gz && echo "gzip: ok"; zcat /w/dump.gz | tail -1'
tools 'for p in "CREATE TABLE" "CREATE.*TRIGGER" "CREATE.*PROCEDURE" "CREATE.*FUNCTION" "CREATE.*EVENT" "CREATE.*VIEW" "CREATE USER" "GRANT "; do
         printf "%-20s %s\n" "$p" "$(zcat /w/dump.gz | grep -c -- "$p")"; done; rm -f /w/dump.gz'
```

Result:

- `gzip: ok`.
- The last line is `-- Dump completed on <date>`.
- `CREATE TABLE` 10, `TRIGGER` 1, `PROCEDURE` 1, `FUNCTION` 1, `EVENT` 1, `VIEW` 1.
- `CREATE USER` 0 and `GRANT` 0. The dump does not contain accounts.

### Step 1.5: Delete the instance and its data

CAUTION: This step deletes all data of the test instance.

```bash
PV=$(kc get pvc storage-$MDB-0 -o jsonpath='{.spec.volumeName}'); echo "$PV"
kc delete backups.k8s.mariadb.com -l drtest/on-demand=true --ignore-not-found
kc delete restores.k8s.mariadb.com -l drtest/restore=true --ignore-not-found
kc delete mariadbs.k8s.mariadb.com $MDB --wait=true --timeout=10m
kc wait --for=delete pod -l app.kubernetes.io/instance=$MDB --timeout=10m
kc delete pvc storage-$MDB-0 --wait=true --timeout=10m
sleep 30
kx get pv "$PV"
```

Result: the last command shows `NotFound` (if the reclaim policy of the storage class is
`Delete`). The on-demand `Backup` resources are deleted too, thus the restore uses only the files
in S3. The files in S3 stay.

The function `dr_destroy` does the same for all PVCs of the instance.

### Step 1.6: Make a new, empty instance

```bash
render manifests/mariadb.yaml | kc apply -f -
kc wait --for=condition=Ready mariadbs.k8s.mariadb.com/$MDB --timeout=20m
kc annotate databases.k8s.mariadb.com,users.k8s.mariadb.com,grants.k8s.mariadb.com --all \
  "drtest/force-reconcile=$(date -u +%Y%m%dT%H%M%SZ)" --overwrite
sleep 30
echo "SELECT user, host FROM mysql.user ORDER BY 1;" | sqlp "$(primary)"
echo "SELECT table_schema, COUNT(*) FROM information_schema.tables WHERE table_schema LIKE 'drtest\_%' GROUP BY 1;" | sqlp "$(primary)"
```

Result:

- The users `drtest-app` and `drtest-ro` are in `mysql.user`.
- The last query shows no rows. The 4 databases are empty.

CAUTION: Do not skip the `annotate` command. Without it, the operator does not make the users and
grants on the new instance (finding A). The `User` and `Grant` resources still show `Ready`.

### Step 1.7: Restore from S3

```bash
T=$(cat "$RUN/restore-point")
RS=drtest-restore-$(date -u +%H%M%S)
NAME=$RS TIME=$T render manifests/restore.yaml | kc create -f -
kc wait --for=condition=Complete restores.k8s.mariadb.com/$RS --timeout=30m
kc get restores.k8s.mariadb.com $RS -o jsonpath='{.status.conditions[?(@.type=="Complete")].reason}{"\n"}'
```

Result: the reason is `JobComplete`.

The `Restore` reads S3 directly. It does not need a `Backup` resource.

### Step 1.8: Verify

```bash
dr_checksum "$RUN/after.tsv"
dr_verify "$RUN/before.tsv" "$RUN/after.tsv"
dr_logins
```

Result:

- `10 tables, 2056000 rows`.
- `PASS: logical data identical` and `1000:1000000.00`.
- `drtest-app@%` and `drtest-ro@%`. Both users can log in.

Phase 1 passes when all three results are correct.

### Step 1.9: Restore when the instance is created (`bootstrapFrom`)

This variant restores the dump while the operator makes the instance.

1. Delete the instance: do step 1.5.
2. Make the instance with `bootstrapFrom`:

   ```bash
   NAME=$MDB TIME=$(cat "$RUN/restore-point") render manifests/mariadb-bootstrap.yaml | kc apply -f -
   kc wait --for=condition=BackupRestored mariadbs.k8s.mariadb.com/$MDB --timeout=30m
   ```

   CAUTION: Wait for `BackupRestored`, not for `Ready`. `Ready` can come before the restore is
   complete (finding B). A check at `Ready` can see only part of the data.

3. Run `dr_accounts`, then do step 1.8 with the file `"$RUN/boot.tsv"`.
4. Remove `bootstrapFrom` from the instance. The pod does not restart:

   ```bash
   render manifests/mariadb.yaml | kc apply -f -
   ```

Result: the same results as step 1.8.

### Step 1.10: Restore of a dump of all databases

A `Backup` without `databases` dumps all databases, also the `mysql` database with the users and
the root password of the source. The `kubeaid-addons` chart does this by default. This step
restores such a dump into an instance with a new root password, one database at a time. Then it
restarts the instance.

```bash
dr_checksum "$RUN/all-before.tsv"
dr_backup all1 manifests/backup-all-databases.yaml
dr_destroy
kc delete secret "$MDB-root" --ignore-not-found
render manifests/mariadb.yaml | kc apply -f -
kc wait --for=condition=Ready mariadbs.k8s.mariadb.com/$MDB --timeout=20m
dr_accounts
for db in drtest_main drtest_feed drtest_sales drtest_catalog; do dr_restore "$(cat "$RUN/all1.time")" "$db"; done
kc delete pod $MDB-0
sleep 10
kc wait --for=condition=Ready pod/$MDB-0 --timeout=10m
dr_checksum "$RUN/all-after.tsv"
dr_verify "$RUN/all-before.tsv" "$RUN/all-after.tsv"
dr_logins
```

The operator makes a new root password, because the Secret `$MDB-root` is deleted. A `Restore`
with `database` uses `mariadb --one-database`: it loads only the tables of this database, and
nothing from `mysql`. It can also make empty databases for other names in the dump. The database
must exist first: `dr_accounts` makes it.

Expected result:

- The reason of each restore is `JobComplete`.
- The pod is `Ready` after the restart, and `dr_checksum` logs in as `root` with the new password.
- `PASS: logical data identical` and `1000:1000000.00`.
- `drtest-app@%` and `drtest-ro@%`.

Result in our test: not run on a cluster yet. A local test with MariaDB 11.8.2 and the commands of
the operator (`mariadb-dump --all-databases`, then `mariadb --one-database` for each database) gave
the expected result: after a restart, the new root password works, and the old one does not.

CAUTION: Do not restore such a dump whole (`dr_restore` without a database) into an instance with
another root password. The restore also loads `mysql.global_priv` with the old root password.
After the next restart, the operator cannot log in. See
[Restore all databases](../../backup-process.md#restore-all-databases).

### Step 1.11: Backup and restore with TLS required

By default, the operator turns on TLS (`spec.tls.enabled`), and its backup and restore jobs
connect with a client certificate. This step makes TLS necessary for all connections
(`spec.tls.required`). The operator then sets `require_secure_transport`.

```bash
kc patch mariadbs.k8s.mariadb.com $MDB --type merge -p '{"spec":{"tls":{"required":true}}}'
until [ "$(echo 'SELECT @@require_secure_transport;' | sqlp $MDB-0 2>/dev/null)" = 1 ]; do sleep 10; done
kc wait --for=condition=Ready mariadbs.k8s.mariadb.com/$MDB --timeout=20m
kc exec $MDB-0 -c mariadb -- sh -c 'mariadb -h 127.0.0.1 -uroot -p"$MARIADB_ROOT_PASSWORD" --skip-ssl -e "SELECT 1"'
dr_checksum "$RUN/tls-before.tsv"
dr_backup tls1
dr_restore "$(cat "$RUN/tls1.time")"
dr_checksum "$RUN/tls-after.tsv"
dr_verify "$RUN/tls-before.tsv" "$RUN/tls-after.tsv"
kc patch mariadbs.k8s.mariadb.com $MDB --type merge -p '{"spec":{"tls":{"required":null}}}'
```

Expected result:

- The connection with `--skip-ssl` fails.
- The reasons of `tls1` and of the restore are `JobComplete`.
- `PASS: logical data identical`.

Result in our test: not run yet.

## 9. Change to two instances

CAUTION: Do not change a running instance that has data from one to two pods. The new replica can
start empty and replication can fail to start (finding C). Delete the instance first.

```bash
dr_destroy
render manifests/physicalbackup-template.yaml | kc apply -f -
render manifests/mariadb-replication.yaml | kc apply -f -
kc wait --for=condition=Ready mariadbs.k8s.mariadb.com/$MDB --timeout=20m
dr_accounts
kc get pods -l app.kubernetes.io/instance=$MDB
primary; replica
replica_status "$(replica)"
```

Result:

- Both pods are `Running`.
- `Slave_IO_Running: Yes`, `Slave_SQL_Running: Yes`, `Seconds_Behind_Master: 0` and error
  numbers 0.

The PhysicalBackup template uses `target: PreferReplica`. With the default (`Replica`), the
operator cannot rebuild the only replica of a two-pod instance (finding D).

`mariadb-replication.yaml` sets `semiSyncEnabled` from `SEMI_SYNC`. The operator default is `true`
(semi-synchronous replication). Use the same setting as your production instances. Our test runs
used `false` (asynchronous replication).

From here on, use `manifests/mariadb-replication.yaml` when a step makes a new instance.

## 10. Phase 2 tests

Do the tests in sequence. Before each test, make sure that the replica has no lag
(`replica_status "$(replica)"`).

### 2.1 Full round with two instances

1. Do steps 1.1 to 1.8. In step 1.5 use `dr_destroy`, because there are two PVCs. In step 1.6 use
   `manifests/mariadb-replication.yaml`.
2. Then examine the replica:

   ```bash
   sleep 30
   dr_checksum "$RUN/after-replica.tsv" "$(replica)"
   dr_verify "$RUN/before.tsv" "$RUN/after-replica.tsv"
   ```

Result: `PASS` on the primary and on the replica. The restore got to the replica through
replication.

### 2.2 Backup during writes

The writer pod calls `transfer()` and adds one `heartbeat` row 3 to 5 times each second. Each
transfer moves 1.00 between two accounts, thus the ledger sum does not change.

```bash
dr_seed 500000
render manifests/writer-pod.yaml | kc apply -f -
kc wait --for=condition=Ready pod/drtest-writer --timeout=2m
sleep 20
dr_backup w1
sleep 10
kc logs drtest-writer > "$RUN/writer-22.log"
dr_writer_report "$RUN/writer-22.log"
kc delete pod drtest-writer
dr_destroy
render manifests/mariadb-replication.yaml | kc apply -f -
kc wait --for=condition=Ready mariadbs.k8s.mariadb.com/$MDB --timeout=20m
dr_accounts
dr_restore "$(cat "$RUN/w1.time")"
sqlp "$(primary)" <<'SQL'
SELECT 'ledger', COUNT(*), SUM(balance) FROM drtest_main.accounts;
SELECT 'orphans orders', COUNT(*) FROM drtest_main.orders o LEFT JOIN drtest_main.customers c ON c.id=o.customer_id WHERE c.id IS NULL;
SELECT 'orphans feed_items', COUNT(*) FROM drtest_feed.feed_items f LEFT JOIN drtest_feed.import_runs r ON r.id=f.run_id WHERE r.id IS NULL;
SELECT 'orphans deal_lines', COUNT(*) FROM drtest_sales.deal_lines l LEFT JOIN drtest_sales.deals d ON d.deal_id=l.deal_id AND d.market=l.market WHERE d.deal_id IS NULL;
SELECT 'heartbeat rows', COUNT(*) FROM drtest_main.heartbeat WHERE writer LIKE 'w%';
SELECT 'transfers committed', SUM(version) DIV 2 FROM drtest_main.accounts;
SQL
```

Replace `<TR>` with the number of committed transfers. Then run the replay check:

```bash
sqlp "$(primary)" drtest_main <<'SQL'
WITH t AS (SELECT seq i FROM seq_1_to_<TR>),
     d AS (SELECT (i MOD 1000)+1 id, -1.00 amt FROM t UNION ALL SELECT ((i*7) MOD 1000)+1, 1.00 FROM t),
     e AS (SELECT a.id, 1000.00 + COALESCE(SUM(d.amt),0) bal FROM accounts a LEFT JOIN d ON d.id=a.id GROUP BY a.id)
SELECT 'balances differing', COUNT(*) FROM e JOIN accounts a USING(id) WHERE a.balance<>e.bal;
SQL
```

Result:

- Ledger `1000  1000000.00`. All orphan counts are 0.
- Committed transfers = heartbeat rows, or heartbeat rows + 1.
- `balances differing 0`.

These results show that the dump is one consistent snapshot (`--single-transaction`).

### 2.3 Backup source

Do this in a second terminal while the backup of test 2.2 runs:

```bash
for p in $MDB-0 $MDB-1; do echo "== $p"; echo "SELECT id, user, host, time, LEFT(info,100) FROM information_schema.processlist WHERE info LIKE '%SQL_NO_CACHE%' AND id<>CONNECTION_ID();" | sqlp "$p"; done
```

After the backup:

```bash
kc get jobs.batch w1 -o jsonpath='{.spec.template.spec.initContainers[*].args}{.spec.template.spec.containers[*].args}' | grep -o 'mariadb-dump[^>]*'
```

Result:

- The dump query is only on the primary.
- The command contains `--host=<instance>-primary...` and `--single-transaction`.
- The command does not contain `--master-data` or `--dump-slave`. The dump has no binlog
  position (finding F).
- The writer log shows no long write gap during the dump.

### 2.4 Restore to a selected time

```bash
P=$(primary)
dr_backup p1
echo "CALL transfer(1,2,5.00); INSERT INTO heartbeat(ts,writer) VALUES (NOW(6),'marker-2');" | sqlp "$P" drtest_main
sleep 3
dr_backup p2
dr_checksum "$RUN/m2.tsv"
TMID=$(date -u +%Y-%m-%dT%H:%M:%SZ)
sleep 5
echo "CALL transfer(3,4,7.00); INSERT INTO heartbeat(ts,writer) VALUES (NOW(6),'marker-3'); UPDATE drtest_catalog.products SET name=CONCAT(name,'-p3') WHERE id<=50;" | sqlp "$P" drtest_main
dr_backup p3
dr_restore "$TMID"
dr_checksum "$RUN/after24.tsv"
dr_verify "$RUN/m2.tsv" "$RUN/after24.tsv"
echo "SELECT writer FROM heartbeat WHERE writer LIKE 'marker%';" | sqlp "$P" drtest_main
sleep 20
dr_checksum "$RUN/after24-replica.tsv" "$(replica)"
dr_verify "$RUN/m2.tsv" "$RUN/after24-replica.tsv"
```

Result: `PASS` on both pods. Only `marker-2` is in the table. The restore used the dump of `p2`,
the newest dump before `$TMID`.

### 2.5 Restore of one database

```bash
P=$(primary)
dr_backup s1
dr_checksum "$RUN/s1.tsv"
sqlp "$P" drtest_main <<'SQL'
CALL transfer(5,6,9.00); INSERT INTO heartbeat(ts,writer) VALUES (NOW(6),'marker-5');
DELETE FROM drtest_feed.feed_items ORDER BY id LIMIT 25;
UPDATE drtest_feed.import_runs SET status='failed' WHERE id=1;
SQL
dr_checksum "$RUN/changed.tsv"
dr_restore "$(cat "$RUN/s1.time")" drtest_feed
dr_checksum "$RUN/after25.tsv"
diff <(awk -F'\t' '$2=="drtest_feed" && $1!="chk"' "$RUN/s1.tsv") <(awk -F'\t' '$2=="drtest_feed" && $1!="chk"' "$RUN/after25.tsv") && echo "PASS: drtest_feed reverted"
diff <(awk -F'\t' '$2!="drtest_feed" && $1!="chk" && $1!="ledger"' "$RUN/changed.tsv") <(awk -F'\t' '$2!="drtest_feed" && $1!="chk" && $1!="ledger"' "$RUN/after25.tsv") && echo "PASS: other databases unchanged"
```

Result: both `PASS` lines. `marker-5` is still in `drtest_main.heartbeat`.

### 2.6 Loss of the primary pod

```bash
echo "DELETE FROM heartbeat WHERE writer LIKE 'w%';" | sqlp "$(primary)" drtest_main
render manifests/writer-pod.yaml | kc apply -f -
kc wait --for=condition=Ready pod/drtest-writer --timeout=2m
sleep 30
OLD=$(primary); echo "$OLD"; date -u +%T
kc delete pod "$OLD" --wait=false
kc get mariadbs.k8s.mariadb.com $MDB -w
```

Stop the watch (Ctrl+C) when the column `PRIMARY` shows the other pod. Then, as soon as the old
primary runs again, before replica recovery can rebuild it:

```bash
until kc exec "$OLD" -c mariadb -- sh -c 'mariadb-admin -uroot -p"$MARIADB_ROOT_PASSWORD" ping' >/dev/null 2>&1; do sleep 2; done
gtid_status "$OLD"
kc get mariadbs.k8s.mariadb.com $MDB -o jsonpath='{range .status.conditions[*]}{.type} {.lastTransitionTime}{"\n"}{end}'
sleep 30
kc logs drtest-writer > "$RUN/writer-26.log"
kc delete pod drtest-writer
dr_writer_report "$RUN/writer-26.log"
replica_status "$OLD"
dr_checksum "$RUN/26-primary.tsv" "$(primary)"
dr_checksum "$RUN/26-replica.tsv" "$(replica)"
dr_verify "$RUN/26-primary.tsv" "$RUN/26-replica.tsv"
dr_logins
```

`dr_writer_report` counts only the writes with an `ok` line. A transfer that was committed while
the client got an error is not in this count. `gtid_status` finds such a transfer when it is lost
(test 2.7).

Expected result (no write is lost):

- `PrimarySwitched` a few seconds after the delete.
- `dr_writer_report` shows 0 lost writes.
- `@@gtid_binlog_pos` of the old primary is not newer than its `@@gtid_slave_pos`.
- The old primary is a replica now, with no lag and no errors.
- `PASS` between the two pods.

Result in our test (PASS):

- `PrimarySwitched` a few seconds after the delete.
- `dr_writer_report` showed 0 lost writes.
- The old primary is a replica now, with no lag and no errors. It did not stop with error 1950,
  as in test 2.7. Our run did not include `gtid_status`.
- `PASS` between the two pods.

### 2.7 Planned switchover

CAUTION: With asynchronous replication (`SEMI_SYNC=false`), this test lost committed writes
(finding E). Do it only on the test instance.

```bash
echo "DELETE FROM heartbeat WHERE writer LIKE 'w%';" | sqlp "$(primary)" drtest_main
render manifests/writer-pod.yaml | kc apply -f -
kc wait --for=condition=Ready pod/drtest-writer --timeout=2m
sleep 30
OLD=$(primary); NEW=$(replica); echo "$OLD -> $NEW"
kc patch mariadbs.k8s.mariadb.com $MDB --type merge -p "{\"spec\":{\"replication\":{\"primary\":{\"podIndex\":${NEW##*-}}}}}"
kc get mariadbs.k8s.mariadb.com $MDB -w
```

Stop the watch when `PRIMARY` shows `$NEW`. Then, at once:

```bash
gtid_status "$OLD"
sleep 30
kc logs drtest-writer > "$RUN/writer-27.log"
kc delete pod drtest-writer
dr_writer_report "$RUN/writer-27.log"
```

Expected result (no write is lost):

- `dr_writer_report` shows 0 lost writes.
- `@@gtid_binlog_pos` of the old primary is not newer than its `@@gtid_slave_pos`.
- `Slave_SQL_Running: Yes` on the old primary.

Result in our test (FAIL):

- The old primary had GTIDs after the promotion position, for example `gtid_slave_pos 0-11-4776`
  and `gtid_binlog_pos 0-10-4780`. The binlog showed writer transfers in these GTIDs. The new
  primary did not have them. They were lost.
- The old primary stopped with error 1950 (`out-of-order sequence number ... gtid strict mode`).
- Replica recovery rebuilt it from a PhysicalBackup in approximately 7 minutes.
- `dr_writer_report` showed 0 lost writes. The heartbeat check does not see this loss, because the
  client got an error for these iterations. Use `gtid_status`.

After the rebuild:

```bash
until replica_status "$OLD" 2>/dev/null | grep -q 'Slave_SQL_Running: Yes'; do sleep 15; done; date -u +%T
dr_checksum "$RUN/27-primary.tsv" "$(primary)"
dr_checksum "$RUN/27-replica.tsv" "$(replica)"
dr_verify "$RUN/27-primary.tsv" "$RUN/27-replica.tsv"
```

### 2.8 Loss of the replica disk

```bash
R=$(replica); echo "$R"; date -u +%T
kc delete pvc storage-$R --wait=false
kc delete pod $R
kc get events --sort-by=.lastTimestamp -w | grep -E 'pb-recovery|pb-init|Killing|Unhealthy|Completed'
```

Stop the watch when the `pb-init` Job is `Completed`. Then:

```bash
until replica_status "$R" 2>/dev/null | grep -q 'Slave_SQL_Running: Yes'; do sleep 15; done; date -u +%T
dr_checksum "$RUN/28-primary.tsv" "$(primary)"
dr_checksum "$RUN/28-replica.tsv" "$R"
dr_verify "$RUN/28-primary.tsv" "$RUN/28-replica.tsv"
```

Result: `PASS`. The operator rebuilds the replica from a PhysicalBackup with no manual step
(finding G).

### 2.9 Replica data is different from the primary

```bash
R=$(replica); P=$(primary)
echo "SET SESSION sql_log_bin=0; DELETE FROM drtest_main.accounts WHERE id=1000;" | sqlp "$R"
echo "CALL transfer(1000, 1, 0.00);" | sqlp "$P" drtest_main
date -u +%T
sleep 20
replica_status "$R"
```

Result: `Last_SQL_Errno: 1032` (row not found).

Wait for the recovery:

```bash
until [ "$(echo 'SELECT COUNT(*) FROM drtest_main.accounts' | sqlp "$R" 2>/dev/null)" = 1000 ] \
      && replica_status "$R" 2>/dev/null | grep -q 'Last_SQL_Errno: 0'; do sleep 15; done; date -u +%T
dr_checksum "$RUN/29-primary.tsv" "$P"
dr_checksum "$RUN/29-replica.tsv" "$R"
dr_verify "$RUN/29-primary.tsv" "$RUN/29-replica.tsv"
```

Result: `PASS`. Recovery starts after `errorDurationThreshold` (default 5 minutes).

### 2.10 Node drain

This procedure does not include a node drain. A drain moves the pods of all workloads on the node.
Do it only on a cluster that runs no other workloads.

### 2.11 Primary stops during a backup

With the test data, the dump takes only a few seconds. Thus, the trigger runs in the primary pod.
It stops the server when the dump reads `drtest_main.orders`.

```bash
P=$(primary); echo "$P"
s3 'aws --endpoint-url "$E" s3 ls "$U/"' | sort > "$RUN/s3-before-211.txt"
kc exec -i "$P" -c mariadb -- sh -s > "$RUN/trigger.log" 2>&1 <<'SH' &
q='SELECT COUNT(*) FROM information_schema.processlist WHERE info LIKE "%SQL_NO_CACHE%orders%"'
i=0
while [ $i -lt 1800 ]; do
  n=$(mariadb -uroot -p"$MARIADB_ROOT_PASSWORD" -N -e "$q" 2>/dev/null)
  if [ "${n:-0}" -gt 0 ]; then date -u +%T; mariadb -uroot -p"$MARIADB_ROOT_PASSWORD" -e SHUTDOWN; exit 0; fi
  i=$((i+1)); sleep 0.1
done
SH
sleep 3
dr_backup d1
cat "$RUN/trigger.log"
kc get pods -l job-name=d1
kc logs job/d1 --all-containers | grep -E 'Taking backup|pushing|error'
s3 'aws --endpoint-url "$E" s3 ls "$U/"' | sort > "$RUN/s3-after-211.txt"
comm -13 "$RUN/s3-before-211.txt" "$RUN/s3-after-211.txt"
```

For each new file, do the checks of step 1.4 (set `F` to the file name). Then:

```bash
replica_status "$(replica)"
dr_backup d2
```

Result:

- The trigger log shows a time. The dump stopped.
- The interrupted attempt did not upload a file. The Job tried again on the new primary and
  uploaded one complete dump (`gzip: ok`, `Dump completed`).
- The reason of `d1` is `JobComplete` only after the good file is in S3.
- The stopped primary is a replica now. The reason of `d2` is `JobComplete`.

### 2.12 Failure modes

Each case must fail in a way that you can see. No case can change data.

```bash
dr_checksum "$RUN/212-before.tsv"
```

(a) Restore to a time before all backups:

```bash
dr_restore 2020-01-01T00:00:00Z
```

(b) Backup with wrong S3 credentials. The values are not real:

```bash
kc create secret generic drtest-bad-s3-creds --from-literal=AWS_ACCESS_KEY_ID=NOTAREALKEY \
  --from-literal=AWS_SECRET_ACCESS_KEY=00000000-0000-0000-0000-000000000000
NAME=badcreds S3_SECRET=drtest-bad-s3-creds render manifests/backup.yaml | kc create -f -
kc logs -f job/badcreds --all-containers
kc wait --for=condition=Complete backups.k8s.mariadb.com/badcreds --timeout=15m
kc get backups.k8s.mariadb.com badcreds -o jsonpath='{.status.conditions[?(@.type=="Complete")].reason}{"\n"}'
```

(c) Restore from a prefix that does not exist:

```bash
NAME=drtest-restore-noprefix TIME=$(date -u +%Y-%m-%dT%H:%M:%SZ) S3_PREFIX=$S3_PREFIX-does-not-exist \
  render manifests/restore.yaml | kc create -f -
kc wait --for=condition=Complete restores.k8s.mariadb.com/drtest-restore-noprefix --timeout=15m
kc get restores.k8s.mariadb.com drtest-restore-noprefix -o jsonpath='{.status.conditions[?(@.type=="Complete")].reason}{"\n"}'
```

Then:

```bash
dr_checksum "$RUN/212-after.tsv"
dr_verify "$RUN/212-before.tsv" "$RUN/212-after.tsv"
kc delete restores.k8s.mariadb.com -l drtest/restore=true
kc delete backups.k8s.mariadb.com badcreds
kc delete secret drtest-bad-s3-creds
```

Result:

- The reason of each case is `JobFailed`.
- `PASS: logical data identical`.
- The resource does not show why the Job failed, and the operator deletes the failed pod. To see
  the cause, read the pod log while the Job runs (`kc logs -f`).

### 2.13 Retention and bucket protection

CAUTION: This test deletes all test dumps that are older than one hour. If the bucket has no
versioning, the deletion is permanent.

Examine the bucket settings (read-only):

```bash
s3 'aws --endpoint-url "$E" s3api get-bucket-versioning --bucket "$B"'
s3 'aws --endpoint-url "$E" s3api get-object-lock-configuration --bucket "$B"'
s3 'aws --endpoint-url "$E" s3api get-bucket-lifecycle-configuration --bucket "$B"'
```

Make a backup with `maxRetention: 1h`:

```bash
s3 'aws --endpoint-url "$E" s3 ls "$U/"' | sort > "$RUN/s3-before-213.txt"
tools 'date -u -d "-1 hour" +%Y-%m-%dT%H:%M:%S'
NAME=ret1 render manifests/backup.yaml | awk '{print} /^  compression: gzip$/{print "  maxRetention: 1h"}' | kc create -f -
kc wait --for=condition=Complete backups.k8s.mariadb.com/ret1 --timeout=10m
kc logs job/ret1 --all-containers | grep -E 'cleaning|delete'
s3 'aws --endpoint-url "$E" s3 ls "$U/"' | sort > "$RUN/s3-after-213.txt"
comm -23 "$RUN/s3-before-213.txt" "$RUN/s3-after-213.txt"
s3 'aws --endpoint-url "$E" s3api list-object-versions --bucket "$B" --prefix "$PREFIX/" --output json' \
  | jq '{versions: ((.Versions // []) | length), noncurrent: ([.Versions[]? | select(.IsLatest == false)] | length), deleteMarkers: ((.DeleteMarkers // []) | length)}'
kc delete backups.k8s.mariadb.com ret1
```

Result:

- Only the files older than the time that `date` shows are deleted, and only under the test
  prefix.
- If versioning is on, the deleted files have noncurrent versions or delete markers. If
  `noncurrent` and `deleteMarkers` are 0, the deleted files are gone (finding I).

### 2.14 Restore from S3 and credentials only

This test makes a second instance in the same namespace. The instance uses only the files in S3
and the S3 Secret.

```bash
T=$(date -u +%Y-%m-%dT%H:%M:%SZ)
dr_checksum "$RUN/214-source.tsv"
NAME=$MDB-offsite TIME=$T render manifests/mariadb-bootstrap.yaml | kc create -f -
kc wait --for=condition=BackupRestored mariadbs.k8s.mariadb.com/$MDB-offsite --timeout=30m
dr_checksum "$RUN/214-offsite.tsv" $MDB-offsite-0
dr_verify "$RUN/214-source.tsv" "$RUN/214-offsite.tsv"
echo "SELECT user FROM mysql.user;" | sqlp $MDB-offsite-0
kc delete mariadbs.k8s.mariadb.com $MDB-offsite --wait=true --timeout=10m
kc delete pvc storage-$MDB-offsite-0
```

Result:

- `PASS: logical data identical`.
- `mysql.user` has only the operator accounts. For a real recovery, apply the `User` and `Grant`
  resources to the new instance (finding A).

### 2.15 Restore of a production-size dump (optional)

CAUTION: This test copies production data into the test namespace. Get approval first. Delete the
instance at the end. Only read from the production prefix. Never make a `Backup` resource with the
production prefix: it deletes old files under that prefix.

A production dump can have all databases (the `kubeaid-addons` default), also `mysql` with the
users and the root password of production. Thus, this test makes an empty instance and restores
the application databases one at a time, as in step 1.10.

Find the newest production dump (read-only). For an instance from `kubeaid-addons` 1.9.0 or
later, the production prefix is `mariadb/<namespace>/<instanceName>/logical_backups`:

```bash
s3 'aws --endpoint-url "$E" s3 ls "s3://$B/<production prefix>/" | sort | tail -3'
```

If the production dumps are in a different bucket or need different keys, also set `S3_BUCKET` and
`S3_SECRET` in front of `dr_restore`. Set `T` to a time after the newest dump, and `DBS` to the
application databases in the dump. Use the size and memory of the production instance:

```bash
T=<time after the newest production dump>
DBS="<application databases, separated by spaces>"
MDB=$MDB-realsize STORAGE_SIZE=<size> MEMORY=<memory> BUFFER_POOL=<buffer pool> render manifests/mariadb.yaml | kc create -f -
kc wait --for=condition=Ready mariadbs.k8s.mariadb.com/$MDB-realsize --timeout=20m
for db in $DBS; do echo "CREATE DATABASE \`$db\`;" | sqlp $MDB-realsize-0; done
date -u +%T
for db in $DBS; do WAIT=4h MDB=$MDB-realsize S3_PREFIX=<production prefix> dr_restore "$T" "$db"; done
date -u +%T
```

Monitor the progress in a second terminal:

```bash
echo "SELECT table_schema, COUNT(*) FROM information_schema.tables GROUP BY 1;" | sqlp $MDB-realsize-0
kc exec $MDB-realsize-0 -c mariadb -- df -h /var/lib/mysql
```

The time between the two `date` commands is the restore part of your recovery time (RTO). Add the
time to make the instance and the accounts (`dr_accounts`), to change the application
configuration and to decide on the recovery.

NOTE: Our run of this test used `mariadb-bootstrap.yaml`, with a dump of only the application
databases. The steps above were not run yet.

Optional: count the tables in the dump. Set `F` to the file name, then:

```bash
s3 'aws --endpoint-url "$E" s3 cp "s3://$B/<production prefix>/$F" /w/prod.gz --only-show-errors'
tools 'echo "tables: $(zcat /w/prod.gz | grep -c "^CREATE TABLE")"; echo "views: $(zcat /w/prod.gz | grep -c "CREATE.*VIEW")"; rm -f /w/prod.gz'
```

Delete the instance and its disk:

```bash
PV=$(kc get pvc storage-$MDB-realsize-0 -o jsonpath='{.spec.volumeName}')
kc delete mariadbs.k8s.mariadb.com $MDB-realsize --wait=true --timeout=10m
kc delete pvc storage-$MDB-realsize-0 --wait=true
sleep 30
kx get pv "$PV"
```

## 11. Cleanup

CAUTION: Delete the S3 files first: the toolbox needs the S3 Secret in the namespace. If the
bucket has no versioning, the deletion is permanent.

```bash
s3 'aws --endpoint-url "$E" s3 ls "$U/" --recursive --summarize'
s3 'aws --endpoint-url "$E" s3 rm "$U/" --recursive'
kx delete namespace "$NS"
```

## 12. Findings

The findings come from tests with mariadb-operator 26.10.2 and MariaDB 11.8.2.

| | Finding | What to do |
|---|---|---|
| A | A new or restored instance does not get the application users and grants. The `User`, `Grant` and `Database` resources keep their old `Ready` status. The dump has no `mysql.*` tables. By default, the operator checks these resources again only every 10 hours, plus up to 1 hour ([`--requeue-sql`](https://github.com/mariadb-operator/mariadb-operator/blob/26.10.2/cmd/controller/main.go#L154) and `--requeue-sql-max-offset`) | Make the operator apply them again: `kubectl annotate users.k8s.mariadb.com,grants.k8s.mariadb.com,databases.k8s.mariadb.com --all <key>=<new value> --overwrite`. Or set a shorter `spec.requeueInterval` on the resources. Add this to your recovery runbook |
| B | With `bootstrapFrom`, `Ready` can come before the restore is complete | Wait for the condition `BackupRestored` |
| C | A running instance with data that changes from one to two pods can get an empty replica, and replication can fail to start | Start replication on an empty instance, or rebuild the replica from a PhysicalBackup |
| D | The PhysicalBackup `target` default is `Replica`. With two pods, the operator cannot rebuild the only replica, because no ready replica is available | Set `target: PreferReplica` on the PhysicalBackup template |
| E | A planned switchover (`spec.replication.primary.podIndex`) with asynchronous replication and write load lost committed transactions. They stayed on the old primary, which then stopped with error 1950 (GTID strict mode) and was rebuilt | Stop the writes before a switchover, or use semi-synchronous replication and test again |
| F | The logical dump always reads the primary and records no binlog position | A logical dump cannot be a start point for point-in-time recovery. See `PointInTimeRecovery` in the operator documentation |
| G | After the loss of a replica disk, the replica was not available for 10 to 14 minutes. The new empty pod fails its probes until recovery starts after `errorDurationThreshold` | Consider a shorter `errorDurationThreshold` |
| H | A failed `Backup` or `Restore` also has `Complete=True`. Only the reason (`JobComplete` or `JobFailed`) shows the result. The operator deletes the failed pod | Examine the reason in scripts, alerts and runbooks |
| I | Retention deletes dumps under the prefix. Without bucket versioning or object lock, a deletion with the backup keys is permanent | Turn on versioning and object lock for the backup bucket, and use keys that can access only their own prefix |
| — | A dump that stops because the primary stops is not uploaded. The Job tries again and uploads one complete dump | No action |

## 13. Reference results

These values come from one test cluster with the test data at `ROWS=500000` (2,056,000 rows,
approximately 68 MB gzip dump) and `SEMI_SYNC=false`. Your values can be different.

| Step | Time |
|---|---|
| Seed | 60 to 105 s |
| Backup | 15 to 25 s |
| New empty instance | 45 to 55 s |
| Restore (all databases) | 65 to 110 s |
| Restore (one database, `drtest_feed`) | 35 s |
| Restore at creation (`bootstrapFrom`) | 90 to 110 s to `BackupRestored` |
| Failover after the primary pod is deleted | approximately 8 s of failed writes |
| Switchover | approximately 1 to 2 s of failed writes (see finding E) |
| Replica rebuild after the loss of its disk | 10 to 14 min |
| Recovery of a replica with different data | approximately 8 min |
