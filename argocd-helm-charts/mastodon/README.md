# Mastodon

[Mastodon](https://joinmastodon.org) is a social network server that federates with other servers.

## What KubeAid adds

- a CloudNativePG database, `mastodon-pgsql`
- a Redis instance, `mastodon-redis`

## Install

[Add the Argo CD app](../Readme.md#add-an-app). The `cloudnative-pg` and `redis-operator` charts must be
installed first. [Seal a Secret](../Readme.md#3-add-secrets-if-the-app-needs-any) named `mastodon-secrets` in the
namespace `mastodon`, with the keys `SECRET_KEY_BASE`, `OTP_SECRET`, `VAPID_PRIVATE_KEY`, `VAPID_PUBLIC_KEY`,
`ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY`, `ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY` and
`ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT`.

Mastodon also reads the key `redis-password` from a Secret named `mastodon-redis`, which nothing creates. The Redis
here has no password, so seal one with an empty value:

```bash
mkdir -p k8s/<cluster>/sealed-secrets/mastodon
kubectl create secret generic mastodon-redis --namespace mastodon \
  --from-literal=redis-password= --dry-run=client -o yaml |
  kubeseal --controller-namespace sealed-secrets --controller-name sealed-secrets-controller \
    --format yaml > k8s/<cluster>/sealed-secrets/mastodon/mastodon-redis.yaml
```

Two jobs set up and migrate the database. Argo CD runs them before it creates the database, so the first sync would
wait forever. Turn them off for the first sync, with the `hooks` in the example below. Mastodon's pods fail until the
database has its tables. When `mastodon-pgsql` is ready, remove `hooks` and sync again.

After that, set `mastodon.mastodon.hooks.dbPrepare.enabled: false` and keep it. Otherwise Argo CD runs that job before
every sync. At an upgrade it would then also run the migrations that must wait until the new version is up.

## Configuration

Mastodon's own settings go under `mastodon.mastodon`:

```yaml
mastodon:
  mastodon:
    hooks:                # only for the first sync
      dbPrepare:
        enabled: false
      dbMigrate:
        enabled: false
    local_domain: social.example.com
    secrets:
      existingSecret: mastodon-secrets
    s3:
      enabled: false
    smtp:
      server: smtp.example.com
      from_address: mastodon@example.com
      existingSecret: mastodon-smtp
  ingress:
    annotations:
      kubernetes.io/ingress.class: traefik
      cert-manager.io/cluster-issuer: letsencrypt-prod
    hosts:
      - host: social.example.com
        paths:
          - path: /
    tls:
      - secretName: mastodon-tls
        hosts:
          - social.example.com
```

Choose `local_domain` before the first start. It's part of every account name and can't be changed later. The SMTP
Secret has the keys `login` and `password`.

With `s3.enabled: false`, uploads go to the volume `mastodon-system`, which the web and Sidekiq pods share. It is
`ReadWriteOnce`, so these pods must run on the same node. To spread them, use S3, or set
`mastodon.mastodon.persistence.system.accessMode` and `mastodon.mastodon.persistence.assets.accessMode` to
`ReadWriteMany` before the first sync. For S3, `s3.existingSecret` names a Secret with the keys `AWS_ACCESS_KEY_ID` and
`AWS_SECRET_ACCESS_KEY`.
