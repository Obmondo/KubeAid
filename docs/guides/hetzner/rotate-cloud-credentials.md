# Rotating Hetzner Cloud Credentials

To rotate the HCloud token or Robot password: reseal, sync, restart consumers, verify. No bootstrap re-run is needed.

## Where they live

`cloud-credentials` holds `hcloud` (every mode) and `robot-user`/`robot-password` (`bare-metal`, `hybrid`). It is
sealed in `k8s/<cluster>/sealed-secrets/{kube-system,capi-cluster}/` and synced by the `secrets` Argo CD app.
Update `secrets.yaml` (`hetzner.apiToken`, `hetzner.robot.password`) too, or kubeaid-cli reseals the old value.

| Consumer | Restart |
| --- | --- |
| `kube-system/ccm-hetzner`, `kube-system/hetzner-robot-failover` | yes |
| hcloud-csi controller, `egress-node-labeller` (`hcloud` only) | yes |
| `capi-cluster/caph-controller-manager` | no, re-reads every reconcile |

## Reseal one key

`kubeseal --merge-into` panics on kubeaid-cli files, so seal the value with `--raw`. Fetch the cert with
`kubeseal --fetch-cert --controller-namespace system --controller-name sealed-secrets-controller > <cluster>.pem`.

```bash
CLUSTER=<cluster> CERT=<cluster>.pem KEY=hcloud   # or KEY=robot-password
read -rs VALUE
for NS in kube-system capi-cluster; do
  F=k8s/$CLUSTER/sealed-secrets/$NS/cloud-credentials.yaml
  grep -qE "^ +$KEY: " "$F" || continue
  CT=$(printf %s "$VALUE" | kubeseal --cert "$CERT" --raw --scope strict \
    --namespace "$NS" --name cloud-credentials --from-file=/dev/stdin)
  sed -i -E "s|^( +$KEY: ).*|\1$CT|" "$F"
done
```

## HCloud token (no downtime)

1. Create a **Read & Write** token in the Hetzner Console (project → Security → API tokens).
2. Reseal with `KEY=hcloud`, merge, sync, [verify](#verify) 1–2, then restart all consumers.
3. [Verify](#verify) 3–4, then delete the old token.

## Robot password (about 15 minutes of outage)

The old password dies immediately, and Robot blocks an IP for 10 minutes after 3 failed logins. Until the new
password is in place, failover-IP moves and new bare-metal nodes fail. Running workloads are unaffected.

1. Reseal with `KEY=robot-password` for every cluster on the account. Open the PR, but don't merge it yet.
2. Change the password in Robot (Settings → Web service and app settings).
3. Merge right away, sync, and restart `ccm-hetzner` and `hetzner-robot-failover` everywhere.
4. Wait about 10 minutes, then [verify](#verify).

```bash
kubectl -n kube-system rollout restart deployment/ccm-hetzner deployment/hetzner-robot-failover
kubectl -n kube-system rollout restart deployment -l app=hcloud-csi-controller
```

## Verify

```bash
# 1. Decrypted (expect True; check both namespaces)
kubectl -n kube-system get sealedsecret cloud-credentials -o jsonpath='{.status.conditions[?(@.type=="Synced")]}'
# 2. New value present (hashes match; use .data.robot-password for Robot)
kubectl -n kube-system get secret cloud-credentials -o jsonpath='{.data.hcloud}' | base64 -d | sha256sum
printf %s "$VALUE" | sha256sum
# 3. No auth errors; every node has a provider ID
kubectl -n kube-system logs deployment/ccm-hetzner --since=10m | grep -iE 'unauthori|401|forbidden'
kubectl get nodes -o custom-columns='NAME:.metadata.name,ID:.spec.providerID'
# 4. CAPH accepts the token (expect True)
kubectl -n capi-cluster get hetznercluster \
  -o jsonpath='{.items[*].status.conditions[?(@.type=="HCloudTokenAvailable")].status}'
```

If the condition in step 1 says `no key could decrypt`, you sealed with the wrong certificate or namespace. If it
says `not managed by SealedSecret`, run
`kubectl -n kube-system annotate secret cloud-credentials sealedsecrets.bitnami.com/managed=true`.
