# MariaDB operator

The [mariadb-operator](https://github.com/mariadb-operator/mariadb-operator) runs MariaDB from custom resources:
`MariaDB`, `Database`, `User`, `Grant`, `Backup`, `Restore` and more. Install it when an application on the cluster
uses MariaDB. This chart installs only the operator, no database.

## Install

[Add the Argo CD app](../Readme.md). The chart leaves out the CRDs by default, and the operator can't start without
them. Let the chart install them:

```yaml
mariadb-operator:
  crds:
    enabled: true
```

Keep it on, so that a chart upgrade also updates the CRDs. You can also install the upstream `mariadb-operator-crds`
chart as an Argo CD app of its own, in the same version, and leave `crds.enabled` off.

> [!CAUTION]
> Never delete the CRDs, and never remove this chart with `helm uninstall`. Kubernetes then deletes every MariaDB on the
> cluster. Argo CD doesn't delete them: they stay when you delete the app or sync with prune.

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

To test backup, restore, failover and replica recovery from start to end, see the
[disaster-recovery test](./examples/dr-test/README.md).
