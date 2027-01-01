# Log in with another identity provider

Keycloak can send people to a login they already have, such as Google, Microsoft or another Keycloak, and create the
local account on their first login.

For another Keycloak, see [Keycloak-to-Keycloak login with groups](keycloak-to-keycloak-idp.md).

In all cases, the provider needs the redirect URI of your realm. Keycloak shows it when you add the provider:

```text
https://keycloak.example.com/auth/realms/<realm>/broker/<alias>/endpoint
```

Do the steps in the realm of your users, not in `master`.

## Google

1. In the [Google Cloud console](https://console.cloud.google.com/), create a project and set up the OAuth consent
   screen. Choose **Internal** if only people in your Google Workspace may log in.
2. Create an OAuth client of type **Web application**. As redirect URI, use the one above with the alias `google`.
3. In Keycloak, go to **Identity providers > Google** and enter the client ID and the client secret.
4. Set **Hosted Domain** to your domain. Without it, and with an external consent screen, anyone with a Google account
   can create an account in your realm.
5. Turn on **Trust Email** in the advanced settings, and save.

More in [Keycloak's docs](https://www.keycloak.org/docs/latest/server_admin/#_google).

## Microsoft Entra ID (Azure AD)

### In Azure

1. In Microsoft Entra ID, go to **App registrations > New registration**. Choose accounts in your organisation only.
2. On the overview page, copy the **Application (client) ID** and the **Directory (tenant) ID**.
3. Under **Certificates & secrets**, create a client secret and copy its value. Azure shows it only once. It expires,
   and then nobody can log in, so note the date.
4. Under **API permissions**, add the delegated Microsoft Graph permissions `User.Read`, `openid`, `profile` and
   `email`.

### In Keycloak

1. Go to **Identity providers** and choose **OpenID Connect v1.0**:

   ![The list of identity providers with OpenID Connect v1.0 marked](../static/8.png)

2. Choose an alias, for example `entra`. Leave **Use discovery endpoint** on and enter the address with your tenant ID,
   then the client ID and the secret:

   ```text
   https://login.microsoftonline.com/<tenant-id>/v2.0/.well-known/openid-configuration
   ```

   ![The form for a new OpenID Connect provider](../static/9.png)

3. Copy the **Redirect URI** at the top, and click **Add**.
4. Back in Azure, open the app registration and go to **Authentication > Add a platform > Web**. Enter the
   redirect URI and save.

## Check it works

Open `https://keycloak.example.com/auth/realms/<realm>/account/` in a private browser window. The login page has a
button for the provider, and after the login you see your account. The new user is under **Users** in the admin console.

## Map groups of the provider to local groups

This puts people into a group of your realm if they are in a group at the provider. The provider must send the groups in
its token. Entra ID only does that after you add a groups claim under **Token configuration**, and it sends IDs, not
names.

1. Create the group in Keycloak under **Groups**, for example `ArgocdDev`.
2. Go to **Identity providers** > the provider > **Mappers > Add mapper**:

   ![The form for an Advanced Claim to Group mapper](../static/identity_provider_mapper.png)

   - Sync mode override: **Force**, so that changes at the provider arrive with the next login
   - Mapper type: **Advanced Claim to Group**
   - Claims: key `groups`, value the group at the provider. With **Regex Claim Values** on, the value is a regular
     expression.
   - Group: the group from step 1

3. Send the group to the application. Go to **Clients** > the client, for example `argocd` >
   **Client scopes** > `argocd-dedicated` > **Add mapper > By configuration > Group Membership**. Set
   **Token Claim Name** to `groups`, and turn **Full group path** off.
4. Log in again, and look at **Users** > the user > **Groups**.
