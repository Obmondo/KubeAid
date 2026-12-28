# Nextcloud

[Nextcloud](https://nextcloud.com) is a server for files, calendars and contacts.

## What KubeAid adds

- a CloudNativePG database, `nextcloud-pgsql`
- a Redis instance, `nextcloud-redis`

## Install

[Add the Argo CD app](../Readme.md#add-an-app). The `cloudnative-pg` and `redis-operator` charts must be
installed first. Create a Secret named `nextcloud-admin` with the keys `nextcloud-username` and `nextcloud-password`.

## Configuration

```yaml
nextcloud:
  nextcloud:
    host: cloud.example.com
  phpClientHttpsFix:
    enabled: true
  persistence:
    size: 100Gi
  ingress:
    enabled: true
    className: traefik
    annotations:
      cert-manager.io/cluster-issuer: letsencrypt-prod
    tls:
      - secretName: nextcloud-tls
        hosts:
          - cloud.example.com
```

`nextcloud.nextcloud.host` is also the only trusted domain, so Nextcloud refuses requests for other names. The first
start can take several minutes.

The bundled Redis has its settings in the top-level key `externalRedis`. To use your own Redis, set
`externalRedis.enabled: false` and put its address in `nextcloud.externalRedis.host`.

To edit documents in the browser, add [Collabora Online](../collabora-online/).

## Backup

Back up the database and the `nextcloud-nextcloud` volume together. Database backups are off. `enabled: true` isn't
enough to turn them on, they also need a bucket, a schedule and credentials. Set every value listed for
[CloudNativePG](../cloudnative-pg/readme.md#physical-backups-with-kubeaid-addons).
