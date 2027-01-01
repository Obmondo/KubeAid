# Teleport cluster

> [!WARNING]
> Teleport is deprecated in KubeAid. New clusters use [NetBird](../netbird/README.md) with Keycloak for access. This
> chart is only here for existing installations.

[Teleport](https://goteleport.com) gives people access to servers and Kubernetes clusters through a central proxy. This
chart runs that central part. Each cluster people should reach runs the
[teleport-kube-agent](../teleport-kube-agent/README.md) chart, which connects to it.

## Configuration

Set at least your own hostname and Let's Encrypt contact. The defaults are Obmondo's.

```yaml
teleport-cluster:
  clusterName: teleport.example.com
  acmeEmail: admin@example.com
```

## Upgrade

Back up first:

1. Check that the volume survives if its claim is deleted. The command should print `Retain`:

   ```sh
   kubectl get pv -o jsonpath='{.spec.persistentVolumeReclaimPolicy}{"\n"}' \
     "$(kubectl -n teleport-cluster get pvc teleport-cluster -o jsonpath='{.spec.volumeName}')"
   ```

2. Export the configuration to your machine:

   ```sh
   kubectl -n teleport-cluster exec deploy/teleport-cluster-auth -- tctl get all --with-secrets > state.yaml
   ```

> [!CAUTION]
> `state.yaml` contains the private keys of Teleport's certificate authorities. Store it encrypted and don't commit it.
