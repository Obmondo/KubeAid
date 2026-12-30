# Velero

[Velero](https://velero.io) backs up the objects of a Kubernetes cluster to a bucket and takes snapshots of its volumes.
For what else needs a backup, such as databases and the Sealed Secrets keys, see
[Backup and restore](../../docs/operations/backup-restore.md).

## What KubeAid adds

- Schedules for daily, weekly and six-hourly backups, and optional copies of them in a second bucket.
- The volumes of some databases are skipped. See [Volumes that Velero skips](#volumes-that-velero-skips).
- Only the storage plugins that the cluster's locations name are loaded, `aws` (any S3 store) and `azure`. For another
  provider, add its image under `velero.pluginImages`.

## Install

ClusterAid installs Velero on AWS and Azure if you set `cloud.disasterRecovery`.

> [!WARNING]
> Then add a `VolumeSnapshotClass`, as in the ClusterAid guide for
> [AWS](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/aws.md#disaster-recovery) or
> [Azure](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/azure.md#disaster-recovery). Without one, a backup that finds a
> volume ends as `PartiallyFailed`, and the data of the volume isn't in it. Don't set it in `values-velero.yaml`:
> bootstrap writes that file again.

On other clusters, follow the [general steps](../Readme.md) with namespace `velero`. You need:

- a bucket or blob container, and credentials that may read, write and delete in it
- a CSI driver with snapshot support, and the [snapshot controller](../snapshot-controller/README.md)
- a `VolumeSnapshotClass` for each CSI driver. The [rook-ceph](../rook-ceph/README.md) chart brings its own. For another
  driver, set one class in `volumeSnapshotClasses` here. If you need more, add them yourself, with the label
  `velero.io/csi-volumesnapshot-class: "true"`.

### Credentials on S3

Create a file `cloud`:

```ini
[default]
aws_access_key_id = <access key>
aws_secret_access_key = <secret key>
```

Create a Secret from it, [seal it](../sealed-secrets/README.md) and commit it:

```sh
kubectl create secret generic cloud-credentials -n velero --from-file=cloud --dry-run=client -o yaml |
  kubeseal --controller-namespace sealed-secrets --controller-name sealed-secrets-controller \
    --format yaml > cloud-credentials.yaml
```

On AWS you can use an IAM role instead. Set `velero.credentials.useSecret: false`, as in
[values-aws.yaml](examples/values-aws.yaml). That file also turns on `networkpolicies`, which are Calico resources.
Remove that line on a cluster with Cilium.

### Credentials on Azure

ClusterAid uses workload identity (`useAAD: true` on the storage location), so there is no password to keep. If you
can't, create a service principal that may only touch the resource group, and create a new one before it expires:

```sh
az ad sp create-for-rbac --role Contributor \
  --scopes /subscriptions/<subscription-id>/resourceGroups/<resource-group> --years 1 --output json
```

The file `cloud` is then:

```ini
AZURE_SUBSCRIPTION_ID=<subscription-id>
AZURE_TENANT_ID=<tenant>
AZURE_CLIENT_ID=<appId>
AZURE_CLIENT_SECRET=<password>
AZURE_RESOURCE_GROUP=<resource-group>
AZURE_CLOUD_NAME=AzurePublicCloud
```

Make the Secret from it with the command above.

## Configuration

```yaml
velero:
  credentials:
    existingSecret: cloud-credentials
  configuration:
    backupStorageLocation:
      - name: default
        provider: aws
        bucket: my-velero-backups
        config:
          region: eu-west-1
          s3ForcePathStyle: "true"        # for S3 stores other than AWS
          s3Url: https://s3.example.com   # for S3 stores other than AWS
    volumeSnapshotLocation:
      - name: default
        provider: aws
        config:
          region: eu-west-1

volumeSnapshotClasses:
  - name: velero-snapshots
    driver: ebs.csi.aws.com           # on Azure: disk.csi.azure.com
    deletionPolicy: Retain
```

| Schedule | Runs (UTC) | Kept | Switch |
| --- | --- | --- | --- |
| `daily-backup` | Monday to Saturday, 03:00 | 30 days (`schedule.dailyTTL`) | `schedule.daily`, on |
| `weekly-backup` | Sunday, 03:00 | 90 days (`schedule.weeklyTTL`) | `schedule.weekly`, on |
| `6hrly-backup` | 06:00, 12:00 and 18:00 | 14 days | `schedule.sixhourly`, off |

`schedule.dailyHour` moves the daily and weekly runs. `schedule.includedNamespaces` and `schedule.excludedResources`
limit what goes in.

### Volumes that Velero skips

`skipVolumePolicies` leaves out the data of these volumes, because a snapshot of a running database is a poor backup.
Their Kubernetes objects are still in the backup. The other backup exists only if you set it up:

| Skipped volumes | Other backup |
| --- | --- |
| CloudNativePG | [Physical backups and dumps](../cloudnative-pg/readme.md) |
| MongoDB, the replica set `mongodb-replica-set` of Graylog | [Dumps](../mongodb-kubernetes/README.md#backup-and-restore) |
| OpenSearch | [Snapshots to S3](../opensearch/README.md#snapshot-opensearch-to-s3) |
| `Redis` and `RedisCluster` of the redis-operator | None |

To back up one of them with Velero after all, set its entry to null, for example
`skipVolumePolicies: {opensearch: null}`.

- PostgreSQL and MongoDB from [`kubeaid-addons`](../kubeaid-addons/README.md) are left out whatever you set here, volume
  claims included. They carry the label `velero.io/exclude-from-backup: "true"`.
- A `RedisReplication`, such as `global.redis` in `kubeaid-addons` creates, isn't skipped.
- RabbitMQ from the rabbitmq-operator isn't skipped either. The entry `rabbitmq` only matches volumes with the label
  `app: rabbitmq`, which the operator doesn't set. Save its definitions [by hand](../rabbitmq-operator/README.md#backup)
  as well.

### Keep a copy of the volumes in the bucket

> [!WARNING]
> By default, only the Kubernetes objects go to the bucket. The volume snapshots stay in the storage system they were
> taken from. If that is a Ceph cluster inside this Kubernetes cluster and you lose it, the snapshots are gone too.

These values make Velero copy the data of each snapshot to the bucket:

```yaml
velero:
  deployNodeAgent: true
  nodeAgent:                      # only on Azure with workload identity
    podLabels:
      azure.workload.identity/use: "true"
  configuration:
    defaultSnapshotMoveData: true
```

This runs a `node-agent` pod on every node, and backups take longer. More in
[Velero's docs](https://velero.io/docs/main/csi-snapshot-data-movement/).

### Copy the backups to a second bucket

Add a second entry to `backupStorageLocation`, and name it here:

```yaml
schedule:
  offsite:
    storageLocation: offsite
    daily: true
    weekly: true
```

The schedules `daily-backup-offsite` and `weekly-backup-offsite` run at 06:00 UTC (`schedule.offsite.hour`).

## Check it works

The commands on this page use the `velero` command line tool. If you don't have it, the pod does:

```sh
alias velero='kubectl -n velero exec deploy/velero -- /velero'
```

```sh
velero backup-location get     # Available
velero schedule get
velero backup get              # Completed
velero backup describe <backup> --details
```

Backups are named after the schedule and the time, such as `daily-backup-20260105030000`. `--details` lists the volumes.
Test a restore into another namespace now and then: a completed backup doesn't show that you can restore it.

## Triggering manual backups

With the settings of a schedule, for example before an upgrade:

```sh
velero backup create before-upgrade --from-schedule daily-backup
velero backup describe before-upgrade
```

Wait for the phase `Completed`.

## Restoring using existing backups

> [!CAUTION]
> Velero doesn't overwrite. It skips every object that already exists, and an existing volume keeps the data it has. To
> go back to older data in the same namespace, you have to delete the PersistentVolumeClaims first, and with them the
> current data. Restore into another namespace first, and look at the result. Never delete the claim of a database that
> [Velero skips](#volumes-that-velero-skips): its data isn't in the backup.

Restore next to the running application, into a new namespace:

```sh
velero restore create test-restore --from-backup <backup> \
  --include-namespaces <namespace> --namespace-mappings <namespace>:<namespace>-restored
```

The copy starts its pods too. If they send mail or write to outside systems, restore only the volumes and
their snapshots, with
`--include-resources persistentvolumeclaims,persistentvolumes,volumesnapshots.snapshot.storage.k8s.io,volumesnapshotcontents.snapshot.storage.k8s.io`.
If the StorageClass has `volumeBindingMode: WaitForFirstConsumer`, the claims stay `Pending` until a pod mounts them.

Restore a namespace that is gone, or go back to older data in it:

1. If the application syncs automatically in Argo CD, turn that off. Otherwise it creates new, empty volumes before
   Velero restores the old ones.
2. If the namespace still exists, back it up as it is now, and wait for `Completed`. Then delete the workloads that use
   the volumes, and after them the claims:

   ```sh
   velero backup create before-restore --include-namespaces <namespace>
   velero backup get before-restore
   kubectl -n <namespace> delete statefulset/<name> deployment/<name>
   kubectl -n <namespace> delete pvc <claim>
   ```

   While a StatefulSet exists, it replaces deleted claims with new, empty ones at once, and Velero skips those. Don't
   scale it to 0 instead: Velero restores the pods too, the StatefulSet deletes them again, and a restore that needs the
   pod never finishes. If an operator manages the workload, scale the operator to 0 first and start it again after the
   restore.

3. Restore. It creates the workloads again:

   ```sh
   velero restore create <name> --from-backup <backup> --include-namespaces <namespace>
   ```

4. Check the result. Warnings about objects that already exist are normal:

   ```sh
   velero restore describe <name> --details
   velero restore logs <name>
   kubectl -n <namespace> get pvc,pods
   ```

5. Sync the application in Argo CD. Turn automatic sync on again if you turned it off.

[Volumes that Velero skips](#volumes-that-velero-skips) come back empty. Restore those databases from
[their own backup](../../docs/operations/backup-restore.md).

## Upgrade

A new KubeAid version brings a new Velero and the matching plugins. If you set `velero.pluginImages` or
`velero.initContainers` yourself, pick versions from the compatibility tables of the
[AWS](https://github.com/velero-io/velero-plugin-for-aws#compatibility) and
[Azure](https://github.com/velero-io/velero-plugin-for-microsoft-azure#compatibility) plugins. The CSI plugin is
part of Velero itself since version 1.14, so remove it from your own list.

## Troubleshooting

Start with the log of the backup. [Known issues](known-issues.md) explains one `PartiallyFailed` that is harmless.

```sh
velero backup describe <backup> --details
velero backup logs <backup>
```

### Snapshots stay after the backup is deleted

A `VolumeSnapshot` can stay behind, and the snapshot in the storage system with it, which costs money in a cloud.
Look for old ones:

```sh
kubectl get volumesnapshots -A
kubectl get volumesnapshotcontents
```

If no backup needs a snapshot any more, let Kubernetes delete it in the storage system too:

```sh
kubectl patch volumesnapshotcontent <content> --type merge -p '{"spec":{"deletionPolicy":"Delete"}}'
kubectl -n <namespace> delete volumesnapshot <snapshot>
```

### Metrics of a deleted schedule stay

Velero [keeps publishing them](https://github.com/velero-io/velero/issues/1333) until it restarts. Do that when no
backup or restore is running:

```sh
kubectl -n velero rollout restart deploy/velero
```
