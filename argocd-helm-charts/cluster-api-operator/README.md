# Cluster API Operator

The [Cluster API Operator](https://github.com/kubernetes-sigs/cluster-api-operator) installs and upgrades the
controllers of [Cluster API](https://cluster-api.sigs.k8s.io/). You declare a provider as a Kubernetes resource instead
of running `clusterctl init`.

This chart installs the Cluster API core, the kubeadm bootstrap provider and the kubeadm control-plane provider. The
infrastructure provider for your cloud, and the cluster itself, come from [`capi-cluster`](../capi-cluster/README.md).

## Install

ClusterAid installs this chart on every cluster it creates with Cluster API, before `capi-cluster`. It writes the
namespace of the three providers, and `configSecret: cloud-credentials` on clouds that need a static credential. Azure
uses workload identity and BYOH has no cloud API, so they don't get one.

[cert-manager](../cert-manager/README.md) must run first. It issues the certificate of the operator's webhook.

If you install it yourself, deploy it to the same namespace as `capi-cluster`, with `CreateNamespace=true` in the
Application. The providers have `createNamespace: false`.

- [Credentials for AWS](./docs/aws.md)
- [Credentials for Hetzner](./docs/hetzner.md)

## Configuration

Upstream values go under `cluster-api-operator:`. Set the same namespace on all three providers:

```yaml
cluster-api-operator:
  core:
    cluster-api:
      namespace: capi-cluster
  bootstrap:
    kubeadm:
      namespace: capi-cluster
  controlPlane:
    kubeadm:
      namespace: capi-cluster
  configSecret:
    name: cloud-credentials
    namespace: capi-cluster
```

The provider versions are pinned in [`values.yaml`](./values.yaml). Keep the three equal, and read the
[version table](../capi-cluster/README.md#versions) before you change them.

## Check it works

```sh
kubectl get coreproviders,bootstrapproviders,controlplaneproviders,infrastructureproviders -A
```

Every provider should be `READY`.
