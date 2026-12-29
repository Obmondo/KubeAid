# Hetzner credentials for Cluster API

Cluster API manages Hetzner Cloud and Hetzner Robot servers through
[CAPH](https://github.com/syself/cluster-api-provider-hetzner), the provider by Syself. ClusterAid creates the two
Secrets on this page. Use it when you install the charts yourself.

To replace the token or the Robot password of a running cluster, follow
[Rotate Hetzner credentials](../../../docs/guides/hetzner/rotate-cloud-credentials.md). Other apps have their own copies
of them, which this page doesn't change.

You need:

- an [API token](https://docs.hetzner.com/cloud/api/getting-started/generating-api-token/) with read and write access,
  for Hetzner Cloud
- a web service user, created in the [Robot settings](https://robot.hetzner.com/preferences/index), for bare metal
- an SSH key pair that CAPH uses to log in to bare-metal servers

Commit the sealed files to `k8s/<cluster>/sealed-secrets/capi-cluster/` and sync the `secrets` Application.

## API credentials

```sh
kubectl create secret generic cloud-credentials --namespace capi-cluster --dry-run=client \
  --from-literal=hcloud="$HCLOUD_TOKEN" \
  --from-literal=robot-user="$HETZNER_ROBOT_USER" \
  --from-literal=robot-password="$HETZNER_ROBOT_PASSWORD" -o yaml \
| kubeseal --controller-name sealed-secrets-controller --controller-namespace sealed-secrets -o yaml \
> cloud-credentials.yaml
```

Leave out the two `robot-` keys if you only use Hetzner Cloud.

## SSH key

```sh
kubectl create secret generic hetzner-ssh-keypair --namespace capi-cluster --dry-run=client \
  --from-literal=sshkey-name=<name-of-the-key-in-hetzner> \
  --from-file=ssh-privatekey=<private-key-file> \
  --from-file=ssh-publickey=<public-key-file> -o yaml \
| kubeseal --controller-name sealed-secrets-controller --controller-namespace sealed-secrets -o yaml \
> hetzner-ssh-keypair.yaml
```

## Kubeconfig of the new cluster

```sh
clusterctl get kubeconfig <cluster> -n capi-cluster > <cluster>.kubeconfig
```

## Troubleshooting

### Only the first node comes up

The cloud controller manager must run in the new cluster before Cluster API creates the other nodes
([CAPH #252](https://github.com/syself/cluster-api-provider-hetzner/issues/252)). Look at the pods of
[`ccm-hetzner`](../../ccm-hetzner/README.md) in `kube-system`.

### A server reboots over and over

Read the conditions of the server first:

```sh
kubectl -n capi-cluster describe hetznerbaremetalhost <host>
```

If they don't lead anywhere, delete its Machine so that the server is installed again:

```sh
kubectl -n capi-cluster delete machine <machine>
```

> [!CAUTION]
> If the Machine stays in `Deleting`, find out what it waits for before you remove its finalizers. Without them, Cluster
> API forgets the server and doesn't clean it up.

### The API server isn't reachable on a failover IP

Check in Robot that the failover IP points to a control-plane server. [`hetzner-robot`](../../hetzner-robot/README.md)
moves it when a node fails.
