# Argo CD Image Updater

[Argo CD Image Updater](https://argocd-image-updater.readthedocs.io/) watches container registries for new image tags
and updates the Applications that use those images. Install it when you want new image versions rolled out without
editing a values file each time.

## Install

Add the Application as described in [Applications](../Readme.md), with the namespace `argocd`. Image Updater only looks
at Applications in its own namespace. ClusterAid doesn't install it, and the chart changes no upstream defaults.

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

Which images are updated is set in an `ImageUpdater` resource. Put it next to the Application, in
`k8s/<cluster>/argocd-apps/templates/`. This one follows the newest 1.x version of an image and commits the new tag to
the app's values file:

```yaml
apiVersion: argocd-image-updater.argoproj.io/v1alpha1
kind: ImageUpdater
metadata:
  name: my-app
  namespace: argocd
spec:
  writeBackConfig:
    method: git
    gitConfig:
      repository: git@github.com:<your-org>/kubeaid-config.git
      branch: main
      writeBackTarget: helmvalues:/k8s/<cluster>/argocd-apps/values-my-app.yaml
  applicationRefs:
    - namePattern: my-app
      images:
        - alias: app
          imageName: harbor.example.com/team/my-app:1.x
          manifestTargets:
            helm:
              tag: my-app.image.tag        # the key in the values file
```

Set everything under `gitConfig`. Applications here have two sources, and without it Image Updater tries to commit to
the first one, the KubeAid repository. Use the same `repository` URL as in the Application: Image Updater takes the
credentials that Argo CD has for it, and they need write access.

Use `method: git` on KubeAid clusters. The default, `argocd`, changes only the Application in the cluster, and the root
Application then reports it as `OutOfSync`. The
[update methods](https://argocd-image-updater.readthedocs.io/en/stable/basics/update-methods/) page explains how to give
it credentials of its own, or have it open a pull request instead of pushing to the branch.

If your Applications still carry the `argocd-image-updater.argoproj.io/*` annotations from versions before 1.0, they are
ignored until you add an `ImageUpdater` with `useAnnotations: true` for them.
