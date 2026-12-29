# CloudNativePG wishlist

Open improvements for this chart. Pull requests are welcome.

- Document how to take backups from a second instance that is created from a volume snapshot. A dump of a large database
  can hold locks for hours and slow down queries in that time.
- Add the CNPG Grafana dashboard. Backup alerts exist already, see [Backup alerts](./readme.md#backup-alerts); alerts for
  replication and failover don't.
- Document how to use the [`cnpg` kubectl plugin](https://cloudnative-pg.io/docs/current/kubectl-plugin/) for daily work
  on the clusters.
