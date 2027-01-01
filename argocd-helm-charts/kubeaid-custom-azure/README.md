# KubeAid custom resources for Azure

Creates the StorageClass `kubeaid-azurefile-ext4`. The StorageClasses that come with Azure Files mount SMB shares, and
some applications can't run on those. This class gives them an ext4 file system on Azure Files. It was added for the
PostgreSQL database of Keycloak.

Add the Application as described in [Applications](../Readme.md). ClusterAid doesn't install it. The cluster needs the
[Azure File CSI driver](https://github.com/kubernetes-sigs/azurefile-csi-driver), which AKS has already.

The chart has no values. To use the class, name it in a PersistentVolumeClaim:

```yaml
storageClassName: kubeaid-azurefile-ext4
```

Volumes are locally redundant (`Standard_LRS`) and are deleted together with their claim.

Choose the size with room to grow. The StorageClass accepts a larger size later, but the driver refuses it
(`vhd disk volume ... is not supported on ControllerExpandVolume`), and the volume keeps its old size. To get a bigger
one, create a new volume and copy the data. The driver calls ext4 on Azure Files experimental.
