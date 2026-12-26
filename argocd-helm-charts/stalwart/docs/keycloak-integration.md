# Keycloak integration

Stalwart signs users in through Keycloak with an OIDC directory. The WebUI (`/admin` and `/account`) uses a
**public** Keycloak client. Keycloak has no Client ID Metadata Document support, so Stalwart uses a static client ID,
`oidc.webuiClientId`. The default is `stalwart-webui`.

## Client

1. In Clients → Create client, set Client ID to `stalwart-webui`.
2. Under **Capability config**:
   - Set **Client authentication** to off.
   - Select only **Standard flow**.
   - Turn **Require PKCE** on, and set **PKCE Method** to `S256`.

   <img src="../static/keycloak-capability-config.png" alt="Capability config: client authentication off, standard flow only, PKCE required with S256" width="560" height="451">

3. Under **Access settings**:
   - Set **Valid redirect URIs** to `https://<host>/admin/oauth/callback` and
     `https://<host>/account/oauth/callback` for each host in `stalwart.ingress.hosts`.
   - Set **Valid post logout redirect URIs** to `https://<host>/admin/login` and `https://<host>/account/login`
     for the same hosts. Without them, Keycloak answers "Invalid redirect uri" when a user signs out.
   - Set **Web origins** to `+`. Keycloak then allows the origins of the valid redirect URIs.

   <img src="../static/keycloak-access-settings.png" alt="Access settings: the two callback URIs on mail.example.com, and web origins +" width="640" height="357">

## Audience mapper

Stalwart rejects tokens whose `aud` does not match `oidc.acceptedAudiences`. The chart always adds
`oidc.webuiClientId` to that list.

In Client scopes, open `stalwart-webui-dedicated` → Add mapper → By configuration → **Audience**:

- Set Included Client Audience to `stalwart-webui`.
- Turn **Add to access token** on.

<img src="../static/keycloak-audience-mapper.png" alt="Audience mapper: included client audience stalwart-webui, add to access token on" width="400" height="647">

## Full-access scope

The WebUI requests the scope `urn:stalwart:oauth:scope:full`. Without it, Keycloak rejects the login with
`Invalid scopes: openid email urn:stalwart:oauth:scope:full`.

1. In Client scopes → Create client scope:
   - Set Name to `urn:stalwart:oauth:scope:full` (exactly).
   - Set Type to None, and Protocol to OpenID Connect.
   - Turn **Include in token scope** on.
2. On the `stalwart-webui` client, add the scope as an **Optional** client scope.

Keep this scope on `stalwart-webui` only. Never make it a realm default. A token with this scope gets the account's
full permissions. For an administrator, this includes managing the server.

## Groups

This step is optional. Add a **Group Membership** mapper with token claim `groups`, and turn Full group path off.
Then set `oidc.claimGroups: groups`.

## Other clients

A webmail such as Bulwark can sign in through its own Keycloak client, and send that token to Stalwart. In that case,
add the client ID of that client to `oidc.acceptedAudiences`, and set `oidc.unscopedTokens`:

```yaml
oidc:
  acceptedAudiences:
    - bulwark
  unscopedTokens: interoperable
```

Stalwart refuses a token that has none of its scopes, and Bulwark asks Keycloak for `openid email profile` by default.
With `interoperable`, such a token gets mail, contacts, calendars and files only.

That client needs its own audience mapper. Do not give it the full-access scope. For Bulwark, see
[Keycloak integration](../../bulwark-mail/docs/keycloak-integration.md) in the bulwark-mail chart.

## Accounts

Stalwart takes the account name from the claim in `oidc.claimUsername`. The default is `preferred_username`. If the
name has no `@`, Stalwart adds `@` and `oidc.usernameDomain`: `john` becomes `john@example.com`. If
`oidc.usernameDomain` is empty, Stalwart uses the `email` claim. The domain of the account name must be in `domains`,
as a name or as an alias. If it is not, the login fails.

A domain can have aliases. With these values, `john` has one mailbox for `john@example.com`, `john@example.org`
and `john@example.net`, and can send from each address. Every alias domain needs its own MX record that points at
`hostname`.

```yaml
domains:
  - name: example.com
    aliases: [example.org, example.net]
oidc:
  usernameDomain: example.com
```

Accounts are created on the first Keycloak login. Mail for an address that has never logged in is rejected until the
account exists. Pre-create mailboxes with `plan.extra`, using `Account` upserts.

Mail apps such as Thunderbird and phones cannot get Keycloak tokens themselves. Users sign in to
`https://<host>/account` through Keycloak, and create an **app password** for IMAP and SMTP.
`<host>` is a host in `stalwart.ingress.hosts`.
