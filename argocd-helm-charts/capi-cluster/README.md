# CAPI (Core Cluster API)

This is the chart that renders the actual [Cluster API](https://cluster-api.sigs.k8s.io/) manifests (`Cluster`,
control-plane, and worker `MachineDeployment`/`MachinePool` resources) for a managed cluster — `kubeaid-cli` deploys
it as the `capi-cluster` ArgoCD Application when provisioning or updating a cluster.

## Why it's in KubeAid

KubeAid provisions and manages Kubernetes clusters declaratively via Cluster API. This chart is the per-provider
(Hetzner/AWS/Azure/BYOH) manifest layer; the [`cluster-api-operator`](../cluster-api-operator/README.md) chart installs
the CAPI core and the provider CRDs/controllers this chart's resources depend on.

## Setup

Install the [cluster-api-operator chart](../cluster-api-operator/README.md) first — it installs the CAPI core and
provider controllers this chart's resources (`Cluster`, `HetznerCluster`, `AWSManagedControlPlane`, etc.) depend on.

[hetzner robot control plane](./examples/hetzner-robot-control-plane.yaml)

## Versions

Cluster API core is pinned in [`cluster-api-operator/values.yaml`](../cluster-api-operator/values.yaml), the
infrastructure providers in [`values.yaml`](./values.yaml) (`global.caph.version`, `global.capa.version`,
`global.capz.version`, `global.byoh.version`).

| Component | Pinned | Cluster API contract |
| --- | --- | --- |
| Cluster API core, kubeadm bootstrap, kubeadm control plane | v1.13.8 | v1beta2, still accepts v1beta1 providers |
| CAPH (Hetzner) | v1.1.14 | v1beta1 |
| CAPA (AWS) | v2.13.1 | v1beta1 |
| CAPZ (Azure) | v1.26.2 | v1beta1 |
| BYOH (Platform9, bring-your-own hosts, experimental) | v2026.12.0-55-g70b60ec5 (a `main` build, vendored under `files/byoh/`) | v1beta1 |

The chart writes the Cluster API kinds (`Cluster`, `KubeadmControlPlane`, `MachineDeployment`, ...) as `v1beta2`.
Infrastructure kinds use each provider's own API version: `v1beta1` for CAPH, CAPZ and BYOH, `v1beta2` for CAPA. CAPA's
`v1beta2` is its own numbering, not the Cluster API contract.

### KubeAid clusters manage themselves

Cluster API separates the management cluster, where its controllers run, from the workload clusters it creates, and
supports fewer Kubernetes versions for the management cluster. KubeAid only uses the self-hosted model: `kubeaid-cli`
creates the cluster from a temporary local k3d cluster, then moves Cluster API into it with `clusterctl move`, and the
cluster manages itself from then on. A temporary cluster manages it from outside only while it is being created or
deleted.

So the management range is the one that counts, both for the cluster itself and for the temporary k3d cluster. Cluster
API's docs say a self-hosted cluster's Kubernetes version "is limited to the Kubernetes version currently supported
for the Management clusters".

### Upgrade path

Checked 2026-12-04. The provider columns show the release documented for, or built against, each Cluster API minor;
for v1.16, the first release that implements the v1beta2 contract.

| Cluster API | Status | Kubernetes (KubeAid clusters) | CAPH | CAPA | CAPZ |
| --- | --- | --- | --- | --- | --- |
| **v1.13** (pinned v1.13.8) | supported; maintenance mode from v1.15.0, EOL at v1.16 | 1.32–1.37 | v1.1.x | v2.13.x | v1.26.x: works, but CAPZ no longer patches it |
| v1.14 (latest v1.14.4) | current stable | 1.33–1.37 | v1.1.x, not in CAPH's table | v2.14, unreleased | v1.27.x, v1.28.x |
| v1.15 (v1.15.0-rc.1 out 2026-12-01) | release planned 2026-12-08 | 1.34–1.37 | v1.1.x, not in CAPH's table | no release yet | no release yet |
| v1.16 | planned April 2027, drops the v1beta1 contract | not published | v1.2+, unreleased | v2.14+, unreleased | none planned |

- "Not in CAPH's table": Cluster API's rules say v1beta1-contract providers still work on v1.14 and v1.15, but
  Syself hasn't tested CAPH v1.1.x there.
- CAPZ only patches its two newest minors, now v1.27 and v1.28.
- Cluster API v1.16 only works with providers that implement the v1beta2 contract, and none of the three has
  released one yet: CAPH [#2017](https://github.com/syself/cluster-api-provider-hetzner/issues/2017), CAPA
  [#6209](https://github.com/kubernetes-sigs/cluster-api-provider-aws/pull/6209) (on hold for
  [cluster-api#14086](https://github.com/kubernetes-sigs/cluster-api/issues/14086)), CAPZ
  [#6136](https://github.com/kubernetes-sigs/cluster-api-provider-azure/issues/6136). Removal plan:
  [cluster-api#11920](https://github.com/kubernetes-sigs/cluster-api/issues/11920).
- An upgrade can skip at most three Cluster API minors: v1.11 → v1.14 works, v1.11 → v1.15 doesn't. The cluster must
  already run a Kubernetes version in the target's range, e.g. 1.34 or newer before moving to v1.15.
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
docker run --rm -v $(pwd):/apps helmunittest/helm-unittest charts/aws charts/azure charts/byoh charts/hetzner
```

## Bring-your-own hosts (BYOH)

`provider.byoh: true` builds a cluster on Linux hosts that already exist, using
Platform9's [Cluster API Provider BYOH](https://github.com/platform9/cluster-api-provider-bringyourownhost).
It runs side by side with the KubeOne `bare-metal` path in kubeaid-cli; it
doesn't replace it.

> **Experimental.** BYOH support is new and pins a Platform9 `main` build, not a tagged release.
> Its values and behaviour may still change, so don't use it for production clusters yet.

* Each host runs the BYOH agent, which registers it as a `ByoHost` labelled
  `kubeaid.io/byoh-pool: <pool>`. The control plane takes hosts from the
  `control-plane` pool and each node group from the pool named after it
  (override with `hostSelector`). kubeaid-cli installs the agent over SSH.
* `controlPlane.endpoint.host` is a virtual IP held by kube-vip; it must be a
  free address on the hosts' subnet.
* Kubernetes is installed from Platform9's bundles
  (`<bundleRegistry>/byoh-bundle-ubuntu_<os>_x86-64_k8s:<version>`), which
  exist only for specific patch versions. `installKubernetes: false` skips
  that for golden images.
* Platform9 publishes no `infrastructure-components.yaml`, so the controller
  is vendored under `files/byoh/<version>/` and served to the operator from a
  ConfigMap. To move to another version, run
  `files/byoh/generate.sh <version>` (a published controller-manager tag) and
  set `global.byoh.version` to it. `global.byoh.image` overrides just the
  controller image, e.g. for a local build.
* The BYOH controller runs in `byoh-system`, not `capi-cluster`: its ByoHost webhook only trusts
  the controller's ServiceAccount under that namespace.

* Hosts are finite, so workers are replaced one at a time (`maxSurge: 0`), and a control plane of 3
  or more nodes too. A smaller control plane is replaced by adding a node first, on a spare host of
  its pool.
* `kubelet` (`maxPods`, `systemReserved`, `kubeReserved`, `evictionHard`) becomes kubelet flags on
  every node, and `global.additionalUsers` are created on every node : BYOH runs a subset of
  cloud-init that skips `users:`.

See [values.example.yaml](./charts/byoh/values.example.yaml).
