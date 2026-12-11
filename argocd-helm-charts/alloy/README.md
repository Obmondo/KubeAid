# Alloy

## Telemetry collection in KubeAid

Grafana Alloy is Grafana's OpenTelemetry Collector distribution. It collects logs, metrics, and traces and ships
them to a backend. It replaces Grafana Agent and Promtail, both of which are end of life.

The chart wraps the upstream [`alloy`](https://grafana.com/docs/alloy/latest/configure/kubernetes/) chart, so every
value goes under the `alloy:` key.

---

## What you get by default

- **DaemonSet**, one Alloy pod per node
- **Pod logs to Loki** - each pod reads the container log files under `/var/log/pods` for its own node and pushes
  them to the [`loki`](../loki/README.md) chart's gateway at
  `http://loki-gateway.loki.svc.cluster.local/loki/api/v1/push`
- **Bounded stream labels**: `namespace`, `container`, and `stream` (stdout/stderr). The pod name goes into
  **structured metadata** rather than a label, as the [Loki README](../loki/README.md#choosing-labels) recommends
- `/var/log` from the host mounted read-only

The push URL assumes Loki was installed with the release name `loki` in the `loki` namespace. If yours differs,
replace the whole config as shown below.

## Install

Add it as a regular Argo CD application in your `kubeaid-config` repository, pointing at
`argocd-helm-charts/alloy`, and override whatever you need in your cluster's values file. Install the
[`loki`](../loki/README.md) chart first, or change the destination.

## Changing the pipeline

The pipeline lives in `alloy.alloy.configMap.content` in [`values.yaml`](./values.yaml), written in the
[Alloy configuration syntax](https://grafana.com/docs/alloy/latest/get-started/configuration-syntax/). Helm
replaces strings rather than merging them, so to change anything, copy the whole block into your values file and
edit it there:

```yaml
alloy:
  alloy:
    configMap:
      content: |-
        // ... full pipeline ...
```

Common changes:

- **Add a `cluster` label** when several clusters ship into one Loki: add a `stage.static_labels` block with
  `values = { cluster = "<cluster-name>" }` inside `loki.process "pod_logs"`
- **Multi-tenant Loki**: add `tenant_id = "<tenant>"` to the `endpoint` block of `loki.write`, or `basic_auth` if
  the Loki gateway maps users to tenants
- **Metrics to [Mimir](../mimir/README.md)**: add `prometheus.scrape` components forwarding to a
  `prometheus.remote_write` whose endpoint is `http://mimir-gateway.mimir.svc.cluster.local/api/v1/push`. Prometheus
  from `kube-prometheus` already scrapes the cluster, so only do this if you want Alloy instead of Prometheus
  remote write

## Debugging

Alloy serves a UI with the live component graph and each component's health on port `12345`:

```sh
kubectl -n <namespace> port-forward ds/alloy 12345:12345
```

Then open <http://localhost:12345>.
