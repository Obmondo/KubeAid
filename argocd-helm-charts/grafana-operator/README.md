# Grafana operator

The [Grafana operator](https://grafana.github.io/grafana-operator/) manages Grafana instances, dashboards, data
sources and alerts as Kubernetes resources. KubeAid's monitoring brings its own Grafana, so you need this chart only
to manage other instances.

## Install

[Add the Argo CD app](../Readme.md#add-an-app), and add `ServerSideApply=true` to its `syncOptions`: the `grafanas` CRD
is too large for a normal apply. The chart installs the operator and its CRDs, but no Grafana.

## Configuration

By default the operator watches all namespaces. To limit it to its own:

```yaml
grafana-operator:
  namespaceScope: true
```

## Create a Grafana

```yaml
apiVersion: grafana.integreatly.org/v1beta1
kind: Grafana
metadata:
  name: grafana
  labels:
    dashboards: grafana
spec:
  config:
    log:
      mode: console
```

Dashboards and data sources pick their Grafana by label, with `spec.instanceSelector`.

## Check it works

```bash
kubectl get grafanas -A
```
