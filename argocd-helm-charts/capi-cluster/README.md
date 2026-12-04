# CAPI (Core Cluster API)

This is the chart that renders the actual [Cluster API](https://cluster-api.sigs.k8s.io/) manifests (`Cluster`,
control-plane, and worker `MachineDeployment`/`MachinePool` resources) for a managed cluster — `kubeaid-cli` deploys
it as the `capi-cluster` ArgoCD Application when provisioning or updating a cluster.

## Why it's in KubeAid

KubeAid provisions and manages Kubernetes clusters declaratively via Cluster API. This chart is the per-provider
(Hetzner/AWS/Azure) manifest layer; the [`cluster-api-operator`](../cluster-api-operator/README.md) chart installs
the CAPI core and the provider CRDs/controllers this chart's resources depend on.

## Setup

Install the [cluster-api-operator chart](../cluster-api-operator/README.md) first — it installs the CAPI core and
provider controllers this chart's resources (`Cluster`, `HetznerCluster`, `AWSManagedControlPlane`, etc.) depend on.

[hetzner robot control plane](./examples/hetzner-robot-control-plane.yaml)

## Versions

Cluster API core is pinned in [`cluster-api-operator/values.yaml`](../cluster-api-operator/values.yaml), the
infrastructure providers in [`values.yaml`](./values.yaml) (`global.caph.version`, `global.capa.version`,
`global.capz.version`).

| Component | Pinned | Cluster API contract |
| --- | --- | --- |
| Cluster API core, kubeadm bootstrap, kubeadm control plane | v1.13.8 | v1beta2, still accepts v1beta1 providers |
| CAPH (Hetzner) | v1.1.14 | v1beta1 |
| CAPA (AWS) | v2.13.1 | v1beta1 |
| CAPZ (Azure) | v1.26.2 | v1beta1 |

The chart writes the Cluster API kinds (`Cluster`, `KubeadmControlPlane`, `MachineDeployment`, ...) as `v1beta2`.
Infrastructure kinds use each provider's own API version: `v1beta1` for CAPH and CAPZ, `v1beta2` for CAPA. CAPA's
`v1beta2` is its own numbering, not the Cluster API contract.

### Upgrade path

Checked 2026-12-04. The provider columns show the release documented for, or built against, each Cluster API minor.

| Cluster API | Status | Kubernetes, workload / management | CAPH | CAPA | CAPZ |
| --- | --- | --- | --- | --- | --- |
| **v1.13** (pinned) | maintenance mode from v1.15.0, EOL at v1.16 | 1.30–1.37 / 1.32–1.37 | v1.1.x | v2.13.x | v1.26.x, outside CAPZ's support window |
| v1.14 | supported | 1.31–1.37 / 1.33–1.37 | v1.1.x not in CAPH's table | v2.14, unreleased | v1.27.x, v1.28.x |
| v1.15 | GA planned 2026-12-08 | 1.32–1.37 / 1.34–1.37 | v1.1.x not in CAPH's table | no release yet | no release yet |
| v1.16 | planned April 2027, drops the v1beta1 contract | not published | v1.2+, unreleased | v2.14+, unreleased | none planned |

- Cluster API v1.16 only works with providers that implement the v1beta2 contract, and none of the three has
  released one yet: CAPH [#2017](https://github.com/syself/cluster-api-provider-hetzner/issues/2017), CAPA
  [#6209](https://github.com/kubernetes-sigs/cluster-api-provider-aws/pull/6209) (on hold for
  [cluster-api#14086](https://github.com/kubernetes-sigs/cluster-api/issues/14086)), CAPZ
  [#6136](https://github.com/kubernetes-sigs/cluster-api-provider-azure/issues/6136). Removal plan:
  [cluster-api#11920](https://github.com/kubernetes-sigs/cluster-api/issues/11920).
- An upgrade can skip at most three Cluster API minors: v1.11 → v1.14 works, v1.11 → v1.15 doesn't.
- KubeAid clusters manage themselves after bootstrap, so the management column applies to the cluster's own
  Kubernetes version.
- Kubernetes 1.36 needs Cluster API >= v1.13.1, and 1.37 needs >= v1.13.6 (>= v1.14.1 on v1.14). CAPH v1.1.x is
  tested on 1.32–1.37. CAPA and CAPZ follow Cluster API; EKS and AKS follow the cloud's own supported versions.

Sources: [Cluster API versions](https://cluster-api.sigs.k8s.io/reference/versions.html),
[CAPH compatibility](https://github.com/syself/cluster-api-provider-hetzner/blob/main/docs/caph/01-getting-started/01-introduction.md#compatibility-with-cluster-api-and-kubernetes-versions).

## Managed control planes

The AWS and Azure subcharts can provision cloud-managed control planes instead
of self-managed kubeadm ones:

* `aws.eks: true` — EKS via CAPA's `AWSManagedControlPlane`; workers stay
  self-managed MachineDeployments (NodeadmConfig on EKS optimized AL2023
  AMIs). See [values.example.eks.yaml](./charts/aws/values.example.eks.yaml).
* `azure.aks: true` — AKS via CAPZ's `AzureManagedControlPlane`; workers are
  AKS agent pools (`AzureManagedMachinePool`), scaled by AKS's built-in
  autoscaler, with kube-proxy disabled (Cilium replaces it — the
  `KubeProxyConfigurationPreview` feature must be registered on the
  subscription). See
  [values.example.aks.yaml](./charts/azure/values.example.aks.yaml).

Both suites are covered by helm-unittest tests (`charts/aws/tests/`,
`charts/azure/tests/`) — run them with:

```bash
docker run --rm -v $(pwd):/apps helmunittest/helm-unittest charts/aws charts/azure
```
