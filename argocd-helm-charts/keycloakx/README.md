# Keycloak

[Keycloak](https://www.keycloak.org) is the login server of KubeAid: people log in once, and NetBird, Argo CD, Harbor
and other applications accept it. The chart wraps [`keycloakx`](https://github.com/codecentric/helm-charts) from
codecentric.

- [Realms, users and login rules](doc/realm-user-management.md)
- [Log in with Google, Microsoft Entra ID or another provider](doc/idp-integrations.md)
- [Log in with another Keycloak, groups included](doc/keycloak-to-keycloak-idp.md)
- [Use Keycloak logins for `kubectl`](doc/kubernetes-integration.md)
- [Own login page and plugins](doc/customization-plugins.md)
- [Upgrade](doc/keycloak.md)
- [Backup, restore and troubleshooting](doc/operations-maintenance.md)
- [One login realm for many tenant realms](../../docs/guides/keycloak-realm-brokering.md)

## What KubeAid adds

- a PostgreSQL cluster (`keycloak-pgsql`) run by [CloudNativePG](../cloudnative-pg/readme.md)
- login counters per realm and client for Prometheus
- `realmImports`, which creates realms at the first start

## Install

ClusterAid installs Keycloak on the clusters that need it. By hand, follow the [general steps](../Readme.md) with
namespace `keycloakx`. The CloudNativePG operator must be in the cluster.

Create the administrator password first, [seal it](../sealed-secrets/README.md) and commit it:

```sh
kubectl create secret generic keycloak-admin -n keycloakx --dry-run=client -o yaml \
  --from-literal=KEYCLOAK_PASSWORD="$(openssl rand -base64 24)" |
  kubeseal --controller-namespace sealed-secrets --controller-name sealed-secrets-controller \
    --format yaml > keycloak-admin.yaml
```

Keycloak reads it only on the first start, when it creates the `master` realm. A later change of the Secret has no
effect. Use this account to create [a personal administrator](doc/realm-user-management.md#first-login), and keep it
for emergencies.

## Configuration

> [!WARNING]
> Both backups are on in the chart, but without a bucket. Set your own before the first sync, or Keycloak doesn't start:
> Kubernetes rejects an `ObjectStore` without `destinationPath`, and CloudNativePG then creates no database pods. To run
> without backups, set `backups.enabled` and `logicalbackup.enabled` to `false`.

```yaml
keycloakx:
  ingress:
    enabled: true
    ingressClassName: traefik
    annotations:
      cert-manager.io/cluster-issuer: letsencrypt-prod
    tls:
      - hosts: [keycloak.example.com]
        secretName: keycloak-tls
    rules:
      - host: keycloak.example.com
        paths:
          - path: /
            pathType: Prefix

global:
  postgresql:
    backups:
      enabled: true
      schedule: "0 0 2 * * *"           # six fields, the first one is seconds
      retentionPolicy: 30d
      provider: aws
      destinationPath: s3://my-backups/cnpg/keycloakx/keycloak
      aws:
        enableKube2IAMIntegration: true
    logicalbackup:
      enabled: true
      schedule: "0 3 * * *"
      pgversion: "19"                   # the PostgreSQL major of the cluster, 19 for a new one
      provider: s3
      s3bucket: my-backups
      s3region: eu-west-1
```

The CloudNativePG page explains the credentials for
[physical](../cloudnative-pg/readme.md#physical-backups-with-kubeaid-addons) (`backups`) and
[logical](../cloudnative-pg/readme.md#logical-backups) (`logicalbackup`) backups.

Keycloak answers under `/auth`, for example `https://keycloak.example.com/auth/admin/`.

### Create a realm from Git

`realmImports` takes realm files in JSON and puts them in the ConfigMap `<release>-realm-imports`. The comment in
[values.yaml](values.yaml) explains how to mount it. An import only creates: Keycloak skips a realm that exists already,
so later changes to the file do nothing.

## Clients that use the Admin API

Since 26.8.2, the Admin REST API accepts a token only if it has the client scope `kc-admin-api`. The release closes
CVE-2026-19688. Keycloak gives the scope only to its own clients, `admin-cli` and `security-admin-console`. Every other
client gets `401 Unauthorized`, whatever `realm-management` roles it has.

Add the scope to each client that calls the Admin API: **Clients** > the client >
**Client scopes > Add client scope** > `kc-admin-api` > **Default**. In KubeAid that is:

- `netbird-backend`, with which NetBird lists the users. Without the scope, the NetBird dashboard keeps loading after a
  successful login. The `KeycloakIntegration` composition in
  [crossplane-compositions](../crossplane-compositions/README.md#netbird) sets it for you.
- the client of the Crossplane Keycloak provider. Without the scope, every reconcile fails with
  `GET /admin/serverinfo: 401`.

## Check it works

```sh
kubectl -n keycloakx get pods
kubectl -n keycloakx get clusters.postgresql.cnpg.io
curl -s https://keycloak.example.com/auth/realms/master/.well-known/openid-configuration
```

The last command returns JSON, and `issuer` in it is the public address.
