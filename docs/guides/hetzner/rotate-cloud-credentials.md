# Rotating Hetzner Cloud Credentials

This guide rotates the two Hetzner credentials a KubeAid cluster holds: the HCloud API token and the Robot
webservice password. You do not need to re-run `kubeaid-cli cluster bootstrap`. Reseal the new value into the
kubeaid-config repository, let Argo CD sync it, restart the pods that read it at startup, and verify.

Rotating the HCloud token causes no downtime. Rotating the Robot password causes a short gap in Robot API access,
covered in [Rotating the Robot webservice password](#rotating-the-robot-webservice-password).

## Where the credentials live

Both credentials sit in a Secret named `cloud-credentials`, sealed once per namespace:

| Secret | Key | Present when |
| --- | --- | --- |
| `kube-system/cloud-credentials` | `hcloud` | Every Hetzner mode |
| | `robot-user`, `robot-password` | `bare-metal` and `hybrid` modes |
| | `network` (the HCloud network name, not a credential) | VPN clusters, workload clusters on a VPN, `hybrid` mode |
| `capi-cluster/cloud-credentials` | `hcloud` | Every Hetzner mode |
| | `robot-user`, `robot-password` | `bare-metal` and `hybrid` modes |

The sealed files are `k8s/<cluster>/sealed-secrets/kube-system/cloud-credentials.yaml` and
`k8s/<cluster>/sealed-secrets/capi-cluster/cloud-credentials.yaml` in your kubeaid-config repository. The `secrets`
Argo CD application syncs that directory. If you set `global.capiClusterNamespace`, use that namespace instead of
`capi-cluster`.

kubeaid-cli generates these files from `secrets.yaml`, under `hetzner.apiToken`, `hetzner.robot.user` and
`hetzner.robot.password`.

## What reads them

| Workload | Namespace | Keys | Picks up a new value |
| --- | --- | --- | --- |
| `ccm-hetzner` Deployment (`ccm-hetzner` and `ccm-hcloud` apps) | `kube-system` | `hcloud`, `robot-user`, `robot-password` | Restart: environment variables |
| `hetzner-robot-failover` Deployment (`hetzner-robot` app) | `kube-system` | `robot-user`, `robot-password`, `hcloud` | Restart: environment variables |
| hcloud-csi controller (`app=hcloud-csi-controller`) | `kube-system` | `hcloud`, when `controller.hcloudToken.existingSecret` points at `cloud-credentials` | Restart: environment variables |
| `egress-node-labeller` Deployment | its release namespace | `hcloud` | Restart: environment variables |
| `caph-controller-manager` (CAPH) | `capi-cluster` | `hcloud`, `robot-user`, `robot-password` through `HetznerCluster.spec.hetznerSecretRef` | Automatic: CAPH reads the Secret on every reconcile |

`egress-node-labeller` reads `cloud-credentials` from its own release namespace. If it runs outside `kube-system`, that
namespace has its own sealed `cloud-credentials` file to update too.

## Before you start

- **Update `secrets.yaml` first.** Each sealed file starts with a `# kubeaid-sha256:` header, which kubeaid-cli uses
  as a cache key. If `secrets.yaml` still holds the old value, a later kubeaid-cli run can reseal the old value over
  your change.
- **Seal against the right cluster.** Each cluster's sealed-secrets controller has its own key pair. Fetch the public
  certificate once per cluster. KubeAid installs the controller as `sealed-secrets-controller` in the `system`
  namespace. Check `values-sealed-secrets.yaml` in case your cluster overrides that.

  ```bash
  kubeseal --fetch-cert --controller-namespace system --controller-name sealed-secrets-controller > <cluster>.pem
  ```

- **Don't use `kubeseal --merge-into` on these files.** The header and the `---` line that follows it make
  kubeseal 0.37 panic with `assignment to entry in nil map`. Without the `---`, it rewrites the whole file as JSON.
  Seal the single value with `--raw` instead, as shown below.
- **Robot blocks IP addresses after failed logins.** Hetzner blocks an IP for 10 minutes after 3 failed logins
  ([Robot webservice documentation](https://robot.hetzner.com/doc/webservice/en.html)). This shapes the Robot
  procedure below.

## Sealing a new value

This replaces one key in both namespaces of one cluster. It leaves every other key and the header untouched. Run it
from the root of your kubeaid-config repository with GNU sed.

```bash
CLUSTER=<cluster>                 # directory name under k8s/
CERT=<cluster>.pem
KEY=hcloud                        # or robot-password
read -rs VALUE                    # paste the new value, then press Enter

for NS in kube-system capi-cluster; do
  F=k8s/$CLUSTER/sealed-secrets/$NS/cloud-credentials.yaml
  grep -qE "^ +$KEY: " "$F" || { echo "skip $F: no $KEY key"; continue; }
  CT=$(printf %s "$VALUE" | kubeseal --cert "$CERT" --raw --scope strict \
    --namespace "$NS" --name cloud-credentials --from-file=/dev/stdin)
  sed -i -E "s|^( +$KEY: ).*|\1$CT|" "$F"
done

git diff --stat                   # expect 1 insertion and 1 deletion per file
```

The namespace and name passed to kubeseal must match the SealedSecret exactly. A value sealed for another namespace
does not decrypt.

## Rotating the HCloud API token

The old token keeps working until you delete it, so you can switch over with no gap. HCloud tokens belong to one
project. Rotate each cluster's token in that cluster's own project.

1. In the Hetzner Console, open the cluster's project, go to **Security → API tokens** and generate a new token with
   **Read & Write** permission. Keep the old token for now.
2. Check that the new token works. Passing it through `-K-` keeps it out of the process list.

   ```bash
   printf 'header = "Authorization: Bearer %s"\n' "$VALUE" \
     | curl -fsS -o /dev/null -K- 'https://api.hetzner.cloud/v1/servers?per_page=1' && echo ok
   ```

3. Set `hetzner.apiToken` in `secrets.yaml`.
4. Seal the token with `KEY=hcloud`, as in [Sealing a new value](#sealing-a-new-value).
5. Open a pull request against your kubeaid-config repository and merge it. Then sync the `secrets` Argo CD
   application, or wait for it to sync on its own.
6. [Verify the Secret](#verifying), then [restart](#restarting-consumers) `ccm-hetzner`, `hetzner-robot-failover`,
   the hcloud-csi controller and `egress-node-labeller`, whichever the cluster runs.
7. [Verify the consumers](#verifying).
8. Delete the old token in the Hetzner Console.

## Rotating the Robot webservice password

Changing the password in Robot invalidates the old one immediately. Until the new one reaches the cluster, every
consumer still using the old password fails to log in, from the node it runs on. After 3 failures, Robot blocks that
node's IP for 10 minutes, and the block applies to the new password as well. Plan for about 15 minutes without
Robot API access. During that time:

- `hetzner-robot` cannot move the failover IP.
- `ccm-hetzner` cannot initialize new bare-metal nodes.
- CAPH cannot provision or reconcile bare-metal hosts.

Workloads that are already running keep running. One Robot account usually serves every `bare-metal` and `hybrid`
cluster of a customer, so rotate all of them in the same window.

1. Pick a quiet window. Don't rotate during control-plane maintenance, node replacement or any planned failover.
2. Choose the new password, and prepare everything before you change it in Robot:
   - Set `hetzner.robot.password` in `secrets.yaml` for every cluster that uses the account.
   - Seal the new password with `KEY=robot-password` for every cluster. Sealing does not need the password to be
     valid yet.
   - Open the pull request, but don't merge it yet.
3. In Robot, change the password under **Settings → Web service and app settings**.
4. Right away, merge the pull request and sync the `secrets` application on every cluster. Then
   [restart](#restarting-consumers) `ccm-hetzner` and `hetzner-robot-failover` on every cluster.
5. Wait about 10 minutes for any IP block to expire, then [verify](#verifying). You can check the new password from
   your workstation with one request. A wrong password counts toward the 3-failure limit for your IP too.

   ```bash
   printf 'user = "%s:%s"\n' "<robot-user>" "$VALUE" \
     | curl -fsS -o /dev/null -K- https://robot-ws.your-server.de/server && echo ok
   ```

## Restarting consumers

Run only the lines for workloads the cluster has. CAPH needs no restart.

```bash
kubectl -n kube-system rollout restart deployment/ccm-hetzner
kubectl -n kube-system rollout restart deployment/hetzner-robot-failover
kubectl -n kube-system rollout restart deployment -l app=hcloud-csi-controller
kubectl -n <namespace> rollout restart deployment/egress-node-labeller

kubectl -n kube-system rollout status deployment/ccm-hetzner
```

Restart only after the Secret holds the new value (the first two checks under [Verifying](#verifying)). A pod
restarted earlier starts with the old value again.

## Verifying

1. Check that the controller decrypted the SealedSecret. Run this for both namespaces.

   ```bash
   kubectl -n kube-system get sealedsecret cloud-credentials \
     -o jsonpath='{.status.conditions[?(@.type=="Synced")].status} {.status.conditions[?(@.type=="Synced")].message}{"\n"}'
   ```

   Expect `True`. Two messages point to known problems:

   - `no key could decrypt secret (<key>)`: the value was sealed with another cluster's certificate, or for another
     namespace or name. The Secret keeps its old value.
   - `Resource "cloud-credentials" already exists and is not managed by SealedSecret`: the Secret predates the
     `sealedsecrets.bitnami.com/managed` annotation. Add the annotation, and the controller then takes over the Secret.

     ```bash
     kubectl -n kube-system annotate secret cloud-credentials sealedsecrets.bitnami.com/managed=true
     ```

2. Check that the Secret holds the new value, without printing it.

   ```bash
   kubectl -n kube-system get secret cloud-credentials -o jsonpath='{.data.hcloud}' | base64 -d | sha256sum
   printf %s "$VALUE" | sha256sum
   ```

   The two hashes must match. For the Robot password, use `{.data.robot-password}`.
3. Check that the cloud controller manager authenticates and that every node is initialized.

   ```bash
   kubectl -n kube-system logs deployment/ccm-hetzner --since=10m | grep -iE 'unauthori|401|forbidden|invalid'
   kubectl get nodes -o custom-columns='NAME:.metadata.name,PROVIDER-ID:.spec.providerID,TAINTS:.spec.taints[*].key'
   ```

   The first command should print nothing. Every node should have a provider ID and no
   `node.cloudprovider.kubernetes.io/uninitialized` taint.
4. Check that CAPH accepts the token.

   ```bash
   kubectl -n capi-cluster get hetznercluster \
     -o jsonpath='{range .items[*]}{.metadata.name}: {.status.conditions[?(@.type=="HCloudTokenAvailable")].status}{"\n"}{end}'
   kubectl -n capi-cluster logs deployment/caph-controller-manager --since=10m | grep -iE 'unauthori|401|credentials'
   ```

   Expect `True`, and no authentication errors in the logs.
5. If the cluster runs `hetzner-robot`, check its logs for authentication errors.

   ```bash
   kubectl -n kube-system logs deployment/hetzner-robot-failover --since=10m | grep -iE 'unauthori|401|forbidden'
   ```

6. When everything passes, run `unset VALUE` in your shell.

## Why not re-run bootstrap

On a new cluster, `kubeaid-cli cluster bootstrap` writes `kube-system/cloud-credentials` directly, because neither
component can start first. The cloud controller manager needs the Secret to start. Until it starts, the nodes keep a
taint that stops the sealed-secrets controller from scheduling, and without that controller nothing can decrypt the
SealedSecret. On a running cluster the controller is already up, so the normal path is enough: Git, then Argo CD,
then the sealed-secrets controller. Re-running bootstrap also updates the Secret, but it runs the whole provisioning
flow just to change one value.
