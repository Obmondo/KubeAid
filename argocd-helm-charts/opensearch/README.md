# OpenSearch

[OpenSearch](https://opensearch.org) stores logs and makes them searchable. In KubeAid it runs either as the storage of
[Graylog](../graylog/README.md), or on its own with [OpenSearch Dashboards](../opensearch-dashboards/README.md), a fork
of Kibana. [Monitoring](../../docs/monitoring.md#logs) compares the log stacks.

## Install

[Add the Argo CD app](../Readme.md). For Graylog, use the namespace `graylog`: the backup jobs and the network policies
in this chart only work there. The policies are off by default and need Calico. Turn them on with
`networkpolicies: true`.

Before the first sync, give the user `admin` a password. Without one the first start fails, because OpenSearch 2.12 and
later refuses to set up its demo certificates. The password needs an upper case letter, a lower case letter and a digit.
Put it in a Secret and pass it in:

```bash
kubectl create secret generic opensearch-admin -n graylog --dry-run=client -o yaml \
  --from-literal=OPENSEARCH_INITIAL_ADMIN_PASSWORD="$(pwgen 24 1)"
```

```yaml
opensearch:
  replicas: 3
  opensearchJavaOpts: "-Xms2g -Xmx2g"
  resources:
    requests:
      cpu: 1000m
      memory: 4Gi
    limits:
      memory: 6Gi
  persistence:
    size: 100Gi
  envFrom:
    - secretRef:
        name: opensearch-admin
  extraEnvs:
    - name: plugins.security.ssl.http.enabled
      value: "false"
```

OpenSearch then asks for a login on port 9200, over plain HTTP. Graylog needs it that way: the demo certificate is only
valid for `localhost` and `node-0.example.com`, and Graylog refuses it. If only OpenSearch Dashboards
uses this OpenSearch, leave `extraEnvs` out. Port 9200 then serves HTTPS with the demo certificate.

> [!WARNING]
> Over plain HTTP, logs and passwords cross the cluster network unencrypted. The private keys of the demo certificates,
> which the nodes still use between themselves, are public. Don't let anything outside the cluster reach ports 9200 and
> 9300, and use your own certificates and `opensearch.securityConfig` where other people share the cluster.

For Graylog, [create the user `graylog`](#setting-users-and-passwords) when the pods run.

Set resources under `opensearch.resources`. The `resources` key at the top level of `values.yaml` does nothing.
Leave `serviceMonitor.enabled` off: Kubernetes rejects the ServiceMonitor that this chart makes.

The image tag is pinned, because each Graylog version only supports OpenSearch up to a certain version. If your cluster
already runs a newer OpenSearch, set `opensearch.image.tag` yourself. OpenSearch can't be downgraded.

### Running the commands on this page

Run them in an OpenSearch pod. They use this address:

```bash
kubectl exec -it opensearch-cluster-master-0 -n graylog -- bash
OS='http://localhost:9200'         # https:// if TLS is on
curl -sk -u admin "$OS/_cluster/health?pretty"
```

`curl -u admin` asks for the password. Settings below are `persistent`, so they are still there after a restart. Each
procedure removes its own setting at the end.

## Setting users and passwords

This creates the user `graylog` with admin rights. Run it again to give the user another password:

```bash
curl -k -u admin -X PUT "$OS/_plugins/_security/api/internalusers/graylog" -H 'Content-Type: application/json' \
  -d '{"password": "<password>", "backend_roles": ["admin"]}'
```

Then change the password in everything that logs in, for example the Secret `graylog-es-svc` of Graylog.

The API can't change `admin` and `kibanaserver`, because they are reserved. The script `securityadmin.sh` can, but only
over HTTPS. If TLS is off, take `plugins.security.ssl.http.enabled` out of `extraEnvs` first and sync, and put it back
afterwards. Graylog can't connect in between and keeps new messages in its journal.

1. Make a hash in the pod, and copy it:

   ```bash
   cd /usr/share/opensearch/plugins/opensearch-security/tools
   bash hash.sh
   ```

2. Save the current security settings. The next step overwrites the users in OpenSearch with the ones in the file, so
   this is also where you see users that are missing from the file:

   ```bash
   CERTS=/usr/share/opensearch/config
   mkdir -p /tmp/security-backup
   bash securityadmin.sh -backup /tmp/security-backup -icl -nhnv \
     -cacert $CERTS/root-ca.pem -cert $CERTS/kirk.pem -key $CERTS/kirk-key.pem
   ```

3. Put the hash into `/tmp/security-backup/internal_users.yml`, and load only that file:

   ```bash
   bash securityadmin.sh -f /tmp/security-backup/internal_users.yml -t internalusers -icl -nhnv \
     -cacert $CERTS/root-ca.pem -cert $CERTS/kirk.pem -key $CERTS/kirk-key.pem
   ```

OpenSearch keeps the users in an index, so they survive a restart. The file in the pod doesn't. For the same reason,
changing the Secret `opensearch-admin` later doesn't change the password.

## Snapshot opensearch to s3

Two CronJobs can create and delete snapshots with [Curator](https://github.com/elastic/curator). They need a snapshot
repository in OpenSearch, which this chart doesn't create.

1. Install the S3 plugin, and give OpenSearch the S3 credentials in its keystore:

   ```yaml
   opensearch:
     plugins:
       enabled: true
       installList:
         - repository-s3
     keystore:
       - secretName: opensearch-s3-credentials
   ```

   The Secret `opensearch-s3-credentials` needs the keys `s3.client.default.access_key` and
   `s3.client.default.secret_key`.

2. Register the repository:

   ```bash
   curl -k -u admin -X PUT "$OS/_snapshot/ops-s3" -H 'Content-Type: application/json' \
     -d '{"type": "s3", "settings": {"bucket": "<bucket-name>"}}'
   ```

3. Create the Secret with Curator's login to OpenSearch. Copy [`examples/s3-backup.yaml`](./examples/s3-backup.yaml) to
   `k8s/<cluster-name>/sealed-secrets/graylog/s3-backup.yaml` in kubeaid-config, then seal the user name and password
   into it. The template in the example connects without TLS. For HTTPS, add `use_ssl: true` and
   `ssl_no_validate: true` under `client`.

   ```bash
   kubectl create secret generic s3-backup -n graylog --dry-run=client -o yaml \
     --from-literal=username=admin --from-literal=password=<password> \
     | kubeseal --controller-namespace sealed-secrets --controller-name sealed-secrets-controller -o yaml \
       --merge-into k8s/<cluster-name>/sealed-secrets/graylog/s3-backup.yaml
   ```

4. Turn on the jobs. `retention` and `labels` have no default and must be set. Set `image` too, because the default
   image is no longer on Docker Hub:

   ```yaml
   backup:
     enable: true
     image: ghcr.io/obmondo/opensearch-curator:v1.3.0
     repository: ops-s3      # the name from step 2, not the bucket
     retention: 30           # days
     secret: s3-backup
     labels:
       app.kubernetes.io/name: opensearch-curator
   ```

The jobs run in the namespace `graylog`, once a day. Change the times with `backup.backupSchedule` and
`backup.deleteSchedule`. Run one by hand and check that the snapshot has the state `SUCCESS`:

```bash
kubectl create job -n graylog --from=cronjob/opensearch-s3-snapshot-create opensearch-manual-backup-01
curl -sk -u admin "$OS/_snapshot/ops-s3/_all?pretty"      # in the pod
```

A snapshot of about 4 TB takes around an hour.

## Restore Instruction

Use this to rebuild a broken cluster from a snapshot. If the cluster still works and only some indices are gone,
skip to step 5.

> [!CAUTION]
> Step 3 deletes the volumes from the cluster. Do step 1 first, and check it. A PV with the reclaim policy `Delete`
> takes the data with it.

1. Keep the disks. Run this for every OpenSearch PV, and check that the column says `Retain`:

   ```bash
   kubectl patch pv <pv-name> -p '{"spec":{"persistentVolumeReclaimPolicy":"Retain"}}'
   kubectl get pv | grep opensearch-cluster-master
   ```

2. Check that the snapshot you want is in the bucket. List the snapshots as above if OpenSearch still answers, or
   look in the bucket.

3. Turn off auto-sync for the app, then delete the StatefulSet and its PVCs:

   ```bash
   kubectl delete sts opensearch-cluster-master -n graylog
   kubectl get pvc -n graylog | grep opensearch-cluster-master
   kubectl delete pvc <pvc-name> -n graylog
   ```

   The PVs are now `Released`, and a new PVC doesn't pick them up.

4. Sync the app. The new cluster starts empty. Register the repository again, as in
   [step 2 of the snapshot setup](#snapshot-opensearch-to-s3).

5. Restore everything but the security index, which would replace the users of the new cluster. An index that exists
   and is open can't be restored over, so delete or close it first.

   ```bash
   curl -k -u admin -X POST "$OS/_snapshot/ops-s3/<snapshot-name>/_restore?pretty" \
     -H 'Content-Type: application/json' -d '{
     "indices": "-.opendistro_security",
     "include_global_state": false
   }'
   ```

6. Compare the indices with what you expect in `$OS/_cat/indices?v`. With Graylog, recalculate the
   [index ranges](../graylog/README.md#troubleshooting). Delete the old PVs only when you no longer need them.

## Upgrade Instruction

1. Check which OpenSearch versions your Graylog supports.
2. Take a snapshot and check that it succeeded. A cluster can't be downgraded, only restored.
3. Follow [Upgrading OpenSearch](../graylog/README.md#3-upgrading-opensearch) in the Graylog README. It keeps logs from
   being lost during the restart.

The pods start in parallel, but an update replaces them one by one, starting with the highest number.

## Down sizing the cluster

This can take hours. Remove one pod at a time, always the one with the highest number, because the StatefulSet removes
that one first.

> [!WARNING]
> Check that the other nodes have room for the data, and that no index has more replicas than nodes will be left. If you
> lower `replicas` before the pod is empty, its shards are gone.

1. Move all shards away from the last pod, here the 12th:

   ```bash
   curl -k -u admin -X PUT "$OS/_cluster/settings" -H 'Content-Type: application/json' \
     -d '{"persistent": {"cluster.routing.allocation.exclude._name": "opensearch-cluster-master-11"}}'
   ```

2. Wait until the pod has no shards, `relocating_shards` is `0` and the status is `green`:

   ```bash
   curl -sk -u admin "$OS/_cat/shards" | grep opensearch-cluster-master-11
   curl -sk -u admin "$OS/_cluster/health?pretty"
   ```

3. Set `opensearch.replicas` to one less, here `11`, and sync. The other pods restart too, because the number of nodes
   is part of their settings.

4. When the cluster is green again, clear the exclusion:

   ```bash
   curl -k -u admin -X PUT "$OS/_cluster/settings" -H 'Content-Type: application/json' \
     -d '{"persistent": {"cluster.routing.allocation.exclude._name": null}}'
   ```

5. Delete the PVC of the removed pod.

## Shrink the volumes

Kubernetes can't shrink a volume. Empty one node at a time and give it a new, smaller volume. The cluster keeps running.

> [!WARNING]
> All data must fit on the smaller disks, and during the move on one node less. Never delete a PVC before its node has 0
> shards.

1. Turn off auto-sync for the app. Set the new `opensearch.persistence.size` in kubeaid-config and merge it.

2. The volume template of a StatefulSet can't change. Delete the StatefulSet without its pods, then sync, so that it is
   created again with the new size and takes over the running pods:

   ```bash
   kubectl delete sts opensearch-cluster-master -n graylog --cascade=orphan
   ```

3. Move all shards away from one node:

   ```bash
   curl -k -u admin -X PUT "$OS/_cluster/settings" -H 'Content-Type: application/json' \
     -d '{"persistent": {"cluster.routing.allocation.exclude._name": "opensearch-cluster-master-1"}}'
   ```

4. Wait until the column `shards` is `0` for this node:

   ```bash
   curl -sk -u admin "$OS/_cat/allocation?v"
   ```

5. Replace the volume. The PVC stays `Terminating` until its pod is gone, and the StatefulSet then makes both again:

   ```bash
   kubectl delete pvc opensearch-cluster-master-opensearch-cluster-master-1 -n graylog --wait=false
   kubectl delete pod opensearch-cluster-master-1 -n graylog
   kubectl get pvc -n graylog      # the new PVC has the new size
   ```

   If the pod stays `Pending` because its PVC doesn't exist, delete the pod once more.

6. Clear the exclusion, or the new volume stays empty:

   ```bash
   curl -k -u admin -X PUT "$OS/_cluster/settings" -H 'Content-Type: application/json' \
     -d '{"persistent": {"cluster.routing.allocation.exclude._name": null}}'
   ```

7. Wait for `green`, then repeat steps 3 to 6 for the next node. Turn auto-sync on again when all are done.

## Troubleshooting

### How to increase the ES index limit

Graylog logs this error when an index has too many different field names:

```text
index [graylog_2], type [_doc], id [938e8b50-2d32-11ec-b77c-0ad5e9494873], message [ElasticsearchException[Elasticsearch exception [type=illegal_argument_exception, reason=Limit of total fields [1000] has been exceeded]]]
```

Look at the current limit of the index, then raise it:

```bash
curl -sk -u admin "$OS/graylog_2/_settings?pretty"
curl -k -u admin -X PUT "$OS/graylog_2/_settings?pretty" -H 'Content-Type: application/json' \
  -d '{"index": {"mapping.total_fields.limit": 2000}}'
```

More fields use more memory. The setting only applies to this index, so the error can come back after Graylog rotates to
a new one. The lasting fix is to find the log source with the many fields, for example JSON logs with IDs as keys, and
to stop Graylog from extracting them.

### Argo CD shows the app as out of sync

The live ConfigMap, Service and PodDisruptionBudget can differ from Git without any effect on OpenSearch. Ignore those
fields in the Application:

```yaml
spec:
  ignoreDifferences:
    - group: ""
      kind: ConfigMap
      jsonPointers:
        - /data
    - group: ""
      kind: Service
      jsonPointers:
        - /spec
    - group: policy
      kind: PodDisruptionBudget
      jsonPointers:
        - /spec
```

[`examples/argocd-application-ignore-drift.yaml`](./examples/argocd-application-ignore-drift.yaml) is a full
Application. Argo CD then doesn't show real changes to these fields as out of sync either.

### Upgrade from an OpenSearch that Graylog installed

See [Coming from Graylog 5](../graylog/README.md#coming-from-graylog-5).
