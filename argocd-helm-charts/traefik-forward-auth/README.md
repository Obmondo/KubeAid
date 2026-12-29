# Traefik Forward Auth

Puts a login in front of web applications that don't have one. Traefik asks
[traefik-forward-auth](https://github.com/mesosphere/traefik-forward-auth) about each request. It sends the user to an
OIDC provider such as Keycloak to log in, and can check Kubernetes RBAC rules to decide which URLs a user may open.

KubeAid adds the Traefik middleware that an Ingress refers to.

## Install

Install it in the namespace `traefik`. The name of the middleware in the examples below contains that namespace.

1. In Keycloak, create a client named `traefik-forward-auth` with **Client authentication** on. The redirect URI of each
   protected application is `https://<host>/_oauth`.

   It also needs a client scope `groups`. traefik-forward-auth always asks for it, and Keycloak answers `invalid_scope`
   if it doesn't exist. Create it under **Client scopes** if your realm has none, with the mapper **Group Membership**:
   **Token Claim Name** `groups`, **Full group path** off, **Add to ID token** on. Then add it to the client, under
   **Client scopes > Add client scope**, as **Default**.

2. Store the client secret as a Sealed Secret:

   ```sh
   kubectl create secret generic traefik-forward-auth-keycloak --namespace traefik \
     --dry-run=client --from-literal=client-secret=<client-secret> -o yaml \
     | kubeseal --controller-name sealed-secrets-controller --controller-namespace sealed-secrets -o yaml \
     > traefik-forward-auth-keycloak.yaml
   ```

3. Add the Application as described in [adding an application](../Readme.md), with these values:

   ```yaml
   traefik-forward-auth:
     traefikForwardAuth:
       oidcUri: https://keycloak.example.com/auth/realms/<realm>
       clientId: traefik-forward-auth
       clientSecret:
         valueFrom:
           secretKeyRef:
             name: traefik-forward-auth-keycloak
             key: client-secret
   ```

4. Add the middleware to the Ingress of the application:

   ```yaml
   metadata:
     annotations:
       traefik.ingress.kubernetes.io/router.middlewares: traefik-traefik-forward-auth@kubernetescrd
   ```

Every user of the realm can now log in and open the application. To limit that, turn on RBAC.

## Allow only some users

Turn on RBAC in the values:

```yaml
traefik-forward-auth:
  traefikForwardAuth:
    enableRBAC: true
  env:
    GROUP_CLAIM_PREFIX: ""
    ENABLE_V3_URL_PATTERN_MATCHING: "true"
    AUTHZ_PASS_THROUGH: "/healthz,/public"
```

- `GROUP_CLAIM_PREFIX` is put in front of the group names from the token. The default is `oidc:`, which turns the group
  `sre` into `oidc:sre` in the bindings below.
- `ENABLE_V3_URL_PATTERN_MATCHING` allows rules on the whole URL, as regular expressions that start with `~`.
- `AUTHZ_PASS_THROUGH` lists paths that skip the RBAC check.

Then say who may open what, with a ClusterRole and a ClusterRoleBinding. A group is a group from the token, and a user
is an email address:

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: grafana-web
rules:
  - nonResourceURLs:
      - ~^https?://grafana\.example\.com/
    verbs:
      - get
      - post
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: grafana-web
subjects:
  - kind: Group
    name: sre
    apiGroup: rbac.authorization.k8s.io
  - kind: User
    name: jane@example.com
    apiGroup: rbac.authorization.k8s.io
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: grafana-web
```

The verb is the HTTP method, or `*` for all. Without `ENABLE_V3_URL_PATTERN_MATCHING`, a rule is a path such as
`/dashboard`, for every host.

[examples/values.yaml](./examples/values.yaml) has a full values file.

## Troubleshooting

A user who is logged in but not allowed gets `401 Not Authorized`. The reason is in the log at level `info`, but the
default level is `warn`. Raise it:

```yaml
traefik-forward-auth:
  traefikForwardAuth:
    logLevel: info
```

```sh
kubectl -n traefik logs deploy/traefik-forward-auth
```
