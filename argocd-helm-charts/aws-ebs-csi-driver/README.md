# AWS EBS CSI driver

Creates [EBS](https://github.com/kubernetes-sigs/aws-ebs-csi-driver) volumes for PersistentVolumeClaims on AWS. EBS
volumes attach to one node at a time. For shared volumes use [`aws-efs-csi-driver`](../aws-efs-csi-driver/README.md).

## Install

ClusterAid installs it on EKS clusters, in `kube-system`, because EKS comes without a storage driver. It writes a
default StorageClass for encrypted `gp3` volumes that can be expanded and are created in the zone of the pod.

ClusterAid doesn't install it on self-managed AWS clusters. Add the Application yourself there, see
[Applications](../Readme.md).

The driver needs EBS permissions. The AWS managed policy `AmazonEBSCSIDriverPolicy` has them. Attach it to the role of
the nodes, or to a role for the driver's ServiceAccount.

## Configuration

Upstream values go under `aws-ebs-csi-driver:`. The chart itself creates no StorageClass, so add one:

```yaml
aws-ebs-csi-driver:
  storageClasses:
    - name: gp3
      annotations:
        storageclass.kubernetes.io/is-default-class: "true"
      volumeBindingMode: WaitForFirstConsumer
      allowVolumeExpansion: true
      parameters:
        type: gp3
        encrypted: "true"
```

`networkpolicies: true` adds a Calico NetworkPolicy. It is written for a cluster with Calico and
[`kube2iam`](../kube2iam/README.md), and for a driver that runs in the namespace `aws`. Leave it off with Cilium.
