# network-policies

Part of [kubeaid-addons](../../README.md): the per-component `CiliumNetworkPolicy` templates.

## Enabling network policies

### Master switch

```yaml
global:
  netpol:
    enabled: true
    releaseName: <helm-release-name>
    traefik:
      namespace: traefik
      labels:
        app.kubernetes.io/name: traefik
        app.kubernetes.io/instance: traefik
```

### Per-component flags

```yaml
global:
  rabbitmq:
    netpol: true
  redis:
    netpol: true
  grafana:
    netpol: true
  engine:
    netpol: true
  celery:
    netpol: true
  whoami:
    netpol: true
  postgresql:
    netpol: true
  argocd:
    netpol: true
  harbor:
    netpol: true  
  sonarqube:
    netpol: true
  openobserve:
    netpol: true
    postgres:
      cnpgCluster: openobserve-postgres  
    ingestors:
      - name: collector
        namespace: openobserve
        labels:
          app.kubernetes.io/name: openobserve-collector
    azure:
      enabled: true
    openfga:
      enabled: true
```

**OpenObserve** (`networkpolicy-openobserve*.yaml`) renders policies across separate template files: core workloads (`networkpolicy-openobserve.yaml`), ingestor egress (`networkpolicy-openobserve-ingestor.yaml`), OpenFGA, NATS, CNPG postgres, and OpenTelemetry operator. Postgres is provisioned by the openobserve chart, not kubeaid-addons — set `global.openobserve.postgres.cnpgCluster` if the cluster name differs, and do not enable `global.postgresql.enabled` for OpenObserve.

Policies are rendered by the **`openobserve` parent chart**, which includes `kubeaid-addons` as a Helm dependency (`openobserve/Chart.yaml` + `charts/kubeaid-addons` symlink — same pattern as `harbor` / `sonarqube`). Enable them from the OpenObserve Argo CD app values via `global.netpol.enabled` and `global.openobserve.netpol`. Default-deny for the namespace still comes from the standalone `kubeaid-addons` Argo app ([Setup §1](../../README.md#1-standalone-argocd-app-default-deny)).

Argo CD baseline policy is configured under **`global.argocd`** plus shared **`global.netpol.traefik`** / **`global.netpol.prometheus`**. Render it via a parent chart (for example `argo-cd`) that includes `kubeaid-addons` as a dependency; Helm only passes `global` into subcharts.

```yaml
global:
  netpol:
    enabled: true
    traefik:
      namespace: traefik
      labels:
        "k8s:app.kubernetes.io/name": traefik
        "k8s:app.kubernetes.io/instance": traefik
    prometheus:
      namespace: monitoring
      labels:
        "k8s:app.kubernetes.io/name": prometheus
  argocd:
    netpol: true
    namespace: argocd
    endpointSelectorLabels:
      app.kubernetes.io/part-of: argocd
    kubeaidAgent:
      namespace: monitoring
      labels:
        "k8s:app.kubernetes.io/name": kubeaid-agent
    # Optional: allow kube-prometheus blackbox-exporter probes to Argo (off unless you use that).
    blackboxExporter:
      enabled: false
      namespace: monitoring
      labels:
        "k8s:app.kubernetes.io/name": blackbox-exporter
```

## Network policy design notes

Two Cilium behaviours explain why some templates look the way they do. Both come from real incidents.

### `toFQDNs` needs a DNS proxy rule on the pod itself

![How Cilium resolves toFQDNs](../../docs/images/cilium-tofqdns-dns-proxy-flow.png)

A `toFQDNs` rule only works if Cilium's DNS proxy has seen the pod's DNS lookup. The proxy records the
FQDN-to-IP mapping, and the eBPF datapath then allows the connection when the IP matches. DNS proxy activation is
**per endpoint**: the DNS rule in a default-deny policy does not activate it for other pods. So a policy that uses
`toFQDNs` must also allow DNS egress to `kube-dns` with a `rules.dns` section in the same pod's policy.

### `toPorts` must use the Pod's port, not the Service port

![Service DNAT flow: the destination is rewritten before the policy check](../../docs/images/cilium-toservices-dnat-flow.png)

Cilium rewrites (DNATs) the Service ClusterIP and port to the backend Pod's IP and port **before** the policy check
runs. The policy therefore never sees the Service address, and `toPorts` has to match the Pod's real `targetPort`,
not the port the Service exposes. Where possible, prefer `toEndpoints` with stable labels over `toServices`, since
Helm-templated Service names change on release rename or reinstall.

## Adding a new network policy template

1. Create `charts/network-policies/templates/networkpolicy-<component>.yaml`
2. Use the nil-safe guard:
   ```yaml
   {{- if and ((.Values.global).netpol).enabled ((.Values.global).<component>).netpol }}
   ```
   For Argo CD, the guard is `global.netpol.enabled` plus `global.argocd.netpol` (see `networkpolicy-argocd.yaml`).
3. Add `global.<component>.netpol: false` to the parent chart's `values.yaml` (for Argo CD use `global.argocd.netpol: false`)
4. Because dependent charts use a symlink, no re-packaging is needed - changes are picked up immediately
