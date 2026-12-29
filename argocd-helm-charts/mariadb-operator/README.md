# MariaDB operator

The [mariadb-operator](https://github.com/mariadb-operator/mariadb-operator) runs MariaDB from custom resources:
`MariaDB`, `Database`, `User`, `Grant`, `Backup`, `Restore` and more. Install it when an application on the cluster
uses MariaDB. This chart installs only the operator, no database.

## Install

[Add the Argo CD app](../Readme.md). Then decide where the CRDs come from. The chart leaves them out by default, and the
operator can't start without them.

> [!CAUTION]
> When this chart installs the CRDs, deleting the Argo CD app deletes them, and with them every MariaDB on the cluster.

- Simple: let this chart install them.

  ```yaml
  mariadb-operator:
    crds:
      enabled: true
  ```

- Safer: install the upstream `mariadb-operator-crds` chart as an Argo CD app of its own, in the same version, and
  leave `crds.enabled` off.

Sync with `ServerSideApply=true`: the `MariaDB` CRD is close to the size limit of a normal apply.

The operator makes its own webhook certificate. To use cert-manager instead:

```yaml
mariadb-operator:
  webhook:
    cert:
      certManager:
        enabled: true
```

KubeAid turns on `mariadb-operator.metrics.enabled`, so the cluster needs the Prometheus operator's CRDs
(`ServiceMonitor`).

## Create a database

- For a chart that includes [`kubeaid-addons`](../kubeaid-addons/README.md), set `global.mariadb`. See
  [MariaDB instances](../kubeaid-addons/charts/mariadb/README.md).
- [`castopod`](../castopod) and [`friendica`](../friendica) create their own `MariaDB` with
  `externalMariadb.enabled`, [`matomo`](../matomo) with `mariadb.enabled`, and [`erpnext`](../erpnext) always does.

Pin the MariaDB image in the application's values. Without it the operator picks its own default.

## Backup and restore

See [Back up and restore MariaDB](./backup-process.md).
