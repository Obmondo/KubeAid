# Alloy

## Telemetry collection in KubeAid

Grafana Alloy is Grafana's OpenTelemetry Collector distribution. It collects logs, metrics, and traces and ships
them to a backend. It replaces Grafana Agent and Promtail, both of which are end of life.

The chart wraps the upstream [`alloy`](https://grafana.com/docs/alloy/latest/configure/kubernetes/) chart, so every
value goes under the `alloy:` key.

---

## What you get by default

KubeAid sets no values for this chart. You always supply the pipeline in your `kubeaid-config` repository, because
what Alloy collects and where it sends it is different for each cluster.

With no values, the upstream defaults apply:

- **DaemonSet**, one Alloy pod per node
- **An example pipeline** (`config/example.alloy` in the upstream chart). It only runs `discovery.kubernetes`
  components. It collects nothing and ships nothing
- **The `PodLogs` CRD** (`monitoring.grafana.com`)
- **A UI** with the live component graph on port `12345`
- **Anonymous usage reporting** to Grafana Labs (`alloy.alloy.enableReporting: true`)
- `/var/log` from the host is **not** mounted

## Install

Add it as a regular Argo CD application in your `kubeaid-config` repository, pointing at
`argocd-helm-charts/alloy`, and put the pipeline in your cluster's values file.

You can install the chart more than once, with different release names, when the pipelines need different
controller types. For example, a DaemonSet for logs and a single-replica Deployment for Prometheus rules.

## Writing the pipeline

The pipeline goes in `alloy.alloy.configMap.content`, written in the
[Alloy configuration syntax](https://grafana.com/docs/alloy/latest/get-started/configuration-syntax/).

The addresses below assume that [`loki`](../loki/README.md) and [`mimir`](../mimir/README.md) are installed with
the release names `loki` and `mimir`. Replace `<namespace>` with the namespace of each.

### Pod logs to Loki

[`loki.source.kubernetes`](https://grafana.com/docs/alloy/latest/reference/components/loki/loki.source.kubernetes/)
reads the logs through the Kubernetes API, so no host mount is necessary. One replica is enough for a small
cluster:

```yaml
alloy:
  controller:
    type: deployment
  alloy:
    enableReporting: false
    configMap:
      content: |-
        discovery.kubernetes "pods" {
          role = "pod"
        }

        loki.source.kubernetes "pods" {
          targets    = discovery.kubernetes.pods.targets
          forward_to = [loki.write.default.receiver]
        }

        loki.write "default" {
          endpoint {
            url = "http://loki-gateway.<namespace>.svc.cluster.local/loki/api/v1/push"
          }
        }
```

Loki in KubeAid runs single tenant (`auth_enabled: false`), so `loki.write` needs no `tenant_id`.

### Prometheus rules to the Mimir ruler

When Prometheus remote-writes to Mimir, the Mimir ruler evaluates the alert and recording rules.
[`mimir.rules.kubernetes`](https://grafana.com/docs/alloy/latest/reference/components/mimir/mimir.rules.kubernetes/)
reads the `PrometheusRule` resources in the cluster and loads them into the ruler. Run it as one replica, so only
one instance writes to the ruler API:

```yaml
alloy:
  controller:
    type: deployment
    replicas: 1
  alloy:
    enableReporting: false
    configMap:
      content: |-
        mimir.rules.kubernetes "default" {
          address = "http://mimir-gateway.<namespace>.svc.cluster.local"
        }
```

Mimir in KubeAid runs with `multitenancy_enabled: false`, so the component needs no `tenant_id`. Use the
`rule_selector` and `rule_namespace_selector` blocks to load only some of the rules.

The upstream chart's ClusterRole already lets Alloy read `PrometheusRule` resources and namespaces.

## Debugging

Alloy serves a UI with the live component graph and each component's health on port `12345`:

```sh
kubectl -n <namespace> port-forward <daemonset or deployment>/alloy 12345:12345
```

Then open <http://localhost:12345>.
