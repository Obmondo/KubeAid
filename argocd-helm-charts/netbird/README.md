# NetBird

[NetBird](https://netbird.io) is a WireGuard mesh VPN. This chart runs its server side: management, signal, relay,
dashboard and a [coturn](https://github.com/coturn/coturn) STUN/TURN server. Users log in through Keycloak. People reach
KubeAid clusters over this mesh, so the Kubernetes API doesn't have to be public.

How the VPN cluster, Keycloak and the workload clusters fit together is in ClusterAid's
[NetBird VPN architecture](https://github.com/Obmondo/ClusterAid/blob/main/docs/architecture/netbird-vpn-architecture.md).
To join a server that already runs, go to [connect a client](#connect-a-client).

## Install

On a VPN cluster, ClusterAid installs NetBird and creates the Secrets. With `cluster.keycloak.mode: managed` it also
installs Keycloak and sets up the realm. Continue with its
[post-bootstrap guide](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/post-bootstrap.md).

To install the chart yourself you need:

- the [cloudnative-pg](../cloudnative-pg/readme.md) operator, for the `netbird-pgsql` database;
- [Traefik](../traefik/README.md) and [cert-manager](../cert-manager/README.md);
- a Keycloak realm, set up as in [Keycloak realm prerequisites](#keycloak-realm-prerequisites);
- DNS records for the NetBird host and for its `stun.` and `turn.` names.

Then:

1. Set up the Keycloak realm.
2. Write the values file. Start from [examples/values.yaml](./examples/values.yaml) and replace the hosts and the realm
   name. Then set the [class of the Ingresses](#set-up-the-ingresses) and a
   [bucket for the database dumps](#back-up-the-database).
3. Add an Argo CD Application in the `netbird` namespace, as described in [adding an application](../Readme.md), and
   sync it. This creates the database. The NetBird and coturn Pods stay in `CreateContainerConfigError`, because the
   next step is still missing.
4. Create the [`netbird` Secret](#create-the-netbird-secret), and sync it. The Pods then start on their own.

### Keycloak realm prerequisites

ClusterAid creates everything in this section in managed mode. Do it by hand when you use `mode: external`, or don't use
ClusterAid. The settings are shown in the Keycloak UI in
[NetBird's guide](https://docs.netbird.io/selfhosted/identity-providers/keycloak#standalone-setup-advanced).

Only NetBird uses this realm. No kube-apiserver trusts Keycloak, so you don't need a client for Kubernetes. ClusterAid
still creates one, `kubernetes-<cluster-name>`, but nothing uses it since kubelogin was dropped.

#### Clients

| Setting | `netbird-client` | `netbird-backend` |
|---|---|---|
| Used for | Login to the dashboard, and `netbird up` | Management looks up users in Keycloak |
| Client authentication | Off (public) | On (confidential) |
| Standard flow | On, with PKCE | Off |
| Direct access grants | Off | Off |
| OAuth 2.0 Device Authorization Grant | On | Off |
| Service accounts roles | Off | On |

Set these on `netbird-client`:

- Valid redirect URIs: `https://<netbird-host>/*` and `http://localhost:53000`. The second one is where the NetBird apps
  listen during login. It must match `pkceAuthorizationFlow.providerConfig.redirectURLs` in the values.
- Web origins: `https://<netbird-host>`

Copy the client secret of `netbird-backend` into the `netbird` Secret, as `idpClientMgmtSecret`. With ClusterAid in
external mode, put it in `secrets.yaml` as `keycloak.netBirdBackendClientSecret` instead.

#### Client scopes

| | `api` | `groups` |
|---|---|---|
| Protocol | `openid-connect` | `openid-connect` |
| Include in token scope | On | On |
| Mapper type | Audience | Group Membership |
| Mapper setting | Included Client Audience: `netbird-client` | Token Claim Name: `groups`, Full group path: off |
| Add to | ID token, access token | ID token, access token, userinfo |
| Default scope of | `netbird-client`, `netbird-backend` | `netbird-client` |

Leave **Included Custom Audience** empty on the `api` mapper. Management accepts a token only if its audience is the
client ID, `netbird-client`.

The `groups` scope is for JWT group sync, which copies Keycloak groups to NetBird. Turn that on in the NetBird
dashboard, under **Settings > Groups**.

#### Service account role

NetBird looks up users through Keycloak's admin API. Give it access:

1. Open the `netbird-backend` client and go to **Service accounts roles**.
2. Choose **Assign role** and filter by clients.
3. Assign `view-users` of `realm-management`.

### Create the `netbird` Secret

The server and coturn read all their secrets from one Secret, `netbird`, in the `netbird` namespace. ClusterAid creates
it. If you don't use ClusterAid, create it with [Sealed Secrets](../sealed-secrets/README.md), after the first sync:

```sh
kubectl create secret generic netbird -n netbird --dry-run=client -o yaml \
  --from-literal=idpClientID=netbird-client \
  --from-literal=idpClientMgmtID=netbird-backend \
  --from-literal=idpClientMgmtSecret='<client-secret>' \
  --from-literal=datastoreEncryptionKey="$(openssl rand -base64 32)" \
  --from-literal=relayPassword="$(openssl rand -hex 32)" \
  --from-literal=stunServer=stun:stun.vpn.example.com:3478 \
  --from-literal=turnServer=turn:turn.vpn.example.com:3478 \
  --from-literal=turnServerUser=netbird \
  --from-literal=turnServerPassword="$(openssl rand -hex 24)" \
  --from-literal=postgresDSN="$(kubectl get secret netbird-pgsql-app -n netbird -o jsonpath='{.data.uri}' | base64 -d)" \
  | kubeseal --controller-name sealed-secrets-controller --controller-namespace sealed-secrets -o yaml > netbird.yaml
```

- `<client-secret>` is the client secret of `netbird-backend` in Keycloak.
- `postgresDSN` is the connection string of the database. CloudNativePG generates its password on the first sync and
  stores it in the Secret `netbird-pgsql-app`.

> [!CAUTION]
> Run this once. NetBird can't read the encrypted fields in its database with another `datastoreEncryptionKey`. Keep a
> copy of the key outside the cluster:
>
> ```sh
> kubectl get secret netbird -n netbird -o jsonpath='{.data.datastoreEncryptionKey}' | base64 -d
> ```

## Configuration

### Set up the management config

The chart builds `management.json` from `netbird.backend.split.management.config`. KubeAid sets what is the same on all
clusters. A cluster sets its own hosts and its Keycloak realm:

```yaml
netbird:
  backend:
    split:
      management:
        config:
          relay:
            addresses:
              - rels://vpn.example.com:443/relay
          signal:
            uri: vpn.example.com:443
          httpConfig:
            oidcConfigEndpoint: https://keycloak.example.com/auth/realms/netbird/.well-known/openid-configuration
          idpManagerConfig:
            clientConfig:
              tokenEndpoint: https://keycloak.example.com/auth/realms/netbird/protocol/openid-connect/token
            extraConfig:
              AdminEndpoint: https://keycloak.example.com/auth/admin/realms/netbird
        server:
          singleAccountModeDomain: vpn.example.com
      relay:
        config:
          exposedAddress: rels://vpn.example.com:443/relay
  dashboard:
    env:
      NETBIRD_MGMT_API_ENDPOINT: https://vpn.example.com:443
      NETBIRD_MGMT_GRPC_API_ENDPOINT: https://vpn.example.com:443
      AUTH_AUTHORITY: https://keycloak.example.com/auth/realms/netbird
coturn:
  coturn:
    realm: turn.vpn.example.com
    auth:
      existingSecret: netbird
      secretKeys:
        username: turnServerUser
        password: turnServerPassword
```

NetBird reads the other Keycloak URLs from `oidcConfigEndpoint` when it starts. The `/auth` in these URLs is right for
KubeAid's Keycloak. Leave it out if yours has no such path.

Peers get names under `management.server.dnsDomain`, `netbird.selfhosted` by default.

> [!WARNING]
> A missing or mistyped key gives no error and keeps the `example.com` value. Render the chart with your values and
> search the output for `example.com` before you sync. It must not be there.

### Set up the Ingresses

Management and signal use gRPC, so Traefik needs the `h2c` annotation on their gRPC Services. The chart sets it. A
cluster sets its own class, TLS and hosts.

Set `className` and the issuer on all five Ingresses. The default class, `traefik-cert-manager`, doesn't exist on a new
cluster, where the class of KubeAid's Traefik is `traefik`. With the default, NetBird gets no traffic and no
certificate:

```yaml
netbird:
  backend:
    split:
      management:
        ingress:
          grpc:
            className: traefik
            annotations:
              cert-manager.io/cluster-issuer: letsencrypt-prod
            tls:
              - hosts:
                  - vpn.example.com
                secretName: vpn.example.com
            hosts:
              - host: vpn.example.com
                paths:
                  - path: /management
                    pathType: ImplementationSpecific
```

The other four need the same keys, with their own path:

| Key | Path |
|---|---|
| `netbird.backend.split.management.ingress.http` | `/api` |
| `netbird.backend.split.signal.ingress.grpc` | `/signalexchange` |
| `netbird.backend.split.relay.ingress` | `/relay` |
| `netbird.dashboard.ingress` | `/` |

### Set up STUN and TURN

Two peers connect directly when they can. coturn helps them find each other's address (STUN) and carries the traffic
when a direct connection isn't possible (TURN).

coturn is a DaemonSet on the host network, so every node serves these ports on its own public IP:

| Port | Protocol | Use |
|---|---|---|
| 3478 | UDP | STUN and TURN |
| 5349 | UDP and TCP | TLS |
| 61000-63000 | UDP | Relayed connections |

A Service can't replace the host network, because TURN picks a port from the range for each connection and no Service
type can publish a port range. With a NodePort Service in front of coturn nothing listens on 3478, and every peer falls
back to the relay with `Connection type: Relayed`.

For it to work:

- The `stun.` and `turn.` DNS records resolve to the public IPs of nodes that run a coturn Pod.
- The ports in the table are open to those IPs in the provider's firewall, and in the cluster's host firewall policy if
  you have one.
- coturn tolerates the taints of those nodes. Control plane nodes usually have one. Set `coturn.deployment.tolerations`,
  or the DaemonSet runs nowhere and STUN and TURN don't answer.
- If the DNS records point at a Floating IP that is configured on the nodes, set `coturn.coturn.listeningIP` to that
  address. Otherwise coturn answers from the node's own address, and clients drop the reply.
- If a node reaches the internet through a NAT address, `coturn.coturn.extraTurnserverConfiguration` contains
  `external-ip=<public-ip>/<private-ip>`. Otherwise coturn advertises the address it is bound to. Copy the default lines
  too, because your value replaces the whole text.

> [!WARNING]
> Every enrolled peer has the same static TURN password, because `turnConfig.timeBasedCredentials` is `false`. The chart
> therefore stops coturn from relaying to private ranges, with `denied-peer-ip` lines and `no-tcp-relay`. It can't know
> the public IPs of your nodes. List them in `coturn.coturn.extraDeniedPeerIPs`, which adds to the default lines.

### Back up the database

The nightly dump, `global.postgresql.logicalbackup`, is on by default but has no bucket, so it fails. Give it one, or
turn it off with `enabled: false`:

```yaml
global:
  postgresql:
    logicalbackup:
      pgversion: "19"      # the major version of your database
      s3bucket: <bucket>
      s3endpoint: https://s3.example.com
      s3region: <region>
```

`pgversion` is `16` by default, and that version refuses to dump a newer database. A new database gets PostgreSQL 19.
For an existing one, see which version you have:

```sh
kubectl get clusters.postgresql.cnpg.io netbird-pgsql -n netbird -o jsonpath='{.status.image}'
```

The dump job reads `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY` from the Secret `netbird-postgres-pod-env`.
Continuous backups, `global.postgresql.backups`, are off by default. Both are described in
[kubeaid-addons](../kubeaid-addons/README.md).

## Upgrade from chart 1.x

KubeAid 42.0.0 moved to version 2 of the NetBird chart, which has other keys for the server. Move the values of a
cluster as follows:

| Chart 1.x, under `netbird` | Chart 2.x, under `netbird.backend.split` |
|---|---|
| `management.configmap` (JSON) | `management.config`, see [Set up the management config](#set-up-the-management-config) |
| `management.podCommand.args`, `--single-account-mode-domain` | `management.server.singleAccountModeDomain` |
| `management.podCommand.args`, `--dns-domain` | `management.server.dnsDomain` |
| `management.podCommand.args`, `--log-level` | `management.log.level` |
| `management.ingressGrpc` | `management.ingress.grpc` |
| `management.ingress` | `management.ingress.http` |
| `signal.ingress` | `signal.ingress.grpc` |
| `relay.env.NB_EXPOSED_ADDRESS` | `relay.config.exposedAddress` |
| `relay.ingress` | `relay.ingress` |

`netbird.dashboard` and `coturn` do not change. For keys that are not in the table, see the
[upstream upgrade guide](https://github.com/netbirdio/helms/blob/netbird-v2.0.1/charts/netbird/README.md#upgrade-from-1x).

Do not copy the JSON block. If a cluster changed other fields in it, set the same fields under `management.config`. The
`netbird` Secret does not need the keys `idpServiceAccountUser` and `idpServiceAccountPassword` any more.

> [!CAUTION]
> Change the values and the KubeAid version of the `netbird` Application in the same commit. Sync the root Application
> first, then `netbird`. Chart 2.x does not render with the old keys. Chart 1.x ignores the new keys without an error,
> and moves the server to `vpn.example.com`.

The `netbird-management-grpc` Service moves from port 33073 to port 80, and management no longer listens on 33073.
Update your own routes, if you have any.

## Connect a client

[Install the NetBird client](https://docs.netbird.io/get-started/install), then:

```sh
netbird up --management-url https://vpn.example.com
```

The client opens a browser, where you log in with your Keycloak user. On a machine without a browser it prints a URL
and a code to enter on another machine. For machines that join on their own, create a setup key in the dashboard:

```sh
netbird up --management-url https://vpn.example.com --setup-key <key>
```

Always give the URL the first time. Without it the client connects to NetBird's own cloud.

Keep the client and the server on the same version, to avoid incompatibilities.

To use `kubectl` over the mesh, see the
[post-bootstrap guide](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/post-bootstrap.md#4-use-kubectl-over-the-mesh).

## Troubleshooting

Start on the client:

```sh
netbird status -d
```

- `Management` and `Signal` should say `Connected`.
- Under `Relays`, the `stun:`, `turn:` and `rels:` addresses should be `Available`.
- `Connection type: P2P` on a peer is a direct connection. `Relayed` works too, but is slower.
- `Status: Idle` means there is no traffic to that peer at the moment.

For problems with cluster access through the operator, see
[debugging the NetBird operator](../netbird-operator/docs/netbird-debug.md).

### Every peer is relayed, or TURN is unavailable

Go through the list in [Set up STUN and TURN](#set-up-stun-and-turn). If the `turn:` line shows `error 401:
Unauthorized`, coturn doesn't accept the username or password. Compare `turnServerUser` and `turnServerPassword` in the
Secret with the `coturn.coturn.auth` values.

### Login fails with `invalid JWT token audience field`

The audience mapper on the `api` scope is missing or wrong. See [client scopes](#client-scopes).

### `netbird up` says the device flow is disabled

Turn on **OAuth 2.0 Device Authorization Grant** on the `netbird-client` client.

### GET /api/users returns 401

NetBird keeps a cache of the Keycloak users. When it can't fetch them, management logs:

```text
unable to get keycloak token, statusCode 401
```

1. Read the management log. Its level is `debug` by default (`netbird.backend.split.management.log.level`).
2. Check that `idpClientMgmtSecret` in the `netbird` Secret is the client secret of `netbird-backend`.
3. Check that the service account of `netbird-backend` has the `view-users` role.
4. Check that `idpManagerConfig.extraConfig.AdminEndpoint` has the form
   `https://keycloak.example.com/auth/admin/realms/<realm>`.

### A routed network can't be reached

These commands follow a connection to an address behind a routing peer, here `10.0.0.60` port 25.

1. On the client, check that NetBird has a route to it. Use `table all` for the routes of all interfaces.

   ```sh
   ip route show table netbird
   ip route get 10.0.0.60
   ```

   The device should be the NetBird interface, `wt0` by default. If it isn't, check the network and its access policy
   in the dashboard.

2. On the routing peer, capture the traffic while you connect from the client:

   ```sh
   # on the routing peer
   tcpdump -i wt0 port 25

   # on the client
   telnet 10.0.0.60 25
   ```

   If no packets arrive, the problem is between the peers. If packets arrive and get no answer, look at the next step.

3. Check that **Masquerade** is on for the routing peer in the dashboard. Without it the target must know a route back
   to the mesh addresses.

4. On the routing peer, check the forwarding rules:

   ```sh
   nft list table netbird
   ```

   The chain `netbird-rt-fwd` should have an `accept` rule for the target address and port, and
   `netbird-rt-postrouting` a `masquerade` rule. The packet counters show whether traffic matches them.

## More information

- [How NetBird works](https://docs.netbird.io/about-netbird/how-netbird-works)
- [NetBird self-hosting troubleshooting](https://docs.netbird.io/selfhosted/troubleshooting)
