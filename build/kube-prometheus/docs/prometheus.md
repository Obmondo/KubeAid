# Prometheus

## Fields without a setting

The vars file only accepts the names in
[Prometheus configuration](../../../docs/kubeaid/prometheus-configuration.md#settings). Anything else is ignored, so an
upstream field can't be set by writing it there. To make one available, [add a setting](mixins.md#add-a-setting) and use
it in `common-template.jsonnet`.

The fields you can choose from:

- [kube-prometheus component defaults](https://github.com/prometheus-operator/kube-prometheus/tree/main/jsonnet/kube-prometheus/components),
  for example `alertmanager.libsonnet`
- [Prometheus Operator API](https://prometheus-operator.dev/docs/api-reference/api/). In Jsonnet the Alertmanager
  resource's spec is `alertmanager.alertmanager.spec`, and the Prometheus one is `prometheus.prometheus.spec`

## Deleting metrics with the admin API

The admin API is off, because anyone who can reach Prometheus can delete data with it. Turn it on for the job only. If the
`kube-prometheus` app syncs automatically, Argo CD turns it off again.

```sh
kubectl patch prometheus k8s -n monitoring --type merge -p '{"spec":{"enableAdminAPI":true}}'
kubectl rollout status statefulset/prometheus-k8s -n monitoring
kubectl port-forward -n monitoring pod/prometheus-k8s-0 9090:9090
```

`http://localhost:9090/flags` should show `web.enable-admin-api` as `true`. Delete the series, then remove them from
disk:

```sh
curl -X POST -g 'http://localhost:9090/api/v1/admin/tsdb/delete_series?match[]=ceph_pool_metadata{job="job"}'
curl -X POST http://localhost:9090/api/v1/admin/tsdb/clean_tombstones
```

Without the second call the data is hidden from queries at once, but stays on disk until Prometheus next compacts it.
With several replicas, repeat this for each pod.

Turn the admin API off again:

```sh
kubectl patch prometheus k8s -n monitoring --type merge -p '{"spec":{"enableAdminAPI":false}}'
```
