# Rotate Hetzner credentials

How to change the HCloud token or the Robot password of a running cluster. You seal the new value, sync it, restart what
uses it and check. You don't have to run bootstrap again.

## Where they live

`cloud-credentials` holds `hcloud` (every mode) and `robot-user`/`robot-password` (`bare-metal`, `hybrid`). It is
sealed in `k8s/<cluster>/sealed-secrets/{kube-system,capi-cluster}/` and synced by the `secrets` Argo CD app.
Update `secrets.yaml` (`hetzner.apiToken`, `hetzner.robot.user`, `hetzner.robot.password`) too, or ClusterAid
reseals the old value.

| Consumer | Restart |
| --- | --- |
| `kube-system/ccm-hcloud` (`hcloud` and `hybrid`) and `kube-system/ccm-hetzner` (`bare-metal` and `hybrid`) | yes |
| `kube-system/hetzner-robot-failover`, only with a Failover IP | yes |
| hcloud-csi controller, `egress-node-labeller` (`hcloud` only) | yes |
| `kube-system/hcloud-fip-controller`: same token, but from its own Secret `hcloud-fip-controller-token` | yes |
| `capi-cluster/caph-controller-manager` | no, re-reads every reconcile |

## Reseal one key

`kubeseal --merge-into` panics on ClusterAid files, so seal the value with `--raw`. Fetch the cert with the command
below. ClusterAid installs the controller in `sealed-secrets`; the chart's own default is `system`.

```bash
# Not sure where the controller runs? This shows its namespace.
kubectl get deploy -A --field-selector metadata.name=sealed-secrets-controller
kubeseal --fetch-cert --controller-namespace sealed-secrets --controller-name sealed-secrets-controller > <cluster>.pem
```

```bash
CLUSTER=<cluster> CERT=<cluster>.pem KEY=hcloud   # or robot-user, robot-password
read -rs VALUE
for NS in kube-system capi-cluster; do
  F=k8s/$CLUSTER/sealed-secrets/$NS/cloud-credentials.yaml
  grep -qE "^ +$KEY: " "$F" || continue
  CT=$(printf %s "$VALUE" | kubeseal --cert "$CERT" --raw --scope strict \
    --namespace "$NS" --name cloud-credentials --from-file=/dev/stdin)
  sed -i -E "s|^( +$KEY: ).*|\1$CT|" "$F"
done
```

### hcloud-fip-controller token

Multi-CP HCloud VPN clusters run `hcloud-fip-controller`. ClusterAid seals the same HCloud token into its own
Secret, `kube-system/hcloud-fip-controller-token`, under the key `HCLOUD_API_TOKEN`. Reseal it whenever you rotate
`hcloud`, in the same shell (same `CLUSTER`, `CERT` and `VALUE`):

```bash
# The file path varies between ClusterAid versions, so find it by the Secret's name.
F=$(grep -rlE "name: hcloud-fip-controller-token" k8s/$CLUSTER/sealed-secrets/ | head -1)
CT=$(printf %s "$VALUE" | kubeseal --cert "$CERT" --raw --scope strict \
  --namespace kube-system --name hcloud-fip-controller-token --from-file=/dev/stdin)
sed -i -E "s|^( +HCLOUD_API_TOKEN: ).*|\1$CT|" "$F"
```

## HCloud token (no downtime)

Nothing needs to be stopped, `hcloud-fip-controller` included: the old token stays valid until step 4.

1. Create a **Read & Write** token in the Hetzner Console (your project, **Security > API tokens**).
2. Reseal with `KEY=hcloud`, and reseal the [hcloud-fip-controller token](#hcloud-fip-controller-token) in the same
   PR if the cluster runs it. Otherwise deleting the old token in step 4 breaks floating-IP failover. Then merge,
   sync, and [verify](#verify) 1 and 2.
3. Restart the consumers:

   ```bash
   # These read the token when they start. See which ones your cluster has, and restart those.
   kubectl -n kube-system get deployment ccm-hcloud ccm-hetzner hetzner-robot-failover --ignore-not-found
   kubectl -n kube-system rollout restart deployment/<name>
   # Only if hcloud-csi-driver reads its token from cloud-credentials.
   kubectl -n kube-system rollout restart deployment -l app=hcloud-csi-controller
   # Only if hcloud-fip-controller runs, after hcloud-fip-controller-token was resealed.
   kubectl -n kube-system rollout restart deployment/hcloud-fip-controller
   ```

4. [Verify](#verify) 3 and 4, then delete the old token.

## Robot password (brief outage)

The old password dies immediately, and Robot blocks an IP for 10 minutes after 3 failed logins. To avoid the block,
stop every Robot caller before you change the password. While they're stopped, the failover IP can't move and new
nodes aren't initialized. Running workloads are unaffected.

1. Reseal `robot-password` (and `robot-user`, if it changes) for every cluster on the account. Open the PR, but don't
   merge it yet.
2. On each cluster, stop the callers. If the `ccm-hetzner` or `hetzner-robot` Argo CD apps auto-sync with self-heal,
   turn that off first, or Argo CD scales them back up.

   ```bash
   # Stop the CCM and the failover-IP mover; both log in to Robot from the node they run on.
   # Leave hetzner-robot-failover out if the cluster has no Failover IP.
   # hcloud-fip-controller doesn't use Robot, so leave it running.
   kubectl -n kube-system scale deploy/ccm-hetzner deploy/hetzner-robot-failover --replicas=0
   # Pause the CAPI Cluster (name: kubectl -n capi-cluster get cluster). CAPH skips paused clusters, so it stops
   # calling Robot.
   kubectl -n capi-cluster patch cluster <name> --type merge -p '{"spec":{"paused":true}}'
   ```

3. Change the password in Robot, under **Settings > Web service and app settings**.
4. Merge, sync `secrets`, and wait until [verify](#verify) 1 and 2 pass.
5. Start the callers again. They read the new password at startup, so no restart is needed.

   ```bash
   # Both run 1 replica by default; use your own count if you changed it.
   kubectl -n kube-system scale deploy/ccm-hetzner deploy/hetzner-robot-failover --replicas=1
   # Unpause the Cluster so CAPH reconciles again.
   kubectl -n capi-cluster patch cluster <name> --type merge -p '{"spec":{"paused":false}}'
   ```

6. [Verify](#verify) 3 and 4.

## Verify

```bash
# 1. Decrypted (expect True; check both namespaces)
kubectl -n kube-system get sealedsecret cloud-credentials -o jsonpath='{.status.conditions[?(@.type=="Synced")]}'
# 2. New value present (hashes match; use .data.robot-password for Robot)
kubectl -n kube-system get secret cloud-credentials -o jsonpath='{.data.hcloud}' | base64 -d | sha256sum
kubectl -n kube-system get secret hcloud-fip-controller-token -o jsonpath='{.data.HCLOUD_API_TOKEN}' | base64 -d | sha256sum
printf %s "$VALUE" | sha256sum
# 3. No auth errors; every node has a provider ID. Use ccm-hcloud on hcloud clusters, check both on hybrid
kubectl -n kube-system logs deployment/ccm-hetzner --since=10m | grep -iE 'unauthori|401|forbidden'
kubectl -n kube-system logs deployment/hcloud-fip-controller --since=10m | grep -iE 'unauthori|401|forbidden'
kubectl get nodes -o custom-columns='NAME:.metadata.name,ID:.spec.providerID'
# 4. CAPH accepts the token (expect True)
kubectl -n capi-cluster get hetznercluster \
  -o jsonpath='{.items[*].status.conditions[?(@.type=="HCloudTokenAvailable")].status}'
```

If the condition in step 1 says `no key could decrypt`, you sealed with the wrong certificate or namespace. If it
says `not managed by SealedSecret`, run
`kubectl -n kube-system annotate secret cloud-credentials sealedsecrets.bitnami.com/managed=true`.
