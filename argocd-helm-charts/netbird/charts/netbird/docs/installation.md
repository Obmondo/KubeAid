# Installation

Run the commands in this guide from the repository root.

## Requirements

- Kubernetes 1.24 or newer
- Helm 3.12 or newer
- An ingress controller when ingress is enabled
- A TLS Secret or certificate controller for HTTPS ingress

## Workloads and supported versions

The dashboard is always deployed with separate management, signal, and relay Deployments. Chart `2.0.1` tests the three backend images from NetBird `0.74.0` through the default `0.85.2`. The dashboard is independently pinned to `netbirdio/dashboard:v2.103.0`. To run every workload under the `restricted` Pod Security Standard, see [Pod security](configuration.md#pod-security).

Management uses its stable JSON configuration loader. Signal and relay use portable command-line flags; relay also receives its authentication secret through the environment. This runtime contract works at both tested backend boundaries without detecting the selected image tag.

## Create an installation values file

Start with the relevant example rather than copying the complete defaults:

- Embedded identity provider and local ingress: [`../examples/kind/values.yaml`](../examples/kind/values.yaml)
- External identity providers: [`../examples/nginx-ingress`](../examples/nginx-ingress), [`../examples/traefik-ingress`](../examples/traefik-ingress), and [`../examples/istio`](../examples/istio)

## Create the credentials

The chart does not generate credentials. Create them once, before the first install, and keep them: a new datastore key makes the stored data unreadable.

```bash
kubectl create namespace netbird
kubectl --namespace netbird create secret generic netbird-external-credentials \
  --from-literal=datastore-encryption-key="$(openssl rand -base64 32)" \
  --from-literal=idp-session-cookie-encryption-key="$(openssl rand -hex 16)" \
  --from-literal=relay-auth-secret="$(openssl rand -base64 32)"
```

Omit `idp-session-cookie-encryption-key` when `backend.split.management.config.embeddedIdp.enabled` is `false`. If your identity provider gives the dashboard a client secret, also add `--from-literal=dashboard-client-secret=<secret>`; the `clientSecretRef` below needs that key. If a required credential has no value and no reference, the render stops with an error.

Configure the public endpoints together:

```yaml
dashboard:
  config:
    api:
      httpEndpoint: https://netbird.example.com
      grpcEndpoint: https://netbird.example.com
    auth:
      authority: https://netbird.example.com/oauth2

backend:
  split:
    management:
      config:
        relay:
          addresses:
            - rels://netbird.example.com:443
        signal:
          proto: https
          uri: netbird.example.com:443
        embeddedIdp:
          issuer: https://netbird.example.com/oauth2
          owner:
            email: admin@example.com
            password: replace-me
    relay:
      config:
        exposedAddress: rels://netbird.example.com:443
```

Reference the credentials Secret. Add `dashboard.config.auth.clientSecretRef` only when your identity provider uses a client secret:

```yaml
dashboard:
  config:
    auth:
      clientSecretRef:
        name: netbird-external-credentials
        key: dashboard-client-secret

backend:
  split:
    management:
      config:
        dataStoreEncryptionKeyRef:
          name: netbird-external-credentials
          key: datastore-encryption-key
        embeddedIdp:
          sessionCookieEncryptionKeyRef:
            name: netbird-external-credentials
            key: idp-session-cookie-encryption-key
    relay:
      config:
        authSecretRef:
          name: netbird-external-credentials
          key: relay-auth-secret
```

The referenced Secret must exist in the namespace of the component that uses it (`<component>.namespace`, else `global.namespace`, else the release namespace). Set `name` to the Secret name and `key` to the key containing the value. Do not set the corresponding inline value at the same time. See [configuration and secrets](configuration.md#typed-secret-references) for every supported pair, including TURN/STUN passwords, embedded-IDP storage, and the initial-owner bcrypt hash.

Enable dashboard, management HTTP and gRPC, signal gRPC and HTTP, and relay ingresses for your ingress controller. The management and signal gRPC ingresses usually need a controller-specific backend-protocol annotation. The HTTP ones carry the API, the embedded IdP and the WebSocket proxies browser clients use, which need HTTP/1.1; see [Persistence and network exposure](configuration.md#persistence-and-network-exposure) for which path goes where.

## Client addresses behind a proxy

Management takes a client's address from `X-Forwarded-For` (or `X-Real-IP`) when the connection comes from an address in `backend.split.management.config.reverseProxy.trustedPeers`. That address is what management records for the client and rate-limits it by. The default, an empty list, trusts every address: any client can then send the header and choose its own address. Management logs a warning at start-up, and the chart's install notes warn too.

Set `trustedPeers` to the addresses the proxy in front of management connects from:

- An ingress controller or gateway in the cluster: its pods' addresses, usually the cluster's pod network.
- A load balancer outside the cluster that adds `X-Forwarded-For`: its addresses.

```yaml
backend:
  split:
    management:
      config:
        reverseProxy:
          trustedPeers:
            - 10.244.0.0/16   # the pod network the ingress controller runs in
```

The proxy must see the client's own address to pass it on. A load balancer in front of it has to keep the client address, through client IP preservation or the PROXY protocol, or every client looks like the load balancer.

`trustedHTTPProxies` is for more than one proxy in a row: it lists the proxies whose `X-Forwarded-For` entries management skips to reach the client's. `trustedHTTPProxiesCount` skips entries by position instead, and management warns that a wrong count picks the wrong address. To trust every client on purpose, which silences the install notes' warning but not management's, set `trustedPeers` to `["0.0.0.0/0", "::/0"]`.

Tools that render with `helm template`, such as Argo CD, don't show the install notes, so check this setting when you write the values.

## Install or upgrade

```bash
helm upgrade --install netbird charts/netbird \
  --namespace netbird \
  --create-namespace \
  --values values-production.yaml \
  --wait
```

Use the same command for upgrades. To upgrade from chart 1.x, read [Upgrade from 1.x](../README.md#upgrade-from-1x) first. Keep the credentials Secret unchanged between upgrades: a new datastore key makes the stored data unreadable.

The 0.77.0-only `pprofAddress`, `trustedProxies`, and `agentNetwork.pricingDefaultsFile` values are ignored by 0.74.0. Keep them empty unless their runtime requirements are configured.

## Local kind environment

The repository can create a dedicated kind cluster, ingress-nginx controller, local TLS certificate, and split NetBird release:

```bash
task dev:up
```

Open `https://dashboard.netbird.localhost` and use the development-only credentials printed by:

```bash
task dev:urls
```

Inspect or delete the environment with:

```bash
task dev:status
task dev:down
```
