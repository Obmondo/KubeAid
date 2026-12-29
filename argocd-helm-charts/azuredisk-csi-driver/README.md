# Azure Disk CSI driver

Creates [Azure managed disks](https://github.com/kubernetes-sigs/azuredisk-csi-driver) for PersistentVolumeClaims.

ClusterAid installs it in `kube-system` on self-managed Azure clusters. Don't install it on AKS, which already runs its
own Azure Disk driver, snapshot controller and StorageClasses.

The identity of the nodes needs permission to create and attach disks in the cluster's resource group.

The chart installs the driver but no StorageClass, so volumes stay `Pending` until you create one:

```yaml
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: managed-csi
  annotations:
    storageclass.kubernetes.io/is-default-class: "true"
provisioner: disk.csi.azure.com
parameters:
  skuName: StandardSSD_LRS
volumeBindingMode: WaitForFirstConsumer
allowVolumeExpansion: true
```

KubeAid and ClusterAid change no upstream values. Your own go under `azuredisk-csi-driver:`.
