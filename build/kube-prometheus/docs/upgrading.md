# Upgrading

To move one cluster to another kube-prometheus version, see
[Prometheus configuration](../../../docs/kubeaid/prometheus-configuration.md#upgrade-kube-prometheus). This page is about
the versions KubeAid ships.

Run the commands from the root of the repository. They need
[`jb`](https://github.com/jsonnet-bundler/jsonnet-bundler):

```sh
go install github.com/jsonnet-bundler/jsonnet-bundler/cmd/jb@latest
```

## Add a kube-prometheus version

1. Download the libraries:

   ```sh
   ./build/kube-prometheus/setup-version.sh <version-tag>
   ```

   This creates `libraries/<version-tag>/` with kube-prometheus and every upstream mixin. The exact commits are in its
   `jsonnetfile.lock.json`.

2. Copy a directory in `e2e/vars/` to `e2e/vars/<version-tag>/` and change `kube_prometheus_version` in each file. The
   version in the file decides what is built, not the directory name.
3. Add the version to the compatibility table in `build.sh` and in the [README](../README.md#compatibility).
4. Run the [tests](debugging.md#run-the-tests).
5. To make it the default, change `kube_prometheus_version` in `lib/default_vars.libsonnet`. Every cluster that doesn't
   set a version gets it with its next build.

Check the [kube-prometheus changelog](https://github.com/prometheus-operator/kube-prometheus/blob/main/CHANGELOG.md) for
breaking changes before you change the default.

## Update an upstream mixin

```sh
# Names you can use
./build/kube-prometheus/update-mixin.sh --list

# One mixin, in the default kube-prometheus version
./build/kube-prometheus/update-mixin.sh ceph-mixin

# One mixin in another version
./build/kube-prometheus/update-mixin.sh ceph-mixin v0.18.0

# Everything
./build/kube-prometheus/update-mixin.sh --all
```

Without a version the script updates only the default one, so repeat it for the others.

It stays on the branch or tag in the version's `jsonnetfile.json`. Mixins on a branch move to its latest commit. The Loki
and Mimir mixins and kube-prometheus are pinned to a tag or commit: to move those, change the version in `setup-version.sh`
and in each `jsonnetfile.json` first.

## Reinstall a broken version

`setup-version.sh` refuses to touch a version that exists, so remove it first:

```sh
rm -rf ./build/kube-prometheus/libraries/v0.19.0/
./build/kube-prometheus/setup-version.sh v0.19.0
```

This downloads the mixins that follow a branch at their latest commit, not at the commit you had. To get back what is in
Git, run `git checkout -- build/kube-prometheus/libraries/v0.19.0` instead.

## Older versions

The v0.16.0 tag of kube-prometheus had a bug. KubeAid releases that contain v0.16.0 use the commit that fixed it,
[prometheus-operator/kube-prometheus#2733](https://github.com/prometheus-operator/kube-prometheus/pull/2733), and not the
tag.
