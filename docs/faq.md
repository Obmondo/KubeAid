# Frequently asked questions

Short answers for people who are looking at KubeAid or already run it. To build a cluster, start with
[Getting started](./getting-started/README.md). When something is broken, see [Troubleshooting](./troubleshooting.md).

## What is the difference between KubeAid, ClusterAid, and kubeaid-config?

- KubeAid, this repository, is the catalogue: Helm charts in [`argocd-helm-charts/`](../argocd-helm-charts/) and the
  monitoring build. You don't change it.
- kubeaid-config is your own private repository. It says which charts each cluster runs, at which release, with which
  settings and secrets.
- [ClusterAid](https://github.com/Obmondo/ClusterAid) is the command-line tool. It creates, upgrades and deletes the
  clusters, and writes the first version of kubeaid-config.

Argo CD in each cluster reads both repositories and installs the result. See
[Git repositories](./getting-started/prerequisites.md#git-repositories).

## Can I try KubeAid without a cloud account?

Yes. A [local cluster](./hosting/single-host-k8s.md) runs on your own machine, and is free. The K3D kind runs in Docker
and is for testing: you can't upgrade or recover it, only delete it and build it again.

## What clouds and managed control planes are supported?

AWS, Azure and Hetzner, with a control plane on your own machines; AWS EKS and Azure AKS; servers you reach over SSH;
and local clusters. The [platform table](./getting-started/README.md#choosing-your-platform) says which ones scale and
upgrade.

## Do I need Terraform or other infrastructure tooling?

No. `clusteraid` has Helm, K3D, clusterctl, KubeOne and k0sctl built in. You need Docker and `kubectl`. See
[Common dependencies](./getting-started/prerequisites.md#common-dependencies).

## Do I need to mirror the KubeAid repository?

Not to start. Clusters read it from GitHub, pinned to a release tag.

For production, consider a mirror on your own Git server. Your clusters then don't depend on GitHub, and you decide what
gets in. The upstream charts are copied into the repository, so what you review is what gets installed. That also
protects you if somebody tampers with an upstream chart repository.

## Why can't I commit to my mirror's master branch?

You can, but the next update from upstream may then conflict with your commits. Put your settings in kubeaid-config,
which [overrides any chart value](./kubeaid/helm-umbrella-pattern.md#customizing-an-application) per cluster.

## How do updates reach my cluster?

When you decide. Every Argo CD Application names a KubeAid release tag. You change the tag in kubeaid-config, merge it,
read the diff in Argo CD and sync. On clusters with their own control plane, an update also replaces the control-plane
machines. See [Update KubeAid](./getting-started/basic-operations.md#update-kubeaid), and for a cluster other people
depend on, [Upgrade in a service window](./operations/argocd-apps-service-window.md).

## Is auto-sync enabled, and who applies changes?

Only for the `secrets` app. Argo CD notices every change in Git and marks the app `OutOfSync`, but someone has to sync
it. That way nothing restarts because a pull request was merged at a bad time.

You can turn on `syncPolicy.automated` for an app in its Application file. With `selfHeal`, Argo CD also undoes manual
changes in the cluster at once, which can surprise you during an incident. See
[GitOps drift detection](./kubeaid/gitops-drift-detection.md).

## How do I upgrade Kubernetes, and why is EKS/AKS different?

On clusters with their own control plane, you set the version in `general.yaml` and run `clusteraid cluster upgrade`. On
EKS and AKS the cloud provider upgrades the control plane, so you change the version in kubeaid-config and Cluster API
asks the provider for it. Not every platform works today; see
[Cluster upgrade](./getting-started/basic-operations.md#cluster-upgrade).

## How are secrets handled?

With [Sealed Secrets](../argocd-helm-charts/sealed-secrets/README.md). You encrypt a secret with the cluster's public
key and commit the result. Only the controller in that cluster can decrypt it, and only for the name and namespace you
sealed it for. [Secret management](./getting-started/post-configuration.md#step-5-secret-management) shows the command.

[Back up the controller's keys](../argocd-helm-charts/sealed-secrets/README.md#how-to-backup-and-restore-sealed-secrets).
A rebuilt cluster can't read old secrets without them.

## What monitoring comes built in?

Prometheus, Alertmanager and Grafana with dashboards and alerts, from
[kube-prometheus](./kubeaid/prometheus-configuration.md). Logs are separate and optional: OpenObserve, Graylog or
OpenSearch. See [Monitoring](./monitoring.md).

## Can KubeAid run without internet access?

Not completely. The charts are all in the repository, so a mirror covers Git. Container images still come from public
registries unless you send them through your own.

For that, run [Harbor](./guides/harbor-registry.md) as a proxy cache and turn on `harborProxyCache` in the
[kyverno](../argocd-helm-charts/kyverno/) chart. It rewrites image names from Docker Hub, and optionally ghcr.io and
registry.k8s.io, to your Harbor when a pod is created. Harbor itself still needs to reach the registries the first time.
An install with no outside access at all is on the [roadmap](../ROADMAP.md).

## What is a VPN-type cluster?

A Hetzner HCloud cluster with `cluster.type: vpn`. It runs [NetBird](https://netbird.io) for the VPN and Keycloak for
logins. You reach its Kubernetes API, and other clusters that join the network, through NetBird. With three
control-plane nodes, bootstrap also turns off the public address of the API. It needs a ClusterAid release newer than
`v0.35.0` and KubeAid 42.0.0 or newer. See the
[post-bootstrap guide](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/post-bootstrap.md) and
[what it needs](./getting-started/pre-configuration.md#keycloak--netbird--acme-vpn-type-clusters).

## Where do I get help?

- Something is broken: [Troubleshooting](./troubleshooting.md), or for a failed bootstrap the
  [ClusterAid guide](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/troubleshooting.md).
- A question, bug or idea: [GitHub issues](https://github.com/Obmondo/KubeAid/issues).
- A security problem: follow the [security policy](../SECURITY.md), not a public issue.
- Paid support: [Obmondo](https://obmondo.com).
