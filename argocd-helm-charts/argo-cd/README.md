# Argo CD

[Argo CD](https://argo-cd.readthedocs.io/) watches Git repositories and keeps the cluster in the state they describe.
Every other chart in KubeAid is deployed through it, and it also manages its own upgrades.

This chart wraps [`argo-cd`](https://github.com/argoproj/argo-helm/tree/main/charts/argo-cd) from argo-helm. How wrapper
charts work is described in [Helm umbrella pattern](../../docs/kubeaid/helm-umbrella-pattern.md).

## What KubeAid adds

- An AppProject named `kubeaid` that all KubeAid Applications belong to. It allows every source repository, destination
  and resource kind. Turn it off with `kubeaidAppProject.enabled: false`. To add project roles, set
  `kubeaidAppProject.roles`, in the format of the AppProject's `spec.roles`.
- Resources are tracked by annotation (`application.resourceTrackingMethod: annotation`). With the default label
  tracking, a composite resource that Crossplane generates from a claim inherits the claim's
  `argocd.argoproj.io/instance` label. The Application then stays `OutOfSync`, and a sync with pruning deletes the
  composite resource.
- A list of kinds that Argo CD doesn't watch (`resource.exclusions`), among them EndpointSlices, Leases, CSRs, Cilium
  identities, Kyverno reports and Velero and CloudNativePG `Backup` objects. It also leaves out kubescape's aggregated
  storage API, `spdx.softwarecomposition.kubescape.io`. Listing those objects can take longer than the API server
  timeout, and then the controller can't load the live state of any Application.
- Metrics and ServiceMonitors for the controller, API server, repo server, notifications controller and Redis, with
  resource requests and limits. The Redis one finds no metrics until you set `argo-cd.redis.exporter.enabled: true`.
- Dex is off. Single sign-on goes straight to [Keycloak](#log-in-with-keycloak).

## Install

[ClusterAid](https://github.com/Obmondo/ClusterAid) installs Argo CD on every cluster it creates, as the Application
`argocd` in the namespace `argocd`. The only value it writes is `argo-cd.configs.ssh.extraHosts`, for Git servers whose
SSH host keys Argo CD doesn't know already.

If you install Argo CD yourself, apply the root Application from your kubeaid-config repository once. Argo CD creates
the rest from Git:

```sh
helm template k8s/<cluster>/argocd-apps --show-only templates/root.yaml | kubectl apply -f -
```

After that, change the values in Git instead of running `helm upgrade`. Argo CD reports changes made any other way as
drift, see [GitOps drift detection](../../docs/kubeaid/gitops-drift-detection.md).

> [!WARNING]
> Don't sync the `argocd` Application with **Force** or **Replace**. That can stop Argo CD in the middle of its own
> sync.

## Configuration

Upstream values go under `argo-cd:`, in `k8s/<cluster>/argocd-apps/values-argocd.yaml`.
[`examples/helmfile.yaml`](examples/helmfile.yaml) adds a Helmfile plugin. Don't start from
`examples/basic_values.yaml`: it uses keys that the upstream chart no longer has, so its login, RBAC and repository
settings do nothing.

### Log in with Keycloak

Create the client as described in the
[Argo CD guide for Keycloak](https://argo-cd.readthedocs.io/en/stable/operator-manual/user-management/keycloak/), in the
realm your users are in, not in `master`. The
[`ArgoCDClient`](../crossplane-compositions/README.md#application-clients) composite API can create it for you. Then add:

```yaml
argo-cd:
  configs:
    cm:
      url: https://argocd.example.com
      oidc.config: |
        name: Keycloak
        issuer: https://keycloak.example.com/auth/realms/<realm>
        clientID: argocd
        clientSecret: $oidc.keycloak.clientSecret
        requestedScopes: ["openid", "profile", "email", "groups"]
    rbac:
      policy.csv: |
        g, ArgoCDAdmins, role:admin
        g, ArgoCDDevs, role:readonly
      scopes: '[groups, email]'
```

`$oidc.keycloak.clientSecret` is a key in the Secret `argocd-secret`. Add it there, unless the
[Secret is in Git](#manage-argocd-secret-in-git):

```sh
kubectl -n argocd patch secret argocd-secret \
  -p '{"stringData": {"oidc.keycloak.clientSecret": "<client-secret>"}}'
```

The group names in `policy.csv` are Keycloak groups. To make someone an admin, add the user to that group in Keycloak.

If a login works but shows no Applications, check that `argocd-secret` has the key `oidc.keycloak.clientSecret`, that
the user is in the group, and that the group name matches `policy.csv` exactly.

### Manage `argocd-secret` in Git

The chart creates `argocd-secret` empty. Argo CD adds the admin password and the key that signs its tokens, and you add
the OIDC client secret. To keep all of it in Git, turn the running Secret into a SealedSecret.

> [!CAUTION]
> Keep this order. If you set `createSecret: false` first, a sync with **Prune** deletes the Secret. Don't make up a new
> `server.secretkey` either: it ends all sessions and API tokens, the one of KubeAid Agent included.

1. Allow the sealed-secrets controller to take over the Secret, and seal the values it has now:

   ```sh
   kubectl -n argocd annotate secret argocd-secret sealedsecrets.bitnami.com/managed=true

   kubectl -n argocd get secret argocd-secret -o json |
     jq '{apiVersion, kind, type, data, metadata: {name: "argocd-secret", namespace: "argocd",
       labels: {"app.kubernetes.io/part-of": "argocd"}}}' |
     kubeseal --controller-name sealed-secrets-controller --controller-namespace sealed-secrets -o yaml \
       > argocd-secret.yaml
   ```

2. Commit the file in `k8s/<cluster>/sealed-secrets/argocd/`, and sync the `secrets` Application. Go on when `SYNCED` is
   `True`:

   ```sh
   kubectl -n argocd get sealedsecret argocd-secret
   ```

3. Tell the chart not to create the Secret any more, and sync the `argocd` Application:

   ```yaml
   argo-cd:
     configs:
       secret:
         createSecret: false
   ```

To add or change a key later, use
[`kubeseal --merge-into`](../sealed-secrets/README.md#encrypt-only-part-of-a-file). If Argo CD is down, apply the file
with `kubectl apply -f argocd-secret.yaml`.

### Add a Git repository

Argo CD needs one Secret per private repository. Create it as a SealedSecret in `k8s/<cluster>/sealed-secrets/argocd/`:

```sh
kubectl create secret generic <repo-name> --namespace argocd --dry-run=client \
  --from-literal=type=git \
  --from-literal=name=<repo-name> \
  --from-literal=url=https://git.example.com/<your-org>/<repo-name>.git \
  --from-literal=username=<user> \
  --from-literal=password=<token> \
  --output yaml \
| yq eval '.metadata.labels.["argocd.argoproj.io/secret-type"]="repository"' - \
| yq eval '.metadata.annotations.["managed-by"]="argocd.argoproj.io"' - \
| kubeseal --controller-name sealed-secrets-controller --controller-namespace sealed-secrets -o yaml \
> <repo-name>.yaml
```

Commit it and sync the `secrets` Application. Under **Settings > Repositories** the connection status should be
`Successful`.

### Create an API token

A token belongs to a local account with the `apiKey` capability. Declare the account and give it a role:

```yaml
argo-cd:
  configs:
    cm:
      accounts.automation: apiKey
    rbac:
      policy.csv: |
        g, automation, role:readonly
```

After the sync, log in as an admin and generate the token:

```sh
argocd login argocd.example.com --username admin
argocd account list
argocd account generate-token --account automation
```

ClusterAid makes the token for KubeAid Agent in another way: a project role named `kubeaid-agent` in the `kubeaid`
AppProject, with its token in the Secret `argocd-project-role-kubeaid-agent`.

## Use the `argocd` command

Install it from the [release page](https://argo-cd.readthedocs.io/en/stable/cli_installation/). With access to the
Kubernetes API you don't need an Argo CD login:

```sh
kubectl config set-context --current --namespace=argocd
argocd login argocd.example.com --core
argocd app list
```

## Reset the admin password

Read the generated password, if nobody has changed it yet:

```sh
argocd admin initial-password -n argocd
```

To set a new one, hash it and patch the Secret. The leading space keeps the plain text out of the history of shells set
up to skip such lines.

```sh
 argocd account bcrypt --password '<new-password>'

kubectl -n argocd patch secret argocd-secret \
  -p '{"stringData": {"admin.password": "<bcrypt-hash>", "admin.passwordMtime": "'$(date -u +%FT%TZ)'"}}'

kubectl -n argocd rollout restart deployment -l app.kubernetes.io/name=argocd-server
```

If `argocd-secret` is a SealedSecret, change it in Git as well.

ClusterAid logs in with the password in the Secret `argocd-initial-admin-secret`, so
[write the new one there too](../../docs/getting-started/post-configuration.md#publish-argo-cd).

## Troubleshooting

General `OutOfSync` problems are covered in [Troubleshooting](../../docs/troubleshooting.md).

### OutOfSync after a Kyverno policy rewrites an image

An Application stays `OutOfSync` although nothing changed, and the only difference is the image: Git has
`nginx:1.27`, the cluster has `<proxy>/docker.io/library/nginx:1.27`. This happens on clusters where a Kyverno
policy (`harbor-proxy-cache-mutate` or `replace-container-image-registries`) rewrites images to pull them
through Harbor or a pull-through cache. Argo CD compares Git with the cluster as written, so it keeps reporting the
rewritten image as a difference.

Check that the image is the only difference:

```sh
argocd app diff <app-name>
```

Fix it on the Application that owns the rewritten workloads, in the cluster's `argocd-apps/templates/` directory in
kubeaid-config:

```yaml
metadata:
  annotations:
    argocd.argoproj.io/compare-options: ServerSideDiff=true,IncludeMutationWebhook=true
spec:
  syncPolicy:
    syncOptions:
      - ServerSideApply=true
```

`ServerSideDiff=true` makes Argo CD ask the API server, in a dry run, what the object would look like after
applying. `IncludeMutationWebhook=true` lets the Kyverno policy take part in that dry run, so Argo CD expects
the rewritten image and shows `Synced`.

Use `ServerSideApply=true` with it. The server-side diff relies on `managedFields`, and with a client-side apply a field
that you remove from Git can go undetected ([argo-cd#25205](https://github.com/argoproj/argo-cd/issues/25205)).

The settings are per Application. Each Application whose images a policy rewrites needs them, and so does a new one.
They don't go on the `kyverno` Application or in a chart's `values.yaml`. The
[Kyverno page](../kyverno/README.md#argo-cd-outofsync-with-mutating-image-policies) says which policies do this.

Only the proxy prefix is ignored. When the image tag changes in Git, the Application shows `OutOfSync` until that change
is synced.

### Application stuck in Progressing

`status.loadBalancer` on an Ingress stays empty, so Argo CD never sees the Ingress as healthy. Traefik and a few other
ingress controllers do this, see [traefik#3377](https://github.com/traefik/traefik/issues/3377). Check the Ingress of
Argo CD itself:

```sh
kubectl -n argocd get ingress -l app.kubernetes.io/name=argocd-server -o jsonpath='{.items[*].status}'
```

### `spec.source.repoURL and spec.source.path either spec.source.chart are required` after an upgrade

The Application CRD still has its old schema. Apply the
[CRD](https://github.com/argoproj/argo-cd/blob/master/manifests/crds/application-crd.yaml) of the version you run:

```sh
kubectl apply --server-side -f application-crd.yaml
```

> [!CAUTION]
> Don't delete the CRD to have Argo CD recreate it. Kubernetes then deletes every Application in the cluster.

### `ComparisonError: groupVersion shouldn't be empty`

An Application manifest, usually the root one, has the wrong `apiVersion`.
