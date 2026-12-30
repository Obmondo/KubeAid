# kube-prometheus build

This directory turns a cluster's `<cluster-name>-vars.jsonnet` into the Kubernetes manifests of its monitoring stack. It
is for people who change the build: add an alert or a dashboard for every cluster, add a setting, or bring in a new
kube-prometheus release.

To configure monitoring on your own cluster, read
[Prometheus configuration](../../docs/kubeaid/prometheus-configuration.md). It also lists the
[tools to install](../../docs/kubeaid/prometheus-configuration.md#build-the-manifests) and every setting.

## Layout

| Path | What it is |
| --- | --- |
| `build.sh` | Builds one cluster's manifests |
| `common-template.jsonnet` | Combines upstream kube-prometheus, the mixins and the cluster's vars |
| `lib/default_vars.libsonnet` | Every setting with its default |
| `lib/validate.libsonnet` | Checks on the vars, run before the build |
| `mixins/` | Alerts and dashboards written in KubeAid |
| `libraries/<version>/` | Upstream kube-prometheus and mixins, vendored per kube-prometheus version. Don't edit these |
| `setup-version.sh`, `update-mixin.sh` | Add a kube-prometheus version, update an upstream mixin |
| `tests/`, `e2e/` | Unit tests, and vars files that must build |
| `examples/alertmanager-config/` | Alertmanager configurations to start from |

The `.jsonnet` files in `examples/` name a kube-prometheus version that is no longer in the repository, so they don't
build. For vars files that do, look in `e2e/vars/`.

## Try a change

1. Create a cluster directory outside the repository with a small vars file:

   ```sh
   mkdir -p /tmp/test-cluster
   echo "{ platform: 'kubeadm', connect_obmondo: false }" > /tmp/test-cluster/test-cluster-vars.jsonnet
   ```

2. Build with your working tree. Run this from the root of the repository:

   ```sh
   ./build/kube-prometheus/build.sh --kubeaid-repo . /tmp/test-cluster
   ```

3. Look at the result in `/tmp/test-cluster/kube-prometheus/`. To see what your change does, build once before it, copy
   the folder, build again and compare the two with `diff -r`.

4. Run the [tests](docs/debugging.md#run-the-tests).

Without `--kubeaid-repo`, your uncommitted changes are not built.

## Which KubeAid version is built

`build.sh` reads the `kubeaid.io/version` label on the cluster's `kube-prometheus` Application
(`argocd-apps/templates/kube-prometheus.yaml` in the cluster directory). It checks out that tag in a temporary Git
worktree and builds there, so the manifests match the KubeAid release the cluster is on. Your own checkout isn't touched.

- No label or no Application file: it warns and builds the current commit of your checkout.
- `--kubeaid-repo <path>`: it builds that checkout as it is, uncommitted changes included.

It ignores `spec.source.targetRevision`, which points at the kubeaid-config repository and is always `HEAD`.

## Flags

| Flag | What it does |
| --- | --- |
| `--commit` | Commits the manifests on a new branch in the kubeaid-config repository |
| `--kubeaid-repo <path>` | Builds from this checkout as it is |
| `--versions` | Prints the compatibility table |
| `-d`, `--debug` | Keeps the temporary output folder when the build fails |

`--commit` creates a branch named `kube-prometheus-<cluster>-<version>-<timestamp>`, commits only the `kube-prometheus/`
folder, and asks whether to push the branch or rebase your current branch onto it. It doesn't work for the first build of
a cluster: Git doesn't track the folder yet, so the script finds nothing to commit. Commit that one by hand.

## Compatibility

| kube-prometheus | Kubernetes versions | In this repository |
| --- | --- | --- |
| v0.19.0 (default) | 1.35, 1.36, 1.37 | yes |
| v0.18.0 | 1.33, 1.34, 1.35, 1.36 | yes |
| v0.17.0 | 1.33, 1.34, 1.35 | yes |
| v0.16.0 | 1.32, 1.33, 1.34 | no |
| v0.13.0 | 1.26, 1.27, 1.28 | no |

The last two are only in older KubeAid releases. The table follows
[upstream's](https://github.com/prometheus-operator/kube-prometheus#compatibility). Update it together with the one in
`build.sh`.

Other Kubernetes versions may work, but nobody tests them. CI runs the unit tests against every version in the
repository. The build tests only cover v0.17.0, so when you change something for a newer version, build it yourself.

## More

- [Mixins](docs/mixins.md): add alerts and dashboards
- [Upgrading](docs/upgrading.md): add a kube-prometheus version, update a mixin
- [Debugging and testing](docs/debugging.md)
- [Grafana](docs/grafana.md): dashboards, Loki data sources, compression
- [Prometheus](docs/prometheus.md): fields without a setting, deleting metrics
- [Grafana login with Keycloak](NOTES.md)
