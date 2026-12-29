# AWS EFS CSI driver

Mounts [EFS](https://github.com/kubernetes-sigs/aws-efs-csi-driver) file systems as volumes on AWS. Several pods on
different nodes can write to the same volume (`ReadWriteMany`), which EBS can't do.

## Install

Add the Application as described in [Applications](../Readme.md). ClusterAid doesn't install it. Before that you need:

- an EFS file system with mount targets in the subnets of your nodes
- IAM permissions for the driver to use it. The AWS managed policy is `AmazonEFSCSIDriverPolicy`.

## Configuration

Upstream values go under `aws-efs-csi-driver:`. The driver runs two controller replicas, set
`controller.replicaCount: 1` there for one.

The chart creates no StorageClass. This one creates an access point for each PersistentVolumeClaim:

```yaml
aws-efs-csi-driver:
  storageClasses:
    - name: efs
      parameters:
        provisioningMode: efs-ap
        fileSystemId: fs-0123456789abcdef0
        directoryPerms: "700"
```

`networkpolicies: true` adds a Calico NetworkPolicy. It is written for a cluster with Calico and
[`kube2iam`](../kube2iam/README.md), and for a driver that runs in the namespace `aws`. Leave it off with Cilium.
