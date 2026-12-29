# Snapshot controller

The [snapshot controller](https://github.com/kubernetes-csi/external-snapshotter) and its CRDs let Kubernetes take
snapshots of volumes. Every storage driver that supports snapshots needs it, and so does Velero when it backs up volumes
through them.

## Install

ClusterAid installs it in the namespace `snapshot-controller` on AWS, on self-managed Azure, and on Hetzner clusters with
[`rook-ceph`](../rook-ceph/README.md). Some platforms include it, AKS for example. Check before you add it:

```sh
kubectl get crd volumesnapshotclasses.snapshot.storage.k8s.io
```

To take a snapshot, see [Volume snapshots](https://kubernetes.io/docs/concepts/storage/volume-snapshots/) in the
Kubernetes docs.

## Configuration

Turn the network policies off. They are on by default, but they are Calico resources and one of them goes to a namespace
named `aws`, so the sync fails on a cluster without Calico. ClusterAid writes this value:

```yaml
networkpolicies: false
```

Upstream values go under `snapshot-controller:`. The conversion webhook is off by default
(`snapshot-controller.webhook.enabled`). The chart always creates the self-signed Issuer for its certificate, so
[`cert-manager`](../cert-manager/README.md) has to be on the cluster, also without the webhook.

## Old snapshots

Snapshots that Velero created can stay behind after their backup is gone, and the cloud provider keeps charging for them.
The [Velero README](../velero/README.md#troubleshooting) describes how to find and remove them.
