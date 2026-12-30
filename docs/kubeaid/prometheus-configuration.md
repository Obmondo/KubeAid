# Prometheus configuration

KubeAid monitors a cluster with [kube-prometheus](https://github.com/prometheus-operator/kube-prometheus): Prometheus,
Alertmanager, Grafana, node-exporter, kube-state-metrics and the Prometheus Adapter, all in the `monitoring` namespace.

It is not a Helm chart. Each cluster has one Jsonnet file with its settings, and a script turns that file into plain
manifests that Argo CD applies:

```mermaid
flowchart LR
  vars[("vars file<br/>kubeaid-config")]:::repo
  build["build.sh<br/>KubeAid"]:::cli
  out[("manifests<br/>kubeaid-config")]:::repo
  cluster["Your cluster"]:::good

  vars --> build -->|"writes"| out -->|"Argo CD sync"| cluster

  classDef cli fill:#eef2ff,stroke:#6366f1,stroke-width:2px,color:#1e1b4b
  classDef repo fill:#fffbeb,stroke:#d97706,color:#451a03
  classDef good fill:#f0fdf4,stroke:#16a34a,stroke-width:2px,color:#052e16
```

ClusterAid writes the file and runs the first build when it creates the cluster. After that, you edit the file and build
again yourself.

> [!WARNING]
> `clusteraid cluster bootstrap` on a running cluster writes this file again from `general.yaml`, builds and syncs. Add
> `--skip-monitoring-setup` to keep your settings.

This page is for people who run a cluster. To change the build itself, see
[build/kube-prometheus](../../build/kube-prometheus/README.md).

## Change a setting

1. Edit `k8s/<cluster-name>/<cluster-name>-vars.jsonnet` in your kubeaid-config repository. For example, to scrape a new
   namespace and keep metrics longer:

   ```jsonnet
   {
     platform: 'kubeadm',
     prometheus_scrape_namespaces: ['my-app'],
     prometheus+: {
       retention: '30d',
       storage+: { size: '100Gi' },
     },
   }
   ```

   If the file already has a setting, change that line. ClusterAid's file has all of the ones above. If a name is there
   twice, the build stops with `Duplicate field`.

2. [Build the manifests](#build-the-manifests).
3. Review the diff, commit it, and get it merged.
4. Sync the `kube-prometheus` app in Argo CD. If you switched something off, such as an alert set, sync with **Prune**.
   A normal sync leaves the old rules in the cluster, and they keep firing.

A new `storage.size` only counts for new volumes. Grow the existing one yourself, one claim per Prometheus pod:

```bash
kubectl patch pvc prometheus-k8s-db-prometheus-k8s-0 -n monitoring --type merge \
  -p '{"spec":{"resources":{"requests":{"storage":"100Gi"}}}}'
```

The StorageClass must have `allowVolumeExpansion: true`. See [Choose storage](../guides/choose-storage.md).

### When to write `+:`

`name+: { ... }` merges your fields into KubeAid's defaults. `name: { ... }` replaces the whole object. For `addMixins`
that difference matters: without the `+`, every alert set you don't list is switched off.

Names that KubeAid doesn't know are ignored without an error. If a setting has no effect, check its spelling against the
[settings](#settings) below.

## Build the manifests

You need `bash`, `git`, `jq`, `jsonnet` (0.18 or newer) and `gojsontoyaml`. With [Go](https://go.dev/doc/install)
installed, get the last two with:

```bash
go install github.com/google/go-jsonnet/cmd/jsonnet@latest
go install github.com/brancz/gojsontoyaml@latest
export PATH="$PATH:$(go env GOPATH)/bin"
```

On macOS, also run `brew install bash jq` to get a current bash.

Then, in a clone of KubeAid next to your kubeaid-config repository:

```bash
git fetch --tags origin
./build/kube-prometheus/build.sh ../kubeaid-config/k8s/<cluster-name>
```

The manifests land in `k8s/<cluster-name>/kube-prometheus/`. The script deletes that folder first, so anything you
changed there by hand is lost.

The build uses the KubeAid release in the `kubeaid.io/version` label of the cluster's `kube-prometheus` Application
(`argocd-apps/templates/kube-prometheus.yaml`), not the branch you have checked out. That is why the tags must be
fetched. To move to a newer release, change the label and build again.

Add `--commit` to have the script commit the result on a new branch and offer to push it. The other flags are in the
[build README](../../build/kube-prometheus/README.md#flags).

## Settings

`platform` is the only setting every cluster must have: `kubeadm`, `kops`, `eks`, `aks` or `gke`. ClusterAid writes
`kubeadm`. On EKS and AKS, change it to `eks` or `aks`, or you get alerts about an etcd that Prometheus can't see.

### Prometheus

| Setting | Default | What it does |
| ------- | ------- | ------------ |
| `prometheus_scrape_namespaces` | `[]` | Extra namespaces to scrape, see [below](#scrape-another-namespace) |
| `prometheus.retention` | `30d` | How long metrics are kept |
| `prometheus.storage.size` | `30Gi` | Volume size |
| `prometheus.storage.classname` | cluster default | StorageClass of the volume |
| `prometheus.replicas` | `1` | Prometheus pods |
| `prometheus.shards` | unset | Splits the scrape targets over several Prometheus instances |
| `prometheus.ruleSelector` | every rule | Which PrometheusRules this Prometheus loads. `null` loads none |
| `prometheus.remoteWrite` | unset | List of `{ url, remoteTimeout, queueConfig, basicAuth: { secret } }`. The Secret holds `username` and `password` |
| `prometheus.remoteWriteReceiver` | off | `{ enabled: true, outOfOrderTimeWindow: '7d' }` accepts remote-write from elsewhere |
| `prometheus_resources` | 3Gi memory limit | Requests and limits |
| `scrape_scheduler_and_controller_manager` | `false` | Scrape kube-scheduler and kube-controller-manager. kubeadm binds both to 127.0.0.1, so turn this on only where Prometheus can reach them |
| `etcd_metrics.endpoints` | `[]` | IPs of the etcd nodes, `kubeadm` only. See [etcd alerts](#etcdmetricsabsent-fires) |

ClusterAid writes its own values for some of these into the file: 15 days, `50Gi` and a 1Gi memory limit.
It also turns the custom metrics API on and the blackbox exporter off.

### Access from outside

Setting a host name creates an Ingress. All three use cert-manager's `letsencrypt` ClusterIssuer and the `traefik`
IngressClass by default. ClusterAid's issuer is named `letsencrypt-prod`, so on its clusters set that too:

```jsonnet
grafana_ingress_host: 'grafana.example.com',
grafana_ingress_annotations: { 'cert-manager.io/cluster-issuer': 'letsencrypt-prod' },
```

| Setting | Default | What it does |
| ------- | ------- | ------------ |
| `grafana_ingress_host`, `prometheus_ingress_host`, `alertmanager_ingress_host` | unset | Host name. Unset means no Ingress |
| `grafana_ingress_class_name` and the same for the other two | `traefik` | IngressClass. `null` uses the cluster's default class |
| `grafana_ingress_annotations` and the same for the other two | `letsencrypt` issuer | Ingress annotations |
| `traefik_pod_name` | `traefik` | `app.kubernetes.io/name` of your Traefik pods. If Traefik runs under another release name, such as `traefik-internal`, set this too, or the network policies block it and you get a 504 |
| `grafana_blackbox_probe_enabled` and the same for the other two | `true` | Probe the host every 30 minutes with the blackbox exporter |
| `grafana_probe_target` and the same for the other two | unset | `{ url, port }`: probe the in-cluster service instead of the host |

> [!WARNING]
> Prometheus and Alertmanager have no login of their own. An Ingress makes them readable, and Alertmanager's silences
> writable, for anyone who can reach the host. Use an internal IngressClass, or annotations that put a login in front.

### Grafana settings

| Setting | Default | What it does |
| ------- | ------- | ------------ |
| `grafana_root_url` | empty | Public URL, needed for Keycloak logins |
| `grafana_keycloak_enable` and `grafana_keycloak_*` | off | [Keycloak login](../../build/kube-prometheus/NOTES.md#integrate-keycloak-with-grafana) |
| `grafana_dashboards` | `{}` | [Your dashboards](#add-a-grafana-dashboard) |
| `grafana_plugins` | `[]` | Plugins to install at start |
| `grafana_external_datasources` | `[]` | Extra data sources |
| `grafana_external_env_vars` | `[]` | Extra environment variables for the pod |
| `grafana_prometheus_datasource_url` | the local Prometheus | Point this at Mimir to query long-term metrics |
| `loki` | off | [Loki data sources](../../build/kube-prometheus/docs/grafana.md#loki-data-sources) |
| `grafana_enable_gzip` | `false` | [Response compression](../../build/kube-prometheus/docs/grafana.md#response-compression-gzip) |
| `grafana_resources` | 350Mi memory limit | Requests and limits |

### Everything else

| Setting | Default | What it does |
| ------- | ------- | ------------ |
| `kube_prometheus_version` | set in the KubeAid release | [Upgrades](#upgrade-kube-prometheus) |
| `addMixins`, `mixin_configs`, `excluded_alerts`, `alert_namespace_selector` | see [Alerts](#alerts) | Which alerts exist |
| `alertmanager_replicas` | `1` | Alertmanager pods |
| `alertmanager_extra_ingress` | `[]` | Extra NetworkPolicy ingress rules for Alertmanager |
| `connect_obmondo`, `certname` | `false`, unset | Send alerts to [Obmondo](https://obmondo.com). `certname` is `<cluster>.<customerid>` |
| `connect_keda` | `false` | Let KEDA query Prometheus |
| `enable_custom_metrics_apiservice` | `false` | [Autoscaling on custom metrics](#pod-autoscaling-with-custom-metrics) |
| `prometheus_adapter_additional_rules` | `[]` | Extra rules for the Prometheus Adapter |
| `prometheus_adapter_prometheus_url` | the local Prometheus | Where the adapter sends its queries |
| `blackbox-exporter` | `true` | Install the blackbox exporter. Quote the name in Jsonnet |
| `blackbox_exporter_modules`, `blackbox_exporter_oauth_modules`, `blackbox_exporter_client_cert_modules` | `{}` | Extra probe modules, the last two for targets that need an OAuth2 client or a client certificate |

Every component has a `*_resources` setting. The names and all defaults are in
[`default_vars.libsonnet`](../../build/kube-prometheus/lib/default_vars.libsonnet).

## Scrape another namespace

```jsonnet
prometheus_scrape_namespaces: ['my-app', 'rook-ceph'],
```

Prometheus only has access to the namespaces in this list and to the ones KubeAid adds: `default`, `kube-system`,
`monitoring`, `argocd`, `cert-manager` and `traefik`, plus `sealed-secrets`, `keycloakx` and `obmondo` when their
features are on. A ServiceMonitor, PodMonitor, Probe or ScrapeConfig in any other namespace is ignored.

PrometheusRules follow the same list with one exception: rules in `default` and `kube-system` are only loaded when you
list those namespaces yourself.

After the sync, open the Prometheus UI and look for your targets under **Status > Target health**:

```bash
kubectl port-forward -n monitoring svc/prometheus-k8s 9090:9090
```

## Alerts

### Switch alert sets on and off

A mixin is a set of alerts, often with dashboards. `addMixins` switches them:

```jsonnet
addMixins+: {
  velero: true,
  'cilium-enterprise': false,
},
```

Some sets, such as `velero`, watch an app in its own namespace. [Add that namespace](#scrape-another-namespace) too,
or the alerts never fire.

| Mixin | Default | Covers |
| ----- | ------- | ------ |
| `argo-cd` | on | Apps in the `kubeaid` project out of sync or unhealthy for 2 hours |
| `cert-manager` | on | Certificates close to expiry or not ready. [Needs cert-manager's metrics](../operations/alert-reference.md#metrics-to-switch-on) |
| `cilium-enterprise` | on | Cilium agent, operator and policy drops |
| `etcd` | on | etcd health, and missing etcd metrics |
| `hpa-maxed-out` | on | Autoscalers stuck at their maximum |
| `kubernetes-version-info` | on | Kubernetes versions near or past end of support |
| `mdraid` | on | Degraded or failed software RAID |
| `orphan-pvc` | on | Volumes no pod uses |
| `sealedsecrets` | on | Secrets that can't be unsealed. [Needs Sealed Secrets' metrics](../operations/alert-reference.md#metrics-to-switch-on) |
| `blackbox-exporter` | off | Failed probes, slow answers and expiring certificates |
| `ceph` | off | Rook Ceph |
| `constant-node-name` | off | [Hetzner bare-metal host names](../../build/kube-prometheus/mixins/constant-node-name/readme.md) |
| `keycloak` | off | Failed logins, plus two dashboards |
| `kubelet-cert-expiry` | off | kubelet certificates about to expire |
| `loki`, `mimir` | off | The Loki and Mimir charts |
| `node-count-monthly-status` | off | Obmondo's monthly node count |
| `opencost`, `opensearch`, `rabbitmq` | off | Those apps |
| `smartmon` | off | Disk SMART errors |
| `velero` | off | Failed and missing Velero backups |
| `zfs` | off | ZFS pools that are not online |

The [alert reference](../operations/alert-reference.md) explains each of KubeAid's own alerts.

`mixin_configs` passes options to a mixin, by name. The options are the `_config` keys in the mixin's source. For
example, this makes the Keycloak alert fire at 50% failed logins instead of 30%:

```jsonnet
mixin_configs+: {
  keycloak+: { keycloakFailedLoginRatio: '0.5' },
},
```

### Silence noisy alerts

```jsonnet
// Drop these alerts everywhere
excluded_alerts: ['KubeJobNotCompleted'],
// Skip these namespaces in the pod, deployment, job, quota and volume alerts
alert_namespace_selector: 'namespace!~"dev-.*"',
```

To skip an alert for some labels only, add a route to the Alertmanager configuration instead.

### Add your own alerts

Save a `PrometheusRule` as a file in `k8s/<cluster-name>/k8s-configs/`, commit it, and sync the `k8s-configs` app. Its
namespace must be one whose rules Prometheus loads. `monitoring` always works:

```yaml
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: my-app
  namespace: monitoring
spec:
  groups:
    - name: my-app
      rules:
        - alert: MyAppDown
          expr: absent(up{job="my-app"} == 1)
          for: 10m
          labels:
            severity: critical
          annotations:
            summary: my-app has no healthy target
```

Don't put it in the generated `kube-prometheus/` folder, which the next build deletes. To share an alert with every
KubeAid cluster, [add a mixin](../../build/kube-prometheus/docs/mixins.md).

### Send alerts somewhere

Alertmanager reads its configuration from the key `alertmanager.yaml` in the Secret `alertmanager-main`. Write that file,
here for Slack:

```yaml
route:
  receiver: slack
  group_by: [namespace]
  routes:
    # Watchdog always fires; InfoInhibitor only exists to mute other alerts
    - receiver: "null"
      matchers: ['alertname =~ "Watchdog|InfoInhibitor"']
receivers:
  - name: "null"
  - name: slack
    slack_configs:
      - api_url: https://hooks.slack.com/services/<your-webhook>
        channel: '#alerts'
        send_resolved: true
```

Seal it into your kubeaid-config repository and delete the plain file:

```bash
mkdir -p k8s/<cluster-name>/sealed-secrets/monitoring
kubectl create secret generic alertmanager-main --namespace monitoring \
  --from-file=alertmanager.yaml --dry-run=client -o yaml |
  kubeseal --controller-namespace sealed-secrets --controller-name sealed-secrets-controller \
    --format yaml > k8s/<cluster-name>/sealed-secrets/monitoring/alertmanager-main.yaml
rm alertmanager.yaml
```

With `connect_obmondo: false`, the build also writes an `alertmanager-main` Secret, whose receivers send nothing.
Replace it with yours in this order:

1. Let Sealed Secrets take over the Secret that is in the cluster. Do this before you merge, or it refuses yours:

   ```bash
   kubectl annotate secret alertmanager-main -n monitoring sealedsecrets.bitnami.com/managed=true
   ```

2. Delete `k8s/<cluster-name>/kube-prometheus/alertmanager-secret.yaml`, now and after every later build.
3. Commit both changes and get them merged. The `secrets` app syncs by itself.
4. Check that the sealed secret has `True` under `SYNCED`. Then sync `kube-prometheus` with pruning.

   ```bash
   kubectl get sealedsecret,secret alertmanager-main -n monitoring
   ```

If it says `already exists and is not managed by SealedSecret`, do step 1 and restart the controller with
`kubectl -n sealed-secrets rollout restart deploy/sealed-secrets-controller`.

With `connect_obmondo: true` the build leaves the Secret to you:

- If `general.yaml` has `obmondo.monitoring: true`, ClusterAid already wrote `alertmanager-main.yaml` and
  `obmondo-clientcert.yaml` to `k8s/<cluster-name>/sealed-secrets/monitoring/`. Change the first one there.
- Otherwise, copy one of the [examples](../../build/kube-prometheus/examples/alertmanager-config/) to that folder as
  `alertmanager-main.yaml`. They send to Obmondo, or to Obmondo and Slack. Remove `group_interval` under `global:` from
  your copy, because Alertmanager only accepts it in a route. If the cluster still has the Secret from the build, follow
  the four steps above.

The configuration in these files, under `spec.template.data`, isn't encrypted. Seal a Slack webhook on its own, and use
it as `api_url: {{ index . "slack-url" }}`, as the Slack example does:

```bash
kubectl create secret generic alertmanager-main --namespace monitoring \
  --from-literal=slack-url='https://hooks.slack.com/services/<your-webhook>' --dry-run=client -o yaml |
  kubeseal --controller-namespace sealed-secrets --controller-name sealed-secrets-controller \
    --format yaml --merge-into k8s/<cluster-name>/sealed-secrets/monitoring/alertmanager-main.yaml
```

If ClusterAid didn't write `obmondo-clientcert.yaml`, seal the client certificate you get from Obmondo:

```bash
kubectl create secret tls obmondo-clientcert --namespace monitoring --dry-run=client \
  --key=./private.key --cert=./cert.pem -o yaml |
  kubeseal --controller-namespace sealed-secrets --controller-name sealed-secrets-controller \
    --format yaml > k8s/<cluster-name>/sealed-secrets/monitoring/obmondo-clientcert.yaml
```

To check that alerts arrive, open Alertmanager with
`kubectl port-forward -n monitoring svc/alertmanager-main 9093:9093` and compare its list with your channel.

## Grafana

### Log in

```bash
kubectl port-forward -n monitoring svc/grafana 3000:3000
```

Then open `http://localhost:3000`. Without Keycloak, Grafana starts with its own default login, `admin` and `admin`.

> [!WARNING]
> Set an admin password or Keycloak before you give Grafana a public host name. Grafana has no persistent volume, so a
> password changed in the UI is back to the default after a restart.

To set the password, seal a Secret with it and pass it to the pod:

```jsonnet
grafana_external_env_vars: [
  {
    name: 'GF_SECURITY_ADMIN_PASSWORD',
    valueFrom: { secretKeyRef: { name: 'grafana-admin', key: 'password' } },
  },
],
```

For a team, use [Keycloak](../../build/kube-prometheus/NOTES.md#integrate-keycloak-with-grafana).

### Add a Grafana dashboard

A dashboard made in the UI is lost when the pod restarts. To keep it, save its JSON in your kubeaid-config repository and
import it. The path is relative to the vars file:

```jsonnet
grafana_dashboards: {
  'My team': {
    'my-app.json': (import 'dashboards/my-app.json'),
  },
},
```

`My team` is the folder in Grafana. The [Grafana page](../../build/kube-prometheus/docs/grafana.md) explains how to
export the JSON and how to change a dashboard later.

## Pod autoscaling with custom metrics

The Prometheus Adapter can hand your application's own metrics to a HorizontalPodAutoscaler (HPA).

> [!WARNING]
> Don't use this and [KEDA](../../argocd-helm-charts/keda/README.md) on the same Deployment. Both create an HPA, and the
> two change the replica count against each other.

You need:

- A Service and a ServiceMonitor for the application, in a [scraped namespace](#scrape-another-namespace).
- The metric in Prometheus with `namespace` and `pod` labels. A ServiceMonitor adds both.
- `enable_custom_metrics_apiservice: true` in the vars file, then a build and a sync. ClusterAid already sets it.

Check that the API is there:

```bash
kubectl api-versions | grep custom.metrics.k8s.io
```

### Scale on a metric as it is

Every metric with a `namespace` and a `pod` label is available without further setup. Counters are turned into a
per-second rate and lose their `_total` ending: `http_requests_total` becomes `http_requests`.

For a gauge `queue_length` in the namespace `my-app`:

```bash
kubectl get --raw '/apis/custom.metrics.k8s.io/v1beta1/namespaces/my-app/pods/*/queue_length' | jq
```

The answer has one item per pod, with its current value. If that works, use the metric in an HPA:

```yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: my-app
  namespace: my-app
spec:
  minReplicas: 2
  maxReplicas: 5
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: my-app
  behavior:
    scaleDown:
      stabilizationWindowSeconds: 50
    scaleUp:
      stabilizationWindowSeconds: 0
      policies:
        - type: Percent
          value: 50
          periodSeconds: 15
  metrics:
    - type: Resource
      resource:
        name: cpu
        target:
          type: Utilization
          averageUtilization: 50
    - type: Pods
      pods:
        metric:
          name: queue_length
        target:
          type: AverageValue
          averageValue: 80
```

For a `Pods` metric the HPA compares the average over all pods with the target. With several metrics, it computes a
replica count for each and uses the highest.

### Scale on a PromQL expression

To combine metrics, add an adapter rule. This one adds two gauges per pod and publishes the result as
`busy_optimizers_pct`:

```jsonnet
prometheus_adapter_additional_rules: [
  {
    seriesQuery: 'optimization_tests_inprogress{namespace!="",pod!=""}',
    name: { as: 'busy_optimizers_pct' },
    resources: {
      overrides: {
        namespace: { resource: 'namespace' },
        pod: { resource: 'pod' },
      },
    },
    metricsQuery: '(sum(optimization_tests_inprogress{<<.LabelMatchers>>}) by (<<.GroupBy>>) + sum(optimization_requests_inprogress{<<.LabelMatchers>>}) by (<<.GroupBy>>)) * 100',
  },
],
```

`seriesQuery` finds the pods, `resources.overrides` says which label is which Kubernetes resource, and `metricsQuery` is
the value. Build, sync, wait a minute, and check it with the same `kubectl get --raw` command and the new name. Then use
it in the HPA like any other metric.

More on this: [adapter rule reference](https://github.com/kubernetes-sigs/prometheus-adapter/blob/master/docs/config.md)
and the [HPA documentation](https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale/).

## Upgrade kube-prometheus

Each KubeAid release contains several kube-prometheus versions and a default one. Which one fits your Kubernetes version
is in the [compatibility table](../../build/kube-prometheus/README.md#compatibility).

1. If your cluster's KubeAid release doesn't contain the version you want, first move the `kubeaid.io/version` label to
   one that does. See [Update KubeAid Argo CD apps](../operations/update-kubeaid-argocd-apps.md).
2. Set `kube_prometheus_version` in the vars file.
3. [Build](#build-the-manifests), review the diff, merge and sync.

Do this before a Kubernetes upgrade when your current version doesn't support the new Kubernetes.

## Troubleshooting

### The build stops with "No such file or directory"

If the missing file is under a temporary directory, as in
`line 268: /tmp/tmp.XXXX/alertmanager-alertmanager: No such file or directory`, run the build again. The script can read
a file just before `jsonnet` has written it.

### The build says "kubeaid ref ... not found"

Your clone doesn't have the release in the `kubeaid.io/version` label. Run `git fetch --tags origin` in the KubeAid clone.

### The build says "Libraries not found"

`kube_prometheus_version` names a version that the cluster's KubeAid release doesn't contain. Use one that it does, listed
under `build/kube-prometheus/libraries/` in that release. Deleting or reinstalling libraries in your clone doesn't help,
because the build doesn't use the files in your working tree.

### A target or alert is missing

Check that the namespace is in `prometheus_scrape_namespaces`, that you built and synced after adding it, and that the
monitor exists:

```bash
kubectl get servicemonitors,podmonitors,prometheusrules -A
```

### EtcdMetricsAbsent fires

Prometheus has no etcd to scrape. On clusters from ClusterAid, etcd's metrics aren't open to Prometheus, so switch the
etcd alerts off:

```jsonnet
addMixins+: { etcd: false },
```

Then [build the manifests](#build-the-manifests), merge, and sync `kube-prometheus` with **Prune**, which removes the
old rules.

On a kubeadm cluster of your own, etcd serves metrics on 127.0.0.1 by default. It must listen on an address Prometheus
can reach (`--listen-metrics-urls`), your firewall must allow it, and the node IPs must be in the vars file. Add `port`
if it isn't 2381:

```jsonnet
etcd_metrics+: { endpoints: ['10.0.0.11', '10.0.0.12', '10.0.0.13'] },
```

The build puts them in `etcd-endpointSlice.yaml`. KubeAid's Argo CD chart
[excludes EndpointSlices](../../argocd-helm-charts/argo-cd/README.md), so Argo CD doesn't apply that file. Apply it with
`kubectl apply -f` after each change.

### Reset the Grafana password

```bash
kubectl exec -it -n monitoring deploy/grafana -c grafana -- \
  grafana cli --homepath /usr/share/grafana admin reset-admin-password '<new-password>'
```

It lasts until the pod restarts. Restarting the pod also brings back the configured or default password. With Keycloak
enabled there is no local admin user to reset.

## See also

- [Monitoring overview](../monitoring.md), with the log stacks
- [Building kube-prometheus](../../build/kube-prometheus/README.md)
