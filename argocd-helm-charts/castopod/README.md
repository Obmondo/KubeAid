# Castopod

[Castopod](https://castopod.org) is a podcast hosting server with ActivityPub support.

## What KubeAid adds

- a MariaDB database, through the MariaDB operator
- a Redis instance, through the Redis operator

## Install

[Add the Argo CD app](../Readme.md#add-an-app). The `mariadb-operator` and `redis-operator` charts must
be installed first. Use the release name `castopod`, because the app looks for its Redis and its media volume under that
name. Create these Secrets:

| Secret | Keys |
| --- | --- |
| `castopod-mariadb-root` | `password` |
| `castopod-mariadb-user` | `password` |
| `castopod-secrets` | `mariadb-password` (same as `castopod-mariadb-user`), `redis-password` (empty) |

The Redis has no password, but the pod doesn't start if the key `redis-password` is missing.

## Configuration

```yaml
castopod:
  env:
    CP_BASEURL: https://podcast.example.com
    CP_ANALYTICS_SALT: "<random-string>"
  ingress:
    className: traefik
    annotations:
      cert-manager.io/cluster-issuer: letsencrypt-prod
    hosts:
      - host: podcast.example.com
        paths:
          - path: /
            pathType: Prefix
    tls:
      - secretName: castopod-tls
        hosts:
          - podcast.example.com
```

Set `CP_ANALYTICS_SALT` before the first start. Without it the chart uses a fixed value.

> [!CAUTION]
> Uploaded media isn't stored on a volume by default, so it's lost when the pod restarts.

To keep it, turn on the volume `castopod-media`. It needs a storage class that supports `ReadWriteMany`. Add this under
`castopod` in the example above:

```yaml
  persistence:
    enabled: true
    storageClass: ceph-filesystem
    size: 50Gi
```

The upstream chart then renders a claim with the same name, so Argo CD warns about a repeated resource.

The sizes of the database and Redis volumes are in `externalMariadb.storage.size` (10Gi) and `externalRedis.storage`
(2Gi). The chart makes no database backups.
