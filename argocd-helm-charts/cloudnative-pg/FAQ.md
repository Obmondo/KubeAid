# FAQ - CloudNativePG / PostgreSQL

## pg_dump / logical-backup fails with `ERROR: out of shared memory`

### Symptoms

The logical backup job fails with:

```text
pg_dump: error: query failed: ERROR:  out of shared memory
HINT:  You might need to increase "max_locks_per_transaction".
pg_dumpall: error: pg_dump failed on database "<db_name>", exiting
```

The log can also show very long `LOCK TABLE ...` statements when there are many partitions or child tables.

### Cause

PostgreSQL keeps all locks in a shared table. Its size depends on `max_locks_per_transaction`: how many objects (tables,
partitions, indexes) one transaction can lock on average. `pg_dump` locks every table it dumps, in one transaction. With
hundreds or thousands of partitions that is more than the default of 64 allows.

See the current value:

```bash
kubectl -n <namespace> exec <cluster>-1 -c postgres -- psql -U postgres -c 'SHOW max_locks_per_transaction;'
```

### Fix

Raise the value. 128 was enough in the case this entry comes from. PostgreSQL only reads it at startup, so the operator
restarts the instances one by one.

For a cluster created by `kubeaid-addons`:

```yaml
global:
  postgresql:
    parameters:
      max_locks_per_transaction: "128"
```

For a CNPG `Cluster` you write yourself, the value must be a string:

```yaml
spec:
  postgresql:
    parameters:
      max_locks_per_transaction: "128"
```

For the `postgresql` resource of the Zalando operator the path is the same: `spec.postgresql.parameters`.

Don't edit the live resource only. Argo CD puts back what is in Git.
