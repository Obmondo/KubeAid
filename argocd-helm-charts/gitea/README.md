# Gitea

[Gitea](https://about.gitea.com) is a Git server with issues, pull requests and CI.

## What KubeAid adds

- a CloudNativePG database, `gitea-pgsql`
- a Redis cluster, `<release>-redis-cluster`, with its settings under `redisCluster`. Gitea keeps its cache in memory
  until you point it to Redis, as in the example

## Install

[Add the Argo CD app](../Readme.md#add-an-app). The `cloudnative-pg` and `redis-operator` charts must be
installed first. Create a Secret named `gitea-admin` with the keys `username` and `password`.

## Configuration

The default environment points at a database named `gitea-staging`. For a release named `gitea`, set the whole list:

```yaml
gitea:
  gitea:
    admin:
      existingSecret: gitea-admin
      email: admin@example.com
      passwordMode: initialOnlyNoReset
    config:
      server:
        DOMAIN: git.example.com
        ROOT_URL: https://git.example.com
      cache:
        ADAPTER: redis
        HOST: redis+cluster://gitea-redis-cluster-leader:6379/0
  deployment:
    env:
      - name: GITEA__database__DB_TYPE
        value: postgres
      - name: GITEA__database__HOST
        value: gitea-pgsql-rw:5432
      - name: GITEA__database__NAME
        value: giteadb
      - name: GITEA__database__USER
        value: giteadb
      - name: GITEA__database__PASSWD
        valueFrom:
          secretKeyRef:
            name: gitea-pgsql-app
            key: password
```

Always set the admin Secret. Without it the first admin gets the upstream chart's published password.
Without `passwordMode`, Gitea sets the admin's password back to the one in the Secret at every start.

Set `DOMAIN` as well as `ROOT_URL`. SSH clone addresses use it, and the chart's own value is `git.example.com`.

The Ingress is off (`gitea.ingress`).

Repositories are in the `gitea-shared-storage` volume. Database backups are off. `enabled: true` isn't enough to turn
them on, they also need a bucket and credentials. Set every value listed for
[CloudNativePG](../cloudnative-pg/readme.md#physical-backups-with-kubeaid-addons), `schedule` too: it has six
fields, the first is seconds, and the chart's own value runs every hour.
