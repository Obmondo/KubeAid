# OpenOlat

[OpenOlat](https://www.openolat.com) is an open-source (Apache 2.0) learning management system written in Java and
running on Tomcat. OpenOlat ships no Helm chart, so `charts/openolat` is maintained here.

The wrapper chart deploys:

- **openolat**: one Tomcat pod, with a persistent volume for user data (course files, uploads, search index).
- **kubeaid-addons**: a CloudNativePG `Cluster` named `openolat-pgsql` for the database. The
  [cloudnative-pg](../cloudnative-pg) operator must already run in the cluster.

## How it starts

An init container, using the same image:

1. Renders `olat.local.properties` and Tomcat's `ROOT.xml` (the JNDI data source) with the database user and
   password from the CNPG secret `openolat-pgsql-app`.
2. Waits for PostgreSQL.
3. On an empty database, creates the OpenOlat schema from `database/postgresql/setupDatabase.sql`, which it extracts
   from the OpenOlat jar.

OpenOlat then starts and runs its own schema upgrades (`auto.upgrade.database=true`). Logs go to stdout.

On a fresh database OpenOlat creates the built-in account `administrator` with password `openolat`
(from OpenOlat's `userContext.xml`). Change it at first login, before the service is reachable from outside.

## Values

| Key | Default | Description |
| --- | --- | --- |
| `openolat.image.repository` | `frentix/openolat` | The image the OpenOlat maker publishes for testing (amd64 only). Build and pin your own image for production. |
| `openolat.image.tag` | chart `appVersion` | OpenOlat version. |
| `openolat.url.host` / `.port` / `.sslPort` | `localhost` / `8080` / `0` | Public address used in links. Behind a TLS ingress use the ingress host, `port: 0`, `sslPort: 443`. |
| `openolat.language.default` / `.enabled` | `en` / `en,de,fr` | Default and selectable UI languages. Settings saved under Administration > Languages override these. |
| `openolat.language.fallback` | `en` | Language for texts missing in the user's language. OpenOlat accepts only `en` or `de`; its own default is `de`. |
| `openolat.javaOpts` | `-Xms1g -Xmx2g ...` | JVM options; keep `-Xmx` below `resources.limits.memory`. |
| `openolat.database.*` | CNPG cluster `openolat-pgsql` | Host, database, and the secret holding user and password. |
| `openolat.persistence.size` | `20Gi` | User data volume. The PVC is kept when the release is removed. |
| `openolat.ingress.*` | disabled | Ingress with optional TLS. |
| `openolat.extraProperties` | `{}` | Extra `olat.local.properties` entries (SMTP, SAML/Shibboleth, LDAP, ...). |
| `global.postgresql.*` | 1 instance, 10Gi | CloudNativePG cluster, see [kubeaid-addons](../kubeaid-addons). |

## Example

```yaml
openolat:
  url:
    host: lms.example.com
    port: 0
    sslPort: 443
  ingress:
    enabled: true
    className: traefik
    host: lms.example.com
    tls:
      enabled: true
    annotations:
      cert-manager.io/cluster-issuer: letsencrypt
```

## Limitations

- Single instance only (`Recreate` strategy, `ReadWriteOnce` volume). OpenOlat clustering needs shared storage and
  messaging that this chart does not set up.
- `frentix/openolat` is published for testing, amd64 only.
- Danish in OpenOlat 19.1 covers about 2,400 of 26,000 UI strings. A missing string is shown in the fallback
  language (`openolat.language.fallback`), not the default language, so the chart sets it to `en` instead of
  OpenOlat's `de`. A complete Danish UI needs a language pack, imported under Administration > Languages.
- A user's language is stored on their account and applies from their next login.

## Local test

```sh
k3d cluster create openolat --k3s-arg "--disable=traefik@server:0"
helm install cnpg ../cloudnative-pg/charts/cloudnative-pg -n cnpg-system --create-namespace --wait
helm install openolat . -n openolat --create-namespace
kubectl -n openolat port-forward svc/openolat 8080:8080
```

Then open <http://localhost:8080/>.
