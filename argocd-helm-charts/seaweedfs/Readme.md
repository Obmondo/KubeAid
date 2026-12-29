# SeaweedFS

[SeaweedFS](https://github.com/seaweedfs/seaweedfs) is a distributed file store with an S3-compatible API. Use it when
applications in the cluster need object storage and no cloud bucket is available.

Add the Application as described in [Applications](../Readme.md). ClusterAid doesn't install it. The examples here use
the namespace `seaweedfs`.

> [!WARNING]
> By default the data is stored in directories on the nodes (`/ssd` and `/storage`), not in PersistentVolumes. Decide
> where it should go before you store anything.

## Add S3 users

The users and their permissions are in one JSON file, which SeaweedFS reads from a Secret. Turn the S3 API and its
authentication on:

```yaml
seaweedfs:
  s3:
    enabled: true
    enableAuth: true
    existingConfigSecret: seaweedfs-s3-config
```

Write the file `s3-config.json`:

```json
{
  "identities": [
    {
      "name": "my-app",
      "credentials": [
        {
          "accessKey": "<access-key>",
          "secretKey": "<secret-key>"
        }
      ],
      "actions": [
        "Read:my-bucket",
        "Write:my-bucket",
        "List:my-bucket",
        "Tagging:my-bucket"
      ]
    }
  ]
}
```

Seal it and commit the result to `k8s/<cluster>/sealed-secrets/seaweedfs/`:

```sh
kubectl create secret generic seaweedfs-s3-config --namespace seaweedfs --dry-run=client \
  --from-file=seaweedfs_s3_config=s3-config.json -o yaml \
| kubeseal --controller-name sealed-secrets-controller --controller-namespace sealed-secrets -o yaml \
> seaweedfs-s3-config.yaml
```

Keep `s3-config.json` in your password store, not in Git. You need the whole file again to add the next user, because the
sealed one can't be read back.
