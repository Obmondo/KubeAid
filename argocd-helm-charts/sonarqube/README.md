# SonarQube

[SonarQube](https://docs.sonarsource.com/sonarqube-community-build/) scans source code for bugs, vulnerabilities and
missing test coverage. This chart wraps SonarSource's chart and runs the Community Build.

## What KubeAid adds

- A CloudNativePG database, `sonarqube-pgsql`, from [kubeaid-addons](../kubeaid-addons), with scheduled backups turned
  on.
- The [OIDC plugin](https://github.com/sonar-auth-oidc/sonar-auth-oidc) for login through Keycloak.
- A Prometheus `Probe` for each Ingress host, through the blackbox exporter (`blackbox.probe`).

## Install

Use the namespace `sonarqube`. The [cloudnative-pg](../cloudnative-pg) operator must run in the cluster. Create two
Secrets, sealed into your `kubeaid-config` repository:

| Secret | Keys |
| --- | --- |
| `sonarqube-admin-credentials` | `password`, the new admin password, and `currentPassword`, which is `admin` on a new install |
| `sonarqube-monitoring` | `passcode`, any random string |

The default `jdbcOverwrite` values fit a database from the Zalando postgres-operator. With the CloudNativePG database
that this chart creates, set the host and the Secret. Set `imageName` too. Without it the operator picks its newest
PostgreSQL, now 19, and SonarQube 26.12 supports 15 to 18.

> [!WARNING]
> Backups are on in the chart, but without a bucket. Set your own before the first sync, or SonarQube doesn't start:
> Kubernetes rejects an `ObjectStore` without `destinationPath`, and CloudNativePG then creates no database pods. To run
> without backups, set `global.postgresql.backups.enabled` to `false`.

```yaml
sonarqube:
  jdbcOverwrite:
    jdbcSecretName: sonarqube-pgsql-app
    jdbcUrl: "jdbc:postgresql://sonarqube-pgsql-rw/sonarqube?socketTimeout=1500"
  monitoringPasscodeSecretName: sonarqube-monitoring
  monitoringPasscodeSecretKey: passcode
  ingress:
    enabled: true
    ingressClassName: traefik
    annotations:
      cert-manager.io/cluster-issuer: letsencrypt-prod
    hosts:
      - name: sonarqube.example.com
        path: /
    tls:
      - secretName: sonarqube-tls
        hosts:
          - sonarqube.example.com
global:
  postgresql:
    imageName: ghcr.io/cloudnative-pg/postgresql:18.7-system-trixie
    backups:
      destinationPath: s3://my-bucket/cnpg/sonarqube/sonarqube
      endpointURL: https://s3.example.com
```

The backups use an IAM role through kube2iam. For an access key, set
`global.postgresql.backups.aws.enableKube2IAMIntegration: false` and create the Secret `sonarqube-pgsql-backup-creds`
with `ACCESS_KEY_ID` and `ACCESS_SECRET_KEY`. If you also turn on the daily dump, `global.postgresql.logicalbackup`, set
its `pgversion` to the PostgreSQL major of the cluster, here `"18"`. The default 16 can't dump a newer database.

The other settings are in the [upstream README](./charts/sonarqube/README.md).

## OpenID Connect

SonarQube can log users in through Keycloak with the
[sonar-auth-oidc plugin](https://github.com/sonar-auth-oidc/sonar-auth-oidc). Follow the steps in the plugin's README.

The plugin also needs the public URL of your server. In SonarQube, open
**Administration > Configuration > General Settings > General**. Set **Server base URL** (`sonar.core.serverBaseURL`),
for example to `https://sonarqube.example.com`, and save.

![The Server base URL setting under General Settings](./docs/images/sonar.core.serverBaseURL.jpg)

## SonarQube tokens

SonarQube has three types of tokens: global, project and user. Each user creates tokens under
**My Account > Security**.

Global and project tokens can only run an analysis. A CI system that calls the SonarQube API needs a user token.

The prefix shows the type of a token:

| Prefix | Type |
| --- | --- |
| `sqa_` | Global |
| `sqp_` | Project |
| `squ_` | User |

## Securing SonarQube

SonarQube puts every user in the group `sonar-users`. If all members of your organization can log in through Keycloak,
they can all see what that group can see. To limit this:

- Give `sonar-users` as few permissions as possible.
- Make projects private and remove the permission **See Source Code**.
- Create a group per team, with access to that team's projects only.
- Use permission templates to apply permissions to all projects whose key matches a regular expression.
- For CI systems, create a separate user with its own token and give it only the permission **Execute Analysis**.

## Upgrading SonarQube

Follow [upgrading.md](./upgrading.md) if your SonarQube is older than 25.12, or if its database still comes from the
Zalando operator. SonarQube 26.12, the version in this chart, refuses to upgrade anything older than 25.12.

Otherwise, read the [release notes](https://github.com/SonarSource/helm-chart-sonarqube/releases), then:

1. Back up the database.
2. Sync the new chart version in Argo CD.
3. Open SonarQube in the browser. If it says that it is under maintenance, the database needs an upgrade.

   ![SonarQube's maintenance page](./docs/images/maintanance.png)

4. Open `https://sonarqube.example.com/setup` and click **Upgrade**. It can take several minutes. SonarQube stays in
   maintenance mode until you do this.

   ![The Upgrade Database page with the Upgrade button](./docs/images/upgradedb-1.png)

   The page shows a message when the upgrade is done:

   ![The message after the database upgrade](./docs/images/upgradedb-2.png)

From one year to the next you can't skip the December release, see
[SonarSource's update path](https://docs.sonarsource.com/sonarqube-community-build/server-update-and-maintenance/update/determine-path).

## References

- [Web API](https://docs.sonarsource.com/sonarqube-community-build/extension-guide/web-api)
- [Tokens](https://docs.sonarsource.com/sonarqube-community-build/user-guide/managing-tokens)
- [Reindexing](https://docs.sonarsource.com/sonarqube-community-build/server-update-and-maintenance/maintenance/reindexing)
- [Backup and restore](https://docs.sonarsource.com/sonarqube-community-build/server-update-and-maintenance/maintenance/backup-and-restore)
