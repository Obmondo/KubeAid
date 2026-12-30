# Monitoring in KubeAid

A KubeAid cluster has a metrics stack from the start: `kube-prometheus`, which is Prometheus, Alertmanager and Grafana.
Logs are separate and optional. You pick one of the log stacks below and add it like any other app.

```mermaid
flowchart LR
  apps["Apps and nodes"]
  shipper["Log shipper<br/>one per node"]
  prom["Prometheus"]:::good
  am["Alertmanager"]
  logs["Log stack"]:::good
  graf["Grafana"]

  apps -->|"metrics"| prom
  apps -->|"logs"| shipper
  prom -->|"alerts"| am
  prom -->|"queries"| graf
  shipper --> logs
  logs -->|"Loki only"| graf

  classDef good fill:#f0fdf4,stroke:#16a34a,stroke-width:2px,color:#052e16
  classDef default fill:#ffffff,stroke:#94a3b8,color:#0f172a
```

## Metrics: kube-prometheus

[kube-prometheus](https://github.com/prometheus-operator/kube-prometheus) is configured per cluster in one Jsonnet file,
`<cluster-name>-vars.jsonnet`, in your kubeaid-config repository. A build script turns that file into Kubernetes
manifests, and Argo CD applies them.

[Prometheus configuration](./kubeaid/prometheus-configuration.md) covers all of it: namespaces to scrape, retention and
storage, alert receivers, Grafana logins, dashboards and scaling on custom metrics.

### Long-term metrics: Mimir

Prometheus keeps metrics for `prometheus.retention`, 30 days unless the cluster's vars file says otherwise. To keep them
longer, or to query several clusters from one place, let Prometheus remote-write to Grafana Mimir. Prometheus still does
the scraping and alerting, and Grafana reads the history from Mimir. See the
[Mimir chart](../argocd-helm-charts/mimir/README.md).

## Logs

All four options run next to `kube-prometheus`. None of them replaces it.

| Stack | Pick it when | Logs come from | Search in |
| ----- | ------------ | -------------- | --------- |
| [Loki](../argocd-helm-charts/loki/README.md) | You want logs in the Grafana you already have | Alloy, Fluent Bit, OpenTelemetry Collector, or anything that speaks the Loki push API | Grafana |
| [OpenObserve](../argocd-helm-charts/openobserve/README.md) | You want one tool that takes logs and can also take metrics and alerts from Prometheus | OpenTelemetry Collector | OpenObserve |
| [Graylog](../argocd-helm-charts/graylog/README.md) | You want log management with streams, pipelines and access rules | Fluent Bit, Fluentd, Beats, syslog, GELF | Graylog |
| [OpenSearch](../argocd-helm-charts/opensearch/README.md) | You want an ELK-style stack without Graylog on top | Fluent Bit, Fluentd, OpenTelemetry Collector | [OpenSearch Dashboards](../argocd-helm-charts/opensearch-dashboards/README.md) |

Loki indexes labels and not the log text, so it needs less storage and memory than a full-text index, but a search over
the text of many streams is slower. The [Alloy chart](../argocd-helm-charts/alloy/README.md) ships pod logs to Loki; you
write the pipeline yourself. For Loki data sources in Grafana, see
[Loki data sources](../build/kube-prometheus/docs/grafana.md#loki-data-sources).

Graylog uses OpenSearch as its storage, so the two rows are also combined. Kibana is not packaged; use OpenSearch
Dashboards.

## Alerts

Prometheus evaluates the metric alerts and Alertmanager sends them out. Log alerts are evaluated by the log stack itself.

Besides the kube-prometheus defaults, KubeAid ships extra alert sets, called mixins, that you switch on per cluster. The
[list of mixins and their defaults](./kubeaid/prometheus-configuration.md#alerts) says what each covers,
and the [alert reference](./operations/alert-reference.md) what to do when one fires.

### Orphan PVC detection

`KubeDetectOrphanPvc` fires when a PersistentVolumeClaim has been `Bound` for an hour without any pod mounting it. It
only looks at namespaces that an Argo CD Application in the `kubeaid` project deploys to.

It is on by default. A vars file that sets `addMixins` without the `+` drops the defaults, so there you need to add it:

```jsonnet
addMixins+: {
  'orphan-pvc': true,
},
```

### Backups

The backup exporter in the [`kubeaid-agent`](../argocd-helm-charts/kubeaid-agent/README.md) chart alerts on late, failed
and missing backups for Velero and the databases. See the [backup exporter guide](./guides/backup-exporter.md).

### Linux hosts

The [`prometheus-linuxaid`](../argocd-helm-charts/prometheus-linuxaid/README.md) chart is a second Prometheus, for servers
managed with LinuxAid. Its ZFS rules include two for snapshot replication. Both are `critical` and wait 30 minutes:

| Alert | Fires when |
| ----- | ---------- |
| `monitor::system::zfs::snapshot_missing_on_replica` | A snapshot exists on the source but not on the replica |
| `monitor::system::zfs::replica_snapshot_stale` | The newest replicated snapshot of a dataset is more than 2 hours old |

`monitor::security::scan::failing` waits 24 hours, so one failed vulnerability scan doesn't alert.

## See also

- [Prometheus configuration](./kubeaid/prometheus-configuration.md)
- [Backup exporter](./guides/backup-exporter.md)
- [Building kube-prometheus](../build/kube-prometheus/README.md), for contributors
