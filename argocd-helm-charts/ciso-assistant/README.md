# CISO Assistant

[CISO Assistant](https://github.com/intuitem/ciso-assistant-community) is an open source tool for governance, risk and
compliance work. For what you do with it once it runs, see the [guide](../../docs/guides/ciso-assistant.md).

## What KubeAid adds

A PostgreSQL cluster (`ciso-assistant-pgsql`) run by [CloudNativePG](../cloudnative-pg/readme.md), and a database dump
CronJob that you can turn on.

## Install

Follow the [general steps](../Readme.md) with namespace `ciso-assistant`. The CloudNativePG operator must be in the
cluster.

> [!CAUTION]
> Set the values below before the first sync. Without `databaseType: externalPgsql` under the `ciso-assistant` key, the
> app keeps its data in SQLite in a temporary directory, and everything is gone when the pod restarts.

Create the key that Django signs sessions with, and [seal it](../sealed-secrets/README.md):

```sh
kubectl create secret generic ciso-assistant-django -n ciso-assistant \
  --from-literal=django-secret-key="$(openssl rand -hex 32)" --dry-run=client -o yaml
```

## Configuration

```yaml
ciso-assistant:
  global:
    domain: ciso.example.com
    tls: true
  backend:
    config:
      emailAdmin: admin@example.com
      databaseType: externalPgsql
      djangoExistingSecretKey: ciso-assistant-django
    persistence:
      sqlite:
        enabled: true          # the task queue needs it, also with PostgreSQL
      localStorage:
        enabled: true          # uploaded evidence files
  externalPgsql:
    host: ciso-assistant-pgsql-rw
    user: ciso-assistant
    database: ciso-assistant
    existingSecret: ciso-assistant-pgsql-app
  ingress:
    enabled: true
    ingressClassName: traefik
    annotations:
      cert-manager.io/cluster-issuer: letsencrypt-prod
    tls:
      enabled: true
      existingSecret: ciso-assistant-tls

global:
  postgresql:
    database: ciso-assistant
    owner: ciso-assistant
```

### Email

CISO Assistant sends invitations and password resets by email. The default server is `smtp.server.local:25`, which
doesn't exist, so without this setting the emails are lost without an error in the UI:

```yaml
ciso-assistant:
  backend:
    config:
      smtp:
        host: mail.system        # the mail chart in the namespace system, or your own server
        port: 587
        useTls: false            # true if the server wants STARTTLS
        defaultFrom: no-reply@example.com
        # username: ciso-assistant
        # existingSecret: ciso-assistant-smtp    # key: email-primary-password
```

To test it, [add a user](../../docs/guides/ciso-assistant.md#add-people) and look for the email. Errors are in the log:

```sh
kubectl logs -n ciso-assistant deploy/ciso-assistant-backend -c backend | grep -iE 'mail|smtp'
```

## Create the first administrator

At the first start, the app creates an administrator with the address in `emailAdmin`, without a password. Set one:

```sh
kubectl exec -it -n ciso-assistant deploy/ciso-assistant-backend -c backend -- \
  poetry run python manage.py changepassword admin@example.com
```

To create an administrator with another address, use `createsuperuser` in place of `changepassword <address>`. It asks
for the address and a password.

## Troubleshooting

If an administrator lost the password, set a new one with `changepassword` as above.

To see which administrators exist, open a Django shell with `poetry run python manage.py shell` in the same container:

```python
from iam.models import User
for u in User.objects.filter(is_superuser=True):
    print(u.email, u.is_active, u.date_joined)
```

## Backup

Backups are off by default. Turn on `global.postgresql.logicalbackup` or `global.postgresql.backups` for the database,
as described for [CloudNativePG](../cloudnative-pg/readme.md). For `backups`, set `schedule` too. It has six fields, the
first is seconds, so `0 0 2 * * *` is 02:00. The chart's own value runs every hour.

The uploaded files are on the backend's volume, which only a volume backup such as [Velero](../velero/README.md) covers.
