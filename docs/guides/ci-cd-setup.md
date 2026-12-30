# Rebuild the monitoring, by hand or in CI

The monitoring manifests of a cluster are generated, not installed from a chart. ClusterAid builds them once at
bootstrap, into `k8s/<cluster>/kube-prometheus/` in your kubeaid-config repository. After that you rebuild them when:

- you change the cluster's `<cluster>-vars.jsonnet`
- you move the cluster to another KubeAid release, to get its new alerts and fixes

For a few clusters, do it by hand: see
[Build the manifests](../kubeaid/prometheus-configuration.md#build-the-manifests). This page is for doing it in a CI job
that opens a pull request.

> [!NOTE]
> KubeAid doesn't ship a workflow for this. Older versions had one, configured with variables such as
> `OBMONDO_DEPLOY_REPO_TARGET` and `KUBERNETES_CONFIG_REPO_TOKEN`. It was removed, and those variables do nothing now.

## What the job has to do

Run it in your kubeaid-config repository, when a `*-vars.jsonnet` file or a cluster's
`argocd-apps/templates/kube-prometheus.yaml` changes. It needs `bash`, `git`, `jq` and Go. Set `cluster` to the
name of the folder under `k8s/`:

```sh
go install github.com/google/go-jsonnet/cmd/jsonnet@v0.22.0
go install github.com/brancz/gojsontoyaml@v0.1.0
export PATH="$PATH:$(go env GOPATH)/bin"

cluster=<cluster>
branch="kube-prometheus-$cluster"
git config user.name "kubeaid-ci"
git config user.email "kubeaid-ci@example.com"

git clone https://github.com/Obmondo/KubeAid.git /tmp/KubeAid
git switch -C "$branch"
/tmp/KubeAid/build/kube-prometheus/build.sh "k8s/$cluster"

# your own Alertmanager Secret replaces the one from the build
if [ -f "k8s/$cluster/sealed-secrets/monitoring/alertmanager-main.yaml" ]; then
  rm -f "k8s/$cluster/kube-prometheus/alertmanager-secret.yaml"
fi

git add "k8s/$cluster/kube-prometheus"
if git diff --cached --quiet; then
  echo "Nothing changed"
  exit 0
fi
git commit -m "kube-prometheus: rebuild manifests for $cluster"
git push --force origin "$branch"
```

Then open the pull request with your Git host's tool, if the branch doesn't have one yet.

- Clone KubeAid with its full history. The build checks out the release named in the `kubeaid.io/version` label of the
  cluster's `kube-prometheus` Application, and a shallow clone doesn't have it.
- `git push --force` replaces the branch of an earlier run that isn't merged yet. Don't commit to that branch by hand,
  because the next run removes your commit.
- If the job says `Nothing changed` and an older pull request from this branch is still open, close it. The default
  branch already has the right manifests, and merging the old pull request would change them.
- Don't use the script's `--commit` option in CI. It asks a question at the end.
- Give the job the smallest credentials that work: write access to the kubeaid-config repository only. In GitHub
  Actions the built-in `GITHUB_TOKEN` is enough for a workflow in that same repository. Turn on **Settings > Actions >
  General > Allow GitHub Actions to create and approve pull requests**, and give the job these permissions:

  ```yaml
  permissions:
    contents: write
    pull-requests: write
  ```

After the merge, sync the `kube-prometheus` app in Argo CD.

## Secrets the monitoring needs

The build doesn't create real credentials. Seal these into `k8s/<cluster>/sealed-secrets/monitoring/`:

| Secret | What it is |
| --- | --- |
| `alertmanager-main` | The Alertmanager configuration: where alerts go |
| `obmondo-clientcert` | The client certificate for sending alerts to Obmondo. Only with `connect_obmondo: true`, and Obmondo gives you the certificate |

[Send alerts somewhere](../kubeaid/prometheus-configuration.md#send-alerts-somewhere) has the commands.
