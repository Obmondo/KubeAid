# kubeaid-addons

A Helm chart for managing firewall rules and common operator configurations per namespace - network policies,
database instances, message brokers, and any other shared infrastructure primitive. The idea is
simple: anything that is "common infrastructure" (CNPG, RabbitMQ, MariaDB, MongoDB, etc.) lives
here rather than being scattered across individual application charts.

## How it fits together

<!-- markdownlint-disable MD033 -->
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="./docs/images/kubeaid-addons-overview-dark.svg">
  <img alt="kubeaid-addons overview. The kubeaid-addons chart in the KubeAid repo holds a default-deny template and the
    per-app network policy templates. Inside the Kubernetes cluster, in namespace argocd, two kinds of Argo CD app pull
    the chart over git. The standalone kubeaid-addons app renders one default-deny policy in each namespace listed in
    defaultDeny.namespaces: once per namespace, never per app. Each application's own Argo CD app includes
    kubeaid-addons as a subchart through the charts/kubeaid-addons symlink and renders only its own targeted
    CiliumNetworkPolicy, when global.netpol.enabled and the component's own netpol flag are set. Namespaces team-a and
    team-b each get one default-deny, and every app gets its own policy."
    src="./docs/images/kubeaid-addons-overview.svg">
</picture>
<!-- markdownlint-enable MD033 -->

`kubeaid-addons` renders two kinds of network policy, and they are deliberately kept apart:

- **Network policies** - one targeted `CiliumNetworkPolicy` per app (arrows labelled "renders its own policy").
  Each app only gets the rules it needs.
- **Default-deny** - rendered **exactly once per namespace, never per app** (arrows labelled "renders default-deny"),
  by the standalone `kubeaid-addons` Argo CD app (see [Setup](#1-standalone-argocd-app-default-deny)).

Keeping default-deny in one place avoids the pile-up of overlapping per-team policies in a shared namespace, where
nobody can tell which rule dropped a packet.

## What does this chart do?

| Feature | Kind | Guard | Docs |
|---|---|---|---|
| Namespace-wide default-deny network policy | `CiliumNetworkPolicy` | `defaultDeny.enabled` | [Setup §1](#1-standalone-argocd-app-default-deny) |
| Per-component Cilium network policies | `CiliumNetworkPolicy` | `global.netpol.enabled` + component flag | [network-policies](charts/network-policies/README.md) |
| CNPG PostgreSQL cluster + scheduled backup | `Cluster`, `ScheduledBackup` | `global.postgresql.enabled` | [Setup §2](#2-as-a-subchart-dependency-component-netpols--infra) |
| MongoDB replica set + logical backup | `MongoDBCommunity`, `CronJob` | `global.mongodb.enabled` | [mongodb](charts/mongodb/README.md) |
| MariaDB instance, databases, users + logical backup | `MariaDB`, `Database`, `User`, `Grant`, `Backup`, `PhysicalBackup` | `global.mariadb.enabled` (`Backup`: `global.mariadb.backup.enabled`) | [mariadb](charts/mariadb/README.md) |
| RabbitMQ cluster (via Cluster Operator) | `RabbitmqCluster` | `global.rabbitmq.enabled` | [values.yaml](values.yaml) |
| Redis primary with replicas, watched by Sentinel (via redis-operator) | `RedisReplication`, `RedisSentinel` | `global.redis.enabled` | [redis](docs/redis.md) |
| Argo CD baseline policy | `CiliumNetworkPolicy` | `global.netpol.enabled` + `global.argocd.netpol` | [network-policies](charts/network-policies/README.md) |
| Harbor network policies | `CiliumNetworkPolicy` | `global.netpol.enabled` + `global.harbor.netpol` | [network-policies](charts/network-policies/README.md) |
| SonarQube network policy | `CiliumNetworkPolicy` | `global.netpol.enabled` + `global.sonarqube.netpol` | [network-policies](charts/network-policies/README.md) |
| OpenObserve network policy | `CiliumNetworkPolicy` | `global.netpol.enabled` + `global.openobserve` | [network-policies](charts/network-policies/README.md) |

Everything is **nil-safe** - if a key is missing from values, the template renders nothing rather
than panicking. New operator types (MariaDB, MongoDB, etc.) can be added by dropping a new
template in `templates/`.

> **Private values live in `kubeaid-config` repo.**
> The chart ships with empty/disabled defaults. All environment-specific configuration lives in
> your `kubeaid-config` private repository.

## Setup

### 1. Standalone ArgoCD app (default-deny)

Create one `kubeaid-addons` ArgoCD Application per cluster. This app is responsible for rendering
the **namespace wide default deny policies** across all managed namespaces and for providing shared
FQDN values consumed by other charts.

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
    - repoURL: <your-repo-url>
      path: argocd-helm-charts/kubeaid-addons
      targetRevision: main
      helm:
        valueFiles:
          - <path-to-values-kubeaid-addons.yaml>
    - repoURL: <your-repo-url>
      targetRevision: main
      ref: values
  syncPolicy:
    syncOptions:
      - ApplyOutOfSyncOnly=true
      - CreateNamespace=true
```

The corresponding private values file contains **only the default-deny configuration**:

```yaml
# default-deny - one entry per namespace you want protected
defaultDeny:
  enabled: true
  namespaces:
    my-app-namespace: {}         # full deny, no exclusions
    another-namespace:
      excludedPods:
        - <label-key>: <label-value>   # pods matching this are excluded from the deny
```

### 2. As a subchart dependency (component netpols + infra)

For each application chart that needs network policies or operator resources, add `kubeaid-addons`
as a Helm dependency. This gives the application chart access to all network policy templates and
infrastructure primitives without duplicating logic.

**`Chart.yaml`**:
```yaml
dependencies:
  - name: my-app
    version: x.y.z
    repository: https://charts.example.com

  - name: kubeaid-addons
    version: ">=1.0.0"
    repository: file://../kubeaid-addons
```

Keep the range. Helm takes `kubeaid-addons` from this repository, and with an exact version it refuses to
update your chart as soon as the `kubeaid-addons` version changes.

**Create a symlink** from the chart's `charts/` directory to the `kubeaid-addons` source:
```bash
ln -s ../../kubeaid-addons argocd-helm-charts/my-app/charts/kubeaid-addons
git add argocd-helm-charts/my-app/charts/kubeaid-addons
```

ArgoCD resolves the symlink directly, so any changes to `kubeaid-addons` templates are picked up without re-packaging.
Without the symlink, ArgoCD builds the dependency from `Chart.lock`, which holds an exact version.

**`values.yaml`** (chart-level defaults):
```yaml
global:
  netpol:
    enabled: false
  my-component:
    netpol: false
```

**Private values**:
```yaml
global:
  netpol:
    enabled: true
    releaseName: my-app
    traefik:
      namespace: traefik
      labels:
        app.kubernetes.io/name: traefik
        app.kubernetes.io/instance: traefik

  postgresql:
    enabled: true
    instanceName: my-app-pgsql
    size: 10Gi
    netpol: true
    clients:
      - labels:
          app.kubernetes.io/instance: my-app
          app.kubernetes.io/component: backend
```

Set `global.postgresql.imageName` to pin the PostgreSQL image. If it is left empty, the CNPG operator picks its default image once, when the `Cluster` is created, and operator upgrades never change it, so minor upgrades are done by bumping `imageName`. See [PostgreSQL image and minor version upgrades](../cloudnative-pg/readme.md#postgresql-image-and-minor-version-upgrades).

The other features have their own pages, linked from the table above.

### 3. From outside this repository (OCI)

`kubeaid-addons` is also published as an OCI artifact on every release: `ghcr.io/obmondo/charts`
from GitHub, and an internal Harbor mirror from Gitea. Use it wherever the symlink above is not
available, typically from a chart in another repository. Both routes are supported and neither is
preferred - pick whichever suits the consumer.

**`Chart.yaml`**:
```yaml
dependencies:
  - name: kubeaid-addons
    version: "1.2.0"
    repository: oci://ghcr.io/obmondo/charts
```

Run `helm dependency update`, then commit the resulting `charts/*.tgz` and `Chart.lock`. Vendoring
keeps the ArgoCD render hermetic: the repo-server needs no registry credentials, and a registry
outage cannot break a sync.

Values behave exactly as they do for an in-repo subchart. Everything consumable lives under
`global:`, which Helm propagates from parent to subchart, so the examples above apply unchanged.
`defaultDeny` deliberately sits outside `global:` so a parent chart can never render a
namespace-wide deny by accident.

This chart only emits custom resources, so the operators must already exist in the target cluster:
`cloudnative-pg` for PostgreSQL and its backups, the MongoDB Community operator, `mariadb-operator`,
`rabbitmq-cluster-operator`, `redis-operator` for Redis, `cert-manager` for `tlsChains`, and Cilium
for any `netpol`.

## Backup folders

Every database backs up to its own folder in the bucket:

```text
<bucket>/<engine>/<namespace>/<instanceName>/logical_backups/   dumps
<bucket>/<engine>/<namespace>/<instanceName>/revision-N/        point in time, PostgreSQL only
```

`<engine>` is `cnpg`, `mariadb` or `mongodb`. The namespace keeps apart two apps with the same `instanceName`,
and the `instanceName` keeps apart two databases in one namespace.

**Use one bucket per cluster.** The path has no cluster name, so two clusters that share a bucket would mix their
backups.

The chart sets the folder for dumps. For point-in-time backups, set it yourself:
`global.postgresql.backups.destinationPath: s3://<bucket>/cnpg/<namespace>/<instanceName>`. The chart adds `revision-N`.

### Why the namespace is in the path

Kubernetes keeps an instance name unique only within its namespace, so two apps can both call their database `mariadb`.
Without the namespace, both would write to `mariadb/mariadb/`. In a shared folder:

- **A restore can load the wrong data.** A dump's file name has a time but not the app, so the newest dump may belong to
  the other app.
- **Cleanup can delete the other app's dumps.** It removes old files by age, whoever wrote them.
- **A failed backup can go unnoticed.** The backup exporter sees the other app's fresh dump and raises no alert.
- **`clusteraid cluster recover` won't restore the dumps,** because it can't tell whose they are.

The engine, namespace and instance name together are unique in a cluster, and the chart fills in the namespace itself.

What it doesn't solve:

- **Moving an app to another namespace changes its folder.** Its old dumps stay in the old one.
- **Clusters are not kept apart.** That still takes one bucket per cluster.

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

1. Add a template in `templates/<resource>.yaml` guarded by `{{- if ((.Values.global).<type>).enabled }}`
2. Document the values keys in `values.yaml` with `# --` comments
3. Because dependent charts use a symlink, no re-packaging is needed - changes are picked up immediately
4. Write its page: `charts/<subchart>/README.md` for a subchart, else `docs/<type>.md`. Link it from the
   table in [What does this chart do?](#what-does-this-chart-do)

Network policies: see [network-policies](charts/network-policies/README.md), which also covers how to
add a new network policy template.
