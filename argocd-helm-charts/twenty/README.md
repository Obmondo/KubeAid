# Twenty

[Twenty](https://twenty.com) is a CRM.

## What KubeAid adds

- a CloudNativePG database, `twenty-pgsql`
- a Redis instance, `twenty-redis`

## Install

[Add the Argo CD app](../Readme.md#add-an-app). The `cloudnative-pg` and `redis-operator` charts must be
installed first. Create a Secret named `twenty-tokens` with a long random string in the key `accessToken`.

## Configuration

```yaml
twenty:
  secrets:
    tokens:
      create: false
      name: twenty-tokens
  server:
    ingress:
      className: traefik
      acme: false
      annotations:
        cert-manager.io/cluster-issuer: letsencrypt-prod
      hosts:
        - host: crm.example.com
          paths:
            - path: /
              pathType: Prefix
      tls:
        - secretName: twenty-tls
          hosts:
            - crm.example.com
```

Use your own token Secret. Otherwise the chart makes up a new token on every render, and Argo CD replaces it on each
sync.

To use a Redis of your own, set `externalRedis.enabled: false` at the top level and `twenty.redis.external.host`.
`externalRedis.storage` is the size of the Redis volume.

`acme: true` would ask for an issuer named `letsencrypt-prod`. The first host in `ingress.hosts` is also the app's
public URL.

Files are in the `twenty-twenty-server` volume. Database backups are off. `enabled: true` isn't enough to turn them on,
they also need a bucket, a schedule and credentials. Set every value listed for
[CloudNativePG](../cloudnative-pg/readme.md#physical-backups-with-kubeaid-addons).
