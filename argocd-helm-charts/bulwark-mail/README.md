# bulwark-mail

[Bulwark](https://github.com/bulwarkmail/webmail) is a webmail client for JMAP servers such as Stalwart. It is a
Next.js application that listens on port 3000.

This chart wraps the community `bulwark-mail` chart from HelmForge (`https://repo.helmforge.dev`). It also uses
[kubeaid-addons](../kubeaid-addons/docs/redis.md) to create a Redis for Bulwark.

`values.yaml` changes these upstream defaults:

- It runs three Bulwark pods that keep their state in Redis, without a data volume. See [Store](#store).
- It uses the existing Secret `bulwark-mail-runtime` and never generates one. See [Secret](#secret).
- It sets a newer Bulwark image tag than the chart's pin. See [Updating](#updating).
- It turns off the update check, so Bulwark does not check upstream for new releases.

## Secret

Upstream generates a random session secret and keeps it with Helm `lookup`. Argo CD renders without access to the
cluster, so every sync writes a new value. At the next pod restart, users lose their sessions and their saved
settings. `values.yaml` therefore sets `secrets.existingSecret: bulwark-mail-runtime` and `secrets.generate: false`.

Create the Secret `bulwark-mail-runtime` in the namespace. Use a SealedSecret in kubeaid-config:

| Key | Use | When |
| --- | --- | --- |
| `session-secret` | `SESSION_SECRET` | Always. |
| `password` | Redis password | Always. Redis, the Sentinels and the redis-operator read it. |
| `shared-store-url` | `REDIS_URL` | Always: `redis://:<password>@bulwark-mail-redis-master:6379/0` |
| `admin-password` | `ADMIN_PASSWORD` | Optional. First password for the Bulwark admin dashboard. |
| `oauth-client-secret` | `OAUTH_CLIENT_SECRET` | Only for a confidential client. A public client with PKCE needs none. |

Put the same password in `password` and in `shared-store-url`. Use only letters and digits, so that the URL needs no
escaping. The Bulwark pods do not start without `session-secret` and `shared-store-url`.

Do not change `session-secret`. It encrypts the saved user settings. A new value signs out all users and makes their
settings unreadable.

## Values

Example for kubeaid-config. Keys of the upstream chart go under `bulwark-mail`:

```yaml
bulwark-mail:
  config:
    mode: declarative
    jmap:
      serverUrl: https://mail.example.com
    oauth:
      enabled: true
      only: true
      clientId: bulwark
      issuerUrl: https://keycloak.example.com/realms/example
  ingress:
    enabled: true
    ingressClassName: traefik
    annotations:
      cert-manager.io/cluster-issuer: letsencrypt
    hosts:
      - host: webmail.example.com
    tls:
      - hosts:
          - webmail.example.com
        secretName: bulwark-mail-tls
```

- Declarative mode needs `config.jmap.serverUrl` and hides the setup API. In the default `wizard` mode, `/` sends
  every visitor to `/setup` until someone completes the setup.
- `config.jmap.serverUrl` is the public Stalwart URL. The browser connects to it, so it must resolve and be trusted
  outside the cluster. When Bulwark and Stalwart have different origins, Stalwart or its proxy must send
  `Access-Control-Allow-Origin` with the exact webmail origin and `Access-Control-Allow-Credentials: true`.
- `config.oauth.only: true` hides the password login. `config.oauth.clientId` is the Keycloak client. See
  [Keycloak integration](#keycloak-integration).
- The image serves only at the path `/`. Give Bulwark its own hostname.
- Upstream defaults already set `TRUSTED_PROXY_DEPTH=1` and `SETTINGS_SYNC_ENABLED=true`.

## Keycloak integration

Bulwark signs users in through a public Keycloak client with PKCE. To set up the client, and to let Stalwart accept
its tokens, see [Keycloak integration](docs/keycloak-integration.md).

## Store

Bulwark keeps the admin configuration, the user settings, the sign-in limits and the sessions in Redis. All pods see
the same state, so they need no sticky sessions and no data volume.

kubeaid-addons creates the Redis `bulwark-mail-redis` through the redis-operator: one primary, two replicas and three
Sentinels. Each Redis pod keeps its data on a PVC. The redis-operator must run in the cluster. Each Redis pod and
each Sentinel needs its own node, so the cluster needs at least three nodes.

Bulwark takes one Redis URL. It connects to the Service `bulwark-mail-redis-master`. After a failover, the operator
moves this Service to the new primary.

To let only Bulwark connect to Redis and the Sentinels, add this to the kubeaid-config values:

```yaml
global:
  netpol:
    enabled: true
  redis:
    netpol: true
```

The Redis pods, the Sentinels and the redis-operator keep their access. If the redis-operator does not run in the
namespace `redis-operator`, set `global.redis.operator.selectorLabels`. For more Redis settings, see
[kubeaid-addons](../kubeaid-addons/docs/redis.md).

## Replicas

Three Bulwark pods run behind the Service, with the `RollingUpdate` strategy, so the webmail stays up during an
upgrade. A PodDisruptionBudget keeps at least one pod during a node drain. The readiness probe uses `/api/ready`. A
pod that cannot reach Redis leaves the Service, but it does not restart.

## Updating

```sh
bin/manage-helm-chart.sh --update-helm-chart bulwark-mail
```

The script updates only the HelmForge chart. `values.yaml` overrides the image tag of the chart, so a chart bump does
not move the image. After a bump, compare `image.tag` in `charts/bulwark-mail/values.yaml` with the override. Remove
the override when the chart pins the same version or a newer one. Read the upstream release notes first.
