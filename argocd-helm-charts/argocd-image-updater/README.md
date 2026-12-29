# Argo CD Image Updater

[Argo CD Image Updater](https://argocd-image-updater.readthedocs.io/) watches container registries for new image tags and
updates the Applications that use those images. Install it when you want new image versions rolled out without editing a
values file each time.

## Install

Add the Application as described in [Applications](../Readme.md). ClusterAid doesn't install it. The chart changes no
upstream defaults.

## Configuration

Values go under `argocd-image-updater:`. Registries that need a login, and the author of the commits it makes, are set
there:

```yaml
argocd-image-updater:
  config:
    git.user: image-updater
    git.email: image-updater@example.com
    registries:
      - name: harbor
        api_url: https://harbor.example.com
        prefix: harbor.example.com
        credentials: pullsecret:argocd/harbor-pull-secret
```

Create the Secrets as SealedSecrets in kubeaid-config. For a registry with short-lived logins, such as ECR or ACR, put a
script that prints `<username>:<password>` under `authScripts`. The commit message and signing are set with the
`config.git.commit-*` values, and `metrics.enabled` turns on Prometheus metrics.

Which images are updated is set in an `ImageUpdater` resource. This one follows the newest 1.x version of an image, and
commits the change to Git instead of changing the Application in the cluster:

```yaml
apiVersion: argocd-image-updater.argoproj.io/v1alpha1
kind: ImageUpdater
metadata:
  name: my-app
  namespace: argocd
spec:
  writeBackConfig:
    method: git
  applicationRefs:
    - namePattern: my-app
      images:
        - alias: app
          imageName: harbor.example.com/team/my-app:1.x
```

Use `method: git` on KubeAid clusters. The default, `argocd`, changes only the Application in the cluster, and the root
Application then reports it as `OutOfSync`. The
[update methods](https://argocd-image-updater.readthedocs.io/en/stable/basics/update-methods/) page describes the
credentials and the branch it commits to.

If your Applications still carry the `argocd-image-updater.argoproj.io/*` annotations from versions before 1.0, they are
ignored until you add an `ImageUpdater` with `useAnnotations: true` for them.
