# Release procedure

For maintainers. A KubeAid release is a Git tag. Clusters pin that tag, so nothing reaches users until it exists.

You need push access to `master`, `git`, and two remotes: `origin` for GitHub and `gitea` for Obmondo's internal
mirror.

## 1. Merge the chart updates

Every Sunday the [Helm Repo Update](https://github.com/Obmondo/KubeAid/actions/workflows/update-helm-chart.yml)
workflow updates all charts and opens a pull request, or updates the one that is still open. Review the diff and merge
it. If the workflow fails, it opens an issue with the label `helm-repo-update-failure`.

To do the same by hand, run `./bin/manage-helm-chart.sh --update-all` and open a pull request with the branch it
creates. See [Add or update a chart](./manage-helm-charts.md).

### On macOS

The script needs Linux. Run it in a container, from the root of the repository:

```sh
docker run --rm -it -v "$PWD:/build" -w /build ubuntu:24.04 bash
```

Inside the container:

```sh
apt-get update && apt-get install -y git curl
curl -fsSL "https://github.com/mikefarah/yq/releases/latest/download/yq_linux_$(dpkg --print-architecture)" \
  -o /usr/local/bin/yq && chmod +x /usr/local/bin/yq
curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash

git config --global --add safe.directory /build
git config --global user.name '<your name>'
git config --global user.email '<your email>'
./bin/manage-helm-chart.sh --update-all
```

Commits made in the container aren't signed. The `linuxaid-agents` chart is reported as failed, because the container
has no GitHub CLI; the other charts are still updated.

## 2. Check the version

`VERSION` holds the number of the next release, and the chart update has already raised it. Change it if something
else you merged calls for more: a new major version when users have to do something by hand.

If the tag already exists, the release script stops.

## 3. Tag the release

On an up-to-date `master` without local changes:

```sh
git switch master
./bin/release.sh
```

The script:

1. Pulls `origin master`, and stops if you are on another branch.
2. Writes `.release-notes.md` and adds it to `CHANGELOG.md`, from the commits since the last tag. Commits are sorted
   by their prefix: `feat`, `fix`, `chore`, and the chart updates by size.
3. Commits both files and `VERSION`, and creates an annotated tag.
4. Pushes `master` and the tag to `origin`, then to `gitea`.

`./bin/release.sh <version>` uses that version instead of the one in `VERSION`, and writes it there.

> [!WARNING]
> The script pushes without asking. There is no dry run.

## 4. Check the result

The tag starts the [release workflow](https://github.com/Obmondo/KubeAid/actions/workflows/release.yaml), on GitHub
and on Gitea:

- GoReleaser publishes the [release](https://github.com/Obmondo/KubeAid/releases) with the notes from
  `.release-notes.md`.
- `bin/publish-helm-chart.sh` pushes the charts listed in `.helm-charts-publish.yaml` to `ghcr.io/obmondo/charts`. A
  chart whose version is already there is skipped, so raise the `version` in its `Chart.yaml` when you change it.

Clusters move to the release when their `targetRevision` is changed. See
[Update the KubeAid release of a cluster](../operations/update-kubeaid-argocd-apps.md).
