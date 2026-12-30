# Contributing to KubeAid

Bug reports, chart updates, new charts, alerts and documentation fixes are all welcome. The repository is Helm charts,
Jsonnet, shell scripts and Markdown. You don't need a cluster for most changes: everything CI checks can run on your
machine.

New here? [Your first chart fix](./docs/maintainers/first-chart-fix.md) walks you through one change from start to end.

Everyone taking part follows the [Code of Conduct](CODE_OF_CONDUCT.md). Found a vulnerability? Don't open an issue;
[report it privately](SECURITY.md).

## Report a bug

Search the [open issues](https://github.com/Obmondo/KubeAid/issues) first, then
[open a new one](https://github.com/Obmondo/KubeAid/issues/new/choose) with:

- the KubeAid release the cluster runs, which is `targetRevision` in the app's file in
  `k8s/<cluster>/argocd-apps/templates/` in your kubeaid-config
- the Kubernetes version and the provider
- the chart, your values without secrets, and the error

If the problem is in creating or upgrading the cluster itself, report it to
[ClusterAid](https://github.com/Obmondo/ClusterAid/issues).

## Make a change

1. Fork the repository on GitHub and clone your fork:

   ```sh
   git clone https://github.com/<your-username>/KubeAid.git
   cd KubeAid
   git remote add upstream https://github.com/Obmondo/KubeAid.git
   ```

2. Create a branch from the latest `master`:

   ```sh
   git fetch upstream --tags
   git switch -c fix/short-description --no-track upstream/master
   ```

3. Make the change. The next sections say how for each part of the repository.
4. [Run the checks](#run-the-checks) for what you changed.
5. Commit with a sign-off, push to your fork, and open a pull request against `master`. Say what was wrong or missing
   and how you tested it.

For a new chart or a large change, open an issue first, so we agree on the approach before you do the work.

### Commits

Sign off every commit with `git commit -s`. It certifies that you wrote the change or may pass it on, as described in
the [Developer Certificate of Origin](https://developercertificate.org/).

Write commit messages as [Conventional Commits](https://www.conventionalcommits.org/), with the chart as the scope:

```text
fix(traefik): keep the client IP behind a load balancer
feat(kube-prometheus): alert when a node clock drifts
docs(velero): explain how to restore one namespace
```

The release notes are sorted by that prefix: `feat`, `fix` and `chore` each have a section, and everything else goes
under "Other Changes".

## Change a chart

```text
argocd-helm-charts/<chart>/
├── Chart.yaml      names the upstream chart and its version
├── values.yaml     KubeAid's defaults
├── charts/         the upstream chart, copied in. Don't edit it
├── templates/      KubeAid's own additions, if there are any
├── tests/          helm-unittest tests, if there are any
├── examples/       example values and manifests, if there are any
└── README.md
```

Don't change files in `charts/`: the next update overwrites them. Change the default in `values.yaml` instead, under
the name of the upstream chart, or send the fix upstream.

Put a setting in `values.yaml` only if nearly every cluster should have it. Anything about one cluster belongs in that
cluster's kubeaid-config.

To move a chart to a newer version or add a new one, use `bin/manage-helm-chart.sh`. It downloads the chart, unpacks
it and commits the result. See [Add or update a chart](./docs/maintainers/manage-helm-charts.md). A job does this for
all charts every Sunday, so you only need it when you can't wait.

If you change what a chart does or what must be configured, update its README in the same pull request.

## Change the monitoring

The Prometheus, Alertmanager and Grafana manifests are generated with Jsonnet from `build/kube-prometheus/`:

| Path | What's there |
| --- | --- |
| `common-template.jsonnet` | The template for every cluster |
| `lib/default_vars.libsonnet` | The default for each cluster setting |
| `mixins/<name>/` | KubeAid's own alerts and their tests |
| `libraries/<version>/` | Vendored kube-prometheus releases. Don't edit them |

To add or change an alert, edit `mixin.libsonnet` in the mixin's folder, regenerate `prometheus.yaml` from it, and
add a test. [Mixins](./build/kube-prometheus/docs/mixins.md) has the commands and the file names CI expects.

To see what a change does to a real cluster's manifests, build from your checkout and look at the diff in your
kubeaid-config clone:

```sh
./build/kube-prometheus/build.sh --kubeaid-repo . ../kubeaid-config/k8s/<cluster>
```

## Fix the documentation

Every page is a Markdown file in `docs/` or a chart's README, and is shown both on GitHub and on
[kubeaid.io](https://kubeaid.io/docs/). For a small fix, edit the file on GitHub and open a pull request.

- Check every command, value and default against the code. Don't paste output you haven't seen.
- Write for someone who hasn't used the chart: say what it does, how to turn it on, and how to see that it works.
- Put placeholders such as `<cluster>` in backticks or a code block, and close HTML tags (`<img ... />`). A bare one
  breaks the website build.
- Draw diagrams in [Mermaid](https://mermaid.js.org/), without an `%%{init}%%` theme, so that GitHub can switch
  between light and dark mode. Check both.
- Don't move or rename a page. Its path is also its address on the website.

## Run the checks

These are the checks GitHub runs on a pull request. Each one runs only when files it covers have changed. Run them
from the root of the repository.

| You changed | Run |
| --- | --- |
| A chart | `helm lint argocd-helm-charts/<chart>` and `./bin/verify-helm-chart.sh ./argocd-helm-charts/<chart>` |
| A chart with a `tests/` folder of `*_test.yaml` files | [helm-unittest](#helm-unittest) |
| Other YAML | `yamllint --strict --config-file .yamllint <files>` |
| A shell script | `shellcheck <files>` |
| A page in `docs/` or the root | [markdownlint](#markdownlint) |
| Gatekeeper policies | `opa test ./argocd-helm-charts/gatekeeper/policies -v --v0-compatible` |
| The monitoring, or the alert rules of a chart | [Monitoring tests](#monitoring-tests) |

Install the tools you need: [Helm 3](https://helm.sh/docs/intro/install/),
[yamllint](https://yamllint.readthedocs.io/en/stable/quickstart.html),
[ShellCheck](https://github.com/koalaman/shellcheck#installing) and
[OPA](https://www.openpolicyagent.org/docs#running-opa). helm-unittest and markdownlint run in Docker.

`verify-helm-chart.sh` renders the chart with its default values. Charts that need values from the user are listed in
`.helm-template-skip`, with the reason, and are skipped. Render those yourself with `helm template` and `-f`.

### helm-unittest

```sh
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp \
  -v "$PWD/argocd-helm-charts:/apps" helmunittest/helm-unittest:latest <chart>
```

The tests of `capi-cluster` are in its subcharts:

```sh
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp \
  -v "$PWD/argocd-helm-charts/capi-cluster:/apps" helmunittest/helm-unittest:latest \
  charts/aws charts/azure charts/byoh charts/hetzner
```

CI only runs the charts listed in `.github/workflows/helm-unittest.yml`. When you add the first tests to a chart, add
it there too.

### markdownlint

```sh
docker run --rm -v "$PWD:/workdir" davidanson/markdownlint-cli2:v0.23.0 \
  "**/*.md" --config .markdownlint-cli2.yaml
```

Lines may be up to 120 characters. Chart READMEs are not linted.

### Monitoring tests

You need Go to install the two tools, and `jq`:

```sh
go install github.com/google/go-jsonnet/cmd/jsonnet@v0.22.0
go install github.com/brancz/gojsontoyaml@v0.1.0
export PATH="$PATH:$(go env GOPATH)/bin"
```

Then:

```sh
cd build/kube-prometheus
bash tests/lint_vars_access.sh
for version in libraries/*/; do
  jsonnet -J "${version}vendor" tests/addmixin_test.jsonnet
  jsonnet -J "${version}vendor" tests/validate_vars_test.jsonnet
done
bash e2e/run.sh
```

`e2e/run.sh` builds the manifests for a set of example clusters and takes a minute or two. If you changed a mixin, CI
also checks and tests its rules with `promtool`, from the [Prometheus download](https://prometheus.io/download/), and
lints it with [mixtool](https://github.com/monitoring-mixins/mixtool):

```sh
cd build/kube-prometheus/mixins
promtool check rules <mixin>/prometheus.yaml
promtool test rules <mixin>/*test*.yaml
```

CI also tests the alert rules in `prometheus-linuxaid`, `kubeaid-backup-exporter` and `trivy-operator`. The commands, and
the versions of the tools, are in `.github/workflows/promtool.yml`.

## Review and release

A maintainer reviews the pull request; see [MAINTAINERS.md](MAINTAINERS.md) and [GOVERNANCE.md](GOVERNANCE.md). Merged
changes reach users with the next [KubeAid release](https://github.com/Obmondo/KubeAid/releases), usually within a
week or two. Maintainers cut it with the [release procedure](./docs/maintainers/release.md).

Stuck, or not sure where something belongs? Ask in `#clusteraid` on the
[CNCF Slack](https://cloud-native.slack.com/archives/C0BLNEHJY8K), after getting an invite at
[slack.cncf.io](https://slack.cncf.io/).
