# homeassistant-operator

![Version: 1.1.0](https://img.shields.io/badge/Version-1.1.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: 1.1.0](https://img.shields.io/badge/AppVersion-1.1.0-informational?style=flat-square)
A Kubernetes operator for deploying and managing Home Assistant instances with declarative configuration, zero-touch bootstrap, and GitOps-ready automations.
**Homepage:** <https://przemekhys.github.io/homeassistant-operator/>
## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| przemekhys |  | <https://github.com/przemekhys> |
## Source Code

* <https://github.com/przemekhys/homeassistant-operator>
## Requirements

Kubernetes: `>=1.30-0`

## Resource condition metrics

The operator exposes stable gauges derived from `status.conditions` of every
managed CR:

| Metric | Labels | Meaning |
|--------|--------|---------|
| `homeassistant_operator_resource_condition` | `kind`, `namespace`, `name`, `condition`, `status` | One-hot value (`true`/`false`/`unknown`) of a stored condition. Three series per reported condition. |
| `homeassistant_operator_resource_observer_synced` | — | `1` only after a complete snapshot of all 13 managed kinds. `0` means "do not trust an empty dashboard". |

Set `metrics.enabled=true` to serve them. The listener is HTTPS and
authenticated/authorized by default (`metrics.secure=true`); supply
`metrics.tls.secretName` or `metrics.certManager.enabled=true` for a production
certificate. `metrics.serviceMonitor.enabled=true` renders discovery for the
Prometheus Operator. Alert rules and a Grafana dashboard live in
`config/observability/` and need neither log parsing nor a CRD-specific
kube-state-metrics configuration. See
[the conditions reference](https://github.com/przemekhys/homeassistant-operator/blob/main/docs/reference/conditions.md#metrics-reference).

About replicas: the chart documents `replicaCount: 1`. The Deployment passes
`--leader-elect`, but the chart does not claim supported multi-replica Home
Assistant topology. If more than one replica runs, every replica publishes its
own cache-derived snapshot; the alert rules and dashboard aggregate them
conservatively (a problem seen by any replica is surfaced, and the "ready" view
takes the minimum). This is a safe rendering of divergent data, not a statement
of HA support.

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| affinity | object | `{}` | Affinity rules for the operator pod, e.g. pod anti-affinity to spread replicas across nodes. |
| fullnameOverride | string | `""` | Override the full generated name of every rendered resource. |
| image.pullPolicy | string | `"IfNotPresent"` | Image pull policy for the operator container. |
| image.repository | string | `"ghcr.io/przemekhys/homeassistant-operator"` | Operator container image repository. |
| image.tag | string | `"1.1.0"` | Image tag. Defaults to the chart's appVersion when empty. |
| imagePullSecrets | list | `[]` | Image pull secrets for a private registry mirror. The same references are propagated to migration worker Jobs and target-side onboarding proxies; create each Secret in every namespace where a migration can run. |
| metrics.bindAddress | string | `":8443"` | Address the metrics server binds to inside the operator container. |
| metrics.certManager.enabled | bool | `false` | Issue the metrics serving certificate with cert-manager. Requires cert-manager (including its CRDs) to be installed. Ignored when `metrics.tls.secretName` is set. |
| metrics.enabled | bool | `false` | Serve the operator's own metrics endpoint (including the stable `homeassistant_operator_resource_condition` gauge derived from CR conditions). Disabled by default, preserving existing installs. When enabled the endpoint is HTTPS and authenticated/authorized by default; do not disable TLS or auth on a network where untrusted clients can reach it. |
| metrics.networkPolicy.enabled | bool | `true` | Restrict ingress to the metrics port to namespaces labeled `metrics: enabled`. Egress is not restricted (see metricsNetworkPolicy). |
| metrics.port | int | `8443` | Container port that must match bindAddress. |
| metrics.secure | bool | `true` | Serve HTTPS (true) and require Kubernetes authn/authz for every scrape. Setting this to false exposes plaintext, unauthenticated metrics; only do that behind a trusted local network policy. |
| metrics.service.annotations | object | `{}` | Extra annotations for the metrics Service, e.g. for a cloud load balancer. |
| metrics.service.enabled | bool | `true` | Render a Service in front of the metrics endpoint. |
| metrics.service.type | string | `"ClusterIP"` | Service type for the metrics endpoint. |
| metrics.serviceMonitor.bearerTokenFile | string | `"/var/run/secrets/kubernetes.io/serviceaccount/token"` | File inside the Prometheus pod that contains the bearer token used to authenticate the scrape. The chart defaults to the mounted ServiceAccount token path. `bearerTokenFile` is the supported file-based mechanism for a ServiceMonitor; use `authorization.credentials` with a Secret selector if your token is stored in a Secret instead. |
| metrics.serviceMonitor.caKey | string | `"ca.crt"` | Key inside `caSecretName` that holds the CA certificate. |
| metrics.serviceMonitor.caSecretName | string | `""` | Existing Secret (same namespace as the ServiceMonitor) containing the CA bundle that signed the metrics serving certificate. Required when `metrics.secure=true` and `insecureSkipVerify=false`; leave empty only for a self-signed development certificate accepted explicitly below. |
| metrics.serviceMonitor.enabled | bool | `false` | Render a Prometheus Operator ServiceMonitor. Requires the `monitoring.coreos.com` CRDs; the operator does not install Prometheus. |
| metrics.serviceMonitor.insecureSkipVerify | bool | `false` | Skip TLS verification when scraping. Keep false in production and point `caSecretName` at the issuing CA. Set true only for the default in-memory self-signed development certificate. |
| metrics.serviceMonitor.interval | string | `"30s"` | Scrape interval. |
| metrics.serviceMonitor.labels | object | `{}` | Extra labels for the ServiceMonitor so an existing Prometheus selects it. |
| metrics.serviceMonitor.scrapeTimeout | string | `"10s"` | Scrape timeout; keep it below the interval. |
| metrics.tls.certPath | string | `"/tmp/k8s-metrics-server/metrics-certs"` | Mount path for the serving certificate inside the operator container. |
| metrics.tls.secretName | string | `""` | Existing Secret (same namespace) with `tls.crt` and `tls.key`. Leave empty to let controller-runtime generate an in-memory self-signed certificate — convenient for development, not a production trust anchor. Prefer this Secret or `certManager.enabled` in production. |
| metricsNetworkPolicy.enabled | bool | `false` | Restrict ingress to the operator pod: its `/metrics` endpoint to namespaces labeled `metrics: enabled`, and — when `webhook.enabled` is also true — its admission webhook to namespaces labeled `webhook: enabled`. That label governs pod-to-pod callers only: on most clusters the API server's AdmissionReview calls do not originate from the pod network, so the rule neither reaches nor blocks them. Where they are evaluated by the policy, an unlabelled caller is denied — with `webhook.failurePolicy: Ignore` (the default) writes are then admitted unvalidated, and with `Fail` they are rejected outright. Egress is deliberately not restricted, because there is no portable way to address the Kubernetes API server across cluster types and CNIs from a generic chart. Unrelated to `spec.alpha.networkPolicy.enabled` on a HomeAssistant resource, which protects the Home Assistant pod instead. |
| migration | object | `{"execution":{"archiveSize":"1Gi","enabled":false,"serviceAccount":"migration-worker-backup"}}` | Optional migration execution is disabled by default. The trusted homelab profile does not require the admission webhook; enable it separately when additional admission protection is desired. |
| nameOverride | string | `""` | Override the chart name used in resource names. |
| namespace.create | bool | `false` | Render the release Namespace and label it to enforce the "restricted" Pod Security Standard (version latest). Helm stores its release state in the target namespace, so that namespace must exist before the chart is applied: pass `--create-namespace` (or create it yourself) on the first install. When false (the default), no Pod Security Admission labels are added at all — the operator pod is restricted-compliant either way, see `securityContext`, but the namespace does not enforce it. |
| nodeSelector | object | `{}` | Node selector for the operator pod. Example — pin to ARM64 nodes: `{"kubernetes.io/arch": "arm64"}` |
| podAnnotations | object | `{}` | Extra annotations for the operator pod. |
| podSecurityContext.runAsNonRoot | bool | `true` | Refuse to start the pod if the image would run as root. |
| podSecurityContext.seccompProfile.type | string | `"RuntimeDefault"` | Seccomp profile for the pod. `RuntimeDefault` is required by the "restricted" Pod Security Standard. |
| priorityClassName | string | `""` | PriorityClass for the operator pod, so it is evicted after your workloads rather than before them. |
| replicaCount | int | `1` | Number of operator replicas. The operator has no leader election across replicas, so values above 1 are not supported. |
| resources.limits.cpu | string | `"500m"` | CPU limit for the operator container. |
| resources.limits.memory | string | `"128Mi"` | Memory limit. Raise it if you validate very large community repositories. |
| resources.requests.cpu | string | `"10m"` | CPU request for the operator container. |
| resources.requests.memory | string | `"64Mi"` | Memory request for the operator container. |
| securityContext.allowPrivilegeEscalation | bool | `false` | Forbid gaining more privileges than the parent process. |
| securityContext.capabilities.drop | list | `["ALL"]` | Linux capabilities to drop. All of them, as "restricted" requires. |
| securityContext.readOnlyRootFilesystem | bool | `true` | Mount the container root filesystem read-only. |
| securityContext.runAsGroup | int | `65532` | GID the operator process runs as. |
| securityContext.runAsNonRoot | bool | `true` | Refuse to start the container if it would run as root. |
| securityContext.runAsUser | int | `65532` | UID the operator process runs as. |
| serviceAccount.annotations | object | `{}` | Extra annotations for the ServiceAccount, e.g. for cloud workload identity. |
| serviceAccount.create | bool | `true` | Create the operator's ServiceAccount. Set to false to supply your own. |
| serviceAccount.name | string | `""` | Name of the ServiceAccount. Defaults to the chart fullname when empty. |
| tolerations | list | `[]` | Tolerations for the operator pod. |
| topologySpreadConstraints | list | `[]` | Topology spread constraints for the operator pod, e.g. spreading across zones with `topologyKey: topology.kubernetes.io/zone`. |
| watchNamespaces | list | `[]` | Namespaces the operator watches for Home Assistant resources. Empty means ALL namespaces, which requires a cluster-wide ClusterRoleBinding and is deprecated. Listing namespaces creates per-namespace RoleBindings instead — least privilege. The operator's own namespace is NOT included automatically; add it explicitly if you run Home Assistant resources alongside the operator. |
| webhook.certManager.enabled | bool | `false` | Have cert-manager issue the webhook's serving certificate instead of the operator self-managing it. Requires cert-manager to be installed. When false (the default) the operator generates and rotates a self-signed certificate and injects the CA itself, so cert-manager is not a dependency. |
| webhook.enabled | bool | `true` | Run the validating admission webhook, which checks resource coherence at admission time. Enabled by default; setting this to false runs the operator with `ENABLE_WEBHOOKS=false` and renders no webhook resources. |
| webhook.failurePolicy | string | `"Ignore"` | failurePolicy for the ValidatingWebhookConfiguration. `Ignore` (the default) keeps validation best-effort, so resource creation is never blocked while the webhook is unavailable — during an operator rollout, for instance. Use `Fail` to reject invalid resources strictly. |
| webhook.port | int | `9443` | Port the webhook server listens on inside the operator pod. |
