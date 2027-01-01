# Upgrade SonarQube from 10.x or 25.x

SonarQube can't jump over a year. SonarSource's
[update path](https://docs.sonarsource.com/sonarqube-community-build/server-update-and-maintenance/update/determine-path)
goes through the last release of each year, and SonarQube refuses to migrate the database when you skip one:

| Step | From | To | KubeAid release that ships it |
| --- | --- | --- | --- |
| 1 | 9.9 or 10.x | 24.12.0.100206, which is 10.8 | 8.1.0 |
| 2 | 24.12 or 25.x | 26.1.0.118079 | 24.0.0 |
| 3 | 25.12 or 26.x | 26.12.0.136340 | 42.2.0 |

Start at the step that fits the version you run. Step 2 goes to 26.1 because SonarSource allows it in place of 25.12,
which has known issues.

Each step migrates the database, and you approve each migration by hand. There is no way back to an older SonarQube on a
migrated database, only a restore of the backup.

> [!CAUTION]
> Up to KubeAid 26.0.0 this chart creates its database, `sonarqube-pgsql`, with the Zalando operator. Newer releases
> create a CloudNativePG database instead, so a sync with **Prune** on deletes the old one with all its data. Turn off
> auto-sync before step 3, and do that step with the
> [migration guide](../cloudnative-pg/zalando-to-cnpg-migration.md).

## Versions

Up to 10.8, SonarQube used `MAJOR.MINOR.PATCH`. Since then the
[release model](https://docs.sonarsource.com/sonarqube-community-build/server-update-and-maintenance/update/release-cycle-model)
is year based: `YYYY.Release.Patch` for the commercial editions (2025.1.2) and `YY.Month` for the Community Build
(25.8). Only the commercial editions have LTA releases.

The Docker image `sonarqube:10.8.0-community` has been retagged as `sonarqube:24.12.0.100206-community`. See
[this thread](https://community.sonarsource.com/t/sonarqube-10-8-0-is-missing-from-docker-hub/132178/4).

The Helm chart changed a lot in the same period. Before each step, check out that KubeAid release and render the chart
with your values file:

```sh
helm template sonarqube argocd-helm-charts/sonarqube -f <values file>
```

## Before you start

### Database

Use a PostgreSQL outside the SonarQube chart, managed by CloudNativePG or the Zalando operator, not the Bitnami
subchart. PostgreSQL 14, the version in the old KubeAid releases, works for steps 1 and 2. SonarQube 26.12 needs 15 to
18, so in step 3 the data moves to a newer PostgreSQL. With the migration guide that happens on the way.

Take a logical backup with `pg_dump` right before the upgrade. If a backup CronJob exists, run it by hand:

```sh
kubectl -n sonarqube create job --from=cronjob/<logical backup cronjob> before-upgrade
```

### Approving a database migration

After each step the pod log says:

```text
The Database needs to be manually upgraded
```

SonarQube then redirects every page to `/maintenance` and stays there until you open
`https://sonarqube.example.com/setup` and approve the upgrade.

### Plugins

A plugin that doesn't fit the new version can stop SonarQube from starting. The OIDC plugin did: the pod went into
`CrashLoopBackOff` until the plugin was at v3.0.0. The KubeAid releases in the table bring a version that fits, so don't
pin an older one in your own `sonarqube.plugins.install`. For other plugins, check the
[plugin version matrix](https://docs.sonarsource.com/sonarqube-community-build/server-installation/plugins/plugin-version-matrix)
or the plugin's own repository.

## Rehearse the upgrade

First check that the target version works at all:

1. Start a new SonarQube 26.12 with your PostgreSQL version and your plugins.
2. Create a user and add a repository. If you use OIDC or SAML, log in with a test user.
3. Delete the test instance with its PVCs and Secrets.

Then run the whole path on a copy:

1. Note the SonarQube version and the chart version you run now.
2. Take a logical backup of the database and restore it into a new PostgreSQL instance.
3. Start a test SonarQube with the same versions on the restored database.
4. Do [the upgrade](#upgrade) on it.
5. Delete the test instance with its PVCs and Secrets.

## Upgrade

1. Take a logical backup of the database and store it where you can restore it from.
2. In the Argo CD app of SonarQube, set `targetRevision` of the KubeAid source to the release from
   [the table](#upgrade-sonarqube-from-10x-or-25x), and sync.
3. Approve the database migration at `/setup`.
4. Check that SonarQube reports it is operational, the Elasticsearch cluster is green, and you can log in. Check that
   users, repositories, plugins and permissions are still there.
5. Take another logical backup, then clean up the database, as
   [SonarSource recommends](https://docs.sonarsource.com/sonarqube-community-build/server-update-and-maintenance/update/post-update-steps#clean-up-postgresql):

   ```sql
   VACUUM FULL ANALYZE;
   ```

6. Repeat this for each release that is left in the table. For 26.12 with a Zalando database, follow the
   [migration guide](../cloudnative-pg/zalando-to-cnpg-migration.md) in place of step 2.

Afterwards:

- Read the SonarQube log and fix any errors and warnings.
- Wait for the reindexing that SonarQube starts by itself. The issues page is not complete until it's done. If a project
  fails, [reindex it](https://docs.sonarsource.com/sonarqube-community-build/server-update-and-maintenance/maintenance/reindexing).
- Look in the Marketplace for plugin updates.

## References

- [Helm chart releases](https://github.com/SonarSource/helm-chart-sonarqube/releases)
- [SonarQube releases](https://github.com/SonarSource/sonarqube/releases)
- [Update steps](https://docs.sonarsource.com/sonarqube-community-build/server-update-and-maintenance/update/update)
- [PostgreSQL before the update](https://docs.sonarsource.com/sonarqube-community-build/server-update-and-maintenance/update/pre-update-steps#postgresql)
- [Marketplace](https://docs.sonarsource.com/sonarqube-community-build/server-update-and-maintenance/update/marketplace)
