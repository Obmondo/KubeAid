# Grafana login with Keycloak

This lets your team log in to Grafana with Keycloak and maps Keycloak roles to Grafana's `Admin`, `Editor` and `Viewer`.
You need a Keycloak realm, admin access to it, and a public host name for Grafana.

## Integrate Keycloak with Grafana

### 1. Create the client

In your realm, create an OpenID Connect client with the client ID `grafana`.

![Keycloak's Create client page with the client ID set to grafana](./img/create-client1.png)

Turn on **Client authentication** and keep **Standard flow**.

![The Capability config step with Client authentication turned on](./img/create-client2.png)

Set these URLs, with your own host name:

| Field | Value |
| --- | --- |
| Valid redirect URIs | `https://grafana.example.com/login/generic_oauth` |
| Valid post logout redirect URIs | `https://grafana.example.com/login` |

Copy the secret from the client's **Credentials** tab.

![The Credentials tab with the client secret](./img/create-secret.png)

### 2. Create the roles

On the client's **Roles** tab, create `Admin` and `Editor`. The names are case-sensitive.

![Creating a client role](./img/create-role.png)

![The client's list of roles](./img/all-roles.png)

You can also create `Viewer`, but it isn't needed: anyone who can log in to the realm and has neither of the other roles
becomes a Viewer.

### 3. Put the roles in the token

Open **Client scopes**, then `grafana-dedicated`, and choose **Configure a new mapper**.

![Adding a mapper to the grafana-dedicated scope](./img/add-mapper.png)

Pick **User Client Role**.

![The list of mapper types](./img/new-mapper.png)

Set the client ID to `grafana` and the token claim name to `roles`, and add it to the ID token, access token and userinfo.

![The mapper settings](./img/mapper-config.png)

### 4. Give users a role

In the user's **Role mapping** tab, assign the roles. Filter by clients to find the ones that belong to `grafana`.

![Assigning a client role to a user](./img/roles.png)

### 5. Seal the client secret

```sh
mkdir -p k8s/<cluster-name>/sealed-secrets/monitoring
kubectl create secret generic kube-prometheus-stack-grafana --namespace monitoring \
  --from-literal=grafana-keycloak-secret='<client-secret>' --dry-run=client -o yaml |
  kubeseal --controller-namespace sealed-secrets --controller-name sealed-secrets-controller \
    --format yaml > k8s/<cluster-name>/sealed-secrets/monitoring/kube-prometheus-stack-grafana.yaml
```

Commit it, and wait until the `secrets` app in Argo CD has applied it. Grafana doesn't start without this Secret.

### 6. Turn it on

In the cluster's vars file. ClusterAid already wrote `grafana_root_url` and `grafana_keycloak_enable` there, so change
those two lines and add the others:

```jsonnet
grafana_root_url: 'https://grafana.example.com',
grafana_ingress_host: 'grafana.example.com',
grafana_ingress_annotations: { 'cert-manager.io/cluster-issuer': 'letsencrypt-prod' },
grafana_keycloak_enable: true,
grafana_keycloak_url: 'https://keycloak.example.com',
grafana_keycloak_realm: '<your-realm>',
```

`letsencrypt-prod` is ClusterAid's issuer. Without the line, the build uses `letsencrypt`.

The build adds `/auth/realms/<your-realm>` to `grafana_keycloak_url`, so Keycloak must serve under `/auth`, as the
[keycloakx chart](../../argocd-helm-charts/keycloakx/README.md) does by default. If your client ID or Secret has another
name, set `grafana_keycloak_client_id` or `grafana_keycloak_secretref: { name: '...', key: '...' }`.

[Build and sync](../../docs/kubeaid/prometheus-configuration.md#build-the-manifests), then open Grafana and choose
**Sign in with Keycloak**.

With Keycloak on, Grafana creates no local `admin` user. The way in is a Keycloak user with the `Admin` role.

## Troubleshooting

### Everyone is a Viewer

Grafana found no `Admin` or `Editor` in the token's `roles` claim. Check the mapper's claim name, the spelling of the
roles, and that you assigned roles of the `grafana` client and not realm roles.

### Login fails with a timeout

```text
lvl=eror msg=login.OAuthLogin(NewTransportWithCode) error="Post \"https://keycloak.example.com/auth/realms/devops/protocol/openid-connect/token\": dial tcp 10.2.43.194:443: connect: connection timed out"
```

The browser reaches Keycloak but the Grafana pod doesn't. Check that the host name resolves inside the cluster to an
address the pod can connect to.

### Login fails right after logging out

We have seen the first login after a logout fail now and then, and the second one work. To clear it, end the user's
sessions in Keycloak, or delete the cookies of both sites, and log in again in a new browser window.

## References

- [Grafana documentation on Keycloak](https://grafana.com/docs/grafana/latest/setup-grafana/configure-security/configure-authentication/keycloak/)
