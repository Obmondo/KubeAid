# kubeaid-addons

A Helm chart for managing firewall rules and common operator configurations per namespace - network policies,
database instances, message brokers, and any other shared infrastructure primitive. The idea is
simple: anything that is "common infrastructure" (CNPG, RabbitMQ, MariaDB, MongoDB, etc.) lives
here rather than being scattered across individual application charts.

## How it fits together

![kubeaid-addons overview: one default-deny per namespace, one targeted network policy per app](./docs/images/kubeaid-addons-overview.png)

`kubeaid-addons` renders two kinds of network policy, and they are deliberately kept apart:

- **Network policies** - one targeted `CiliumNetworkPolicy` per app (red lines). Each app only gets the rules it needs.
- **Default-deny** - rendered **exactly once per namespace, never per app** (blue lines), by the standalone
  `kubeaid-addons` Argo CD app (see [Setup](#1-standalone-argocd-app-default-deny)).

Keeping default-deny in one place avoids the pile-up of overlapping per-team policies in a shared namespace, where
nobody can tell which rule dropped a packet.

## What does this chart do?

| Feature | Kind | Guard |
|---|---|---|
| Namespace-wide default-deny network policy | `CiliumNetworkPolicy` | `defaultDeny.enabled` |
| Per-component Cilium network policies | `CiliumNetworkPolicy` | `global.netpol.enabled` + component flag |
| CNPG PostgreSQL cluster + scheduled backup | `Cluster`, `ScheduledBackup` | `global.postgresql.enabled` |
| MongoDB replica set + logical backup | `MongoDBCommunity`, `CronJob` | `global.mongodb.enabled` |
| MariaDB instance, databases, users + logical backup | `MariaDB`, `Database`, `User`, `Grant`, `Backup`, `PhysicalBackup` | `global.mariadb.enabled` (`Backup`: `global.mariadb.backup.enabled`) |
| RabbitMQ cluster (via Cluster Operator) | `RabbitmqCluster` | `global.rabbitmq.enabled` |
| Argo CD baseline policy | `CiliumNetworkPolicy` | `global.netpol.enabled` + `global.argocd.netpol` |
| Harbor network policies | `CiliumNetworkPolicy` | `global.netpol.enabled` + `global.harbor.netpol` |
| SonarQube network policy | `CiliumNetworkPolicy` | `global.netpol.enabled` + `global.sonarqube.netpol` |
| OpenObserve network policy | `CiliumNetworkPolicy` | `global.netpol.enabled` + `global.openobserve` |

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
    version: 0.1.0
    repository: file://../kubeaid-addons
```

**Create a symlink** from the chart's `charts/` directory to the `kubeaid-addons` source:
```bash
ln -s ../../kubeaid-addons argocd-helm-charts/my-app/charts/kubeaid-addons
git add argocd-helm-charts/my-app/charts/kubeaid-addons
```

ArgoCD resolves the symlink directly, so any changes to `kubeaid-addons` templates are picked up without re-packaging.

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

  mongodb:
    enabled: false
    instanceName: my-app-mongodb
    dataVolume: { size: 5Gi }
    logsVolume: { size: 1Gi }
    users:
      - name: app-user
        db: app
        passwordSecretRef:
          name: my-app-mongodb-user-password
        roles:
          - name: readWrite
            db: app
        scramCredentialsSecretName: app-user-scram
```

Set `global.postgresql.imageName` to pin the PostgreSQL image. If it is left empty, the CNPG operator picks its default image once, when the `Cluster` is created, and operator upgrades never change it, so minor upgrades are done by bumping `imageName`. See [PostgreSQL image and minor version upgrades](../cloudnative-pg/readme.md#postgresql-image-and-minor-version-upgrades).

MongoDB TLS (cert-manager, self-signed CA scoped to the instance) is opt-in via
`global.mongodb.tls.enabled: true`. More than one independent replica set in
the same release — e.g. one app needing several databases — goes under
`global.mongodb.instances: [...]`, one full instance config per entry; see
`values.yaml` for the complete shape of both.

### MariaDB instances

`global.mariadb` creates a MariaDB through the `mariadb-operator`, plus its databases, users and grants,
and a nightly logical backup to S3. More instances in the same release go under
`global.mariadb.instances: [...]`, one full instance config per entry. The full shape is in `values.yaml`.

```yaml
global:
  mariadb:
    enabled: true
    netpol: true
    instanceName: my-app-mariadb
    replicas: 2                       # > 1 turns on primary/replica replication
    image: docker-registry1.mariadb.com/library/mariadb:11.8.2
    storage:
      size: 50Gi
    databases:
      - name: app
    users:
      - name: app
        passwordSecretKeyRef:
          name: my-app-mariadb-app-password   # existing Secret, e.g. a SealedSecret
        databases: [app]                      # ALL PRIVILEGES on app.*
    backup:
      enabled: true
      schedule: "30 1 * * *"
      # Extra mariadb-dump flags, passed as is. Here: back up only the
      # structure of a log table that a restore does not need.
      args:
        - --ignore-table-data=app.request_log
      s3:
        bucket: my-backups
        endpoint: s3.example.com
        region: eu-west-1
        credentialsSecret: my-app-mariadb-backup-s3   # AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY
    replicaBootstrap:
      enabled: true                   # new replicas start from a mariadb-backup copy
    clients:
      - selectorLabels:
          app.kubernetes.io/name: my-app
```

Things to know:

- **Pin `image`.** When it is empty, the operator picks its own default image.
- **Removing an entry never drops data.** `Database`, `User` and `Grant` are rendered with
  `cleanupPolicy: Skip`, so deleting or renaming one removes only the CR. Their object names are
  `<instanceName>-<name>`; the SQL name is kept in `spec.name`.
- **Replication adds two server settings.** With `replicas` > 1 the chart appends
  `binlog_expire_logs_seconds=604800` and `loose-slave_connections_needed_for_purge=0` to `myCnf`.
  Without the second one, a MariaDB >= 11.4 replica never purges its binlogs and fills its volume.
  `extraMyCnf` is appended last and can override both.
- **Replica bootstrap.** With `replicaBootstrap.enabled`, a replica added by raising `replicas`
  starts from a `mariadb-backup` copy of a ready replica (`target: PreferReplica`: the primary when
  no replica is ready) instead of an empty volume. Broken replicas are only rebuilt from it when
  `replication.replica.recovery.enabled` is `true`; the operator leaves that off by default.
- **`backup` renders on its own.** With `enabled: false` and `backup.enabled: true`, the chart only
  backs up a MariaDB that is created elsewhere (`instanceName` is that MariaDB's name).
- **Network policies.** With `global.netpol.enabled` and `netpol: true`, the MariaDB pods accept
  their own pods (replication and the agent on 5555), the `mariadb-operator` pods (namespace
  `mariadb-operator` by default, see `operator.selectorLabels`), the backup Jobs, and `clients`.
  Backup Job pods get the labels `app.kubernetes.io/name: mariadb-backup` and
  `app.kubernetes.io/part-of: <instanceName>`, and may reach MariaDB, DNS and the S3 endpoint.
  Not `app.kubernetes.io/instance`: the operator's anti-affinity on the MariaDB pods selects on
  it, and the replica bootstrap Job has to run on the node of the pod it copies.
  Both the MariaDB pods and the backup Jobs may query DNS: replicas and backup Jobs reach MariaDB
  by DNS name. With `galera`, the pods also accept each other on 4444, 4567 and 4568.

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
`rabbitmq-cluster-operator`, `cert-manager` for `tlsChains`, and Cilium for any `netpol`.

## Enabling network policies

### Master switch

```yaml
global:
  netpol:
    enabled: true
    releaseName: <helm-release-name>
    traefik:
      namespace: traefik
      labels:
        app.kubernetes.io/name: traefik
        app.kubernetes.io/instance: traefik
```

### Per-component flags

```yaml
global:
  rabbitmq:
    netpol: true
  redis:
    netpol: true
  grafana:
    netpol: true
  engine:
    netpol: true
  celery:
    netpol: true
  whoami:
    netpol: true
  postgresql:
    netpol: true
  argocd:
    netpol: true
  harbor:
    netpol: true  
  sonarqube:
    netpol: true
  openobserve:
    netpol: true
    postgres:
      cnpgCluster: openobserve-postgres  
    ingestors:
      - name: collector
        namespace: openobserve
        labels:
          app.kubernetes.io/name: openobserve-collector
    azure:
      enabled: true
    openfga:
      enabled: true
```

**OpenObserve** (`networkpolicy-openobserve*.yaml`) renders policies across separate template files: core workloads (`networkpolicy-openobserve.yaml`), ingestor egress (`networkpolicy-openobserve-ingestor.yaml`), OpenFGA, NATS, CNPG postgres, and OpenTelemetry operator. Postgres is provisioned by the openobserve chart, not kubeaid-addons — set `global.openobserve.postgres.cnpgCluster` if the cluster name differs, and do not enable `global.postgresql.enabled` for OpenObserve.

Policies are rendered by the **`openobserve` parent chart**, which includes `kubeaid-addons` as a Helm dependency (`openobserve/Chart.yaml` + `charts/kubeaid-addons` symlink — same pattern as `harbor` / `sonarqube`). Enable them from the OpenObserve Argo CD app values via `global.netpol.enabled` and `global.openobserve.netpol`. Default-deny for the namespace still comes from the standalone `kubeaid-addons` Argo app (§1).

Argo CD baseline policy is configured under **`global.argocd`** plus shared **`global.netpol.traefik`** / **`global.netpol.prometheus`**. Render it via a parent chart (for example `argo-cd`) that includes `kubeaid-addons` as a dependency; Helm only passes `global` into subcharts.

```yaml
global:
  netpol:
    enabled: true
    traefik:
      namespace: traefik
      labels:
        "k8s:app.kubernetes.io/name": traefik
        "k8s:app.kubernetes.io/instance": traefik
    prometheus:
      namespace: monitoring
      labels:
        "k8s:app.kubernetes.io/name": prometheus
  argocd:
    netpol: true
    namespace: argocd
    endpointSelectorLabels:
      app.kubernetes.io/part-of: argocd
    kubeaidAgent:
      namespace: monitoring
      labels:
        "k8s:app.kubernetes.io/name": kubeaid-agent
    # Optional: allow kube-prometheus blackbox-exporter probes to Argo (off unless you use that).
    blackboxExporter:
      enabled: false
      namespace: monitoring
      labels:
        "k8s:app.kubernetes.io/name": blackbox-exporter
```

## Network policy design notes

Two Cilium behaviours explain why some templates look the way they do. Both come from real incidents.

### `toFQDNs` needs a DNS proxy rule on the pod itself

![How Cilium resolves toFQDNs](./docs/images/cilium-tofqdns-dns-proxy-flow.png)

A `toFQDNs` rule only works if Cilium's DNS proxy has seen the pod's DNS lookup. The proxy records the
FQDN-to-IP mapping, and the eBPF datapath then allows the connection when the IP matches. DNS proxy activation is
**per endpoint**: the DNS rule in a default-deny policy does not activate it for other pods. So a policy that uses
`toFQDNs` must also allow DNS egress to `kube-dns` with a `rules.dns` section in the same pod's policy.

### `toPorts` must use the Pod's port, not the Service port

![Service DNAT flow: the destination is rewritten before the policy check](./docs/images/cilium-toservices-dnat-flow.png)

Cilium rewrites (DNATs) the Service ClusterIP and port to the backend Pod's IP and port **before** the policy check
runs. The policy therefore never sees the Service address, and `toPorts` has to match the Pod's real `targetPort`,
not the port the Service exposes. Where possible, prefer `toEndpoints` with stable labels over `toServices`, since
Helm-templated Service names change on release rename or reinstall.

## Adding a new operator resource type

1. Add a template in `templates/<resource>.yaml` guarded by `{{- if ((.Values.global).<type>).enabled }}`
2. Document the values keys in `values.yaml` with `# --` comments
3. Because dependent charts use a symlink, no re-packaging is needed - changes are picked up immediately

## Adding a new network policy template

1. Create `charts/network-policies/templates/networkpolicy-<component>.yaml`
2. Use the nil-safe guard:
   ```yaml
   {{- if and ((.Values.global).netpol).enabled ((.Values.global).<component>).netpol }}
   ```
   For Argo CD, the guard is `global.netpol.enabled` plus `global.argocd.netpol` (see `networkpolicy-argocd.yaml`).
3. Add `global.<component>.netpol: false` to the parent chart's `values.yaml` (for Argo CD use `global.argocd.netpol: false`)
4. Because dependent charts use a symlink, no re-packaging is needed - changes are picked up immediately