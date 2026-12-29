# Qdrant

[Qdrant](https://qdrant.tech/) is a vector database. It stores vectors with a JSON payload, and finds the ones nearest to
a query, with filters on the payload.

## Install

[Add the Argo CD app](../Readme.md) with a block storage class and API keys, as below. Clients connect to port 6333 for
HTTP or 6334 for gRPC.

KubeAid turns off the usage statistics that Qdrant sends to its makers (`qdrant.config.telemetry_disabled`).

### Storage

Qdrant needs a block volume. It doesn't work on a network file system such as NFS or CephFS, nor on object storage. Use
a class such as zfs-localpv or Ceph RBD:

```yaml
qdrant:
  persistence:
    storageClassName: rook-ceph-block
    size: 20Gi
```

### API keys

> [!WARNING]
> Without a key, everything that reaches the Service can read and change all data.

Put the keys in a SealedSecret `qdrant-api-key`, and pass them in as environment variables:

```yaml
qdrant:
  env:
    - name: QDRANT__SERVICE__API_KEY
      valueFrom:
        secretKeyRef:
          name: qdrant-api-key
          key: api-key
    - name: QDRANT__SERVICE__READ_ONLY_API_KEY
      valueFrom:
        secretKeyRef:
          name: qdrant-api-key
          key: read-only-api-key
```

Don't use the chart's own `apiKey` and `readOnlyApiKey`. They look up the existing Secret while Helm renders, and Argo CD
renders without access to the cluster. With `true`, each sync makes a new key. With `valueFrom`, the key is empty.

Restart the pod after you change a key. To scrape `/metrics`, put the key in
`qdrant.metrics.serviceMonitor.authorization` too.

## Snapshots

By default, snapshots are written to a temporary directory in the pod and are gone after a restart. Send them to a
bucket instead, for example in [`rustfs`](../rustfs/README.md):

```yaml
qdrant:
  config:
    storage:
      snapshots_config:
        snapshots_storage: s3
        s3_config:
          bucket: qdrant-snapshots
          region: eu-west-1
          endpoint_url: https://s3.example.com
  env:
    - name: QDRANT__STORAGE__SNAPSHOTS_CONFIG__S3_CONFIG__ACCESS_KEY
      valueFrom:
        secretKeyRef:
          name: qdrant-snapshots-s3
          key: access-key
    - name: QDRANT__STORAGE__SNAPSHOTS_CONFIG__S3_CONFIG__SECRET_KEY
      valueFrom:
        secretKeyRef:
          name: qdrant-snapshots-s3
          key: secret-key
```

`qdrant.env` is a list. If you also set the API keys, put all four entries in the same list.

Create a snapshot and restore it before you rely on this. Qdrant's docs don't say if it uses path-style addresses for the
bucket, and they describe a restore from a URL, a file or an upload, but not directly from the bucket.

To keep snapshots on a volume of the pod, set `qdrant.snapshotPersistence.enabled` instead.
