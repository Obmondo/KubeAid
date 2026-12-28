# Redmine

[Redmine](https://www.redmine.org) is a project management and issue tracking app. This chart wraps the Bitnami chart.

## What KubeAid adds

A PostgreSQL database named `redmine-pgsql`, through the Zalando [`postgres-operator`](../postgres-operator/).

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

The top-level `postgresql` block is required, the chart doesn't render without it. Keep `enabled: false` for the two
databases of the Bitnami chart: they are on by default, and then Redmine connects to a host that doesn't exist.
The Service is a `LoadBalancer` by default.

## Backup

The logical backup is a nightly SQL dump. It is always on, also with `logicalBackup: false`. The operator decides
where it goes, see [logical backup](../postgres-operator/README.md#logical-backup). Attached files are in the `redmine`
volume. That volume isn't in the dump, so back it up with Velero.
