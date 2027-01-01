# Crossplane

[Crossplane](https://docs.crossplane.io/) manages infrastructure outside the cluster, such as storage accounts, managed
identities or Keycloak clients, through Kubernetes resources. This chart installs the Crossplane core and
[Crossview](https://github.com/crossplane-contrib/crossview), a web UI for browsing Crossplane resources.

The core alone manages nothing. Providers and KubeAid's composite APIs are in
[`crossplane-compositions`](../crossplane-compositions/README.md).

## Install

ClusterAid installs Crossplane on self-managed Azure clusters, in the namespace `crossplane`. Cluster API doesn't create
the storage account and managed identities that workload identity and the Velero backups need on Azure, so Crossplane
does. See [Cloud providers](../../docs/hosting/cloud-providers.md).

On other clusters, add an Application as described in [Applications](../Readme.md). Install it before
`crossplane-compositions`.

Argo CD must track resources by annotation, which is the default in KubeAid's [`argo-cd`](../argo-cd/README.md) chart.

## Configuration

Values for Crossplane itself go under `crossplane:`. KubeAid removes the CPU limits of the chart and keeps its memory
limits.

### Crossview

> [!WARNING]
> Crossview is on by default, has no login, and can read everything in the cluster, Secrets included. Expose it only on
> a private ingress, put it behind an authenticating proxy, or turn it off.

```yaml
crossview:
  enabled: false
```

| Value | Meaning | Default |
|---|---|---|
| `crossview.enabled` | Deploy Crossview | `true` |
| `crossview.config.server.auth.mode` | `none`, `header` (the user comes from a header set by a trusted proxy) or `session` (login form, needs PostgreSQL) | `none` |
| `crossview.config.database.enabled` | Use a database | `false` |
| `crossview.database.enabled` | Deploy the PostgreSQL that comes with the Crossview chart | `false` |
| `crossview.ingress` | Ingress for the UI. Set `className` to `traefik`, the upstream default is `nginx` | off |

## Upgrade from a version that had `providers.*` values

This chart used to install the providers, provider configs, functions and composite APIs too. They are in
`crossplane-compositions` now, with the same object names and specs, so Argo CD can move them without recreating them.

1. Move `providers.*` from this chart's values file to the one for `crossplane-compositions`. The paths stay the same.
2. Add the `crossplane-compositions` Application with a higher `kubeaid.io/sync-order` than this one, and sync it. It
   takes over the existing objects.
3. Sync `crossplane`. It now renders only the core and Crossview.

> [!CAUTION]
> Don't delete the old Application with cascade. That removes the providers and every managed resource behind them.
