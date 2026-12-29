# Use Keycloak logins for kubectl

KubeAid clusters with NetBird don't need this page. There, people log in to NetBird with Keycloak and get their
kubeconfig from `netbird kubernetes write-kubeconfig <cluster>`. See
[Log in with another Keycloak](keycloak-to-keycloak-idp.md#step-7-kubernetes-access-through-the-clusterproxy) for how
groups become permissions.

Use this page if the API server itself should accept Keycloak logins. You need administrator access to the realm, and to
the API server's configuration on every control-plane node.

The examples use the realm `<realm>` on `https://keycloak.example.com`.

## Setup the Kubernetes client in Keycloak

1. Log in to the admin console with your personal account and choose the realm. Don't use `master`.
2. Go to **Clients > Create client**. Choose the type **OpenID Connect** and the client ID `kubernetes`.
3. Leave **Client authentication** off. The login runs on people's laptops, where a secret can't be kept. Leave
   **Standard flow** on and turn the others off.
4. Under **Valid redirect URIs**, add `http://localhost:8000` and `http://localhost:18000`, and save.
5. Put the groups in the token. Open the client's **Client scopes** tab > `kubernetes-dedicated` >
   **Add mapper > By configuration > Group Membership**:

   | Setting | Value |
   | --- | --- |
   | Name | `groups` |
   | Token Claim Name | `groups` |
   | Full group path | off |
   | Add to ID token | on |

6. Create a group under **Groups**, for example `sre`. Add people under **Users** > the user >
   **Groups > Join Group**.

## Configure the API server

Add these flags to `kube-apiserver` on every control-plane node:

```text
--oidc-issuer-url=https://keycloak.example.com/auth/realms/<realm>
--oidc-client-id=kubernetes
--oidc-groups-claim=groups
```

A mistake here can stop the API server. Change one node, wait until it's back, and then do the next. The issuer must be
exactly the `issuer` in the realm's `.well-known/openid-configuration`.

## Create Keycloak group based cluster RBAC authorization

Give the group a role. `view` can read most things, `cluster-admin` can do everything:

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: sre-admin
subjects:
  - kind: Group
    name: sre
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: cluster-admin
  apiGroup: rbac.authorization.k8s.io
```

To give a role to one person instead, use a subject of `kind: User`. With the flags above, the name is the issuer URL,
`#` and the user's ID in Keycloak: `https://keycloak.example.com/auth/realms/<realm>#<user-id>`.

## Setup the client side

Each person does this once.

1. Install [krew](https://krew.sigs.k8s.io/docs/user-guide/setup/install/), the plugin manager of `kubectl`, and then
   the [oidc-login](https://github.com/int128/kubelogin) plugin:

   ```sh
   kubectl krew install oidc-login
   ```

2. Test the login. A browser opens, and the command prints the token's content. `groups` must be in it:

   ```sh
   kubectl oidc-login setup \
     --oidc-issuer-url=https://keycloak.example.com/auth/realms/<realm> \
     --oidc-client-id=kubernetes
   ```

3. Add the user to the kubeconfig:

   ```sh
   kubectl config set-credentials oidc \
     --exec-interactive-mode=Never \
     --exec-api-version=client.authentication.k8s.io/v1 \
     --exec-command=kubectl \
     --exec-arg=oidc-login \
     --exec-arg=get-token \
     --exec-arg=--oidc-issuer-url=https://keycloak.example.com/auth/realms/<realm> \
     --exec-arg=--oidc-client-id=kubernetes
   ```

4. Try it, and then make it the user of the current context:

   ```sh
   kubectl --user=oidc auth whoami
   kubectl config set-context --current --user=oidc
   ```

`whoami` lists the groups. If one is missing, [delete the cached token](operations-maintenance.md#kubectl-keeps-using-an-old-token)
and log in again.
