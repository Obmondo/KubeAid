# Update the KubeAid release of a cluster

Every Argo CD Application that comes from KubeAid pins a KubeAid release in `targetRevision`. To upgrade the
applications, you change that tag in your kubeaid-config repository, merge, and sync. Nothing changes in the cluster
until you sync. For how to plan and run the sync, see [Upgrade KubeAid apps in a service window](./argocd-apps-service-window.md).

Pick a tag from the [KubeAid releases](https://github.com/Obmondo/KubeAid/releases) and read the notes of every
release you skip.

If your Applications point to your own fork or mirror of KubeAid, make sure it has the new tag first.

## Change the tag

You need [yq](https://github.com/mikefarah/yq) version 4. Work on a branch, and run this from the `k8s/` folder of
kubeaid-config:

```sh
export CLUSTER=<cluster-name>
export TAG=<kubeaid-release>

for file in $(grep -l 'path: argocd-helm-charts/' "$CLUSTER"/argocd-apps/templates/*.yaml); do
  yq -i '(.. | select(tag == "!!map") | select(.path == "argocd-helm-charts/*") | .targetRevision) = strenv(TAG)' "$file"
  yq -i '.metadata.labels."kubeaid.io/version" = strenv(TAG)' "$file"
done

git diff
```

The diff should change only `targetRevision` on the KubeAid source and the `kubeaid.io/version` label. The second
source of each Application, your kubeaid-config, stays on `HEAD`.

The loop leaves out `kube-prometheus`, which is a build and not a chart, and the version in `values-capi-cluster.yaml`.
[Update KubeAid](../getting-started/basic-operations.md#update-kubeaid) has the steps for both.

> [!CAUTION]
> A new version in `values-capi-cluster.yaml` always replaces every control-plane machine when you sync `capi-cluster`.
> On Hetzner bare metal it reinstalls those servers, so prepare them as in
> [Upgrade Kubernetes on Hetzner bare metal](./hetzner-bare-metal-k8s-upgrade.md#before-the-upgrade) first.

Open a pull request with the change. After it's merged, sync `root`, then the applications, and `capi-cluster` last.

ClusterAid users: set `forkURLs.kubeaid.version` in `general.yaml` to the same tag, so that ClusterAid works with the
version the cluster runs.

## Update from a list of applications

`bin/update-kubeaid-argocd-app.sh` in the KubeAid repository does the same for the applications in a list. It also
moves each of them to the Argo CD project `kubeaid` and sets the labels `kubeaid.io/managed-by` and
`kubeaid.io/priority`. It needs Bash 4 or newer and yq 4. Run it from the `k8s/` folder too:

```sh
<path-to-KubeAid>/bin/update-kubeaid-argocd-app.sh -c <cluster-name> -r <kubeaid-release>
```

It reads the names from this file, and stops if the file doesn't exist:

```text
<cluster-name>/kube-prometheus/argocd-application-prometheus-rulesprometheusRuleExample.yaml
```

The current kube-prometheus build doesn't write that file. If your cluster has none, use the loop above. The script
only needs the names, in this shape:

```yaml
spec:
  groups:
    - rules:
        - labels:
            name: <app>
        - labels:
            name: <another-app>
```

- Each name must match a file in `<cluster-name>/argocd-apps/templates/`, without `.yaml`. A chart that is installed
  more than once under different names needs one entry per Application.
- It changes `targetRevision` only when the source's `repoURL` ends in `KubeAid.git` or `kubeaid.git`. For a URL
  without `.git` it still changes the labels and reports success, so check the diff.

## Check

After the sync, the version each application runs is in Argo CD under **Details > Manifest**:

![An Application manifest in Argo CD, with targetRevision highlighted](../images/argocd-app-update.png)

Or list them all:

```sh
kubectl get applications -n argocd -L kubeaid.io/version
```

To go back, revert the commit and sync again. Read [Go back](./argocd-apps-service-window.md#go-back) first: an old
version may not start on a database that the new one has already migrated.
