# Garage

[Garage](https://garagehq.deuxfleurs.fr) is S3-compatible object storage for small clusters. The chart starts three
nodes and keeps three copies of each object.

## Install

[Add the Argo CD app](../Readme.md#add-an-app). Create a Secret named `garage-credentials` with the
keys `rpcSecret` (64 hex characters) and `adminToken`. Make each value with:

```bash
openssl rand -hex 32
```

## Configuration

```yaml
garage:
  garage:
    secret:
      create: false
      name: garage-credentials
  persistence:
    meta:
      size: 1Gi
    data:
      size: 100Gi
  clusterConfig:
    enabled: true
    buckets:
      - name: backups
    keys:
      my-app:
        secretName: garage-my-app
        keyId: access-key-id
        secretKey: secret-access-key
        buckets:
          - backups
```

The default data volume is only 1Gi. `clusterConfig.enabled` runs a job that sets up the cluster layout and the
buckets, and imports the access keys.

An app needs an access key. In the example it comes from the Secret `garage-my-app`, where `keyId` and `secretKey` are
the names of the keys in the Secret. The ID is `GK` followed by 24 hex characters, and the secret is 64 hex characters.

Without `clusterConfig.enabled` you do all of this with the `garage` command. Garage stores nothing until a layout
exists.

Apps in the cluster use the `garage` Service on port 3900, with the region `garage`. To reach it from outside, set
`ingress.s3.api`.

## Check it works

```bash
kubectl exec -n <namespace> garage-0 -- /garage status
```
