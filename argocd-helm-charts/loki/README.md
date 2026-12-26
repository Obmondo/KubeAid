# Loki

## Log monitoring in KubeAid

Loki is a **log-only** monitoring option in KubeAid. It runs alongside
[`kube-prometheus`](../../docs/kubeaid/prometheus-configuration.md) (Prometheus, Alertmanager, Grafana), which
continues to handle metrics and metric-based alerts. Loki is queried from the same Grafana you already use for
metrics, which is its main advantage over the other log options.

See [Monitoring](../../docs/monitoring.md) for how Loki compares to OpenObserve, Graylog, and OpenSearch + Kibana.

The chart wraps the community-maintained [`loki`](https://github.com/grafana-community/helm-charts) chart, so every
value goes under the `loki:` key.

---

## What you get by default

- **Distributed (microservices) mode** - each Loki component runs as its own workload: 3 ingesters and one each
  of distributor, querier, query-frontend, query-scheduler, index-gateway, ruler and compactor. The
  `SimpleScalable` targets (`backend`, `read`, `write`) are set to 0 replicas
- **S3 object storage** with the `tsdb` store and the `v13` schema. You supply the buckets and the credentials,
  see below
- **Ingester write-ahead log on a PVC**, so a crashed ingester can replay what it had not flushed yet. The compactor
  and the bloom gateway also keep their data on PVCs
- **Zone-aware ingesters** - the upstream default, one ingester per zone. The ingesters carry a `loki` rollout-group
  prefix and name prefix, so their anti-affinity rules do not also match the [`mimir`](../mimir/README.md)
  ingesters
- **Bloom filters** - a bloom planner, a bloom builder and a bloom gateway, one replica each. Queries that filter
  on structured metadata skip the chunks the blooms rule out, so less data is read from object storage
- **180 day retention** (`retention_period: 4320h`), enforced by the compactor
- **Single tenant** (`auth_enabled: false`), so no `X-Scope-OrgID` header is needed
- **Nginx gateway** (`<release>-gateway`) in front of Loki, so shippers have one address to talk to
- **ServiceMonitor** on. Its relabelings make the `job` labels match what the Loki mixin in `kube-prometheus`
  expects. It needs the Prometheus Operator CRDs in the cluster

The upstream defaults that stay on: the Memcached chunk and results caches, the Loki canary DaemonSet and the
Helm test hook. The chart's bundled MinIO subchart is removed by `.helm-prune`. Pattern extraction is off.

## Install

Add it as a regular Argo CD application in your `kubeaid-config` repository, pointing at
`argocd-helm-charts/loki`, and override whatever you need in your cluster's values file.

The addresses below assume the release name `loki`. Replace `<namespace>` with the namespace you install it in.

## Object storage

`Distributed` mode **requires** object storage. Each ingester flushes chunks to the shared bucket and any querier
can read any of them. The chart does not render until you set the bucket names:

```yaml
loki:
  global:
    extraArgs:
      - -config.expand-env=true
    extraEnvFrom:
      - secretRef:
          name: loki-s3-credentials
  loki:
    storage:
      bucketNames:
        chunks: loki-chunks
        ruler: loki-ruler
      s3:
        endpoint: <your-endpoint>
        region: <your-region>
        accessKeyId: ${AWS_ACCESS_KEY_ID}
        secretAccessKey: ${AWS_SECRET_ACCESS_KEY}
```

Put the credentials in a [sealed secret](../sealed-secrets/README.md) named `loki-s3-credentials` with
`AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY` keys rather than committing them. `-config.expand-env=true` makes
Loki replace `${VAR}` in its config with the environment variable.

Any S3-compatible backend works, including the [`minio`](../minio/), [`garage`](../garage/), and
[`rook-ceph`](../rook-ceph/README.md) charts in this repository.

Set the retention you actually want, the default is 180 days:

```yaml
loki:
  loki:
    limits_config:
      retention_period: 2160h  # 90 days
```

## Shipping logs to Loki

Point your shipper at the gateway service:

```raw
http://loki-gateway.<namespace>.svc.cluster.local/loki/api/v1/push
```

KubeAid ships charts that can do the shipping:

- [`alloy`](../alloy/README.md#pod-logs-to-loki) - Grafana's collector, reads pod logs through the Kubernetes API
- [`fluent-bit`](../fluent-bit/) - lightweight, use the `loki` output plugin
- [`opentelemetry-operator`](../opentelemetry-operator/) - use the `loki` or `otlphttp` exporter if you
  also want traces going to the same collector

### Choosing labels

This is the decision that determines whether Loki works well for you, and it is made in the shipper rather than
here.

Loki indexes labels, not log content. Every distinct combination of label values is one **stream**, and streams
are the unit of cost. Keep the set small and bounded: namespace, container, and stdout/stderr, plus a static
`job` or `cluster`. That is a few hundred streams on a normal cluster.

Do not make `pod` a label. Every restart mints a new pod name, so every restart creates another stream that stays
in the index forever. The same goes for node, pod IP, request ID, or anything else unbounded.

Put those in **structured metadata** instead. It is not indexed, still comes back on every line, and is still
filterable once a stream is selected:

```logql
{namespace="checkout"} | pod="checkout-7d9f4b8c6-xk2mn"
```

The syntax matters. `{pod="..."}` inside the braces does not error and does not warn, it matches no stream and
returns nothing, which reads like a broken pipeline rather than a wrong query.


## Grafana data source and alerts

The `kube-prometheus` Grafana adds a Loki data source when you set this in your cluster's
`<cluster-name>-vars.jsonnet`:

```jsonnet
loki+: {
  enable: true,
},
```

It points at `http://loki-query-frontend.monitoring.svc.cluster.local:3100`, so install Loki with the release
name `loki` in the `monitoring` namespace, or set the URL with `settings: { url: '...' }`. With `tenants`, it adds
one data source per tenant, each sending its own `X-Scope-OrgID`.

Turn on the Loki mixin to get its alerts and dashboards:

```jsonnet
addMixins+: {
  loki: true,
},
```

## Scaling

Raise the replicas of the component that is the bottleneck. Keep the compactor at exactly one replica: two
compactors will fight over the same objects. With zone-aware ingesters, each zone gets one third of
`ingester.replicas`, so keep it a multiple of three.

**Skip `SimpleScalable`.** The chart marks it `deprecated, removed in Loki 4`.

## Multi-tenancy

`auth_enabled` is `false`, Turn it on when you want separate rate limits, retention, and query isolation, for example one tenant per cluster when several clusters ship into one central Loki.

```yaml
loki:
  loki:
    auth_enabled: true
```

Once it is on, every request needs an `X-Scope-OrgID` header, shippers and Grafana alike. Without one Loki
rejects reads and writes with a **404 and `no org id`**, which does not look like an auth failure and sends
people looking in the wrong place.

The gateway can supply that header for you. Set `loki.tenants` and enable gateway basic auth: the chart builds
an htpasswd file from the tenant list, and nginx maps the authenticated username straight to the tenant with
`proxy_set_header X-Scope-OrgID $remote_user`.

```yaml
loki:
  loki:
    tenants:
      # htpasswd -nbBC10 cluster-a '<password>'
      - name: cluster-a
        passwordHash: "<bcrypt-hash>"
      - name: cluster-b
        passwordHash: "<bcrypt-hash>"
  gateway:
    basicAuth:
      enabled: true
```

This is worth using rather than setting the header in each client. The tenant comes from the credentials, so a
client cannot write into another client's tenant no matter what it sends, and shippers only need `http_user` and
`http_passwd`. Keep the hashes in a [sealed secret](../sealed-secrets/README.md) rather than in the values file.

Grafana needs one data source per tenant. Set `loki.tenants` in the `kube-prometheus` vars, see
[Grafana data source and alerts](#grafana-data-source-and-alerts).
