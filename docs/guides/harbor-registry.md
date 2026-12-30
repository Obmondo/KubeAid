# Run your own container registry with Harbor

[Harbor](https://goharbor.io) is an open source registry for container images. Run it when you want your images on your
own storage, without the pull limits and prices of a hosted registry. It scans images for vulnerabilities, gives
each project its own members and roles, and can log users in through Keycloak.

This page is for people who push and pull images. To install and operate Harbor, see the
[chart README](../../argocd-helm-charts/harbor/README.md).

The examples use `harbor.example.com` as the registry and `demo` as the project.

## Get access

A project administrator adds you under **Projects** > (project) > **Members** and picks a
[role](https://goharbor.io/docs/main/administration/managing-users/user-permissions-by-role/). You need at least
Developer to push. If your Harbor uses Keycloak, log in to Harbor once first. The administrator can't find you before
that.

If you log in to Harbor through Keycloak, your Keycloak password doesn't work on the command line. Click your name at
the top right, open **User Profile** and copy the **CLI secret**. That is your registry password.

## Push and pull

```sh
docker login harbor.example.com

docker build -t harbor.example.com/demo/my-app:1.0.0 .
docker push harbor.example.com/demo/my-app:1.0.0

docker pull harbor.example.com/demo/my-app:1.0.0
```

To push an image you already have, give it the registry's name first:

```sh
docker tag my-app:latest harbor.example.com/demo/my-app:1.0.0
```

`podman` takes the same commands. With `buildah`:

```sh
echo "$REGISTRY_PASSWORD" | buildah login -u <username> --password-stdin harbor.example.com
buildah build -t harbor.example.com/demo/my-app:1.0.0 .
buildah push harbor.example.com/demo/my-app:1.0.0
```

## Push from CI

Don't use a person's CLI secret in CI. Create a
[robot account](https://goharbor.io/docs/main/working-with-projects/project-configuration/create-robot-accounts/) in the
project that may only push and pull, and store its name and secret as CI secrets. The name has a `$` in it, so in a
shell put it in single quotes:

```sh
echo "$HARBOR_PASSWORD" | docker login harbor.example.com -u 'robot$demo+ci' --password-stdin
```

This workflow runs in Gitea Actions and GitHub Actions:

```yaml
name: Build image

on:
  push:
    branches: [main]

jobs:
  build-and-push:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - uses: docker/setup-buildx-action@v3

      - uses: docker/login-action@v3
        with:
          registry: harbor.example.com
          username: ${{ secrets.HARBOR_USERNAME }}
          password: ${{ secrets.HARBOR_PASSWORD }}

      - uses: docker/build-push-action@v6
        with:
          push: true
          tags: harbor.example.com/demo/my-app:${{ github.sha }}
```

A job can also run inside an image from your registry, for example one with your build tools:

```yaml
  test:
    runs-on: ubuntu-latest
    container:
      image: harbor.example.com/demo/build-tools:1.0.0
      credentials:
        username: ${{ secrets.HARBOR_USERNAME }}
        password: ${{ secrets.HARBOR_PASSWORD }}
    steps:
      - uses: actions/checkout@v4
      - run: make test
```

## Images for more than one platform

Add `platforms: linux/amd64,linux/arm64` to the build step, with commas and no spaces. The runner needs
[QEMU](https://github.com/docker/setup-qemu-action) to build for another architecture than its own.

To see which platforms an image has, and to copy it to another registry with all of them:

```sh
docker buildx imagetools inspect harbor.example.com/demo/my-app:1.0.0
docker buildx imagetools create --tag ghcr.io/<your-org>/my-app:1.0.0 harbor.example.com/demo/my-app:1.0.0
```
