# OpenEverest

Wrapper around the upstream [OpenEverest](https://openeverest.io) chart from
`https://openeverest.github.io/helm-charts/`. OpenEverest is a web UI and API for running databases on Kubernetes.
It creates and manages them through the Percona operators for PostgreSQL, MySQL (PXC) and MongoDB.

It has to run in the `everest-system` namespace: the chart refuses to render in any other. It also creates three
namespaces of its own:

- `everest`: the databases and their operators;
- `everest-olm`: Operator Lifecycle Manager (OLM), which installs those operators;
- `everest-monitoring`: a VictoriaMetrics operator and its own kube-state-metrics, separate from KubeAid's
  kube-prometheus.

OLM pulls the database operators from a catalog image at run time, so they are not vendored in this repository.

## Deploying with Argo CD

`values.yaml` changes four upstream defaults:

- telemetry is off;
- the pre-upgrade check is off, because Argo CD would run it before every sync, including the first one;
- cert-manager issues OLM's certificate, so the cluster needs cert-manager. The upstream default generates a new
  one on every render;
- the database clean-up hook is off (see "Deleting the Application" below).

Argo CD renders the chart without access to the cluster, so the chart can't see the Secrets it created earlier and
generates new ones on every render. Without the settings below, each sync resets the user accounts, the key that
signs logins and the webhook certificate:

```yaml
spec:
  destination:
    namespace: everest-system
  syncPolicy:
    syncOptions:
      - CreateNamespace=true
      - ApplyOutOfSyncOnly=true
      - ServerSideApply=true
      - RespectIgnoreDifferences=true
  ignoreDifferences:
    - kind: Secret
      name: everest-accounts
      namespace: everest-system
      jsonPointers:
        - /data
        - /metadata/annotations/insecure-password~1admin
    - kind: Secret
      name: everest-jwt
      namespace: everest-system
      jsonPointers:
        - /data
    - kind: Secret
      name: webhook-server-cert
      namespace: everest-system
      jsonPointers:
        - /data
    - group: admissionregistration.k8s.io
      kind: MutatingWebhookConfiguration
      name: everest-operator-mutating-webhook-configuration
      jqPathExpressions:
        - .webhooks[]?.clientConfig.caBundle
    - group: admissionregistration.k8s.io
      kind: ValidatingWebhookConfiguration
      name: everest-operator-validating-webhook-configuration
      jqPathExpressions:
        - .webhooks[]?.clientConfig.caBundle
```

- `RespectIgnoreDifferences=true` makes the sync leave these fields alone. Without it they are only hidden from the
  diff, and the sync still overwrites them.
- Keep `webhook-server-cert` and both webhook entries together. Ignoring only some of them leaves a CA that doesn't
  match the certificate, and the webhooks reject every request.
- `ServerSideApply=true` is needed because some of the CRDs are too large for client-side apply.

## Logging in

The user is `admin`. The chart generates the first password and stores it in plain text:

```sh
kubectl get secret everest-accounts -n everest-system -o jsonpath='{.data.users\.yaml}' | base64 --decode
```

Change it with `everestctl` after the first login, which stores it hashed.

## Deleting the Application

**A cascading delete removes every database.** The `everest` namespace belongs to the chart, so it goes with the
Application, along with everything in it. Upstream also runs a pre-delete hook that deletes every DatabaseCluster
there; `values.yaml` turns it off with `cleanupOnUninstall: false`. Keep it off.

To remove OpenEverest and keep the databases, leave `resources-finalizer.argocd.argoproj.io` off the Application and
delete it without cascade.

## Updating

```sh
bin/manage-helm-chart.sh --update-helm-chart everest
```

Upstream recommends upgrading one minor release at a time. The chart is in `.helm-template-skip` because of its fixed
namespace, so CI doesn't render it. Render it yourself after a bump:

```sh
helm template everest argocd-helm-charts/everest --namespace everest-system --include-crds
```
