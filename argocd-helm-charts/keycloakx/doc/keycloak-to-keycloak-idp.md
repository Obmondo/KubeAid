# Keycloak-to-Keycloak login with groups

With this setup, people log in to the Keycloak of one cluster with their account from another Keycloak, and keep their
groups. For example, the staff of a service provider log in to a customer's cluster with their own accounts. The groups
become NetBird groups, and then Kubernetes groups through the NetBird ClusterProxy.

The groups exist only in the organisation's Keycloak. You don't create them in the local realm, and every login copies
them again.

If you have the opposite case, one application for the users of many realms, see
[One login realm for many tenant realms](../../../docs/guides/keycloak-realm-brokering.md).

It's written for Keycloak 26 on both sides. Versions before 24 don't need step 3.

The examples use these names:

| | Upstream (has the accounts) | Local (used by NetBird) |
| --- | --- | --- |
| Keycloak URL | `https://keycloak.acme.com/auth` | `https://auth.example.com/auth` |
| Realm | `acme` | `example` |
| NetBird Management | | `https://vpn.example.com` |
| Kubernetes cluster | | `prod-example-com` |

## How the groups travel

```mermaid
flowchart LR
  UP["Upstream Keycloak<br/>groups"]
  LOCAL["Local Keycloak<br/>idp_groups"]
  NB["NetBird<br/>groups"]
  K8S["Kubernetes<br/>RBAC"]
  UP -- "login" --> LOCAL
  LOCAL -- "JWT group sync" --> NB
  NB -- "ClusterProxy" --> K8S
  classDef default fill:#ffffff,stroke:#94a3b8,color:#0f172a
```

### Why the claim is named `idp_groups`, not `groups`

ClusterAid manages a client scope `groups` on `netbird-client`, which writes the user's local groups into a `groups`
claim. A second mapper with the same claim name conflicts with it: a user without local groups then often gets
`"groups": []`. A new run of the bootstrap also restores ClusterAid's mapper. So these groups use their own claim, and
NetBird reads that one.

## Prerequisites

* Admin access to both Keycloaks; both reachable over HTTPS.
* The local realm was bootstrapped by ClusterAid, i.e. the `netbird-client`
  client already exists.
* The groups you want to forward exist with members in the
  upstream realm.

## Step 1: Create the broker client (upstream)

In the `acme` realm:

1. **Clients > Create client**
   * Client type: `OpenID Connect`
   * Client ID: `example-keycloak` (name it after the customer)
2. **Capability config**:
   * Client authentication: `On`
   * Standard flow: `On`, everything else `Off`
3. **Access settings**, **Valid redirect URIs**:

   ```text
   https://auth.example.com/auth/realms/example/broker/acme/endpoint
   ```

   The last path segment before `/endpoint` is the alias of the identity provider
   in step 2. They must be the same.
4. Save, then copy the client secret from the **Credentials** tab.
5. Make the client emit the groups claim: on the client's **Client scopes** tab,
   choose **Add client scope** > `groups` > **Default**.
   * On a KubeAid-managed upstream realm this scope exists,
     because ClusterAid creates it for NetBird. On any other Keycloak, first create a
     client scope `groups` with a **Group Membership** mapper (Token Claim
     Name `groups`, Full group path `Off`, add to ID/access token `On`).
6. Check it: **Clients** > `example-keycloak` > **Client scopes > Evaluate**, pick a
   test user. The generated access token must contain `"groups": [...]`.

## Step 2: Create the identity provider (local)

In the `example` realm:

1. **Identity providers > Keycloak OpenID Connect**
2. Fill in the form:
   * Alias: `acme`. It's part of the redirect URI from step 1, so don't rename it later.
   * Display name: `Acme SSO` (this is the button users see on login pages)
   * Use discovery endpoint: `On`, with:

     ```text
     https://keycloak.acme.com/auth/realms/acme/.well-known/openid-configuration
     ```

   * Client authentication: `Client secret sent as post`
   * Client ID / Client secret: from step 1
3. After saving, in **Advanced settings**:
   * Scopes: `openid`. The upstream `groups` scope is a default scope, so you don't
     have to ask for it.
   * Trust Email: `On` (otherwise every user has to verify the address first)
   * Sync mode: `Force`, so that group changes arrive with the next login.
     `Import` only copies them on the first login.

Leave the **Issuer** field exactly as the discovery endpoint filled it in. Keycloak compares it with the token as text,
and one slash too many at the end gives the error "Unexpected error when authenticating with identity provider" after a
correct login. To see the right value:

```sh
curl -s https://keycloak.acme.com/auth/realms/acme/.well-known/openid-configuration | jq -r .issuer
```

## Step 3: Declare the user attribute (local)

Since version 24, Keycloak drops user attributes that the realm's user profile doesn't declare, without an error.
Without this step, the mapper in step 4 seems to work, but the user has no attribute.

Go to **Realm settings > User profile > Attributes > Create attribute**:

* Name: `idp-groups`
* Multivalued: `On`
* Who can edit / who can view: admin only (untick **User**). Otherwise users can give
  themselves groups
* Required: `Off`

> [!CAUTION]
> Don't set **Unmanaged attributes** to `Enabled` instead. Users could then edit the attribute themselves and give
> themselves any group. `Admin can edit` is safe.

## Step 4: Save the claim in the attribute (local)

Go to **Identity providers** > `acme` > **Mappers > Add mapper**:

* Name: `idp-groups`
* Sync mode override: `Force`
* Mapper type: `Attribute Importer`
* Claim: `groups`
* User Attribute Name: `idp-groups`

> [!WARNING]
> Every mapper of the identity provider runs on every login, and you can't turn one off. One broken mapper blocks the
> login for everyone, so delete the ones you don't use.

Don't use the **Advanced Claim to Group** mapper here. It puts users into local groups, which this setup avoids.

## Step 5: Put the attribute in the token (local)

Create the scope:

1. **Client scopes > Create client scope**
   * Name: `idp-groups`
   * Type: `None` (it's assigned per-client below)
   * Protocol: `OpenID Connect`
   * Include in token scope: `On`
2. On the new scope: **Mappers > Configure a new mapper > User Attribute**
   * Name: `idp-groups`
   * User Attribute: `idp-groups`
   * Token Claim Name: `idp_groups`
   * Claim JSON Type: `String`
   * Multivalued: `On`
   * Aggregate attribute values: `On`
   * Add to ID token / access token / userinfo: `On` (NetBird reads the
     access token)

Attach it: **Clients** > `netbird-client` > **Client scopes > Add client scope** >
`idp-groups` > **Default**.

## Step 6: Turn on JWT group sync in NetBird

In the NetBird dashboard (`https://vpn.example.com`) as an admin,
**Settings > Groups**:

* Enable **JWT group sync**
* JWT claim: `idp_groups`
* Leave **JWT allow groups** empty. It decides who may log in. Once it's set,
  everyone without one of those groups is refused, and that includes every local
  user, because their tokens have no `idp_groups` claim.
* Enable **user group propagation**, so policies and the ClusterProxy
  see the groups on the user's machines.

NetBird creates each group when the first user with it logs in, with the name
from the claim.

> [!WARNING]
> Don't put the names of these groups in the `groups` values of the netbird-operator chart, on any cluster that uses
> this NetBird. The operator can only create groups. If the name exists already, it stays stuck on HTTP 409.

## Step 7: Kubernetes access through the ClusterProxy

In the cluster's `values-netbird-operator.yaml` (kubeaid-config), reference the
synced groups in the ClusterProxy RBAC, spelled exactly as in the claim:

```yaml
clusterProxy:
  enabled: true
  clusterName: prod-example-com
  rbac:
    - group: sre            # the name of the group in the claim
      clusterRole: cluster-admin
    - group: dev
      clusterRole: view
```

Also make sure a NetBird policy (dashboard-managed) allows the users' group to
reach the `k8s-prod-example-com` group the proxy peer belongs to. The policy
decides whether they can connect, and RBAC what they may do.

The user then runs:

```sh
netbird up                                            # log in with Acme SSO
netbird kubernetes write-kubeconfig prod-example-com
kubectl auth whoami
```

`whoami` lists the groups from the upstream Keycloak as Kubernetes groups.

## Check it works

Go through these in order. The first one that fails shows where the problem is:

1. Login: in a private browser window open
   `https://auth.example.com/auth/realms/example/account/` and pick
   `Acme SSO`. Upstream credentials must land you in the account console.
   (The same button appears on the device-flow verification page `netbird up`
   opens.)
2. Attribute: local admin console > **Users** > the federated user >
   **Attributes** tab shows `idp-groups` with the upstream groups.
3. Claim: **Clients** > `netbird-client` > **Client scopes > Evaluate**,
   select the user. The generated access token contains
   `"idp_groups": ["sre", ...]`.
4. NetBird: after the user logs into NetBird once, the groups
   appear under **Groups** in the dashboard.
5. Kubernetes: `kubectl auth whoami` through the proxy kubeconfig shows
   them.

## Troubleshooting

### "Unexpected error when authenticating with identity provider"

The local Keycloak shows this after a correct upstream login. The login events (local realm > **Events**, look for
`IDENTITY_PROVIDER_LOGIN_ERROR` or `identity_provider_login_failure`) rarely say more. The usual causes, the most likely
one first:

1. The issuer is different, almost always by a slash at the end. Compare it as in step 2.
2. A mapper is broken. Often it's a regular expression like `{One,Two,Three}`, which fails with
   `PatternSyntaxException: Illegal repetition`. Write `(One|Two|Three)`. Delete mappers you don't use.
3. The secret or the redirect URI is wrong. Look at the events of the upstream realm too, a failed exchange of the
   code shows up there.

### Login works, but the attribute `idp-groups` is empty

The attribute isn't declared (step 3), or the upstream token has no `groups` claim (step 1, point 6).

### The attribute is set, but the token has no `idp_groups`

The scope `idp-groups` isn't a default scope of `netbird-client`, or its mapper isn't "Multivalued". Look at the token
with "Evaluate", as in point 3 of the checks.

### Group changes don't arrive

The sync mode isn't `Force`, on the provider and in the mapper. Or the user hasn't logged in again: groups are copied at
login, never in the background.

### Local users can't log in to NetBird any more

**JWT allow groups** is set. Clear it, see step 6.

### `peer is already registered by a different User or a Setup Key`

The login works. NetBird still knows the machine from an earlier login or a setup key. Delete the peer in the dashboard
and run `netbird up` again.

## References

* [Keycloak server administration: identity brokering](https://www.keycloak.org/docs/latest/server_admin/#_identity_broker)
* [NetBird self-hosted identity providers: Keycloak](https://docs.netbird.io/selfhosted/identity-providers)
