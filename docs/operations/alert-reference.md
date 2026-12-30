# Alert reference

What KubeAid's own alerts mean, and what to look at first. Which sets are switched on, how to silence one and how to
send alerts to Slack is in [Prometheus configuration](../kubeaid/prometheus-configuration.md#alerts).

An alert that isn't here comes from an upstream project:

- Most `Kube...`, `Node...`, `Prometheus...` and `Alertmanager...` alerts have a page in the
  [kube-prometheus runbooks](https://runbooks.prometheus-operator.dev/). If there is none, use the alert's description.
  `KubeHpaMaxedOut` is there too, and `KubeDetectOrphanPvc` is [ours](#volumes).
- For Ceph, etcd, cert-manager, Cilium and the other sets, start with the alert's own description.
- `monitor::...` alerts are about Linux servers and come from the
  [prometheus-linuxaid](../../argocd-helm-charts/prometheus-linuxaid/README.md) chart.

## Start here

1. Read the description in the alert. It names the node, app or volume.
2. Open Prometheus and run the alert's query, to see whether it is still true:

   ```bash
   kubectl port-forward -n monitoring svc/prometheus-k8s 9090:9090
   ```

   The queries are under **Alerts** on <http://localhost:9090>.
3. Look at what changed last: recent syncs in Argo CD, and `kubectl get events -A --sort-by=.lastTimestamp`.

`critical` means that something is broken or data is at risk. `warning` can wait until working hours.

> [!IMPORTANT]
> Prometheus only reads metrics and rules from the namespaces it knows. For an app elsewhere, for example Velero in
> `velero`, [add its namespace](../kubeaid/prometheus-configuration.md#scrape-another-namespace). Without that, its alerts
> never fire, even if you switched them on.

### Metrics to switch on

ClusterAid installs cert-manager and Sealed Secrets before Prometheus, with their metrics off. Until you switch them on,
`CertManagerAbsent` fires, and the alerts about certificates and sealed secrets can't. After the first sync of
`kube-prometheus`, set this in your kubeaid-config repository, under the keys that are already in the files:

```yaml
# argocd-apps/values-cert-manager.yaml
cert-manager:
  prometheus:
    enabled: true

# argocd-apps/values-sealed-secrets.yaml
sealed-secrets:
  metrics:
    serviceMonitor:
      enabled: true
```

Then sync the apps `cert-manager` and `sealed-secrets`. Another `clusteraid cluster bootstrap` writes both files again,
so put the change back after it.

## Argo CD

On by default. Only apps in the Argo CD project `kubeaid` count.

| Alert | Severity | Means | Check first |
| --- | --- | --- | --- |
| `ArgoCdAppOutOfSync` | warning | Apps have differed from Git for 2 hours. `root` is left out | The app's diff in Argo CD. Sync it, or see [drift detection](../kubeaid/gitops-drift-detection.md) |
| `ArgoCdAppUnhealthy` | warning | Apps have been unhealthy for 2 hours. `Progressing` doesn't count, and `secrets` is left out | The red resource in the app's tree, then its events and logs |

## Kubernetes

| Alert | Severity | Set, default | Means | Check first |
| --- | --- | --- | --- | --- |
| `CertManagerAbsent` | critical | `cert-manager`, on | Prometheus finds no cert-manager, so no certificate alert can fire | Whether [its metrics are on](#metrics-to-switch-on), then the pods in `cert-manager` |
| `EtcdMetricsAbsent` | warning | `etcd`, on | Prometheus finds no etcd, so no etcd alert can fire. Only with `platform: 'kubeadm'` | [What to set](../kubeaid/prometheus-configuration.md#etcdmetricsabsent-fires). On clusters from ClusterAid, switch the set `etcd` off |
| `KubernetesVersionInfoEos` | warning, critical | `kubernetes-version-info`, on | Security support ends within 30 days, or has ended | [Upgrade the cluster](../getting-started/basic-operations.md#cluster-upgrade) |
| `KubernetesVersionInfoEol` | warning, critical | `kubernetes-version-info`, on | End of life is within 60 days, or has passed | The same |
| `KubeletClientCertExpiry`, `KubeletServerCertExpiry` | critical | `kubelet-cert-expiry`, off | A node's certificate wasn't renewed and is about to expire. With a one-year certificate, less than a day is left | `kubectl get csr` for requests that wait for approval, then the kubelet log on the node |
| `KubeNodePressure` | info | `node-pressure`, on | A node runs short of memory, disk or process IDs. It comes from kube-prometheus itself. The KubeAid set only adds it for v0.13 and v0.14 | `kubectl describe node <node>`, under Conditions |
| `BareMetalNodeLabelsMissingOrMismatch` | warning | `constant-node-name`, off | A Hetzner server has a name that can change, or Prometheus gets no node labels | [Bare-metal node names](../../build/kube-prometheus/mixins/constant-node-name/readme.md) |

> [!NOTE]
> The two `KubernetesVersionInfo` alerts read the metrics `kubernetes_version_info_eos` and `kubernetes_version_info_eol`.
> No chart in this repository exports them. If the query returns nothing in your Prometheus, these alerts can't fire, and
> you have to follow the [Kubernetes release dates](https://kubernetes.io/releases/) yourself.

## Volumes

| Alert | Severity | Set, default | Means | Check first |
| --- | --- | --- | --- | --- |
| `KubeDetectOrphanPvc` | warning | `orphan-pvc`, on | A volume has been in use by no pod for an hour. Only in namespaces of apps in the Argo CD project `kubeaid` | Whether the app was removed or only scaled to zero. See below |

An orphan volume often holds the only copy of the data of an app you removed. Look at what is in it and take a backup
before you delete the claim. Deleting the claim deletes the data if the reclaim policy is `Delete`:

```bash
kubectl get pvc <name> -n <namespace> -o jsonpath='{.spec.volumeName}'
kubectl get pv <volume> -o jsonpath='{.spec.persistentVolumeReclaimPolicy}'
```

## Disks

| Alert | Severity | Set, default | Means | Check first |
| --- | --- | --- | --- | --- |
| `HostRaidDiskFailure` | critical | `mdraid`, on | A disk in a software RAID has failed. The array still runs on the others | `cat /proc/mdstat` on the node |
| `HostRaidDiskDegraded` | critical | `mdraid`, on | An array is inactive, so nothing can use it | `cat /proc/mdstat`, then `mdadm --detail <device>` |
| `ZFSPoolStatus` | critical | `zfs`, off | A pool isn't `online` | `zpool status -x` on the node |
| `SmartMonDevicePercentageUsed` | critical | `smartmon`, off | An NVMe disk has passed the lifetime its maker planned for | Plan a new disk |
| `SmartMonUdmaCrcErrorCountRawValue` | critical | `smartmon`, off | Errors between the disk and the controller | The cable or slot first, it is often not the disk |
| `SmartMonDeviceSmartHealthy` | critical | `smartmon`, off | The disk reports that it is failing | Replace the disk |
| `SmartMonReallocatedSectorCtRawValue` | critical | `smartmon`, off | The disk has replaced too many bad sectors | Replace the disk |

To swap a disk, follow [Replace a failed disk](./fixing-a-k8s-node-disk.md).

The first two `SmartMon` alerts need the [smartmon-exporter](../../argocd-helm-charts/smartmon-exporter/README.md)
chart. The last two read metrics that the exporter doesn't have (`smartmon_...`), so on a Kubernetes node they can't
fire. The exporter chart has its own alerts, such as `SmartCTLDeviceStatus` for a failing disk. They're off by default:

```yaml
prometheus-smartctl-exporter:
  prometheusRules:
    enabled: true
```

## Backups

| Alert | Severity | Means | Check first |
| --- | --- | --- | --- |
| `VeleroUnsuccessfulBackup` | warning | The newest good backup is older than 24 hours, or 6 hours for a `6hrly` schedule | `kubectl -n velero exec deploy/velero -- /velero backup get`, then the same with `backup logs <backup>` |
| `VeleroNoFirstSuccessfulBackup` | critical | Velero has run for 25 hours, and a schedule has no good backup yet | Bucket name and credentials: `kubectl get backupstoragelocation -n velero` |

Both are in the set `velero`, which is off by default. They only see schedules with `6hrly`, `daily` or `weekly` in the
name. The 24 hours also count for weekly schedules, so a cluster with nothing but a weekly one gets the warning for most
of the week.

The backup exporter has more alerts, also for the databases and the Sealed Secrets keys:
[list](../guides/backup-exporter.md#alerts) and [what to do](../guides/backup-exporter.md#when-an-alert-fires).

### CloudNativePG

These come with the [cloudnative-pg](../../argocd-helm-charts/cloudnative-pg/readme.md) chart and are off by default
(`cloudnative-pg.monitoring.prometheusRule.enabled`).

| Alert | Severity | Means | Check first |
| --- | --- | --- | --- |
| `CNPGClusterNoRecentBackup` | critical | No good base backup in 24 hours, or never | `kubectl get backups.postgresql.cnpg.io -n <namespace>` |
| `CNPGClusterWALArchivingStale` | warning | WAL files are waiting, and none was archived for 5 minutes | The log of the database pod, and the bucket's credentials |
| `CNPGClusterWALArchivingFailing` | warning | Archiving a WAL file fails | The same. If it goes on, the volume fills up |
| `CNPGClusterLowRecoverability` | warning | The oldest point you can restore to is more than 30 days old | Compare with your `retentionPolicy`. With 30 days or more, this always fires; raise `firstRecoverabilityPointMaxAgeSeconds` |

`CNPGClusterNoRecentBackup` and `CNPGClusterLowRecoverability` need the Barman Cloud plugin. They stay silent for
clusters that still back up with `barmanObjectStore`.

## Websites

The set `blackbox-exporter` is off by default. It watches the addresses you probe, and also needs
`'blackbox-exporter': true` in the vars file. ClusterAid writes `false` there.

| Alert | Severity | Means | Check first |
| --- | --- | --- | --- |
| `BlackboxHttpEndpointDown` | critical | The probe has failed for 5 minutes | Open the address yourself, then check the app, the Ingress and DNS |
| `BlackboxHttp5xxErrors` | critical | The server answers with an error 500 or higher | The app's log |
| `BlackboxDnsResolutionFailure` | critical | The name doesn't resolve | The DNS record |
| `BlackboxVeryHighLatency` | critical | An answer takes more than 5 seconds | CPU, memory and database of the app |
| `BlackboxHighLatency` | warning | An answer takes more than 2 seconds | The same |
| `BlackboxTlsCertificateExpiringSoon` | critical | The certificate expires in less than 7 days | `kubectl describe certificate -n <namespace>` |
| `BlackboxTlsCertificateExpiring` | warning | The certificate expires in less than 15 days | The same |
| `BlackboxTooManyRedirects` | warning | More than 5 redirects | The app's own URL setting, and redirects from HTTP to HTTPS |
| `BlackboxSlowDnsResolution` | warning | DNS takes more than a second | CoreDNS, and the DNS provider |

## Login

| Alert | Severity | Set, default | Means | Check first |
| --- | --- | --- | --- | --- |
| `KeycloakFailedLoginsHigh` | warning | `keycloak`, off | More than 30% of the logins to one client failed in 10 minutes, and at least 20 | The cause, with the query below. A broken client setting and a password attack look the same at first |

```promql
sum by (error) (increase(keycloak_user_events_total{event="login", error!=""}[10m]))
```

The [keycloakx](../../argocd-helm-charts/keycloakx/README.md) chart counts logins by default. A Keycloak you installed in
another way needs `KC_EVENT_METRICS_USER_ENABLED=true` and `KC_EVENT_METRICS_USER_TAGS=realm,clientId`.

## Runtime security

These come with the [tetragon](../../argocd-helm-charts/tetragon/README.md) chart, which ClusterAid installs if you set
`cluster.security.runtimeDetection`. They need `tetragon` in
[`prometheus_scrape_namespaces`](../kubeaid/prometheus-configuration.md#scrape-another-namespace).

| Alert | Severity | Means | Check first |
| --- | --- | --- | --- |
| `TetragonKernelModuleLoaded` | critical | A program loaded a kernel module, which attackers do to hide | Whether you expect it from this program. If so, add its full path to `kubeaid.prometheusRule.kernelModuleAllowlist` |
| `TetragonPrivilegesRaised` | warning | A process became root or gained capabilities | The program and pod in the alert, and whether that app has a reason to do this |
| `TetragonBpfProgramLoaded` | warning | A program loaded BPF code. Only with the policy `bpf`, off by default | The program. Cilium and Tetragon do this all the time, others rarely |

## Vulnerabilities

These are lists of work, not outages.

| Alert | Severity | Chart | Means | Check first |
| --- | --- | --- | --- | --- |
| `ClusterVulnerabilityBacklogCritical` | critical | [trivy-operator](../../argocd-helm-charts/trivy-operator/README.md) | Images have a vulnerability with a CVSS score of 9 or higher | The images in the description. Update the chart or the tag |
| `ClusterVulnerabilityBacklogWarning` | warning | trivy-operator | The same, for scores from 7.5 to below 9 | The same |
| `TrivyOperatorMetricsMissing` | critical | trivy-operator | No scan results for an hour. The cluster isn't scanned, which is not the same as clean | The pods in the operator's namespace |
| `ImageOutdatedAndVulnerable` | warning | [kubeaid-security-exporter](../../argocd-helm-charts/kubeaid-security-exporter/README.md) | More than 20 vulnerable images have a newer version | `kubectl get vulnerabilityreports -A` |

## Logs

| Alert | Severity | Chart | Means | Check first |
| --- | --- | --- | --- | --- |
| `NoOutputBytesProcessed` | critical | [fluent-bit](../../argocd-helm-charts/fluent-bit/Readme.md) | A Fluent Bit pod has sent no logs for 15 minutes | Its log, and whether the log server answers |

## For Obmondo customers

These need a connection to Obmondo. The last two are in the set `node-count-monthly-status`, off by default, and read
`days_missing_node_count`, which no chart in this repository exports.

| Alert | Severity | Means | Check first |
| --- | --- | --- | --- |
| `MissingNodeCountDetected` | critical | [KubeAid agent](../../argocd-helm-charts/kubeaid-agent/README.md) couldn't report the number of nodes for an hour | The agent's log |
| `ClusterFailedToUpdateNodeCountThisMonth` | warning | The count is missing for up to 10 days this month | The same |
| `ClusterFailedToUpdateNodeCount` | critical | The count is missing for more than 10 days this month | The same |
