# Upgrade SonarQube from 10.3.0 to 25.8

You can't go from 10.3.0 to 25.8 in one step. The path is:

1. 10.3.0 to 10.8.0, the last 10.x release
2. 10.8.0 to 25.1
3. 25.1 to 25.8

Each step migrates the database, and you approve each migration by hand.

## Versions

Up to 10.8, SonarQube used `MAJOR.MINOR.PATCH`. Since then the
[release model](https://docs.sonarsource.com/sonarqube-server/latest/server-upgrade-and-maintenance/upgrade/release-cycle-model/)
is year based: `YYYY.Release.Patch` for the commercial editions (2025.1.2) and `YY.Month` for the Community Build
(25.8). Only the commercial editions have LTA releases.

The Docker image `sonarqube:10.8.0-community` has been retagged as `sonarqube:24.12.0.100206-community`. See
[this thread](https://community.sonarsource.com/t/sonarqube-10-8-0-is-missing-from-docker-hub/132178/4).

The Helm chart changed a lot in the same period. Render it locally with your values file before each step:

```sh
helm template sonarqube argocd-helm-charts/sonarqube -f <values file>
```

## Before you start

### Database

Use a PostgreSQL outside the SonarQube chart, managed by CloudNativePG or the Zalando operator, not the Bitnami
subchart. Check that its version is supported by the SonarQube version you upgrade to. PostgreSQL 14 worked for this
path.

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
`CrashLoopBackOff` until the plugin was at v3.0.0. This chart sets the plugin under `sonarqube.plugins.install`. For
other plugins, check the
[plugin version matrix](https://docs.sonarsource.com/sonarqube-server/latest/server-installation/plugins/plugin-version-matrix/)
or the plugin's own repository.

## Rehearse the upgrade

First check that the target version works at all:

1. Start a new SonarQube 25.8 with your PostgreSQL version and your plugins.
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
2. Move to the chart version that ships SonarQube 10.8.0.
3. Approve the database migration at `/setup`.
4. Check that SonarQube reports it is operational, the Elasticsearch cluster is green, and you can log in. Check that
   users, repositories, plugins and permissions are still there.
5. Take another logical backup, then clean up the database, as
   [SonarSource recommends](https://docs.sonarsource.com/sonarqube-community-build/server-upgrade-and-maintenance/upgrade/post-upgrade-steps/#clean-up-postgresql):

   ```sql
   VACUUM FULL ANALYZE;
   ```

6. Repeat steps 2 to 5 for 25.1.
7. Repeat steps 2 to 5 for 25.8.

Afterwards:

- Read the SonarQube log and fix any errors and warnings.
- Reindex the projects, through the web API as admin or with the project webhook.
- Look in the Marketplace for plugin updates.

## References

- [Helm chart releases](https://github.com/SonarSource/helm-chart-sonarqube/releases)
- [SonarQube releases](https://github.com/SonarSource/sonarqube/releases)
- [Upgrade steps](https://docs.sonarsource.com/sonarqube-server/2025.1/server-upgrade-and-maintenance/upgrade/upgrade/)
- [PostgreSQL before the upgrade](https://docs.sonarsource.com/sonarqube-server/2025.1/server-upgrade-and-maintenance/upgrade/pre-upgrade-steps/#postgresql)
- [Reindex API](https://next.sonarqube.com/sonarqube/web_api/api/issues?query=reindex)
- [Marketplace](https://docs.sonarsource.com/sonarqube-community-build/server-upgrade-and-maintenance/upgrade/marketplace/)
