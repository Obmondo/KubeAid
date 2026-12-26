# Mimir

## Long-term metrics in KubeAid

Grafana Mimir is long-term, horizontally scalable storage for Prometheus metrics. It does **not** replace
[`kube-prometheus`](../../docs/kubeaid/prometheus-configuration.md): Prometheus keeps scraping, and remote-writes
every sample to Mimir. Grafana then queries Mimir for history Prometheus no longer keeps locally, or for several
clusters at once.

You need it when local Prometheus retention is not enough, when Prometheus is sharded, or when several clusters
should be queried from one place. A single cluster with a few weeks of retention does not need it.

The chart wraps the upstream [`mimir-distributed`](https://grafana.com/docs/helm-charts/mimir-distributed/latest/)
chart, so every value goes under the `mimir-distributed:` key.

---

## What you get by default

- **Classic architecture** - distributors push straight to ingesters, which keep a write-ahead log on a PVC. The
  ingest storage architecture (Kafka) is off. Mimir 3 still supports the classic architecture, but it is set to be
  deprecated in a future release. The ingest storage architecture needs a Kafka cluster, which `strimzi` can manage
- **Zone-aware ingesters and store-gateways** (`zone-a`, `zone-b`, `zone-c`), rolled out by the bundled
  rollout-operator. The zones are spread over nodes (`topologyKey: kubernetes.io/hostname`), so you need at least
  three schedulable nodes
- **S3 object storage** for blocks and ruler data, with `SSE-S3` server-side encryption. You supply the bucket and
  the credentials, see below
- **180 day retention** (`compactor_blocks_retention_period`), enforced by the compactor
- **Historic block upload** is allowed (`compactor_block_upload_enabled`), so existing Prometheus TSDB blocks can
  be uploaded to Mimir
- **Ruler on, Alertmanager off** - the Mimir ruler evaluates the rules and sends alerts to the `kube-prometheus`
  Alertmanager at `http://alertmanager-main.monitoring.svc:9093`
- **Single tenant** (`multitenancy_enabled: false`) - every request goes to the `anonymous` tenant, so clients send
  no `X-Scope-OrgID` header
- **Nginx gateway** (`<release>-gateway`) in front of everything, so Prometheus, Grafana and Alloy have one address
- **Raised limits**: 2 million series and 50k samples/s ingestion, 50 rules per group and 200 rule groups

Turned off: the bundled MinIO, the bundled Kafka, the Mimir Alertmanager and all Memcached caches. Enable the
store-gateway chunks cache in query-heavy setups.

The vendored `grafana-agent-operator` and `minio` subcharts are removed by `.helm-prune`. Grafana Agent is end of
life; use [`alloy`](../alloy/README.md) instead.

## Install

Add it as a regular Argo CD application in your `kubeaid-config` repository, pointing at
`argocd-helm-charts/mimir`, and override whatever you need in your cluster's values file.

The addresses below assume the release name `mimir`, so the gateway service is `mimir-gateway`. Replace
`<namespace>` with the namespace you install it in.

## Object storage

Mimir **requires** object storage: every ingester uploads blocks to the shared bucket and any store-gateway or
querier reads them back. The backend is already `s3`; supply the endpoint, the buckets and the credentials:

```yaml
mimir-distributed:
  global:
    extraEnvFrom:
      - secretRef:
          name: mimir-s3-credentials
  mimir:
    structuredConfig:
      common:
        storage:
          s3:
            endpoint: <your-endpoint>
            region: <your-region>
            access_key_id: ${AWS_ACCESS_KEY_ID}
            secret_access_key: ${AWS_SECRET_ACCESS_KEY}
      blocks_storage:
        s3:
          bucket_name: mimir-blocks
      ruler_storage:
        s3:
          bucket_name: mimir-ruler
```

Keep blocks and ruler data in separate buckets, so the compactor's view of the blocks bucket only ever contains
blocks. Put the credentials in a [sealed secret](../sealed-secrets/README.md) named `mimir-s3-credentials` with
`AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY` keys rather than committing them. Mimir expands `${VAR}` in its
config because the chart runs it with `-config.expand-env=true`.

Any S3-compatible backend works, including the [`minio`](../minio/), [`garage`](../garage/), and
[`rook-ceph`](../rook-ceph/README.md) charts in this repository, if it supports `SSE-S3`. If it does not, set
`blocks_storage.s3.sse` and `ruler_storage.s3.sse` to `{}`. The backend must not create directories: Mimir leaves
empty directories behind when it deletes blocks. On Azure Blob Storage, disable the hierarchical namespace.

## Sizing

The upstream chart ships sizing presets next to its `values.yaml`, in
`charts/mimir-distributed/` (`small.yaml`, `large.yaml`, `capped-small.yaml`, `capped-large.yaml`). They are
written for the upstream chart directly, so copy the parts you need into your values file **nested under
`mimir-distributed:`**; Argo CD cannot use them as value files as-is.

## kube-prometheus settings

All of these go in your cluster's `<cluster-name>-vars.jsonnet`.

### Sending metrics

Prometheus pushes to the gateway:

```jsonnet
prometheus+: {
  remoteWrite: [
    {
      url: 'http://mimir-gateway.<namespace>.svc.cluster.local/api/v1/push',
    },
  ],
},
```

`basicAuth` is optional. Set it when you turn on the gateway's basic auth, which you should if anything outside
the cluster can reach the gateway. It reads a secret with `username` and `password` keys in the `monitoring`
namespace:

```jsonnet
prometheus+: {
  remoteWrite: [
    {
      url: 'http://mimir-gateway.<namespace>.svc.cluster.local/api/v1/push',
      basicAuth: { secret: 'mimir-remote-write' },
    },
  ],
},
```

```yaml
mimir-distributed:
  gateway:
    nginx:
      basicAuth:
        enabled: true
        # A secret with a `.htpasswd` key, e.g. from `htpasswd -nbB <user> '<password>'`
        existingSecret: mimir-gateway-htpasswd
```

### Querying from Grafana

Point Grafana's default `prometheus` data source at Mimir's Prometheus API, so dashboards see the full history
and, when Prometheus is sharded, all series:

```jsonnet
grafana_prometheus_datasource_url: 'http://mimir-gateway.<namespace>.svc.cluster.local/prometheus',
```

### Evaluating rules in Mimir

The Mimir ruler evaluates the `PrometheusRule` resources once an [`alloy`](../alloy/README.md#prometheus-rules-to-the-mimir-ruler)
instance loads them into it. To stop Prometheus from evaluating the same rules, and firing every alert twice, remove
its rule selector:

```jsonnet
prometheus+: {
  ruleSelector: null,
},
```

### Mimir alerts and dashboards

Turn on the Mimir mixin to get its alerts and dashboards:

```jsonnet
addMixins+: {
  mimir: true,
},
```
