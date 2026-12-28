# Add or update a chart

`bin/manage-helm-chart.sh` adds upstream Helm charts to `argocd-helm-charts/` and updates them. It downloads the
chart, unpacks it into the wrapper's `charts/` folder, and commits the result on a new branch called `Helm_Update_*`.

Every Sunday a GitHub workflow runs it for all charts, checks that they still render, and opens a pull request. Run it
yourself to add a chart, to get one update sooner, or to pin a version.

## Before you run it

You need Linux, Bash, `git`, `tar`, [Helm](https://helm.sh/docs/intro/install/) 3.8 or newer and the Go version of
[yq](https://github.com/mikefarah/yq). On macOS, use the container in the
[release procedure](./release.md#on-macos).

Commit or stash your own changes first. The script starts from your local copy of `origin/master` and doesn't fetch
it, so fetch it yourself:

```sh
git fetch origin
```

In a clone of your fork, `origin` is the fork. Bring its `master` up to date first, with **Sync fork** on GitHub.

## Update a chart

To the newest version:

```sh
./bin/manage-helm-chart.sh --update-helm-chart <chart>
```

To a certain version, older or newer:

```sh
./bin/manage-helm-chart.sh --update-helm-chart <chart> --chart-version <version>
```

`<chart>` is the name of the folder in `argocd-helm-charts/`. If the chart has several dependencies, the version applies
to the one named after the folder, or to all of them if none is.

Then read the diff, as you would read any code that is about to run in your cluster. `<dependency>` is the name of the
upstream chart in `Chart.yaml`, often the same as the folder:

```sh
git show --stat
git show -- argocd-helm-charts/<chart>/charts/<dependency>/values.yaml
```

Look for renamed or removed values that KubeAid's `values.yaml` or templates still use, for CRD changes, and for
upgrade notes in the upstream changelog. Put anything a user has to do in the chart's README.

## Update every chart

```sh
./bin/manage-helm-chart.sh --update-all
./bin/manage-helm-chart.sh --update-all --skip-charts '<chart>,<chart>'
```

This also raises `VERSION`, by the size of the largest chart update: a new major version of any chart makes a new
major version of KubeAid. If a chart fails, the others are still updated, and the summary at the end lists it. The
`linuxaid-agents` chart needs the [GitHub CLI](https://cli.github.com/), logged in.

## Add a chart

```sh
./bin/manage-helm-chart.sh --add-helm-chart <name> <repository-url> <version>
```

`<name>` has to be the name of the chart in that repository. The URL can be a Helm repository (`https://`) or an OCI
registry (`oci://`), without the chart's name at the end.

You get a folder with a `Chart.yaml`, an empty `values.yaml` and the vendored chart. Then:

1. Put the defaults every cluster should have in `values.yaml`, under `<name>:`.
2. Turn off a database that the upstream chart brings along. KubeAid runs databases with operators, so that backup,
   monitoring and upgrades work the same for every app. Add
   [`kubeaid-addons`](../../argocd-helm-charts/kubeaid-addons/README.md) as a second dependency to get a PostgreSQL
   database, Redis or RabbitMQ.
3. If the upstream package contains a subchart you never want, list its path in a `.helm-prune` file in the chart's
   folder. The script deletes those paths after each update. [`gitea`](../../argocd-helm-charts/gitea/.helm-prune) has
   an example.
4. Write a README: what the app is, what KubeAid adds, what has to be set, how to check it works.
5. Add a line to the [chart list](../../argocd-helm-charts/Readme.md#charts).
6. Add the chart to an area in [`labels.yml`](../../.github/workflows/labels.yml), or its pull requests get no area label.

## Check and send it

```sh
helm lint argocd-helm-charts/<name>
./bin/verify-helm-chart.sh ./argocd-helm-charts/<name>
```

A chart that can't render without the user's values goes in `.helm-template-skip`, with the reason.

The script commits without a sign-off. Add it, together with your own changes, before you push:

```sh
git add argocd-helm-charts .github/workflows/labels.yml .helm-template-skip
git commit --amend --signoff
```

Then open a pull request as described in [CONTRIBUTING.md](../../CONTRIBUTING.md).

## Options

| Option | What it does |
| --- | --- |
| `--add-helm-chart NAME REPO_URL VERSION` | Adds a chart |
| `--update-helm-chart CHART` | Updates one chart |
| `--chart-version VERSION` | The version to update to. Only with `--update-helm-chart`; the default is the newest |
| `--update-all` | Updates every chart |
| `--skip-charts CHARTS` | Charts to leave alone, separated by commas. Only with `--update-all` |
| `-h`, `--help` | Prints the usage |

Use exactly one of the add and update options in a run.

## When it stops

| Message | What to do |
| --- | --- |
| `you have uncommitted changes` | Commit or `git stash -u`. The script never touches your changes |
| `does not exist on origin/master` | Run `git fetch origin`, and check the folder name |
| `already exists on origin/master` | The chart is there. Use `--update-helm-chart` |
| `could not look up the latest ... version` | The upstream repository didn't answer, or it has moved. Check the URL in `Chart.yaml` |
| `no tgz found for ...` | The download failed or the chart has another name in that repository. The old copy is kept |

After a failure with a single chart nothing is committed, but you are on the new branch and there may be changed
files. Discard them with `git restore .` and `git clean -fd argocd-helm-charts/<name>`, and go back with
`git switch master`.
