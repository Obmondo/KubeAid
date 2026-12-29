# Graylog

[Graylog](https://graylog.org) collects logs, makes them searchable, and can process and alert on them. Pick it when you
want log management with streams, pipelines and access rules. [Monitoring](../../docs/monitoring.md#logs) compares it
with the other log stacks in KubeAid.

Graylog stores the logs in OpenSearch and its own configuration in MongoDB. It only handles logs. Metrics stay in
[Prometheus](../../docs/kubeaid/prometheus-configuration.md), which can scrape Graylog itself through a ServiceMonitor.

## Install

Install these first, in this order:

1. [`mongodb-kubernetes`](../mongodb-kubernetes/README.md), the MongoDB operator. It must watch the namespace `graylog`,
   which it doesn't do by default.
2. [`opensearch`](../opensearch/README.md), in the namespace `graylog`.

Then create the three Secrets below in `graylog`, and [add the Argo CD app](../Readme.md). Add each Secret to
kubeaid-config as a SealedSecret.

### Initial admin secret setup

```sh
pwgen 20 1 | tr -d '\n' > graylog-password
sha256sum < graylog-password | cut -d' ' -f1 | tr -d '\n' > graylog-sha2
kubectl create secret generic graylog -n graylog --dry-run=client -o yaml \
  --from-file=graylog-password-secret=./graylog-password \
  --from-file=graylog-password-sha2=./graylog-sha2 \
  | kubeseal --controller-name sealed-secrets-controller --controller-namespace sealed-secrets -o yaml \
  > graylog.yaml
rm graylog-password graylog-sha2
```

Older clusters may run the sealed-secrets controller in the namespace `system`, see the
[sealed-secrets README](../sealed-secrets/README.md#a-note-on-the-controller-namespace).

Tell the chart to use this Secret. Otherwise it renders its own Secret with a random password, and Argo CD makes a new
one on every render:

```yaml
graylog:
  graylog:
    existingRootSecret: graylog
```

- `graylog-password-secret` encrypts passwords and keys that Graylog stores in MongoDB. Never change it on a running
  Graylog, and keep a copy with your MongoDB backups.
- `graylog-password-sha2` is the hash of the password of the user `admin`. The commands above use the same value for
  both, so the admin password is in `graylog-password-secret`.

To change only the admin password, replace `graylog-password-sha2` with the hash of the new password, then restart
Graylog:

```sh
echo -n "Enter Password: " && head -1 </dev/stdin | tr -d '\n' | sha256sum | cut -d" " -f1
```

### Connecting MongoDB

The chart creates the MongoDB replica set `mongodb-replica-set` through [`kubeaid-addons`](../kubeaid-addons/README.md),
with a database `graylog` and a user `graylog-user`. You supply the user's password:

```bash
kubectl create secret generic graylog-user-password -n graylog --dry-run=client \
  --from-literal=password="$(pwgen 24 1)" -o yaml
```

The operator writes the connection string to the Secret `mongodb-replica-set-graylog-graylog-user`, where Graylog reads
it. It looks like this:

```text
mongodb://graylog-user:<password>@mongodb-replica-set-0.mongodb-replica-set-svc.graylog.svc.cluster.local:27017/graylog?replicaSet=mongodb-replica-set&ssl=false
```

The user has the roles `readWrite` and `dbAdmin`. Graylog 7.2 needs `dbAdmin`: at startup it runs `collMod` on
`cluster_events`, which fails with `Unauthorized` without it. Helm replaces lists instead of merging them, so if you
override `global.mongodb.users`, repeat the whole user with both roles. `userAdminAnyDatabase` is not a replacement, it
can't create indexes.

### OpenSearch address

Use the user `graylog` that you [created in OpenSearch](../opensearch/README.md#setting-users-and-passwords). Its
password becomes part of a URL, so keep it to letters and digits:

```bash
kubectl create secret generic graylog-es-svc -n graylog --dry-run=client \
  --from-literal=url='http://graylog:<password>@opensearch-cluster-master:9200' -o yaml
```

The address starts with `http://`, because the install example in
[the OpenSearch README](../opensearch/README.md#install) turns TLS off. Graylog refuses OpenSearch's demo certificate,
and its log then says `Certificate chain validation failed for server trust`.

### Keep OpenSearch from creating the deflector index

`graylog_deflector` is an alias that points to the index Graylog writes to. OpenSearch creates missing indexes by
itself. If the cluster has a hiccup while Graylog rotates the index, a log message can make OpenSearch create a real
index with that name. Graylog can then no longer write anything.

Forbid it once, from an OpenSearch pod:

```bash
curl -X PUT "http://localhost:9200/_cluster/settings" -H 'Content-Type: application/json' -d'
{
  "persistent": {
    "action.auto_create_index": "-*deflector*,+*"
  }
}
'
```

The `curl` commands for OpenSearch on this page leave out the login. Add `-u graylog`, and `curl` asks for the password.

## Configuration

```yaml
graylog:
  graylog:
    existingRootSecret: graylog
    replicas: 2
    persistence:
      size: 50Gi
    journal:
      deleteBeforeStart: false
    ingress:
      enabled: true
      annotations:
        cert-manager.io/cluster-issuer: letsencrypt-prod
      hosts:
        - graylog.example.com
      tls:
        - secretName: graylog-tls
          hosts:
            - graylog.example.com
    input:
      tcp:
        service:
          type: ClusterIP
        ports:
          - name: beats
            port: 5044

global:
  mongodb:
    dataVolume:
      size: 10Gi
```

> [!WARNING]
> KubeAid sets `graylog.graylog.journal.deleteBeforeStart` to `true`. Graylog then deletes its journal each time a pod
> starts, and with it every message it has received but not yet written to OpenSearch. This helps when a corrupt journal
> stops Graylog from starting. For normal operation set it to `false`.

`global.mongodb` takes everything in [MongoDB](../kubeaid-addons/charts/mongodb/README.md). `global.graylog.netpol`,
`global.mongodb.netpol` and `global.netpol.enabled` turn on the
[network policies](../kubeaid-addons/charts/network-policies/README.md).

## First login

```sh
kubectl port-forward -n graylog svc/graylog 9091:9000
kubectl get secret graylog -n graylog -o jsonpath='{.data.graylog-password-secret}' | base64 -d
```

Open <http://localhost:9091> and log in as `admin`. The port-forward also works when the ingress is behind single
sign-on.

### Beats input

An input tells Graylog to listen on a port. The port also has to be in `graylog.graylog.input` in the values.

1. Go to **System > Inputs**.
2. Select **Beats** and click **Launch new input**.
3. Set the title to `Beats` and the port to `5044`, and turn on **Do not add Beats type as prefix**.
4. Click **Save**.

### Index and log retention configuration

1. Go to **System > Indices** and click **Edit** next to "Default index set".
2. Under **Index Rotation Configuration**, select **Index Time** and the period `P1D`.
3. Under **Index Retention Configuration**, select **Delete Index** and set the maximum number of indices, for example
   `180` to keep 180 days.

To rotate the index now instead of at night, run this in the Graylog pod:

```sh
curl -u admin:<password> -XPOST http://127.0.0.1:9000/api/system/deflector/cycle -H 'X-Requested-By: localhost'
```

### Login through Keycloak

Graylog can trust a user name that the ingress puts in a header, for example Traefik with
[`traefik-forward-auth`](../traefik-forward-auth).

> [!CAUTION]
> Graylog believes anyone who can send this header. Turn it on only when the ingress sets the header itself, and when no
> other pod can reach port 9000.

1. Tell Graylog which addresses may send the header. By default there are none, and it ignores the header. Traefik's
   address is in the pod network of your cluster, `10.244.0.0/16` in clusters from ClusterAid. Check it with
   `kubectl get pods -n traefik -o wide`:

   ```yaml
   graylog:
     graylog:
       trustedProxies: 10.244.0.0/16
   ```

2. Go to **System > Authentication > Authenticators** and click **Edit Authenticators**. Turn on **Enable single sign-on
   via HTTP header**, set **Username header** to `X-Forwarded-User` and click **Update Config**.

   ![Trusted Header Authentication turned on, with the user name header X-Forwarded-User](./static/auth.png)

3. Create the user in Graylog. **Username** must be the email address the user has in Keycloak, because that is what
   the header contains.

   ![The form for a new Graylog user](./static/user.png)

## Upgrade Instruction

> [!CAUTION]
> Upgrade Graylog one minor version at a time (6.3, 7.0, 7.1, 7.2) and MongoDB one major version at a time (5.0, 6.0,
> 7.0), each at its latest patch. Skipping a version can break Graylog's database migrations. Check every step against
> the compatibility matrix in
> [Graylog's upgrade guide](https://go2docs.graylog.org/current/upgrading_graylog/upgrading_graylog.html).

Tested path: Graylog 6.3.1 to 7.2.1, MongoDB 5.0.14 to 7.0.45 and OpenSearch 2.19.2 to 3.7.0. Go in the order below, one
version per sync, and check the pods and logs after each sync. From a Graylog 5.x, read
[Coming from Graylog 5](#coming-from-graylog-5) too.

### Before you start

- Back up MongoDB. With `global.mongodb.logicalbackup.enabled`, run the backup job:

  ```bash
  kubectl create job --from=cronjob/mongodb-replica-set-backup manual-backup -n graylog
  ```

- Set `graylog.graylog.journal.deleteBeforeStart` to `false` and sync, see [Configuration](#configuration). Otherwise
  every restart below throws away the messages that wait in the journal.

- Set the PVs to `Retain` and check that no PVC is already being deleted. A PVC deleted while its pod runs stays
  `Terminating` until the next restart. The upgrade restart then finishes the delete, and the pod comes back on an
  empty disk. With the default `Delete` policy, the old disk is gone too.

  ```bash
  kubectl -n graylog get pvc -o jsonpath='{range .items[*]}{.spec.volumeName}{"\n"}{end}' \
    | xargs -I{} kubectl patch pv {} -p '{"spec":{"persistentVolumeReclaimPolicy":"Retain"}}'
  kubectl -n graylog get pvc -o custom-columns=NAME:.metadata.name,DELETING:.metadata.deletionTimestamp   # DELETING must be <none>
  ```

### 1. Upgrading MongoDB

Graylog 7.0 needs MongoDB 7.0 or newer, so MongoDB goes first.

- Set `global.mongodb.version` to the latest patch of the next major version, without a suffix such as `-ubi8`. Sync,
  and wait until every member runs it.
- Raise `featureCompatibilityVersion` to the new major version before the next step. The operator keeps the old
  value after an upgrade, and this chart doesn't set it:

  ```bash
  kubectl -n graylog patch mongodbcommunity mongodb-replica-set --type merge -p '{"spec":{"featureCompatibilityVersion":"6.0"}}'
  ```

- If the operator can't update the StatefulSets because a field is immutable, delete them without their pods. The
  operator creates them again, and the volumes stay:

  ```bash
  kubectl delete statefulset mongodb-replica-set mongodb-replica-set-arb -n graylog --cascade=orphan
  ```

### 2. Upgrading Graylog

Pin `graylog.graylog.image.tag` to the latest patch of the next minor version, then sync.

- 7.0: only the leader, `graylog-0`, runs the database migrations, but the StatefulSet updates the highest pod first.
  With TCP inputs, a follower on 7.0 fails with `Couldn't deserialize value (encrypted_value and salt must be strings
  and cannot be missing)` until the leader has migrated. Move the leader to 7.0, then delete any follower that still
  fails:

  ```bash
  # Without an explicit partition, the StatefulSet recreates graylog-0 on the old version.
  kubectl -n graylog patch sts graylog --type merge -p '{"spec":{"updateStrategy":{"rollingUpdate":{"partition":0}}}}'
  kubectl -n graylog delete pod graylog-0
  ```

- 7.1 ends all sessions, so everyone has to log in again.
- 7.2 needs the `dbAdmin` role on the `graylog` database (see [Connecting MongoDB](#connecting-mongodb)).

### 3. Upgrading OpenSearch

OpenSearch goes last. Graylog 7.2 supports OpenSearch up to 3.7.x, so the opensearch chart pins 3.7.0
(`opensearch.image.tag`). A cluster that already runs a newer version must set its own tag, because OpenSearch
can't be downgraded.

With `backup.enable` set in the opensearch values, take a snapshot first:

```bash
kubectl create job --from=cronjob/opensearch-s3-snapshot-create manual-snapshot -n graylog
```

1. Check that `deleteBeforeStart` is `false`. The messages of the next steps only exist in the journal.
2. Pause message processing on every Graylog node (**System > Nodes > More actions**). Messages then wait in the
   journal instead of failing to index while OpenSearch restarts.
3. From an OpenSearch pod, restrict shard allocation to primaries and flush. Add your login, as in
   [the OpenSearch README](../opensearch/README.md#running-the-commands-on-this-page):

   ```bash
   curl -X PUT localhost:9200/_cluster/settings -H 'Content-Type: application/json' -d '{"persistent":{"cluster.routing.allocation.enable":"primaries"}}'
   curl -X POST localhost:9200/_flush
   ```

4. Sync the opensearch application and wait until every pod runs the new version. During a major upgrade, a node
   still on the old version drops out of the cluster until it's upgraded. This is expected.
5. Turn allocation on again, then restart Graylog. Graylog has to be restarted after a major OpenSearch upgrade, and the
   restart also resumes processing:

   ```bash
   curl -X PUT localhost:9200/_cluster/settings -H 'Content-Type: application/json' -d '{"persistent":{"cluster.routing.allocation.enable":null}}'
   kubectl -n graylog rollout restart sts/graylog
   ```

### Coming from Graylog 5

Tested path: Graylog 5.2.6, 6.3.13, 7.0.8, 7.1.2 with MongoDB 5.0.14, 6.0.16, 7.0.11 and OpenSearch 2.19.2. Move Graylog
to the last 6.x first, then follow the steps above. Three things can go wrong on the way.

Graylog 6.3 keeps crashing with a Jackson deserialization error. An old input has a field that Graylog 6.3 can't read,
for example an empty `tls_key_password` that was stored unencrypted. Back up MongoDB, open a shell on the primary with
`kubectl exec -it <mongodb-primary-pod> -n graylog -c mongod -- mongosh "<connection string>"`, and remove the field:

```javascript
use graylog;
db.inputs.find().pretty();
db.inputs.updateOne(
  { _id: ObjectId("<INPUT_ID>") },
  { $unset: { "configuration.<FIELD_NAME>": "" } }
);
```

Then restart Graylog.

OpenSearch loses its label. This applies if OpenSearch was installed by the Graylog chart itself and not by the
`opensearch` chart. The Graylog chart 3.x changes the pods' `app.kubernetes.io/instance` label from `graylog` to
`opensearch`, and the Service no longer finds the old pods. Keep the old name and label:

```yaml
graylog:
  opensearch:
    fullnameOverride: opensearch-cluster-master
    labels:
      app.kubernetes.io/instance: graylog
```

That OpenSearch also gets `plugins.security.disabled: true` from the new chart. If yours has users and passwords today,
set `graylog.opensearch.extraEnvs` yourself before you sync.

Argo CD can't sync the OpenSearch StatefulSet, because its volume claim templates are immutable. Delete it without its
pods, then sync:

```bash
kubectl delete statefulset opensearch-cluster-master -n graylog --cascade=orphan
```

Keep "Prune" off while resources move between charts.

Older notes, for the step to Graylog 6.0, are in [upgrading.md](./upgrading.md).

## Backup and Restore (source -> target migration runbook)

This moves Graylog's configuration (streams, dashboards, inputs, pipelines, users) from one cluster to another through a
MongoDB dump. It doesn't move the logs: the target OpenSearch stays empty. Tested with Graylog 6.3.1, MongoDB 5.0.14 and
OpenSearch 2.19.2 on both sides.

For the daily backup, set `global.mongodb.logicalbackup`, see
[Backup](../mongodb-kubernetes/README.md#backup-and-restore). To restore one of its files, turn off auto-sync for the
Graylog app, rename the file to `graylog-mongo-dump.tgz`, and start at step 3.

### 1) Prepare the target

Install the same versions of Graylog, MongoDB and OpenSearch on the target as on the source. See what the source runs:

```bash
kubectl --context <source-context> -n graylog get pods -o jsonpath='{range .items[*]}{.metadata.name}{" => "}{range .spec.containers[*]}{.image}{" "}{end}{"\n"}{end}'
```

Copy the values of `graylog-password-secret` and `graylog-password-sha2` in the Secret `graylog` from the source to the
target. The dump has values that are encrypted with `graylog-password-secret`. With another value, Graylog fails with
`Invalid password_secret! Failed to decrypt values from MongoDB`.

Turn off auto-sync for the Graylog app on the target. Otherwise Argo CD starts Graylog again in the middle of the
restore.

### 2) Create MongoDB dump on source

```bash
CTX_SOURCE='<source-context>'
NS='graylog'
URI="$(kubectl --context "$CTX_SOURCE" -n "$NS" get secret mongodb-replica-set-graylog-graylog-user -o jsonpath='{.data.connectionString\.standard}' | base64 -d)"

kubectl --context "$CTX_SOURCE" -n "$NS" exec mongodb-replica-set-0 -c mongod -- \
  env HOME=/tmp sh -c "mongodump --uri='$URI' --db graylog --excludeCollection=index_failures --out /tmp/graylog-dump"
kubectl --context "$CTX_SOURCE" -n "$NS" exec mongodb-replica-set-0 -c mongod -- \
  tar czf /tmp/graylog-mongo-dump.tgz -C /tmp graylog-dump
kubectl --context "$CTX_SOURCE" -n "$NS" cp -c mongod mongodb-replica-set-0:/tmp/graylog-mongo-dump.tgz ./graylog-mongo-dump.tgz
```

`index_failures` is left out because the pod ran out of memory with it. Graylog doesn't need it.

Compare the size or a checksum of the file with the one in the pod. `kubectl cp` can cut a file short without an error.

### 3) Restore dump on target

> [!CAUTION]
> `mongorestore --drop` replaces the collections on the target with the ones from the dump. Check that `CTX_TARGET` is
> the target.

```bash
CTX_TARGET='<target-context>'
NS='graylog'
DUMP='graylog-dump/graylog'     # for a file from the daily backup: backup/dump/graylog
URI="$(kubectl --context "$CTX_TARGET" -n "$NS" get secret mongodb-replica-set-graylog-graylog-user -o jsonpath='{.data.connectionString\.standard}' | base64 -d)"

kubectl --context "$CTX_TARGET" -n "$NS" scale statefulset graylog --replicas=0
kubectl --context "$CTX_TARGET" -n "$NS" cp -c mongod ./graylog-mongo-dump.tgz mongodb-replica-set-0:/tmp/graylog-mongo-dump.tgz
kubectl --context "$CTX_TARGET" -n "$NS" exec mongodb-replica-set-0 -c mongod -- \
  sh -c "mkdir -p /tmp/restore && tar xzf /tmp/graylog-mongo-dump.tgz -C /tmp/restore"
kubectl --context "$CTX_TARGET" -n "$NS" exec mongodb-replica-set-0 -c mongod -- \
  env HOME=/tmp mongorestore --uri "$URI" --drop "/tmp/restore/$DUMP"
kubectl --context "$CTX_TARGET" -n "$NS" scale statefulset graylog --replicas=<replicas>
```

### 4) Check

- You can log in on the target.
- The number of `streams`, `dashboards`, `event_definitions`, `pipeline_processor_rules`,
  `pipeline_processor_pipelines` and `inputs` is the same as on the source.
- Old logs are missing. That is expected.

Then turn auto-sync on again.

If you have to reset a user's password in MongoDB, keep the format the other users have. In this migration it was
`{bcrypt}<hash>{salt}<hash-prefix>`, and a plain `$2a$...` or `{bcrypt}$2a$...` made the login fail.

## Troubleshooting

| Problem | Fix |
|---|---|
| Old logs are missing after an upgrade | Go to **System > Indices**, open the index set and choose **Maintenance > Recalculate index ranges**. For several index sets, wait for one to finish before the next |
| Graylog doesn't start because of a corrupt journal | Set `journal.deleteBeforeStart: true` for one start. Messages in the journal are lost |
| `Limit of total fields [1000] has been exceeded` | See [index limit](../opensearch/README.md#how-to-increase-the-es-index-limit) |
| Errors after a MongoDB downgrade from 5.x to 4.x | MongoDB can't be downgraded this way, see [this issue](https://github.com/Graylog2/graylog2-server/issues/13999) |
