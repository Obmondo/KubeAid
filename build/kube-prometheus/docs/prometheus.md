# Prometheus Operator Options

Options for `alertmanager`, `prometheus`, and other components can be tuned in your cluster vars file. Refer to the upstream sources for available fields:

- [alertmanager.libsonnet](https://github.com/prometheus-operator/kube-prometheus/blob/main/jsonnet/kube-prometheus/components/alertmanager.libsonnet) — kube-prometheus component defaults
- [AlertmanagerSpec API](https://github.com/prometheus-operator/prometheus-operator/blob/main/Documentation/api.md#alertmanagerspec) — all CR fields, accessible in jsonnet as `alertmanager.alertmanager.spec`
- [alertmanager-mixin config](https://github.com/prometheus/alertmanager/blob/main/doc/alertmanager-mixin/config.libsonnet) — mixin options

## etcd metrics on kubeadm

kubeadm binds the etcd metrics listener to `127.0.0.1:2381`, where Prometheus can't reach it. On
`platform: 'kubeadm'` with the `etcd` mixin enabled, the build adds an `etcd-metrics-proxy`
DaemonSet in `kube-system`. It runs kube-rbac-proxy on each control plane node, on the host network,
listening on the node IP at `etcd_metrics.proxyPort` (2382) and forwarding to
`127.0.0.1:<etcd_metrics.port>`. The `etcd` Service selects these pods, so Prometheus finds every
control plane node without a list of IPs, and scrapes over HTTPS with its service account token.

Set `etcd_metrics.port` where etcd serves metrics on another port. To scrape etcd directly instead,
list the addresses; this only works where etcd listens on them (`listen-metrics-urls`):

```jsonnet
etcd_metrics+: {
  endpoints: ['10.0.0.3', '10.0.0.7', '10.0.0.8'],
},
```

## Deleting metrics using Prometheus Admin APIs

Port-forward the Prometheus server:

```sh
kubectl port-forward pod/prometheus-k8s-0 -n monitoring 9090:9090
```

Ensure `web.enable-admin-api` is enabled — check at `http://localhost:9090/rules`.

Delete metrics via the admin API:

```sh
curl -X POST -g 'http://localhost:9090/api/v1/admin/tsdb/delete_series?match[]=ceph_pool_metadata{job="job"}'
```

> **NOTE:** This does not delete metrics instantly. See [this guide](https://faun.pub/how-to-drop-and-delete-metrics-in-prometheus-7f5e6911fb33) for details. Disable the admin API after cleanup.
