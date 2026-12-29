# Realms, users and login rules in Keycloak

The examples use `https://keycloak.example.com` and a realm `<realm>`.

## First login

1. Open `https://keycloak.example.com/auth/admin/` and log in as `admin`. The password is in the Secret:

   ```sh
   kubectl -n keycloakx get secret keycloak-admin -o jsonpath='{.data.KEYCLOAK_PASSWORD}' | base64 -d
   ```

2. Create a personal administrator, as [below](#add-an-administrator), and use it from now on.

3. Create a realm for your users: go to **Manage realms > Create realm** and choose a name without spaces. Skip this if
   ClusterAid already made one.

Keep the `master` realm for administrators of Keycloak. An `admin` there can change every realm.

## Add a user

1. Choose your realm, go to **Users > Add user**, and enter username, email and name.
2. Under **Credentials**, set a password with **Temporary** on. The user has to change it on the first login.
3. Under **Groups > Join Group**, add the groups that give the access they need.

People who come from [another identity provider](idp-integrations.md) don't need step 1 and 2. Their account is created
when they first log in, for example on `https://keycloak.example.com/auth/realms/<realm>/account/`. Then add the groups.

## Add an administrator

1. Choose the realm `master`, and add a user as above.
2. Under **Role mapping > Assign role**, choose the realm role `admin`.
3. Have the person set up a second factor on the first login.

## Send people directly to one provider

If nearly everyone logs in through Google, skip Keycloak's own page:

1. Go to **Authentication > Flows > browser**.
2. Open the settings (gear) of **Identity Provider Redirector**.
3. Set **Alias** to any name and **Default Identity Provider** to the alias of the provider, for example `google`.

People with a local password then don't see a form for it any more. The `master` realm isn't affected.

## Use another login flow for one client

For example, if Argo CD should still show the page with all choices:

1. Go to **Authentication > Flows > browser > Duplicate**, and choose a name.
2. In the copy, make sure **Identity Provider Redirector** has no default provider.
3. Go to **Clients** > the client > **Advanced > Authentication flow overrides**, and choose the copy as
   **Browser Flow**.

## Require a YubiKey or another second factor

> [!WARNING]
> From step 5 on, everybody who logs in to the realm with a password needs a security key. Keycloak has them register it
> on their next login, and people without a key can't get in. Codes from an authenticator app no longer work, so people
> who use one register a key too. Keep a second browser logged in as administrator until you've tested it.

1. In your realm, go to **Authentication > Flows**, and duplicate the "browser" flow.
2. In the copy, set **Browser - Conditional 2FA** to **Required**. In realms from before Keycloak 26.3, it's called
   **Browser - Conditional OTP** and has no **WebAuthn Authenticator** yet. Add it there with **+ > Add execution**.
3. Below it, set **OTP Form** to **Disabled** and **WebAuthn Authenticator** to **Required**. Don't use **Alternative**
   for them: people without a second factor then only see "Invalid username or password".
4. Under **Required actions**, check that **Webauthn Register** is on. Without it, nobody can register a key.
5. Open the copy again, go to **Action > Bind flow**, choose **Browser flow** and save.
6. Log in as a test user in a private window. Keycloak asks for a new key after the password, and for the same key on
   the next login.

To require an authenticator app instead of a key, swap step 3: **OTP Form** on **Required** and
**WebAuthn Authenticator** on **Disabled**.

To go back, bind the original "browser" flow again.

## Send email

Keycloak needs a mail server to reset passwords and verify addresses.

1. Add an email address to your own administrator account. The test goes there.
2. In the realm, go to **Realm settings > Email**:

   | Setting | Example |
   | --- | --- |
   | From | `keycloak@example.com` |
   | From display name | `Example login` |
   | Host | `smtp.example.com` |
   | Port | `587` |
   | Enable StartTLS | on |
   | Authentication | on, with the username and password of the mail server |

   For Amazon SES, the host is `email-smtp.<region>.amazonaws.com` and the username is the ID of an IAM access key. The
   password is the SES SMTP password made from that key (`ses_smtp_password_v4` in Terraform), not the secret key
   itself.

3. Click **Test connection**, and save if it works.
