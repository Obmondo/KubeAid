# kubeaid-addons

Shared building blocks for the application charts in KubeAid: Cilium network policies, and databases and message brokers
created through their operators. An application chart includes `kubeaid-addons` as a subchart and turns on what it needs
with values, instead of carrying its own templates.

## How it fits together

<!-- markdownlint-disable MD033 -->
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="./docs/images/kubeaid-addons-overview-dark.svg" />
  <img alt="kubeaid-addons overview. The kubeaid-addons chart in the KubeAid repo holds a default-deny template and the
    per-app network policy templates. Inside the Kubernetes cluster, in namespace argocd, two kinds of Argo CD app pull
    the chart over git. The standalone kubeaid-addons app renders one default-deny policy in each namespace listed in
    defaultDeny.namespaces: once per namespace, never per app. Each application's own Argo CD app includes
    kubeaid-addons as a subchart through the charts/kubeaid-addons symlink and renders only its own targeted
    CiliumNetworkPolicy, when global.netpol.enabled and the component's own netpol flag are set. Namespaces team-a and
    team-b each get one default-deny, and every app gets its own policy."
    src="./docs/images/kubeaid-addons-overview.svg" />
</picture>
<!-- markdownlint-enable MD033 -->

The chart is used in two ways:

- As a subchart of each application. It then renders that application's own network policy, database, and so on.
- As one Argo CD app of its own per cluster. It then renders the default-deny policy, once for each namespace you list.

An application can't render the default-deny policy by accident, because `defaultDeny` is outside `global`. With one
default-deny per namespace, you can always tell which policy dropped a packet.

## What does this chart do?

Everything is off until you turn it on. Keys that are missing are treated as off.

| Feature | Kind | Turn on with | Docs |
|---|---|---|---|
| Default-deny policy per namespace | `CiliumNetworkPolicy` | `defaultDeny.enabled` | [Setup 1](#1-standalone-argocd-app-default-deny) |
| Network policy per application | `CiliumNetworkPolicy` | `global.netpol.enabled` and `global.<component>.netpol` | [network-policies](charts/network-policies/README.md) |
| PostgreSQL, physical backups | `Cluster`, `ObjectStore`, `ScheduledBackup`, `PodMonitor` | `global.postgresql.enabled`, `global.postgresql.backups.enabled` | [cloudnative-pg](../cloudnative-pg/readme.md) |
| PostgreSQL logical backup | `CronJob` | `global.postgresql.logicalbackup.enabled` | [Logical backups](../cloudnative-pg/readme.md#logical-backups) |
| MongoDB replica set | `MongoDBCommunity` | `global.mongodb.enabled` | [mongodb](charts/mongodb/README.md) |
| MongoDB logical backup | `CronJob` | `global.mongodb.logicalbackup.enabled` | [mongodb](charts/mongodb/README.md) |
| MariaDB, its databases, users and grants | `MariaDB`, `Database`, `User`, `Grant`, `PhysicalBackup` | `global.mariadb.enabled` | [mariadb](charts/mariadb/README.md) |
| MariaDB logical backup | `Backup` | `global.mariadb.backup.enabled` | [mariadb](charts/mariadb/README.md) |
| RabbitMQ cluster | `RabbitmqCluster` | `global.rabbitmq.enabled` | [rabbitmq-operator](../rabbitmq-operator/README.md) |
| Redis primary with replicas, watched by Sentinel | `RedisReplication`, `RedisSentinel` | `global.redis.enabled` | [redis](docs/redis.md) |
| Probes for the blackbox exporter | `Probe` | `global.blackbox.enabled` | [values.yaml](values.yaml) |
| Certificates from a self-signed issuer | `Issuer`, `Certificate` | an entry in `global.tlsChains` | [values.yaml](values.yaml) |
| Priority classes | `PriorityClass` | `global.priorityClass.enabled` | [values.yaml](values.yaml) |
| Pod disruption budgets | `PodDisruptionBudget` | `global.podDisruptionBudget.enabled` | [values.yaml](values.yaml) |

The chart only creates custom resources, so the operators must already run in the cluster:
[`cloudnative-pg`](../cloudnative-pg/readme.md), [`mongodb-kubernetes`](../mongodb-kubernetes/README.md),
[`mariadb-operator`](../mariadb-operator/README.md), [`rabbitmq-operator`](../rabbitmq-operator/README.md) or
[`redis-operator`](../redis-operator/README.md) for what you use, cert-manager for `tlsChains` and MongoDB TLS, and
Cilium for every network policy.

Settings for your cluster belong in the values files in your kubeaid-config repository, not in this chart.

## Setup

### 1. Standalone ArgoCD app (default-deny)

Create one Argo CD app per cluster:

```yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: kubeaid-addons
  namespace: argocd
spec:
  destination:
    server: https://kubernetes.default.svc
    namespace: kubeaid-addons
  project: kubeaid
  sources:
    - repoURL: https://github.com/Obmondo/KubeAid.git
      path: argocd-helm-charts/kubeaid-addons
      targetRevision: <kubeaid-version>
      helm:
        valueFiles:
          - $values/k8s/<cluster>/argocd-apps/values-kubeaid-addons.yaml
    - repoURL: <your-kubeaid-config-url>
      targetRevision: HEAD
      ref: values
  syncPolicy:
    syncOptions:
      - ApplyOutOfSyncOnly=true
      - CreateNamespace=true
```

Its values file holds only the default-deny configuration:

```yaml
defaultDeny:
  enabled: true
  namespaces:
    my-app: {}             # every pod in the namespace
    another-app:
      excludedPods:        # pods with one of these labels keep unrestricted access
        - app.kubernetes.io/name: legacy-worker
```

> [!WARNING]
> From this sync on, pods in the namespace can only do DNS lookups. Turn on the policies of the applications in it
> first, and check that the namespace has no pods without a policy.

See what is dropped with `cilium-dbg monitor --type drop` in the Cilium pod on the application's node, or in Hubble.

### 2. As a subchart dependency (component netpols + infra)

Many charts already include `kubeaid-addons`: look for `kubeaid-addons` in their `Chart.yaml`. Their own `values.yaml`
sets `instanceName`. In your kubeaid-config, add only what you want to change, under `global`, and leave the name alone.

To add it to another chart in this repository, put it in the chart's `Chart.yaml`:

```yaml
dependencies:
  - name: my-app
    version: x.y.z
    repository: https://charts.example.com

  - name: kubeaid-addons
    version: ">=1.0.0"
    repository: file://../kubeaid-addons
```

Keep the range. Helm takes `kubeaid-addons` from this repository, and with an exact version it refuses to update your
chart as soon as the `kubeaid-addons` version changes.

Then add a symlink to the chart:

```bash
ln -s ../../kubeaid-addons argocd-helm-charts/my-app/charts/kubeaid-addons
git add argocd-helm-charts/my-app/charts/kubeaid-addons
```

Argo CD follows the symlink, so changes in `kubeaid-addons` need no repackaging. Without it, Argo CD builds the
dependency from `Chart.lock`, which holds an exact version.

Then turn on what the application needs, at the top level of the new chart's `values.yaml`. Helm passes everything under
`global` to the subchart.

> [!CAUTION]
> Choose `instanceName`, `database` and `owner` before the first sync, and never change them after it. With
> `instanceName: my-app` the `Cluster` is called `my-app-pgsql`. Another name creates a second, empty database, and a
> sync with prune deletes the real one. MariaDB, MongoDB, RabbitMQ and Redis are named after `instanceName` too.
> Don't copy this example into the values of an application that already has a database.

```yaml
global:
  netpol:
    enabled: true
    releaseName: my-app

  postgresql:
    enabled: true
    instanceName: my-app      # creates the Cluster my-app-pgsql
    database: my-app
    owner: my-app
    imageName: ghcr.io/cloudnative-pg/postgresql:18.7-system-trixie
    size: 10Gi
    netpol: true
    cnpg:
      namespace: cnpg-operator   # where the CNPG operator runs, cloudnative-pg by default
    clients:                     # pods that may connect on port 5432
      - labels:
          app.kubernetes.io/instance: my-app
          app.kubernetes.io/component: backend
```

The application then connects to `my-app-pgsql-rw` with the credentials in the Secret `my-app-pgsql-app`.

Pin `imageName`. If it is empty, CNPG picks its default image when the cluster is created and never changes it again, so
you get no minor upgrades. See
[PostgreSQL image and minor version upgrades](../cloudnative-pg/readme.md#postgresql-image-and-minor-version-upgrades).

Check what a values file renders, without a cluster:

```bash
helm template my-app argocd-helm-charts/my-app -f values-my-app.yaml
```

### 3. From outside this repository (OCI)

A chart in another repository can't use the symlink. Every KubeAid release publishes `kubeaid-addons` to
`oci://ghcr.io/obmondo/charts`, with the version from its [`Chart.yaml`](Chart.yaml):

```yaml
dependencies:
  - name: kubeaid-addons
    version: "<version>"
    repository: oci://ghcr.io/obmondo/charts
```

Run `helm dependency update` and commit `charts/*.tgz` and `Chart.lock`. Argo CD then needs no access to the registry to
render the chart. The values are the same as above.

## Backup folders

Every database backs up to its own folder in the bucket:

```text
<bucket>/<engine>/<namespace>/<instanceName>/logical_backups/   dumps
<bucket>/<engine>/<namespace>/<instanceName>/revision-N/        point in time, PostgreSQL only
```

`<engine>` is `cnpg`, `mariadb` or `mongodb`. The namespace keeps apart two apps with the same `instanceName`,
and the `instanceName` keeps apart two databases in one namespace.

Use one bucket per cluster. The path has no cluster name, so two clusters that share a bucket would mix their
backups.

The chart sets the folder for dumps. For point-in-time backups, set it yourself:
`global.postgresql.backups.destinationPath: s3://<bucket>/cnpg/<namespace>/<instanceName>`. The chart adds `revision-N`.

### Why the namespace is in the path

Kubernetes keeps an instance name unique only within its namespace, so two apps can both call their database `mariadb`.
Without the namespace, both would write to `mariadb/mariadb/`. In a shared folder:

- A restore can load the wrong data. A dump's file name has a time but not the app, so the newest dump may belong to
  the other app.
- Cleanup can delete the other app's dumps. It removes old files by age, whoever wrote them.
- A failed backup can go unnoticed. The backup exporter sees the other app's fresh dump and raises no alert.
- `clusteraid cluster recover` won't restore the dumps, because it can't tell whose they are.

The engine, namespace and instance name together are unique in a cluster, and the chart fills in the namespace itself.

What it doesn't solve:

- Moving an app to another namespace changes its folder. Its old dumps stay in the old one.
- Clusters are not kept apart. That still takes one bucket per cluster.

### Upgrading from a chart older than 1.9.0

Dumps move to the new folders. For each database with dumps:

1. If your values set the old folder, remove that setting, so that the chart uses the new one:
   `global.postgresql.logicalbackup.s3bucketscopesuffix`, `global.mariadb.backup.s3.prefix`,
   `global.mongodb.logicalbackup.s3backuppath` or `global.mongodb.logicalbackup.azbackuppath`.
2. Upgrade, and run the backup job once right away.
3. Check that the dump is in the new folder. Until it is, `clusteraid cluster recover` would bring the database back
   empty.
4. Delete the old dumps. Nothing reads them or cleans them up any more.

| Database | Old folder |
|---|---|
| PostgreSQL | `cnpg/<instanceName>/logical_backups/` (`cnpg/logicalbackup/logical_backups/` before 1.8.0) |
| MariaDB | `mariadb/<instanceName>/` |
| MongoDB on S3 | the top level of the bucket |
| MongoDB on Azure | `mongodb-backup/graylog-mongodb/` |

Delete only the dump files. If a namespace has the same name as an instance, the new folder is inside the old one. Old
folders could be shared, so first check that every app that used one has a new dump.

Don't change `destinationPath` for a running database. Its existing point-in-time backups stay in the old folder,
where a restore no longer looks.

## Adding a new operator resource type

1. Add `templates/<resource>.yaml`, wrapped in `{{- if ((.Values.global).<type>).enabled }}` so that missing keys render
   nothing.
2. Add the keys to `values.yaml`, off by default, with `# --` comments.
3. Raise `version` in `Chart.yaml`. A version that is already published is not published again.
4. Add a test in `tests/` and run the tests:

   ```bash
   docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp \
     -v "$PWD/argocd-helm-charts:/apps" helmunittest/helm-unittest:latest kubeaid-addons
   ```

5. Write its page: `charts/<subchart>/README.md` for a subchart, else `docs/<type>.md`. Link it from the table in
   [What does this chart do?](#what-does-this-chart-do)

To add a network policy, see [network-policies](charts/network-policies/README.md).
