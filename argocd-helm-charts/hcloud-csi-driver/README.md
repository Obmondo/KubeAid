# Hetzner Cloud CSI driver

Creates [Hetzner Cloud volumes](https://github.com/hetznercloud/csi-driver) for PersistentVolumeClaims. The StorageClass
is `hcloud-volumes`, and it is the default one. A volume attaches to one node at a time.

ClusterAid installs it in `kube-system` on Hetzner Cloud and hybrid clusters. The values it writes read the API token from
the Secret `cloud-credentials`, let the controller run on control-plane nodes, and keep the driver off bare-metal
servers, which can't attach these volumes:

```yaml
hcloud-csi:
  controller:
    hcloudToken:
      existingSecret:
        name: cloud-credentials
        key: hcloud
    nodeSelector:
      instance.hetzner.cloud/provided-by: cloud
    tolerations:
      - key: node-role.kubernetes.io/control-plane
        operator: Exists
        effect: NoSchedule
  node:
    nodeSelector:
      instance.hetzner.cloud/provided-by: cloud
```

On bare-metal servers, use [`rook-ceph`](../rook-ceph/README.md) or
[`localpv-provisioner`](../localpv-provisioner/README.md).
