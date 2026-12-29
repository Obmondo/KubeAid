# Crossplane compositions

This chart installs the Crossplane providers KubeAid supports and the composite APIs built on them. A composite API is a
CompositeResourceDefinition (XRD) with a
[Composition](https://docs.crossplane.io/latest/composition/compositions/) behind it. You write one small
[composite resource](https://docs.crossplane.io/latest/composition/composite-resources/) (XR), and Crossplane creates the
managed resources it expands to: a Keycloak client for Grafana, the Azure identities for Velero, the Keycloak side of
NetBird.

It is separate from [`crossplane`](../crossplane/README.md), which installs the control plane, so that a new provider
version or a change to a Composition syncs without touching the control plane.

## Install

Before you add the Application (see [Applications](../Readme.md)):

- [`crossplane`](../crossplane/README.md) must be installed. Give this Application a higher `kubeaid.io/sync-order` and
  the same namespace, `crossplane`.
- The credentials Secret of each provider you enable must exist in that namespace.
- For the Keycloak and NetBird APIs, the realm must exist already. The [`keycloakx`](../keycloakx/README.md) chart can
  render it.
- The Application needs a retry block. The first sync after you enable a composite API can fail on the Composition,
  because Argo CD doesn't wait for Crossplane to create the CRD:

  ```yaml
  syncPolicy:
    retry:
      limit: 5
      backoff:
        duration: 30s
        factor: 2
        maxDuration: 5m
    syncOptions:
      - CreateNamespace=true
      - ApplyOutOfSyncOnly=true
  ```

## Configuration

Every provider and every composite API is off by default. The three functions the Compositions run
(`patch-and-transform`, `go-templating` and `auto-ready`) are always installed.

```yaml
providers:
  keycloak:
    enabled: true

keycloak:
  argocdClient:
    enabled: true

netbird:
  keycloakIntegration:
    enabled: true
```

| Value | What it installs | Needs |
|---|---|---|
| `azure.workloadIdentityInfrastructure.enabled` | `WorkloadIdentityInfrastructure` | `providers.azure` |
| `azure.disasterRecoveryInfrastructure.enabled` | `DisasterRecoveryInfrastructure` | `providers.azure` |
| `keycloak.argocdClient.enabled` | `ArgoCDClient` | `providers.keycloak` |
| `keycloak.grafanaClient.enabled` | `GrafanaClient` | `providers.keycloak` |
| `keycloak.openobserveClient.enabled` | `OpenObserveClient` | `providers.keycloak` |
| `keycloak.obmondoKeycloakGroupsPropagation.enabled` | `ObmondoKeycloakGroupsPropagation` | `providers.keycloak` |
| `netbird.keycloakIntegration.enabled` | `KeycloakIntegration` | `providers.keycloak` |

The chart doesn't check the last column. If the provider is missing, the composite resource stays unready.

The switches only install the API. You write the composite resources yourself, in kubeaid-config, next to the manifests
of the application that needs them.

## Providers

| Provider | Credentials Secret and key | Version |
|---|---|---|
| `providers.azure` | `azure-credentials`, `credentials` | fixed in the chart |
| `providers.keycloak` | `keycloak-credentials`, `credentials` | `providers.keycloak.provider.version` |
| `providers.scaleway` | `scaleway-credentials`, `credentials` | `providers.scaleway.provider.version` |
| `providers.opentofu` | none | `providers.opentofu.provider.version` |

Change the Secret with `providers.<name>.credentials.secretName` and `.secretKey`. For Azure, Keycloak and Scaleway the
chart also creates a provider config named `default` that reads this Secret. Managed resources use it unless they name
another one. The Keycloak and Scaleway providers run with management policies turned on.

`providers.azure` installs the packages `azure-network`, `azure-storage`, `azure-managed-identity`, `azure-ad` and
`azure-authorization`. Crossplane adds `crossplane-contrib-provider-family-azure` by itself, which does the login for all
of them. `providers.opentofu` installs only the provider package. Write its provider config yourself.

### Keycloak credentials

The client that the provider logs in with needs Keycloak's `kc-admin-api` client scope. Since Keycloak 26.8.2 the Admin
REST API answers 401 to any token whose audience that scope doesn't set, whatever roles the token carries. Keycloak
assigns the scope only to `admin-cli` and `security-admin-console`. Without it, every reconcile fails with
`GET /admin/serverinfo: 401`.

### Scaleway on arm64

`provider-scaleway` v0.6.0 is published for amd64 only. On an arm64 node its pod crashloops with
`exec /usr/local/bin/provider: exec format error` and the Application shows `Degraded`. Use v0.8.0 or later.

## Azure composite APIs

Both are claims in `azure.kubeaid.org/v1alpha1`.

`WorkloadIdentityInfrastructure` creates what a self-managed Azure cluster needs for workload identity:

- a resource group, and a storage account with the container `oidc-provider`, which serves as the OIDC issuer
- a `Storage Blob Data Owner` role assignment on that account for your Entra ID application
- the managed identity `capi` with the `Contributor` role on the whole subscription
- federated credentials for the ServiceAccounts of Cluster API Provider Azure and Azure Service Operator

`DisasterRecoveryInfrastructure` creates what Velero and the sealed-secrets backup need:

- the containers `velero-backups` and `sealed-secrets-backups`
- the managed identity `velero` with the `Storage Blob Data Owner` role on the whole subscription
- a federated credential for the `velero` ServiceAccount

It uses the resource group and storage account that `WorkloadIdentityInfrastructure` creates, so apply that one first.

| Field | Used by |
|---|---|
| `subscriptionID`, `clusterName`, `location`, `storageAccountName` | both |
| `aadApplicationPrincipalID` | `WorkloadIdentityInfrastructure` |

All of them are required. The resource group, the storage account and the containers have the `Orphan` deletion policy:
they stay in Azure when you delete the claim.

A change to one of these Compositions doesn't reach claims that already exist, because their composition update policy
is `Manual`. Move each claim to the new revision yourself. The Keycloak and NetBird resources follow the newest revision
by themselves.

## Keycloak composite APIs

All of them are in `keycloak.kubeaid.org/v1alpha1`. The composite resources are namespaced, and they read the Secrets
they name from their own namespace. Create them where those Secrets are, usually `keycloakx`, and not in `crossplane`.

### Application clients

There is one API per application. Client ID, login flows, scopes, mappers and roles are fixed in the Composition.

| API | Client ID | Claim the application reads |
|---|---|---|
| `ArgoCDClient` | `argocd` | `groups`, matched by the Argo CD RBAC policy |
| `GrafanaClient` | `grafana` | `roles`, with the client roles `Admin`, `Editor` and `Viewer` |
| `OpenObserveClient` | `openobserve-dex` | `role`, with the client's roles |

```yaml
apiVersion: keycloak.kubeaid.org/v1alpha1
kind: ArgoCDClient
metadata:
  name: argocd
  namespace: keycloakx
spec:
  realm: example
  validRedirectUris:
    - https://argocd.example.com/auth/callback
  validPostLogoutRedirectUris:
    - https://argocd.example.com
  clientSecret:
    name: argocd-client-credentials
    key: clientSecret
    version: 1
```

| Field | Meaning |
|---|---|
| `realm` | Realm to create the client in. Required. |
| `validRedirectUris` | Callback URLs. Required. List several when one client serves several clusters. |
| `validPostLogoutRedirectUris` | URLs allowed after logout. `ArgoCDClient` and `GrafanaClient` only. |
| `webOrigins` | Allowed CORS origins. `OpenObserveClient` only. |
| `clientSecret.name` | Secret with the client secret. Required. |
| `clientSecret.key` | Key in that Secret. Default `clientSecret`. |
| `clientSecret.version` | Default `1`. Raise it after you change the Secret. |
| `propagatedGroupScopes` | Extra client scopes with groups from another identity provider. `ArgoCDClient` only. |

You create the client secret, not Keycloak, so the application can use the same Secret. Keycloak never returns the
value, so the provider can't see that the Secret changed. It pushes the new value only when you raise
`clientSecret.version`.

Assign roles and group membership to users in Keycloak.

### The `groups` client scope

The clients for Argo CD and the NetBird dashboard have a client scope named `groups` in their default scopes, and
Keycloak rejects a default scope that isn't in the realm. Keycloak has no such scope of its own. The `groups` claim in
its built-in `microprofile-jwt` scope carries realm roles, not groups.

This chart doesn't create the scope. If your realm lacks it, add these two resources next to your composite resources:

```yaml
apiVersion: openidclient.keycloak.m.crossplane.io/v1alpha1
kind: ClientScope
metadata:
  name: groups
  namespace: keycloakx
spec:
  forProvider:
    realmId: example
    name: groups
    includeInTokenScope: true
---
apiVersion: client.keycloak.m.crossplane.io/v1alpha1
kind: ProtocolMapper
metadata:
  name: groups
  namespace: keycloakx
spec:
  forProvider:
    realmId: example
    name: groups
    clientScopeIdRef:
      name: groups
      namespace: keycloakx
    protocol: openid-connect
    protocolMapper: oidc-group-membership-mapper
    config:
      claim.name: groups
      full.path: "false"
      id.token.claim: "true"
      access.token.claim: "true"
      userinfo.token.claim: "true"
```

### Groups from Obmondo's Keycloak

If Obmondo operates your cluster, `ObmondoKeycloakGroupsPropagation` lets Obmondo's engineers log in with their own
accounts. Your realm sends their login to Obmondo's Keycloak, and your applications see their Obmondo groups in the
`groups` claim.

```yaml
apiVersion: keycloak.kubeaid.org/v1alpha1
kind: ObmondoKeycloakGroupsPropagation
metadata:
  name: obmondo-keycloak-groups
  namespace: keycloakx
spec:
  realm: example
  issuerURL: https://<obmondo-keycloak-host>/auth/realms/<realm>
  credentialsSecret:
    name: obmondo-keycloak-credentials
```

All three fields are required. Obmondo gives you the issuer URL and the credentials. The Secret holds them in the keys
`clientId` and `clientSecret`. Set `credentialsSecret.clientIdKey` and `.clientSecretKey` if yours are named differently.

It creates four objects:

- an identity provider with the alias `Obmondo`, which refreshes the user on every login
- a mapper that stores the incoming `groups` claim in the user attribute `idp-groups`
- the client scope `obmondo-keycloak-groups`
- a mapper in that scope that turns the attribute back into a `groups` claim

Add `obmondo-keycloak-groups` to `propagatedGroupScopes` of every client that needs these groups. You can use it together
with the `groups` scope. Both write to the same claim.

The alias is part of the login URL that Obmondo allows as a redirect (`/realms/<realm>/broker/Obmondo/endpoint`), so it
can't be changed on one side only.

### netbird

`KeycloakIntegration` (`netbird.kubeaid.org/v1alpha1`) creates everything [NetBird](../netbird/README.md) needs in
Keycloak. There is no NetBird provider involved, so enable `providers.keycloak`.

```yaml
apiVersion: netbird.kubeaid.org/v1alpha1
kind: KeycloakIntegration
metadata:
  name: netbird
  namespace: keycloakx
spec:
  realm: example
  dashboardURL: https://netbird.example.com
  initialNetBirdUser:
    username: netbird
    email: netbird@example.com
    firstName: NetBird
    lastName: Service
    initialPasswordSecret:
      name: netbird-initial-user
      key: password
  netbirdBackendClient:
    clientSecret:
      name: netbird-backend-client
      key: clientSecret
      version: 1
  netbirdClientClient:
    propagatedGroupScopes: []
```

| Field | Meaning |
|---|---|
| `realm` | Realm to create the objects in. |
| `dashboardURL` | Public URL of the NetBird dashboard. Login may redirect to anything below it. |
| `initialNetBirdUser` | The account NetBird's management service uses to read users from Keycloak (`IDP_SERVICE_ACCOUNT_USER` and `IDP_SERVICE_ACCOUNT_PASSWORD`). You create the Secret with its password. It is also the first dashboard login, which makes it the owner of the NetBird account. |
| `netbirdBackendClient.clientSecret` | Secret for the confidential client. NetBird uses it as `IDP_CLIENT_MGMT_SECRET`. Raise `version` after you change it. |
| `netbirdClientClient.propagatedGroupScopes` | Extra client scopes with groups from another identity provider, such as `obmondo-keycloak-groups`. Each must exist in the realm. |

It creates these nine objects:

- the user, with a verified email address and no pending actions, so Keycloak never interrupts its login
- the confidential client `netbird-backend` with its default scopes. Its service account gets the role `view-users`,
  through an observe-only reference to Keycloak's own `realm-management` client, so that NetBird can list users.
- the public client `netbird-client` with its default scopes, for the dashboard and the NetBird apps
- the client scope `api` with a mapper that adds NetBird as an audience. NetBird rejects tokens without it.

`netbird-backend` also gets the `kc-admin-api` scope, for the reason given in
[Keycloak credentials](#keycloak-credentials). Without it the dashboard keeps loading after a successful login.

NetBird ignores the `groups` claim until `groups_propagation_enabled`, `jwt_groups_enabled` and
`jwt_groups_claim_name: groups` are set on the NetBird account.

## Check it works

```sh
kubectl get providers.pkg.crossplane.io,functions.pkg.crossplane.io
kubectl get keycloakintegration -n keycloakx
```

Providers and functions should be `INSTALLED` and `HEALTHY`. `READY=True` on a composite resource means that every
object behind it exists.

## Sync order

| Wave | Objects |
|---|---|
| 0 | Provider and function packages, provider runtime configs |
| 1 | Provider configs, XRDs |
| 2 | Compositions |

Argo CD reports a provider as `Progressing` until it is installed and healthy, so wave 1 starts when the provider's CRDs
exist. It has no health check for XRDs, which is why wave 2 can need the retry.

## Upgrade from `crossplane-provider`

The `crossplane-provider` chart was removed in KubeAid 38.0.0. Its Azure, Keycloak and Scaleway providers and the Azure
composite APIs are in this chart now, under different value names. What this chart has no value for, such as
`scaleway.buckets`, `extraResources` and the `groups` client scope, you now write as manifests in kubeaid-config.

Move those manifests before you remove the old Application, and don't delete it with cascade. A cascading delete also
deletes the managed resources, and with them the real buckets and clients unless their policies forbid it.
