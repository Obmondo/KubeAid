# Pixelfed

[Pixelfed](https://pixelfed.org) is a photo sharing server that federates with other servers.

## What KubeAid adds

- a CloudNativePG database, `pixelfed-pgsql`
- a Redis instance, `pixelfed-redis`

## Install

[Add the Argo CD app](../Readme.md#add-an-app). The `cloudnative-pg` and `redis-operator` charts must be
installed first. Create two Secrets:

| Secret | Keys |
| --- | --- |
| `pixelfed-app` | `key`: the Laravel app key, 32 characters |
| `pixelfed-mail` | `host`, `port`, `username`, `password` of your SMTP server |

## Configuration

```yaml
global:
  postgresql:
    database: pixelfed
    owner: pixelfed
pixelfed:
  pixelfed:
    app:
      url: https://photos.example.com
      domain: photos.example.com
      existingSecret: pixelfed-app
      existingSecretKey: key
    mail:
      from_address: pixelfed@example.com
      existingSecret: pixelfed-mail
      existingSecretKeys:
        host: host
        port: port
        username: username
        password: password
  externalDatabase:
    existingSecretKeys:
      host: host
      port: port
      username: username
      database: dbname
  externalValkey:
    existingSecretKeys:
      port: port
  ingress:
    className: traefik
    annotations:
      cert-manager.io/cluster-issuer: letsencrypt-prod
    hosts:
      - host: photos.example.com
        paths:
          - path: /
            pathType: ImplementationSpecific
    tls:
      - secretName: pixelfed-tls
        hosts:
          - photos.example.com
```

Without the key names under `externalDatabase` and `externalValkey`, the pod refers to Secrets that don't exist. With a
mail Secret, the chart ignores `mail.host` and `mail.port`, so they have to be in the Secret.

Set `database` and `owner`: the app expects `pixelfed`, but the database is named `app` without them. Registration is
closed by default (`pixelfed.pixelfed.open_registration`).

Photos are in the `pixelfed` volume. Database backups are off. `enabled: true` isn't enough to turn them on, they also
need a bucket, a schedule and credentials. Set every value listed for
[CloudNativePG](../cloudnative-pg/readme.md#physical-backups-with-kubeaid-addons).
