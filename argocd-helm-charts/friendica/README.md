# Friendica

[Friendica](https://friendi.ca) is a social network server that talks to other Fediverse servers.

## What KubeAid adds

A MariaDB database named `<release>-mariadb`, through the MariaDB operator. Its size, image and
resources are under `externalMariadb`.

## Install

[Add the Argo CD app](../Readme.md#add-an-app). The `mariadb-operator` chart must be installed first.
With the release name `friendica`, create the Secrets `friendica-mariadb-root` and `friendica-mariadb-user`, each with
the key `password`.

## Configuration

The chart doesn't connect the app to the database. Set the variables yourself:

```yaml
friendica:
  env:
    FRIENDICA_URL: https://social.example.com
    FRIENDICA_ADMIN_MAIL: admin@example.com
    MYSQL_HOST: friendica-mariadb
    MYSQL_DATABASE: friendica
    MYSQL_USER: friendica
    MYSQL_PASSWORD_FILE: /run/secrets/mariadb/password
  additionalVolumes:
    - name: mariadb-user
      secret:
        secretName: friendica-mariadb-user
  additionalVolumeMounts:
    - name: mariadb-user
      mountPath: /run/secrets/mariadb
      readOnly: true
  persistence:
    config:
      enabled: true
      accessMode: ReadWriteOnce
      size: 10Gi
```

Set all of these variables before the first start. If one is missing, Friendica shows its web installer to the first
visitor. The same happens if the first start is cut short, for example because the database isn't ready yet. So set
`friendica.replicas: 0` for the first sync. When the MariaDB resource `friendica-mariadb` is ready, remove it and sync
again.

If you see the installer anyway, delete the `config` volume and let the pod start again.

Don't put the password in `friendica.secret`. That would leave it readable in your kubeaid-config repository.

The chart doesn't run Friendica's
[background tasks](https://github.com/friendica/docker#background-tasks), which send and fetch posts. Add a container
that runs `cron.sh` under `friendica.additionalContainers`, with the same image, variables and `config` volume.

Ingress and persistence are off by default. Without persistence, `/var/www/html` is lost when the pod restarts.
