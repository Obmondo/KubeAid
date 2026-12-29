# Cluster API cluster

This chart renders the [Cluster API](https://cluster-api.sigs.k8s.io/) resources that describe one Kubernetes cluster:
the `Cluster`, its control plane and its node groups. It supports Hetzner, AWS, Azure and hosts that already exist
(BYOH). Change the number of nodes in its values and sync, and Cluster API adds or removes them. The Kubernetes version
and the machine type need more steps, see [Common tasks](#common-tasks).

## Install

ClusterAid installs this chart, as the Application `capi-cluster`, on every cluster it creates with Cluster API. It
writes `k8s/<cluster>/argocd-apps/values-capi-cluster.yaml` from your `general.yaml`. Clusters on bare metal through
KubeOne and local clusters don't use it.

To install it yourself, install [`cluster-api-operator`](../cluster-api-operator/README.md) first. The operator installs
the Cluster API core. This chart then installs the infrastructure provider for your cloud. Deploy both to the
namespace `capi-cluster`. The provider goes to `capi-cluster` whatever the Application says. If you use another
namespace, set it in `global.capiClusterNamespace` as well.

## Configuration

Turn on one provider. Without one the chart renders nothing. Set the cluster name and the Kubernetes version, and put
the content of the example for your setup under the name of the provider (`hetzner`, `aws`, `azure` or `byoh`). At the
top level the example has no effect:

```yaml
global:
  clusterName: <cluster>
  kubernetes:
    version: <version>
provider:
  hetzner: true
hetzner:
  mode: hcloud
  # ... the rest of the example
```

The two hybrid examples also have a `global` block. That one stays at the top level.

| Setup | Switch | Example values |
|---|---|---|
| Hetzner Cloud | `provider.hetzner` | [hcloud](./charts/hetzner/values.example.hcloud.yaml) |
| Hetzner bare metal | `provider.hetzner` | [bare metal](./charts/hetzner/values.example.bare-metal.yaml) |
| Hetzner hybrid | `provider.hetzner` | [private network](./charts/hetzner/values.example.hybrid.private-network.yaml), [public network](./charts/hetzner/values.example.hybrid.public-network.yaml) |
| AWS, self-managed | `provider.aws` | [kubeadm](./charts/aws/values.example.kubeadm.yaml) |
| AWS, EKS | `provider.aws` and `aws.eks` | [eks](./charts/aws/values.example.eks.yaml) |
| Azure, self-managed | `provider.azure` | [kubeadm](./charts/azure/values.example.kubeadm.yaml) |
| Azure, AKS | `provider.azure` and `azure.aks` | [aks](./charts/azure/values.example.aks.yaml) |
| Existing hosts | `provider.byoh` | [byoh](./charts/byoh/values.example.yaml) |

### Managed control planes

On EKS, the control plane is an `AWSManagedControlPlane` and the workers stay MachineDeployments, on Amazon's AL2023
images for EKS.

On AKS, the control plane is an `AzureManagedControlPlane` and the workers are AKS agent pools, scaled by AKS's own
autoscaler. kube-proxy is off because Cilium replaces it. Register the feature `KubeProxyConfigurationPreview` on your
Azure subscription first.

### Bring your own hosts (BYOH)

BYOH builds a cluster on Linux hosts that already exist, with Platform9's
[Cluster API provider](https://github.com/platform9/cluster-api-provider-bringyourownhost). It exists next to the
KubeOne path for bare metal in ClusterAid and doesn't replace it.

> [!WARNING]
> BYOH is experimental. It uses a build of Platform9's `main` branch, not a release, and its values and behaviour may
> still change. Don't use it for production clusters.

- Each host runs the BYOH agent, which registers it as a `ByoHost` with the label `kubeaid.io/byoh-pool: <pool>`.
  ClusterAid installs the agent over SSH. The control plane takes hosts from the pool `control-plane`, and each node
  group from the pool with its own name. Override that with `hostSelector`.
- `controlPlane.endpoint.host` is a virtual IP held by kube-vip. It must be a free address in the hosts' subnet.
- Kubernetes is installed from Platform9's bundles (`<bundleRegistry>/byoh-bundle-ubuntu_<os>_x86-64_k8s:<version>`),
  which exist only for some patch versions. Set `installKubernetes: false` if your host images already contain it.
- Hosts are finite, so workers are replaced one at a time (`maxSurge: 0`), and so is a control plane of three or more
  nodes. A node group with a spare host can set `maxSurge: 1`. A smaller control plane needs a spare host in its pool,
  because the new node is added first.
- `kubelet` (`maxPods`, `systemReserved`, `kubeReserved`, `evictionHard`) becomes kubelet flags on every node.
- `global.additionalUsers` are created on every node. BYOH runs a subset of cloud-init that skips `users:`.
- The controller runs in the namespace `byoh-system`. Its webhook only trusts the controller's ServiceAccount there.

Platform9 publishes no `infrastructure-components.yaml`, so the controller manifests are kept in
`files/byoh/<version>/` and served to the operator from a ConfigMap. To move to another version, run
`files/byoh/generate.sh <version>` with a published controller-manager tag and set `global.byoh.version` to it.
`global.byoh.image` overrides only the controller image, for example with a local build.

## Check it works

```sh
kubectl -n capi-cluster get cluster,machines
clusterctl describe cluster <cluster> -n capi-cluster
```

## Common tasks

- [Upgrade Kubernetes](../../docs/getting-started/basic-operations.md#cluster-upgrade)
- [Upgrade Kubernetes on Hetzner bare metal](../../docs/operations/hetzner-bare-metal-k8s-upgrade.md)
- [Change the name of a node](./docs/node-rename-procedure.md)

### Change a machine type

Cluster API doesn't allow a change to an existing machine template. If you only change `machineType`, `instanceType` or
`vmSize` in the values, the sync fails with an error that the template is immutable.

For a node group, move to a new one:

1. Copy the node group in the values, give the copy a new name and the new machine type, and sync.
2. Wait until its nodes are `Ready`.
3. Remove the old group from the values and sync with **Prune** on. Cluster API drains the old nodes and deletes them.
   Anything stored only on their disks is lost.

If ClusterAid made the cluster, change the node groups in `general.yaml` too.

For the control plane, delete the machine template while the cluster is paused, so that the next sync creates it with
the new type. The commands for Hetzner Cloud are in
[Roll the control plane](../../docs/operations/vpn-cluster-ha-control-plane.md#5-roll-the-control-plane).

## Versions

The Cluster API core is pinned in [`cluster-api-operator/values.yaml`](../cluster-api-operator/values.yaml), the
infrastructure providers in this chart's [`values.yaml`](./values.yaml).

| Component | Pinned | Cluster API contract |
| --- | --- | --- |
| Cluster API core, kubeadm bootstrap, kubeadm control plane | v1.13.8 | v1beta2, still accepts v1beta1 providers |
| CAPH (Hetzner), `global.caph.version` | v1.1.14 | v1beta1 |
| CAPA (AWS), `global.capa.version` | v2.13.1 | v1beta1 |
| CAPZ (Azure), `global.capz.version` | v1.26.2 | v1beta1 |
| BYOH (Platform9), `global.byoh.version` | v2026.12.0-55-g70b60ec5, a `main` build | v1beta1 |

The chart writes the Cluster API kinds (`Cluster`, `KubeadmControlPlane`, `MachineDeployment` and so on) as `v1beta2`.
Infrastructure kinds use each provider's own API version: `v1beta1` for CAPH, CAPZ and BYOH, `v1beta2` for CAPA. CAPA's
`v1beta2` is its own numbering, not the Cluster API contract.

### Which Kubernetes versions work

Cluster API supports fewer Kubernetes versions for the management cluster, where its controllers run, than for the
clusters it creates. A KubeAid cluster is both. ClusterAid creates it from a temporary K3D cluster and then moves
Cluster API into it, and from then on the cluster manages itself. So the management range is the one that counts, for
your cluster and for the temporary one.

### Upgrade path

Checked 2026-12-26. The provider columns show the release documented for, or built against, each Cluster API minor.

| Cluster API | Status | Kubernetes | CAPH | CAPA | CAPZ |
| --- | --- | --- | --- | --- | --- |
| v1.13, pinned here (latest v1.13.9) | Maintenance mode since 2026-12-08, end of life when v1.16.0 is out | 1.32 to 1.37 | v1.1.x | v2.13.x | v1.26.x |
| v1.14 (latest v1.14.5) | Supported | 1.33 to 1.37 | v1.1.x, not in CAPH's table | none yet | v1.27.x, v1.28.x |
| v1.15 (latest v1.15.1) | Current | 1.34 to 1.38 | v1.1.x, not in CAPH's table | none yet | v1.29.x |
| v1.16 | Planned for April 2027, drops the v1beta1 contract | not published | v1.2, unreleased | none yet | none yet |

- "Not in CAPH's table" means that Cluster API's rules allow it, because v1.14 and v1.15 still accept providers with the
  v1beta1 contract, but CAPH's compatibility table stops at v1.13.
- An upgrade can skip at most three Cluster API minors: v1.11 to v1.14 works, v1.11 to v1.15 doesn't. The cluster must
  already run a Kubernetes version in the target's range, for example 1.34 or newer before you move to v1.15.
- Kubernetes 1.36 needs Cluster API v1.13.1 or later. Kubernetes 1.37 needs v1.13.6 or later, or v1.14.1 or later on
  v1.14. Kubernetes 1.38 needs v1.15.1 or later.
- CAPH v1.1.x is tested on Kubernetes 1.32 to 1.37. CAPA and CAPZ follow Cluster API. EKS and AKS follow the versions
  the cloud supports.
- Cluster API v1.16 needs providers with the v1beta2 contract. None of the three has released one. Follow CAPH
  [#2017](https://github.com/syself/cluster-api-provider-hetzner/issues/2017), CAPA
  [#6209](https://github.com/kubernetes-sigs/cluster-api-provider-aws/pull/6209) (waits for
  [cluster-api#14086](https://github.com/kubernetes-sigs/cluster-api/issues/14086)), CAPZ
  [#6136](https://github.com/kubernetes-sigs/cluster-api-provider-azure/issues/6136), and the removal plan in
  [cluster-api#11920](https://github.com/kubernetes-sigs/cluster-api/issues/11920).

Sources: [Cluster API versions](https://cluster-api.sigs.k8s.io/reference/versions.html),
[CAPH compatibility](https://github.com/syself/cluster-api-provider-hetzner/blob/main/docs/caph/01-getting-started/01-introduction.md#compatibility-with-cluster-api-and-kubernetes-versions).

## Run the chart tests

The provider subcharts have [helm-unittest](https://github.com/helm-unittest/helm-unittest) tests, which CI runs too.
From the root of the repository:

```sh
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp \
  -v "$PWD/argocd-helm-charts/capi-cluster:/apps" \
  helmunittest/helm-unittest:latest charts/aws charts/azure charts/byoh charts/hetzner
```
