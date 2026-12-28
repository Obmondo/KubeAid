# Redmine

[Redmine](https://www.redmine.org) is a project management and issue tracking app. This chart wraps the Bitnami chart.

## What KubeAid adds

A PostgreSQL database named `redmine-pgsql`, through the Zalando [`postgres-operator`](../postgres-operator/).

The image comes from `bitnamilegacy`, because Bitnami removed it from its own repository. It is frozen and gets no
security fixes.

## Install

[Add the Argo CD app](../Readme.md#add-an-app). Install `postgres-operator` first, not `cloudnative-pg`.
Create a Secret with the admin password in the key `redmine-password`.

## Configuration

```yaml
postgresql:
  logicalBackup: true
redmine:
  postgresql:
    enabled: false
  mariadb:
    enabled: false
  service:
    type: ClusterIP
  existingSecret: redmine-admin
  redmineUsername: admin
  redmineEmail: admin@example.com
  ingress:
    enabled: true
    ingressClassName: traefik
    hostname: redmine.example.com
    tls: true
    annotations:
      cert-manager.io/cluster-issuer: letsencrypt-prod
```

Keep `enabled: false` for the two databases of the Bitnami chart: they are on by default, and then Redmine connects to
a host that doesn't exist. The Service is a `LoadBalancer` by default.

## Backup

The logical backup is a nightly SQL dump. It is always on, also with `logicalBackup: false`. Set the bucket in the
values of `postgres-operator`. The default, `my-bucket-url`, is only a placeholder:

```yaml
postgres-operator:
  configLogicalBackup:
    logical_backup_s3_bucket: my-postgres-backups
    logical_backup_s3_endpoint: https://s3.example.com
    logical_backup_s3_region: eu-west-1
    logical_backup_cronjob_environment_secret: <secret>   # AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY
```

This applies to every database of the operator. The Secret must be in the namespace of each database. For Redmine
that is the app's own. Where it's missing, the operator makes no backup job. Uploads ask for server-side encryption
with `AES256`. If your store doesn't support that, set `logical_backup_s3_sse: ""` too.

Attached files are in the `redmine` volume. That volume isn't in the dump, so back it up with Velero.
