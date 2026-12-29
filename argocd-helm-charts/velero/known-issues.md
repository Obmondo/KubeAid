# Known issues of Velero alerts

## VeleroUnsuccessfulBackup

The alert fires when a backup ends as `PartiallyFailed`. Look at the errors first:

```sh
velero backup logs <backup> | grep level=error
```

If every error says that a `VolumeSnapshotContent` was not found, as below, the backup is fine. Velero tried to back up
an old `VolumeSnapshot` whose content is gone. This is a [known problem](https://github.com/vmware-tanzu/velero/issues/5781)
in Velero. Any other error is a real one.

```text
NAME                                   STATUS            ERRORS   WARNINGS   CREATED                         EXPIRES   STORAGE LOCATION   SELECTOR
staging-6hrly-backup-20240319060020    PartiallyFailed   18       2          2024-03-19 11:30:20 +0530 IST   13d       default            <none>
staging-6hrly-backup-20240318180019    PartiallyFailed   21       2          2024-03-18 23:30:19 +0530 IST   13d       default            <none>
```

```text
time="2024-03-19T06:04:56Z" level=error msg="Error backing up item" backup=velero/staging-6hrly-backup-20240319060020 error="error executing custom action (groupResource=volumesnapshots.snapshot.storage.k8s.io, namespace=my-app, name=velero-redis-data-my-app-redis-replicas-0-w9bvn): rpc error: code = Unknown desc = error getting volume snapshot content from API: volumesnapshotcontents.snapshot.storage.k8s.io \"snapcontent-098f49a8-ecda-435b-aad9-7e71f8006036\" not found" error.file="/go/src/github.com/vmware-tanzu/velero/pkg/backup/item_backupper.go:366" error.function="github.com/vmware-tanzu/velero/pkg/backup.(*itemBackupper).executeActions" logSource="pkg/backup/backup.go:448" name=velero-redis-data-my-app-redis-replicas-0-w9bvn
```

To get rid of the error, find the leftover snapshot by the name in the message and
[delete it](README.md#snapshots-stay-after-the-backup-is-deleted).

The label `velero.io/exclude-from-backup: "true"` on the snapshot didn't help: manual backups then left it out, but
[scheduled ones still failed](https://github.com/vmware-tanzu/velero/issues/5507).
