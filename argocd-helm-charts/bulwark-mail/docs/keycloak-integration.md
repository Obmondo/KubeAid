# Keycloak integration

Bulwark signs users in through a **public** Keycloak client with PKCE. A public client needs no client secret.
Stalwart must also accept the tokens of this client. See [Stalwart](#stalwart).

## Client

1. In Clients → Create client, set Client ID to `bulwark`. Set the same value in `config.oauth.clientId`.
2. Under **Capability config**:
   - Set **Client authentication** to off.
   - Select only **Standard flow**.
   - Turn **Require PKCE** on, and set **PKCE Method** to `S256`.

   <img src="../static/keycloak-capability-config.png" alt="Capability config: client authentication off, standard flow only, PKCE required with S256" width="560" height="451">

3. Under **Access settings**:
   - Set **Valid redirect URIs** to `https://webmail.example.com/*`. The Bulwark documentation does not give the
     callback path, so this allows all paths on the webmail host.
   - Set **Web origins** to `+`.

## Audience mapper

In Client scopes, open `bulwark-dedicated` → Add mapper → By configuration → **Audience**:

- Set Included Client Audience to `bulwark`.
- Turn **Add to access token** on.

<img src="../static/keycloak-audience-mapper.png" alt="Audience mapper: included client audience bulwark, add to access token on" width="400" height="593">

## Stalwart

Stalwart rejects tokens whose `aud` does not match its accepted audiences. It also rejects tokens that have none of its
scopes, and Bulwark asks Keycloak for `openid email profile` by default. In the values of the stalwart chart, add the
client ID to `oidc.acceptedAudiences`, and set `oidc.unscopedTokens: interoperable`:

```yaml
oidc:
  acceptedAudiences:
    - bulwark
  unscopedTokens: interoperable
```

Do not add the scope `urn:stalwart:oauth:scope:full` to this client. A token with this scope gets the account's full
permissions. For an administrator, this includes managing the server. See
[Keycloak integration](../../stalwart/docs/keycloak-integration.md) in the stalwart chart.
