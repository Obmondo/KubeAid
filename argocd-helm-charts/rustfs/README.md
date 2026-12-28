# RustFS

[RustFS](https://rustfs.com) is S3-compatible object storage. The chart starts four replicas,
each on its own node, so it needs four nodes.

## What KubeAid adds

An optional CronJob, `backupCleanup`, that deletes objects older than `retentionDays` from the buckets you list.

## Install

[Add the Argo CD app](../Readme.md#add-an-app). Create a Secret with the keys `RUSTFS_ACCESS_KEY` and
`RUSTFS_SECRET_KEY`. The chart doesn't render without credentials.

## Configuration

```yaml
rustfs:
  secret:
    existingSecret: rustfs-credentials
  storageclass:
    name: local-path
    dataStorageSize: 100Gi
    logStorageSize: 1Gi
  ingress:
    className: traefik
    annotations:
      cert-manager.io/cluster-issuer: letsencrypt-prod
    tls:
      enabled: true
      certManager:
        enabled: true
    hosts:
      - host: s3.example.com
        paths:
          - path: /
            pathType: Prefix
            servicePort: endpoint
backupCleanup:
  enabled: true
  retentionDays: 30
  buckets:
    - database-backups
```

Set the volume sizes before you install: the default is 256Mi, and the size in a StatefulSet can't be changed later.
Each replica has four data volumes, so `dataStorageSize: 100Gi` takes 1600Gi in total.

> [!WARNING]
> The cleanup deletes by age, and Velero still needs old objects. Give Velero a bucket of its own and don't list it.
> If it shares a listed bucket, add its top-level folder to `backupCleanup.keepOnlyLatestVersion`, without a slash:
> `velero`, not `velero/`. With the slash nothing matches, and the cleanup deletes backups that you still need.

Apps in the cluster use `http://<release>-svc.<namespace>.svc.cluster.local:9000`.
