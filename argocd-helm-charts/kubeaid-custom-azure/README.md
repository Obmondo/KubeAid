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

Volumes are locally redundant (`Standard_LRS`), can be expanded, and are deleted together with their claim.
