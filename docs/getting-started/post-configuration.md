# Post-configuration

What to do in the first hour with a new cluster. The commands assume `KUBECONFIG` points at it, as in
[Access the cluster](./installation.md#access-the-cluster).

## Step 1: Check the cluster

```bash
clusteraid cluster status
```

It lists the nodes, the Argo CD apps with the unhealthy ones first, the certificates, and the kubeconfig path. With
`kubectl`:

```bash
kubectl get nodes
kubectl -n argocd get applications
kubectl get pods -A | grep -vE '([0-9]+)/\1 +Running|Completed'
```

You want every node `Ready`, every application `Synced` and `Healthy`, and only the header line from the last command.

On a cloud cluster, check Cilium too:

```bash
kubectl -n cilium get pods -l k8s-app=cilium
kubectl -n cilium exec ds/cilium -- cilium-dbg status --brief
```

If you set up backups, check them with `clusteraid backup status`. The
[backup status guide](https://github.com/Obmondo/ClusterAid/blob/main/docs/operations/backup-status.md) explains the
output.

## Step 2: Open the dashboards

Nothing is published outside the cluster by default. Use a port-forward.

### Argo CD

```bash
# Password for the user "admin"
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo

kubectl -n argocd port-forward svc/argocd-server 8080:443
```

Open <https://localhost:8080>. The browser warns about the self-signed certificate; that is expected here.

The `argocd` command can use your kubeconfig instead of a password:

```bash
kubectl config set-context --current --namespace=argocd
argocd app list --core
```

### Grafana

```bash
kubectl -n monitoring port-forward svc/grafana 3000
```

Open <http://localhost:3000>. The first login is user `admin`, password `admin`. A password you change in the browser is
lost when the pod restarts, because Grafana has no persistent storage. [Publish Grafana](#publish-grafana) shows how to
set one that stays.

### Prometheus

```bash
kubectl -n monitoring port-forward svc/prometheus-k8s 9090
```

Open <http://localhost:9090>. It has no login of its own, so don't publish it without one in front.

## Step 3: Check storage

Not every platform has storage for PersistentVolumeClaims from the start:

```bash
kubectl get storageclass
```

| Platform | Storage |
| --- | --- |
| AWS | None. Add the [aws-ebs-csi-driver](../../argocd-helm-charts/aws-ebs-csi-driver/) chart |
| AWS EKS | `gp3`, once the nodes may use EBS. See [Cloud providers](../hosting/cloud-providers.md#aws-eks) |
| Azure | The Azure disk driver, but no StorageClass. [Create one](../../argocd-helm-charts/azuredisk-csi-driver/README.md) |
| Azure AKS | The StorageClasses that AKS brings |
| Hetzner HCloud and hybrid | HCloud volumes, at most 16 on one server |
| Hetzner bare metal | Rook Ceph, with three or more workers. With fewer, none |
| Your own servers (KubeOne and BYOH) | `openebs-hostpath`, on the disk of one server. Not the default class |
| Local K3D | `local-path`, from K3s. Lost with the cluster |
| Local k0s | `openebs-hostpath`, on the machine's disk |

If no class is marked `(default)`, name one in each claim with `storageClassName`. Do the same on a hybrid cluster with
Rook Ceph: `rook-ceph-block` and `hcloud-volumes` are both marked as default there, and `hcloud-volumes` only works on
HCloud servers.

To pick one, see [Choose your storage](../guides/choose-storage.md).

## Step 4: Publish services on your domain

You need three things: an ingress controller, a certificate issuer, and DNS records.

1. Traefik. VPN clusters already have it. On other clusters, [add](./basic-operations.md#add-an-app) the
   [traefik](../../argocd-helm-charts/traefik/) chart.
2. The issuer `letsencrypt-prod`. Bootstrap creates it when `cluster.acmeEmail` is set in `general.yaml`. Check with
   `kubectl get clusterissuer`. If it's missing, set `cluster.acmeEmail`, add the `issuer:` block from
   [this example](../../argocd-helm-charts/Readme.md#2-add-the-values-file) to `values-cert-manager.yaml` with your own
   address, merge it and sync `cert-manager`.
3. A DNS record for each name, pointing at the address of the Traefik load balancer:

   ```bash
   kubectl -n traefik get svc
   ```

   On your own servers, `EXTERNAL-IP` stays `<pending>` until something in the cluster hands out addresses. Use
   [Cilium](../../argocd-helm-charts/cilium/README.md#load-balancer-addresses) if the cluster runs it, or
   [MetalLB](../../argocd-helm-charts/metallb/README.md).

The two sections below change files that ClusterAid wrote. Another `clusteraid cluster bootstrap` writes them again, so
put your changes back after it.

### Publish Argo CD

Set this in `k8s/<cluster>/argocd-apps/values-argocd.yaml`. If the file already has an `argo-cd:` block, for example with
the SSH host key of your Git server, put the lines into that block. With two blocks, Helm ignores the first one.

```yaml
argo-cd:
  global:
    domain: argocd.example.com
  server:
    service:
      annotations:
        traefik.ingress.kubernetes.io/service.serverstransport: argocd-argocd-server@kubernetescrd
    ingress:
      enabled: true
      ingressClassName: traefik
      annotations:
        cert-manager.io/cluster-issuer: letsencrypt-prod
      tls: true
  extraObjects:
    - apiVersion: traefik.io/v1alpha1
      kind: ServersTransport
      metadata:
        name: argocd-server
        namespace: argocd
      spec:
        insecureSkipVerify: true   # Argo CD's own certificate is self-signed
```

Merge it and sync the `argocd` app.

For `clusteraid cluster upgrade` and every `cluster bootstrap`, ClusterAid logs in to Argo CD over TLS, as the user
`admin` with the password in the Secret `argocd-initial-admin-secret`. So:

- Don't set `server.insecure` to `true`.
- If you change the admin password under **User Info**, write the new one to that Secret too:

  ```bash
  kubectl -n argocd patch secret argocd-initial-admin-secret -p '{"stringData":{"password":"<new-password>"}}'
  ```

- If you set up [single sign-on](../../argocd-helm-charts/argo-cd/README.md#log-in-with-keycloak) and turn the admin
  user off, turn it on again before you run one of these commands.

### Publish Grafana

> [!WARNING]
> With `grafana_ingress_host` alone, anyone can log in to Grafana as `admin` with the password `admin`. Set a password
> or Keycloak login in the same change.

Create a sealed secret named `grafana-admin` in the `monitoring` namespace with the key `password`, as in
[Step 5](#step-5-secret-management). Then set this in `k8s/<cluster>/<cluster>-vars.jsonnet`. The file already has a
line with `grafana_root_url`, so change that one, and add the others next to it:

```jsonnet
grafana_ingress_host: 'grafana.example.com',
grafana_root_url: 'https://grafana.example.com',
grafana_ingress_annotations: {
  'cert-manager.io/cluster-issuer': 'letsencrypt-prod',
},
grafana_external_env_vars: [{
  name: 'GF_SECURITY_ADMIN_PASSWORD',
  valueFrom: { secretKeyRef: { name: 'grafana-admin', key: 'password' } },
}],
```

Build the manifests as in [Prometheus configuration](../kubeaid/prometheus-configuration.md), merge them and sync the
`kube-prometheus` app. For Keycloak login, see the
[kube-prometheus notes](../../build/kube-prometheus/NOTES.md#integrate-keycloak-with-grafana).

## Step 5: Secret management

Secrets go into Git encrypted. `kubeseal` encrypts them with the cluster's public key, and only the controller in that
cluster can decrypt them. In your `kubeaid-config` checkout:

```bash
mkdir -p k8s/<cluster>/sealed-secrets/my-app

kubectl create secret generic my-secret --namespace my-app \
  --from-literal=username=myuser \
  --from-literal=password=mypassword \
  --dry-run=client -o yaml |
  kubeseal --controller-namespace sealed-secrets --controller-name sealed-secrets-controller \
    --format yaml > k8s/<cluster>/sealed-secrets/my-app/my-secret.yaml
```

Merge the file. The `secrets` app applies it by itself; it is the only app that syncs automatically. The path is always
`k8s/<cluster>/sealed-secrets/<namespace>/<secret-name>.yaml`.

The `secrets` app doesn't create namespaces. For a new app, sync the app first, or the secret can't be applied.

The name and namespace are part of the encryption. To move a secret to another namespace, seal it again.

> [!CAUTION]
> Back up the controller's keys now. Without them, a rebuilt cluster can't decrypt anything you sealed. See
> [Backup and restore](../../argocd-helm-charts/sealed-secrets/README.md#how-to-backup-and-restore-sealed-secrets).

## Step 6: Configure updates

KubeAid updates are published as [release tags](https://github.com/Obmondo/KubeAid/releases). Your apps are pinned to
one tag, so a new release changes nothing until you move them to it. [Update
KubeAid](./basic-operations.md#update-kubeaid) has the steps.

If you run your own mirror, bring new releases into it first:

```bash
git remote add upstream https://github.com/Obmondo/KubeAid.git   # only once
git fetch upstream --tags
git checkout master
git merge upstream/master
git push origin master --tags
```

## Next

Add your first app with [Basic operations](./basic-operations.md#add-an-app). If something looks wrong, see
[Troubleshooting](../troubleshooting.md).
