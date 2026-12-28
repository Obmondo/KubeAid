# Funkwhale

[Funkwhale](https://www.funkwhale.audio) is a music and podcast server that can share its library with other servers.

## What KubeAid adds

- a CloudNativePG database, `funkwhale-pgsql`
- a Redis instance, `funkwhale-redis`, with its settings under `externalRedis`

## Install

[Add the Argo CD app](../Readme.md#add-an-app). The `cloudnative-pg` and `redis-operator` charts must be
installed first. Create a Secret named `funkwhale-django` with a long random string in the key `DJANGO_SECRET_KEY`.

> [!WARNING]
> The API container stops right after it starts. The `funkwhale/api:2.0.18` image has no start command, and the chart
> has no value to set one. You need your own image that adds it.

Build this image and push it to a registry your nodes can pull from without a login:

```dockerfile
FROM funkwhale/api:2.0.18
CMD ["sh", "-c", "/entrypoint.sh collectstatic && exec /entrypoint.sh gunicorn"]
```

Set `funkwhale.migrate.enable: false` for the first sync. The migration job runs before everything else in a sync, so
the first time its database and settings don't exist yet and the sync waits forever. When the `funkwhale-pgsql` cluster
is ready, remove the setting and sync again. That creates the tables.

## Configuration

```yaml
funkwhale:
  djangoSecret: unused
  api:
    image:
      registry: registry.example.com/funkwhale
      tag: 2.0.18-start
  extraEnvVars:
    - name: DJANGO_SECRET_KEY
      valueFrom:
        secretKeyRef:
          name: funkwhale-django
          key: DJANGO_SECRET_KEY
  persistence:
    accessMode: ReadWriteMany
    storageClass: ceph-filesystem
  ingress:
    host: music.example.com
    annotations:
      cert-manager.io/cluster-issuer: letsencrypt-prod
    tls:
      - secretName: funkwhale-tls
        hosts:
          - music.example.com
```

`api.image` is the image you built, here `registry.example.com/funkwhale/api:2.0.18-start`.

Funkwhale uses the key from the Secret. `djangoSecret` still needs a fixed value: if it's empty, Argo CD renders a new
one each time and restarts the pods.

Music files are in the `funkwhale` volume, which the app and its worker share. By default it is `ReadWriteOnce`. If they
then run on different nodes, one of them can't start. Choose a storage class that supports `ReadWriteMany` before the
first sync. On a cluster with one node, leave `persistence` out.

Database backups are off. `enabled: true` isn't enough to turn them on, they
also need a bucket, a schedule and credentials. Set every value listed for
[CloudNativePG](../cloudnative-pg/readme.md#physical-backups-with-kubeaid-addons).
