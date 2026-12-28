# Backup exporter

The backup exporter reads your backup buckets and tells Prometheus how old the newest backup is. It alerts when one is
missing or too old. It covers PostgreSQL, Velero, MongoDB, MariaDB and the Sealed Secrets keys. It takes no backups.

[Backup exporter](../../docs/guides/backup-exporter.md) lists the alerts and the settings.

## Install

This chart is a subchart of [`kubeaid-agent`](../kubeaid-agent/), and that's the usual way to install it. It's off by
default. Create a Secret per bucket in the agent's namespace, with the keys `access-key-id` and `secret-access-key`,
then add this to the values of `kubeaid-agent`:

```yaml
kubeaid-backup-exporter:
  enabled: true
  exporter:
    postgres:
      s3:
        secretName: backup-exporter-postgres
```

The Secret for Velero also needs `region` and `bucket`.

MongoDB, MariaDB and Sealed Secrets have separate switches for the check and for its alerts, see
[Install](../../docs/guides/backup-exporter.md#install). `prometheusRule.<name>.enabled: false` turns off the alerts of
one type, and `serviceMonitor.enabled: false` the metrics.

## Check it works

```bash
kubectl logs -n <namespace> deploy/kubeaid-backup-exporter
```
