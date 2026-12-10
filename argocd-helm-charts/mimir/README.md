# Mimir

## Long-term metrics in KubeAid

Grafana Mimir is long-term, horizontally scalable storage for Prometheus metrics. It does **not** replace
[`kube-prometheus`](../../docs/kubeaid/prometheus-configuration.md): Prometheus keeps scraping and evaluating alerts,
and remote-writes every sample to Mimir. Grafana then queries Mimir for history Prometheus no longer keeps
locally, or for several clusters at once.

You need it when local Prometheus retention is not enough, or when several clusters should be queried from one
place. A single cluster with a few weeks of retention does not need it.

The chart wraps the upstream [`mimir-distributed`](https://grafana.com/docs/helm-charts/mimir-distributed/latest/)
chart, so every value goes under the `mimir-distributed:` key.

---

## What you get by default

The defaults are the upstream ones, with resource names pinned to `mimir-*` (`fullnameOverride: mimir`):

- **Ingest storage architecture** - distributors write to a bundled Kafka, ingesters consume from it
- **Zone-aware ingesters and store-gateways** (`zone-a`, `zone-b`, `zone-c`), rolled out by the bundled
  rollout-operator
- **Nginx gateway** (`mimir-gateway`) in front of everything, so Prometheus and Grafana have one address
- **Single tenant by default** - the gateway fills in `X-Scope-OrgID: anonymous` when a client sends none
- **The chart's bundled MinIO** as object storage, one standalone pod on a 5Gi PVC

The bundled MinIO exists so the chart starts out of the box. It is not production storage: point Mimir at real
object storage before you depend on the data.

The vendored `grafana-agent-operator` subchart is removed by `.helm-prune`. It only served the chart's optional
meta-monitoring and Grafana Agent is end of life; use [`alloy`](../alloy/README.md) instead.

## Install

Add it as a regular Argo CD application in your `kubeaid-config` repository, pointing at
`argocd-helm-charts/mimir`, and override whatever you need in your cluster's values file.

## Object storage

Mimir **requires** object storage: every ingester uploads blocks to the shared bucket and any store-gateway or
querier reads them back. Turn the bundled MinIO off and point the common storage config at your bucket:

```yaml
mimir-distributed:
  minio:
    enabled: false
  mimir:
    structuredConfig:
      common:
        storage:
          backend: s3
          s3:
            endpoint: <your-endpoint>
            region: <your-region>
            access_key_id: ${AWS_ACCESS_KEY_ID}
            secret_access_key: ${AWS_SECRET_ACCESS_KEY}
      blocks_storage:
        s3:
          bucket_name: mimir-blocks
      alertmanager_storage:
        s3:
          bucket_name: mimir-alertmanager
      ruler_storage:
        s3:
          bucket_name: mimir-ruler
  global:
    extraEnvFrom:
      - secretRef:
          name: mimir-s3-credentials
```

Keep blocks, ruler and alertmanager data in separate buckets, so the compactor's view of the blocks bucket only
ever contains blocks. Put the credentials in a [sealed secret](../sealed-secrets/README.md) named `mimir-s3-credentials` with
`AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY` keys rather than committing them. Mimir expands `${VAR}` in its
config because the chart runs it with `-config.expand-env=true`. Any S3-compatible backend works, including the
[`minio`](../minio/), [`garage`](../garage/), and [`rook-ceph`](../rook-ceph/README.md) charts in this repository.

## Sizing

The upstream chart ships sizing presets next to its `values.yaml`, in
`charts/mimir-distributed/` (`small.yaml`, `large.yaml`, `capped-small.yaml`, `capped-large.yaml`). They are
written for the upstream chart directly, so copy the parts you need into your values file **nested under
`mimir-distributed:`**; Argo CD cannot use them as value files as-is.

Zone-aware replication spreads ingesters and store-gateways over three zones. If your nodes do not carry real
`topology.kubernetes.io/zone` labels the zones are only logical, which still works but buys no failure isolation.

To run without Kafka (the "classic" Mimir 2 write path, distributors pushing straight to ingesters), merge the
values from `charts/mimir-distributed/classic-architecture.yaml` under `mimir-distributed:`.

## Sending metrics from kube-prometheus

Prometheus pushes to the gateway:

```raw
http://mimir-gateway.<namespace>.svc.cluster.local/api/v1/push
```

The `remoteWrite` setting in your cluster's `<cluster-name>-vars.jsonnet` always attaches basic auth, read from a
secret with `username` and `password` keys in the `monitoring` namespace:

```jsonnet
prometheus+: {
  remoteWrite: [
    {
      url: 'http://mimir-gateway.mimir.svc.cluster.local/api/v1/push',
      basicAuth: { secret: 'mimir-remote-write' },
    },
  ],
},
```

The gateway ignores those credentials until you turn its basic auth on, which you should if anything outside the
cluster can reach it:

```yaml
mimir-distributed:
  gateway:
    nginx:
      basicAuth:
        enabled: true
        # A secret with a `.htpasswd` key, e.g. from `htpasswd -nbB <user> '<password>'`
        existingSecret: mimir-gateway-htpasswd
```

To keep several clusters apart in one Mimir, have each one send its own `X-Scope-OrgID` header. Without one, all
data lands in the `anonymous` tenant.

## Adding the Grafana datasource

Mimir speaks the Prometheus query API under `/prometheus`:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: mimir-datasource
  namespace: monitoring
  labels:
    grafana_datasource: "1"
data:
  mimir-datasource.yaml: |-
    apiVersion: 1
    datasources:
      - name: Mimir
        type: prometheus
        access: proxy
        url: http://mimir-gateway.mimir.svc.cluster.local/prometheus
        isDefault: false
```

Adjust the label to whatever your Grafana's sidecar watches for, and the namespace in the URL to where you installed
Mimir. If you enabled gateway basic auth, add the credentials to the datasource as well.
