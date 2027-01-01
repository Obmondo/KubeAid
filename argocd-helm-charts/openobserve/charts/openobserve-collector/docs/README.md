# OpenObserve Collector — Data Collection Reference

This chart deploys an OpenTelemetry Collector stack (agent DaemonSet + gateway StatefulSet) that collects logs, metrics, traces, and Kubernetes object state from your cluster and ships them to OpenObserve.

## Architecture

```
┌─────────────────────────────────────────────────────┐
│  Every Node  — Agent DaemonSet                      │
│  • Pod/container logs     (filelog receiver)        │
│  • Node host metrics      (hostmetrics receiver)    │
│  • Pod/container metrics  (kubeletstats receiver)   │
└─────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────┐
│  Gateway StatefulSet (1 replica)                    │
│  • Kubernetes events       (k8sobjects/events)      │
│  • Kubernetes object state (k8sobjects/*)           │
│  • Node allocatable        (k8s_cluster)            │
│  • Prometheus scraping     (prometheus receiver)    │
│    ├─ cadvisor (container FS IOPS)                  │
│    ├─ kube-state-metrics                            │
│    ├─ CoreDNS                                       │
│    ├─ kube-apiserver                                │
│    ├─ kube-scheduler                                │
│    ├─ kube-controller-manager                       │
│    └─ prometheus-autodiscovery (annotated pods)     │
│  • Distributed traces      (otlp receiver)          │
│  • Service graph: built by OpenObserve from traces  │
└─────────────────────────────────────────────────────┘

     Agents and gateway each send OTLP HTTP to
              ┌─────────────────────────┐
              │   OpenObserve Cloud     │
              │   api.openobserve.ai    │
              └─────────────────────────┘
```

The agents can send their metrics through the gateway instead: see
[Agent metrics through the gateway](../README.md#agent-metrics-through-the-gateway).

## OpenObserve Streams

| Stream | Signal | Source |
|--------|--------|--------|
| `default` (logs) | Logs | Pod/container stdout/stderr, and OTLP logs sent to the gateway |
| `k8s_events` | Logs | Kubernetes Events API |
| `k8s_objects` | Logs | Kubernetes object state (nodes, deployments, etc.) |
| `default` (metrics) | Metrics | kubeletstats, hostmetrics, prometheus, k8s_cluster |
| `default` (traces) | Traces | OTLP instrumented apps |

## Documentation Index

| File | What it covers |
|------|----------------|
| [logs.md](logs.md) | Container logs, Kubernetes events and OTLP logs |
| [metrics.md](metrics.md) | All metrics sources and metric names |
| [k8s-objects.md](k8s-objects.md) | Kubernetes object state collection |
| [traces.md](traces.md) | Distributed tracing and auto-instrumentation |
| [collection-modes.md](collection-modes.md) | Watch vs pull mode: current config, rationale, and migration impact |
