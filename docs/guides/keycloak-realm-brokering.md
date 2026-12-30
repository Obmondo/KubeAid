# One login realm for many tenant realms

Use this if you have one Keycloak realm per customer (tenant), and an application that all of them should log in to, such
as a support chat. Most applications accept only one OIDC issuer, so you can't connect them to twenty realms.

One realm, the hub, has the client of the application, and every tenant realm is an identity provider in the hub. A user
types an email address on the hub's login page. Keycloak looks up which tenant has the email domain, sends the user to
that realm to log in, and gets them back with an account in the hub. The application only knows the hub.

Users keep their one password in the tenant realm. For a new tenant you add an entry in the hub, and change nothing in
the application.

For one other Keycloak whose groups should give access to a cluster, see
[Keycloak-to-Keycloak login with groups](../../argocd-helm-charts/keycloakx/doc/keycloak-to-keycloak-idp.md).

You need the [`keycloakx`](../../argocd-helm-charts/keycloakx/README.md) chart with Keycloak 26.8 or newer, and
administrator access to the hub and the tenant realms. In older 26 versions, the switch for routing by domain is on the
identity provider link instead of on the domain.

## How a login works

```mermaid
sequenceDiagram
  participant B as Browser
  participant A as Application
  participant H as Hub realm
  participant T as Tenant realm
  B->>A: Open the application
  A-->>B: Go to the hub
  B->>H: Email address
  Note over H: Domain, organization,<br/>identity provider
  H-->>B: Go to the tenant realm
  B->>T: Password and second factor
  T-->>B: Back to the hub with a code
  B->>H: Code
  H->>T: Exchange the code for tokens
  Note over H: Link or create the hub user
  H-->>B: Back to the application with a code
  B->>A: Code
  A->>H: Exchange the code, read userinfo
```

It uses three features of Keycloak:

- An identity provider of type `Keycloak OpenID Connect` in the hub, one per tenant
  realm. A realm on the same server works like a remote Keycloak.
- Organizations in the hub, one per tenant, each owning the tenant's email
  domains and linked to that tenant's identity provider. With domain routing and
  **Auto redirect** on, the identity-first login page sends a matching email straight
  to the tenant realm without showing a password form.
- Identity provider mappers that copy the attributes the application needs from
  the tenant's token onto the hub user.

The examples copy one user attribute from tenant to hub, `app_user_id`. It's the user's number in the system that creates
the users in the tenant realms. It must be a positive integer, unique across all tenants, and never change.

> [!CAUTION]
> The application recognises an account by this number. A user who can edit it can take over someone else's account. In
> every tenant realm and in the hub, declare the attribute under **Realm settings > User profile** and let only
> administrators edit it. The administrators of a tenant realm can still set any number for their users, so only connect
> realms whose administrators you trust with every account in the application.

`<host>` is the Keycloak base URL, for example
`https://auth.example.com/auth`. Drop `/auth` if the chart runs without
`KC_HTTP_RELATIVE_PATH`.

## Step 1: Prepare the hub realm

The hub is usually the realm the application already logs in against. It needs these realm settings:

1. **Realm settings > General**: switch **Organizations** on.
2. **Realm settings > User profile > Create attribute**: name `app_user_id`, and
   only administrators may view and edit it. Keycloak 24 and later drop attributes
   that aren't declared here. Don't set **Unmanaged Attributes** to **Enabled** instead,
   because users could then edit the number themselves.
3. **Realm settings > Login**: **User registration** and **Forgot password** off.
   Nobody should get a local password in the hub; the only users here are the
   shadow accounts Keycloak creates on first brokered login.
4. **Realm settings > Email**: your mail server. The hub sends an email to users whose address isn't verified in the
   tenant, and to users who [already have a hub account](#users-who-already-have-a-hub-account).

**Save**.

## Step 2: Create a broker client in each tenant realm

The hub authenticates to a tenant realm like any OIDC relying party, so the tenant
needs a confidential client whose redirect URI is the hub's broker endpoint. The
alias in that URI is whatever the identity provider will be called in step 3; using
the tenant realm's own name keeps it obvious.

In the tenant realm:

1. **Clients > Create client**.
   - Client ID: `hub-broker`
   - Name: `Login via <hub realm>`
   - **Next**. **Client authentication** on, **Standard flow** on, **Direct access
     grants** off, **Implicit flow** off.
   - **Next**. **Valid redirect URIs**:
     `<host>/realms/<hub realm>/broker/<tenant realm>/endpoint`
   - **Save**.
2. **Credentials** tab: copy the **Client secret** for step 3.
3. **Client scopes** tab > `hub-broker-dedicated` >
   **Add mapper > By configuration > User Attribute**:
   - Name: `mattermost id`
   - User Attribute: `app_user_id`
   - Token Claim Name: `mattermost_id`
   - Claim JSON Type: String
   - **Add to ID token** on, **Add to access token** on, **Add to userinfo** on
   - **Save**.

The mapper sends the attribute to the hub. Username, email and name need no mapper,
they are in Keycloak's standard claims from the built-in `profile`
and `email` scopes.

## Step 3: Add the tenant as an identity provider in the hub

In the hub realm:

1. **Identity providers > Add provider > Keycloak OpenID Connect**.
   - Alias: the tenant realm name
   - Display name: the tenant realm name
   - Discovery endpoint:
     `<host>/realms/<tenant realm>/.well-known/openid-configuration`
     The endpoint fields fill themselves in.
   - Client ID: `hub-broker`
   - Client Secret: the one copied in step 2
   - **Add**.
2. On the provider's **Settings** tab, in the **OpenID Connect settings** section,
   expand the collapsed **Advanced** link at its bottom and switch **Pass
   login_hint** on. The email the user typed on the hub's page is then prefilled on
   the tenant's login page instead of being asked twice.
3. Scroll to the **Advanced settings** section:
   - **Trust Email** on. The brokered email counts as verified when the tenant's
     token says so, and by default when it carries no `email_verified` claim.
     Without it the hub asks every new user to verify an address the tenant
     has verified. In the tenant realm, switch **Email verified** on for the users whose
     address you know is right. The others get an email from the hub at the first login. If the
     hub has no mail server, they see "Failed to send email" and can't log in.
   - **Hide on login page** on. Organizations do the routing, and a visible button
     per tenant would show your customer list to every visitor.
   - Sync mode: "Force", so a name changed in the tenant realm shows up in the
     hub on the next login.
   - **Save**.
4. **Mappers** tab > **Add mapper**:
   - Name: `mattermost id`
   - Sync mode override: "Import"
   - Mapper type: "Attribute Importer"
   - Claim: `mattermost_id`
   - User Attribute Name: `app_user_id`
   - **Save**.

The importer uses "Import" instead of the provider's sync mode on purpose: it runs
only when the hub creates the shadow user, never on a later login. A hub user who
already carried the attribute before brokering (a local account that gets linked)
keeps it, so the application never sees the id change. A shadow user from before
the importer never gets the attribute. Delete it, and the next login creates it again.

The hub's first-login flow keeps its defaults. "Create User If Unique" creates the
shadow account when the email is new to the hub.

### Users who already have a hub account

The hub shows its own password form to every user who has a password there, and doesn't send them to the tenant realm.
So after step 4, do this in the hub under **Users** for each of them:

1. Open the user's **Identity provider links** tab, click **Link account** next to the tenant's provider, and enter the
   user's ID and username from the tenant realm.
2. On the **Credentials** tab, delete the password.

You can leave out the first step if the hub has a mail server. The user then chooses "Add to existing account" at the
next login, and confirms it with a link in an email.

## Step 4: Create an organization per tenant

Organizations give the hub a lookup table from email domain to identity provider.
Each tenant gets one organization with its domains; a domain can belong to only one
organization in a realm.

In the hub realm:

1. **Organizations > Create organization**.
   - Name: the tenant's name
   - Alias: the tenant realm name (lowercase, URL-safe, cannot be changed later)
   - Domains: the tenant's email domain, Enter after each one
   - **Save**.
2. **Identity providers** tab > **Link identity provider** > pick the alias from
   step 3. Leave the membership type at its default. **Save**.
3. **Domains** tab > click the domain > **Identity provider**: that alias,
   **Auto redirect** on. **Save**.

With that, a user who types `anyone@<tenant domain>` on the hub's login page is
sent to the tenant realm without seeing a password form. Leave **Auto redirect** off
and the user instead gets the provider offered as a choice, which is only useful
while the tenant still has local hub accounts.

After a brokered login the user is added to the organization automatically, but
only when the email domain the tenant returned matches one of the organization's
domains (Keycloak calls this the domain gate). If the organization has a domain, a user
with an address from another domain can't log in through its provider.

Shared mailbox domains such as `gmail.com` can't be routed. If a tenant's staff use
personal addresses, don't create an organization for it. Give them a login link to the
application that adds `kc_idp_hint=<alias>` to the hub's login URL.

The identity-first login page tells a visitor whether a domain is known to the
realm. This belongs to the feature and was reported as CVE-2026-4633. Keep Keycloak up to
date, and don't use secret tenant names as aliases, because they show up in URLs.

## Step 5: Connect the application

If the hub is the realm the application already used, nothing changes in the
application at all: client id, secret, callback URLs and endpoints all stay. If the
hub is new, the realm in the issuer URL is the only thing to swap.

### Mattermost Team Edition

Team Edition has no generic OIDC login; its free SSO is the GitLab connector, which
is plain OAuth 2 with three endpoints and a userinfo call. Keycloak serves that fine
once the hub's client answers userinfo the way the connector expects.

```yaml
mattermostEnv:
  - name: MM_GITLABSETTINGS_ENABLE
    value: "true"
  - name: MM_GITLABSETTINGS_ID
    value: "mattermost"
  - name: MM_GITLABSETTINGS_SECRET
    valueFrom:
      secretKeyRef:
        name: mattermost-gitlab-secret
        key: gitlab-secret
  - name: MM_GITLABSETTINGS_AUTHENDPOINT
    value: "https://auth.example.com/auth/realms/customers/protocol/openid-connect/auth"
  - name: MM_GITLABSETTINGS_TOKENENDPOINT
    value: "https://auth.example.com/auth/realms/customers/protocol/openid-connect/token"
  - name: MM_GITLABSETTINGS_USERAPIENDPOINT
    value: "https://auth.example.com/auth/realms/customers/protocol/openid-connect/userinfo"
```

#### The `openid` scope

`MM_GITLABSETTINGS_SCOPE` is missing on purpose. The GitLab connector sends no `scope` parameter unless one is
configured, so Keycloak issues a token without `openid`, and its userinfo endpoint
refuses that token with a bodiless 403 (Mattermost logs "Received invalid response
from OAuth service provider" with an empty `response_body`). Setting the scope does
not help: Team Edition reroutes any GitLab scope containing `openid` to the OpenID
provider it does not ship, and the login fails with "Gitlab SSO through OAuth 2.0
not available on this server". The way out is to let Keycloak put `openid` on the
token by itself. In the hub realm:

1. **Client scopes > Create client scope**: **Name** `openid`, **Type**
   **Default**, **Protocol** OpenID Connect, **Include in token scope** on, **Display
   on consent screen** off. **Save**. No mappers.
2. **Clients** > the Mattermost client > **Client scopes** tab >
   **Add client scope** > `openid` > **Add** as **Default**.

Keycloak builds the token's scope claim from client scope names, so userinfo then
passes without the connector asking for anything.

#### The userinfo fields

The connector decodes userinfo into a struct with `id`,
`username`, `login`, `email` and `name`, rejects an `id` of `0` or an empty email,
and stores the decimal `id` as the account's `AuthData`. Keycloak's own subject is
a UUID and its default username claim is `preferred_username`, so the client needs
its own mappers. On the Mattermost client, **Client scopes** tab > the client's
dedicated scope > **Add mapper > By configuration**, five times, each with
**Add to userinfo** on:

| Name | Mapper type | Source | Token Claim Name | Claim JSON Type |
| --- | --- | --- | --- | --- |
| `mattermost-id` | User Attribute | `app_user_id` | `id` | long |
| `mattermost-username` | User Property | `username` | `username` | String |
| `mattermost-login` | User Property | `username` | `login` | String |
| `mattermost-email` | User Property | `email` | `email` | String |
| `mattermost-name` | User's full name | | `name` | |

`long` on the id mapper is what makes it a bare number; as String it arrives in
quotes and the connector fails to unmarshal it.

#### Where the id comes from

Take the number from the system that creates the tenant users, and write it to the
Keycloak user when it's created (`app_user_id` here). A user created by hand in a
tenant realm has no number and can't log in to Mattermost. Never change the number
once a user has logged in: Mattermost matches accounts on that number, not on email,
and a changed number means "an account with that email already exists" at the
next login.

#### Check it without logging in

**Clients** > the Mattermost client >
**Client scopes > Evaluate** sub-tab, leave the scope parameter empty, pick a user who
has logged in through the hub, open **Generated user info**. It should show `id` as
a bare number next to `username`, `login`, `email` and `name`. **Generated access
token** should list `openid` in its `scope`.

`username` in userinfo becomes the Mattermost username, `email` the email, and
`name` is split on the first space into first and last name. Tenant realms whose
usernames are email addresses yield Mattermost usernames with the `@` replaced; a
"Username Template Importer" mapper on the identity provider can derive something
nicer from the email's local part.

## Adding a tenant later

Repeat steps 2, 3 and 4. For many tenants, script them with `kcadm.sh` or the admin
REST API. Let the script check whether each object exists before it creates it, so you can run it again.

## Sources

- Keycloak Server Administration Guide, [identity brokering](https://www.keycloak.org/docs/latest/server_admin/#_identity_broker)
  and [managing organizations](https://www.keycloak.org/docs/latest/server_admin/#_managing_organizations)
  (26.8: domain routing replaces the per-provider email-domain setting).
- Keycloak Admin REST API, [OrganizationDomainRepresentation and identity-provider link endpoints](https://www.keycloak.org/docs-api/latest/rest-api/index.html).
- Keycloak forum, [federated identity from another realm of the same server](https://forum.keycloak.org/t/federated-identity-from-another-realm-of-the-same-server/5660).
- Mattermost server, [GitLab OAuth provider source](https://github.com/mattermost/mattermost/blob/master/server/channels/app/oauthproviders/gitlab/gitlab.go)
  and [GitLab SSO docs](https://docs.mattermost.com/administration-guide/onboard/sso-gitlab.html).
- Ashish Jaiswal, [How to make Mattermost Team Edition work with Keycloak 20 and above](https://ashish1099.me/posts/mattermost-team-edition-keycloak-openid-scope-catch22/)
  (the `openid` client scope workaround and the five userinfo mappers).
- Keycloak issue [#52676](https://github.com/keycloak/keycloak/issues/52676), CVE-2026-4633,
  identity-first login domain enumeration.
