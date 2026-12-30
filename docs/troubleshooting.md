# Troubleshooting

Problems on a running KubeAid cluster. If `clusteraid cluster bootstrap` fails, start with
[Installation](./getting-started/installation.md#if-it-stops) and the
[ClusterAid troubleshooting guide](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/troubleshooting.md).

## Where to look first

```bash
clusteraid cluster status
kubectl -n argocd get applications
kubectl get pods -A | grep -vE '([0-9]+)/\1 +Running|Completed'
kubectl get events -A --sort-by=.lastTimestamp | tail -30
```

For one pod that doesn't start, the reason is nearly always at the end of `describe`, or in the log of the previous try:

```bash
kubectl -n <namespace> describe pod <pod>
kubectl -n <namespace> logs <pod> --previous
```

| Symptom | Usual cause |
| --- | --- |
| Pod `Pending`, `Insufficient cpu` or `memory` | No node has room. Check the node group's `maxSize` |
| Pod `Pending`, unbound PersistentVolumeClaim | [No storage driver](./getting-started/post-configuration.md#step-3-check-storage) |
| Pod `CreateContainerConfigError` | A Secret or ConfigMap is missing. Check its [SealedSecret](#sealedsecret-doesnt-become-a-secret) |
| Node `NotReady` | `kubectl describe node <node>`, then `journalctl -u kubelet` on the node |
| Pods can't reach each other | `kubectl -n cilium exec ds/cilium -- cilium-dbg status` |

## Kubeconfig not found

`kubectl` talks to `localhost:8080`, or to the wrong cluster. Point it at the right file. `clusteraid cluster status`
prints the path:

| Cluster | File in `~/.config/clusteraid/<cluster>/` |
| --- | --- |
| Cloud or bare metal | `kubeconfigs/main.yaml` |
| Local K3D or k0s | `kubeconfigs/management/host.yaml` |

```bash
export KUBECONFIG=~/.config/clusteraid/<cluster>/kubeconfigs/main.yaml
```

On macOS the directory is `~/Library/Application Support/clusteraid/`.

If the file is right but the connection times out, the API may be closed to your computer:

- A VPN cluster, or one that joined a VPN, has no public API. Connect with NetBird first.
- On Hetzner bare metal and hybrid clusters, the host firewall lets only the cluster's own servers in. See
  [Reach the API when it's closed][api-closed] in the ClusterAid docs.

[api-closed]: https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/hetzner.md#reach-the-api-when-its-closed-to-the-internet

## Argo CD application stays OutOfSync

An app that is `OutOfSync` after a merge is normal: it waits for you to sync. If it is still `OutOfSync` after a sync,
look at what differs:

```bash
argocd app diff <app> --core
```

- A controller changed a field after Argo CD set it, or Kubernetes filled in a default. Tell Argo CD to skip the field
  with `ignoreDifferences`. See [GitOps drift detection](./kubeaid/gitops-drift-detection.md).
- The field is immutable, such as a StatefulSet's volume template. The sync error names it. The object has to be deleted
  and created again, so back up its data first.
- Something in Git was removed. Sync with prune, after you check what it deletes.

### Annotations too long

```text
metadata.annotations: Too long: may not be more than 262144 bytes
```

Large CRDs don't fit in the annotation a normal apply writes. Sync with **Server-Side Apply** turned on.

### Manifest generation error (cached)

Argo CD remembers a failed render. After you fix the cause, ask for a new one:

```bash
kubectl -n argocd annotate app <app> argocd.argoproj.io/refresh=hard --overwrite
```

If it says the repository can't be read, check that Argo CD's deploy key is still on kubeaid-config. For any other
error, see the logs:

```bash
kubectl -n argocd logs deploy/argocd-repo-server --tail=100
kubectl -n argocd logs statefulset/argocd-application-controller --tail=100
```

## SealedSecret doesn't become a Secret

```bash
kubectl -n <namespace> get sealedsecret <name> -o jsonpath='{.status.conditions}'; echo
```

| Message | Fix |
| --- | --- |
| `no key could decrypt secret` | It was sealed for another cluster, name or namespace. Seal it again |
| `already exists and is not managed by SealedSecret` | A Secret with that name was there first. Delete it, or add the annotation `sealedsecrets.bitnami.com/managed=true` to it |

If there is no SealedSecret at all, check that the file is in `k8s/<cluster>/sealed-secrets/<namespace>/` and that the
`secrets` app is `Synced`.

## Sealed secrets fail to decrypt after cluster recreation

A new cluster makes a new key pair, so it can't read secrets sealed for the old one. Restore the old keys from your
backup:

```bash
kubectl apply -f <sealing-keys-backup>.yaml
kubectl -n sealed-secrets rollout restart deployment sealed-secrets-controller
```

[Backup and restore](../argocd-helm-charts/sealed-secrets/README.md#how-to-backup-and-restore-sealed-secrets) shows how
to make that backup. Without one, seal every secret again from its original value.

## kube-prometheus build errors

| Message from `build.sh` | Fix |
| --- | --- |
| `Libraries not found for ...` | The KubeAid release doesn't have that `kube_prometheus_version`. Set one that the release has under `build/kube-prometheus/libraries/` |
| `kubeaid ref '...' ... not found` | Your KubeAid checkout doesn't have the release tag. Run `git fetch --tags origin` |
| `jsonnet` or `gojsontoyaml` not found | [Install the tools](./kubeaid/prometheus-configuration.md#build-the-manifests) |

## Merge conflicts in your KubeAid mirror

Someone committed to the mirror's `master` branch. Move those changes to kubeaid-config as
[values](./kubeaid/helm-umbrella-pattern.md#customizing-an-application), then make `master` the same as upstream again:

> [!CAUTION]
> This drops every commit on the mirror's `master` that isn't in upstream. The backup branch keeps them, so check that
> `git log` lists them before you reset. Commits on your own `master` that you haven't pushed are not in the backup.

If a merge is still open, stop it with `git merge --abort`. Then:

```bash
git fetch origin
git fetch upstream --tags
git checkout master
git branch backup-$(date +%F) origin/master
git log --oneline upstream/master..backup-$(date +%F)

git reset --hard upstream/master
git push --force-with-lease origin master
git push origin --tags
```

## Node disk full or degraded

For disk pressure, find what uses the space on the node:

```bash
df -h
du -xh --max-depth=2 /var | sort -h | tail -20
```

Volumes nobody uses any more also cost space. The `orphan-pvc` alert in
[Monitoring](./monitoring.md#orphan-pvc-detection) finds them.

For a broken disk or a degraded ZFS pool on a dedicated server, follow
[Fixing a node disk](./operations/fixing-a-k8s-node-disk.md).

## Buzz desktop app: not a relay member

On a members-only Buzz relay (`buzz.relay.requireRelayMembership: true`), a newly installed desktop app
fails to join with `restricted: not a relay member`, although the key you meant to use signs in on your other devices.
The app offers no way to enter that key.

On first launch the desktop app generates an identity key of its own and joins with it, and the relay
admits members by key. Packaged builds differ in their onboarding, and some never show the **Use a different key**
option from [Connecting clients](../argocd-helm-charts/buzz/README.md#connecting-clients) once the app has a key.

Delete the app's own identity, then sign in with yours:

1. In the app, delete the generated identity: **Settings > Sign out > Delete my data** in upstream's build,
   **Identity > Delete identity** in some packaged builds. This also removes the app's agent settings and cache, so
   do it before the app holds anything you need.
2. Onboarding starts over. Choose **Use an existing key** and paste your `nsec1...`. The apps import only the nsec form,
   not hex or `npub1...`; [Relay membership](../argocd-helm-charts/buzz/README.md#relay-membership) shows how to convert
   a hex key.
3. Join `wss://buzz.example.com` again. The relay recognises the key and admits it.
