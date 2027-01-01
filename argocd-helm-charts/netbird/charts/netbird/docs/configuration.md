# Configuration and secrets

The chart exposes Kubernetes settings and source-compatible NetBird configuration through [`../values.yaml`](../values.yaml). Supply a small environment-specific values file and inherit defaults for everything else.

## Typed configuration

Use the structured configuration trees whenever the chart supports the setting:

| Component | Values path | Runtime contract |
| --- | --- | --- |
| Dashboard | `dashboard.config` | Dashboard container environment |
| Management | `backend.split.management.config` | Mounted `management.json` |
| Signal | `backend.split.signal.config` | Stable command-line flags |
| Relay | `backend.split.relay.config` | Stable command-line flags and Secret-backed environment |

The chart tests management, signal, and relay versions `0.74.0` through `0.85.2`; `0.85.2` is the default. Dashboard compatibility is independent and fixed at `netbirdio/dashboard:v2.103.0`.

Kubernetes settings sit beside each component's configuration. Common examples include `image`, `replicaCount`, `resources`, `pod`, `container`, `service`, `ingress`, probes, scheduling values, and management persistence.

### Management server flags

`backend.split.management.server` sets the management command-line flags:

| Value | Flag | Default |
| --- | --- | --- |
| `singleAccountModeDomain` | `--single-account-mode-domain`; when empty, `--disable-single-account-mode=true` | `netbird.selfhosted` |
| `dnsDomain` | `--dns-domain` | `netbird.selfhosted` |
| `disableLegacyPort` | `--disable-legacy-port=true` | `true` |

The management server uses single-account mode when no flag turns it off: every user joins one account. Set `singleAccountModeDomain: ""` for multi-account installations. `container.cmd.args` adds extra flags after these and is empty by default.

### Management JSON pass-through

Keys under `backend.split.management.config` that the chart does not know are copied unchanged into `management.json`. Use this for fields such as `httpConfig`, `idpManagerConfig` or `deviceAuthorizationFlow`.

At start, management replaces `{{ .NAME }}` placeholders in `management.json` with the environment variable `NAME`. Provide the variable through `env` or `envFromSecret`. A missing variable becomes the text `<no value>` and management gives no error, so check the variable names.

When `embeddedIdp.enabled` is `false`, the chart omits the `embeddedIdp` block from `management.json`.

### Dashboard redirect URIs

`dashboard.config.auth.redirectUri` and `silentRedirectUri` are empty by default. When management is enabled in the same release with the embedded IdP, the chart then sets `/nb-auth` and `/nb-silent-auth`; otherwise the dashboard uses `/#callback` and `/#silent-callback`, which external identity providers expect. A dashboard released apart from a management that runs the embedded IdP sets them explicitly. Set them explicitly to override either default.

### Components and namespaces

Each component has `enabled` (default `true`) and `namespace` (default: `global.namespace`, then the release namespace): `dashboard`, `backend.split.management`, `backend.split.signal` and `backend.split.relay`. A disabled component renders no objects, and its required values are not checked. Management still needs `backend.split.relay.config.authSecret` or `authSecretRef`, because it issues relay credentials.

We recommend running every component from one release in one cluster. You can also run components in different releases or clusters: disable the ones a release does not run, and set the addresses and shared credentials that connect them, such as the relay addresses management advertises, the relay secret, and on the enterprise edition the [flow receiver's address](enterprise.md#receivers-and-enrichers-in-different-clusters). When everything runs from one release in one cluster, the chart does that wiring for you: Service names, shared Secrets, and the addresses one component gives another.

Do not change the management namespace of an existing persistent installation without moving its data. The chart creates a new, empty claim in the new namespace, and management starts with an empty datastore; the old claim is kept but not used. Copy the data first, or point `persistence.existingClaim` at a claim in the new namespace that holds it.

For example, a relay-only release in its own namespace:

```yaml
dashboard:
  enabled: false
backend:
  split:
    management:
      enabled: false
    signal:
      enabled: false
    relay:
      namespace: netbird-edge
      config:
        authSecretRef:
          name: netbird-external-credentials
          key: relay-auth-secret
```

### Images

Each component renders `repository:tag`. The dashboard, management and signal leave `repository` and `tag` empty by default, so `edition` picks them (see [Enterprise edition](enterprise.md)); a value you set wins. Set `image.digest` (`sha256:...`) to render `repository@digest`; the tag is then ignored. `global.imageRegistry` adds a registry prefix to every image.

### Pod security

Each component has a `rootless` value, `false` by default. Setting it to `true` applies the `restricted` Pod Security Standard to that component: `runAsNonRoot`, the `RuntimeDefault` seccomp profile, no privilege escalation, and no capabilities. The container also moves to an unprivileged port (dashboard and management `8080`, signal `10000`; relay always uses `33080`). The Service ports do not change.

The backend images default to root, so rootless management, signal and relay run as `65532:65532` with `fsGroup: 65532`. Their root filesystem is read-only (`readOnlyRootFilesystem: true`): management writes only to its data directory and to `/tmp` (the geolocation download), an `emptyDir` named `netbird-tmp` that the chart mounts whenever management's root filesystem is read-only: rootless, `certifiedImages`, or `readOnlyRootFilesystem` set by hand. A `/tmp` mounted through `volumeMounts`, or the data volume mounted at `/tmp`, replaces it, and signal and relay write nothing unless their log file or Let's Encrypt data directory is set to a path, which then needs a volume through `volumes` and `volumeMounts`. The dashboard image rewrites its nginx config and html at start-up, so its root filesystem stays writable until the image changes. A rootless dashboard runs the `-rootless` variant of the edition's default tag (`v2.103.0` renders `v2.103.0-rootless`; published from `v2.95.0`), which runs as `10001:0` and listens on `8080`. A tag or digest you set is used as written, so with `rootless` it must name a rootless image: pin `v2.103.0-rootless`, not `v2.103.0`. That way a mirror's tag, a build tagged by commit, or a digest is never changed by the chart. [`examples/rootless`](../examples/rootless) enables every component:

```yaml
dashboard:
  rootless: true
backend:
  split:
    management:
      rootless: true
    signal:
      rootless: true
    relay:
      rootless: true
```

Keys in `pod.securityContext` and `container.securityContext` replace the rootless default of the same name, and `null` removes one, for example `backend.split.signal.pod.securityContext.fsGroup: null`. A numeric `container.port` wins over the rootless port.

On OpenShift, `restricted-v2` assigns the user and group from the namespace range and rejects fixed IDs outside it, and the stock images cannot bind port 80 as a non-root user, so set `rootless: true` on every component. `global.compatibility.openshift.adaptSecurityContext` drops `runAsUser`, `runAsGroup` and `fsGroup` from the pod security contexts: `auto` (the default) when the cluster serves `security.openshift.io/v1`, `force` always, `disabled` never. `helm template` has no cluster to ask, so GitOps renders for OpenShift should set `force`.

`global.compatibility.openshift.certifiedImages: true` runs the Red Hat certified UBI images of the selected edition, the `-ubi` tags listed in the Red Hat Ecosystem Catalog:

| Component | `community` | `enterprise` |
| --- | --- | --- |
| dashboard | `docker.io/netbirdio/dashboard:v2.103.0-ubi` | `docker.io/netbirdio/dashboard:v2.103.0-ubi` |
| management | `ghcr.io/netbirdio/management:0.85.2-ubi` | `ghcr.io/netbirdio/management-cloud:0.85.2-enterprise.1-ubi` |
| signal | `ghcr.io/netbirdio/signal:0.85.2-ubi` | `ghcr.io/netbirdio/signal-cloud:0.85.2-enterprise.1-ubi` |
| relay | `ghcr.io/netbirdio/relay:0.85.2-ubi` | `ghcr.io/netbirdio/relay:0.85.2-ubi` |

The enterprise dashboard is the community UBI image: it has the same digest as `dashboard-cloud`. The UBI images run as non-root, so the setting also applies the rootless defaults to every component, and the dashboard keeps its tag without a `-rootless` suffix. An `image.repository` or `image.tag` you set still wins; keep the `-ubi` suffix, because only those tags are certified.

```bash
helm upgrade --install netbird ./charts/netbird -f my-values.yaml \
  --set global.compatibility.openshift.certifiedImages=true
```

To expose NetBird through OpenShift Routes, see [`examples/openshift`](../examples/openshift). The router gives no HTTP/2, and so no gRPC, to an edge Route on the default certificate. In the example, management and signal terminate TLS behind passthrough Routes.

Without persistence, management mounts an `emptyDir` at its data directory, so a non-root user can write to it.

That `emptyDir` hides whatever the image ships at the same path. An air-gapped management image that bakes in the geolocation databases should therefore set both `backend.split.management.persistence.enabled: false` and `persistence.mount: false`, which leaves the image's own data directory in place. The directory must already be writable by the container, so pair it with an image built for the user the pod runs as. Leaving `mount: false` while persistence is enabled fails the render, because a claim that is never mounted keeps no data.

Every pod sets `automountServiceAccountToken: false`, and so does every ServiceAccount the chart creates: no NetBird component calls the Kubernetes API, so the pods need no token, and mounting one is flagged by policy scanners such as Kubescape ([C-0190](https://kubescape.io/docs/controls/c-0190/)). The pod's setting overrides its ServiceAccount's, so it also holds for a ServiceAccount the chart does not create (`serviceAccount.create: false`). Set `serviceAccount.automountServiceAccountToken: true` on a component when something else in its pod, such as an injected sidecar, needs the token.

## Version-specific values

The following additive fields are effective on NetBird 0.77.0 or newer and ignored by 0.74.0:

| Values path | Runtime behavior |
| --- | --- |
| `backend.split.management.config.agentNetwork.pricingDefaultsFile` | Added to `management.json`; a non-empty path must reference a file mounted by the operator |
| `backend.split.signal.config.pprofAddress` | Rendered as `NB_PPROF_ADDR` when non-empty |
| `backend.split.relay.config.trustedProxies` | Rendered as `NB_TRUSTED_PROXIES` when non-empty |

No image-tag checks are performed. Unknown environment variables and additive management JSON fields are harmless at the 0.74.0 boundary.

## Environment values

Every component accepts literal, structured, and Secret-backed environment entries:

```yaml
env:
  STATIC_NAME: static-value
  SECRET_NAME:
    valueFrom:
      secretKeyRef:
        name: provider-credentials
        key: client-secret

envRaw:
  - name: POD_NAME
    valueFrom:
      fieldRef:
        fieldPath: metadata.name

envFromSecret:
  PROVIDER_CLIENT_ID: provider-credentials/client-id
```

An `env` value is a string or a map with only `valueFrom`. Unlike `envRaw`, a list that replaces as a whole, `env` merges per key, so one layered values file, or a chart that depends on this one, can turn a default literal into a Secret reference without touching other entries.

`envFromSecret` references use `secret-name/secret-key` syntax. Provider examples use this mechanism for identity-provider, STUN, TURN, and database credentials.

For the dashboard, `dashboard.env` overrides environment values generated from `dashboard.config`. Prefer `dashboard.config` for supported fields.

## Typed Secret references

Each secret-bearing field in the chart's default typed values has an adjacent `*Ref` alternative. A reference selects one key from a Secret in the namespace of the component that uses it. `backend.split.relay.config.authSecretRef` is read by both management and relay, so with different namespaces the Secret must exist in both:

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
    relay:
      config:
        authSecretRef:
          name: netbird-external-credentials
          key: relay-auth-secret
```

Set either the literal value or its reference, never both. Helm rejects references without both `name` and `key`. The chart passes referenced management values through Secret-backed environment variables and expands them into `management.json` only inside the management process; the referenced data is not copied into a rendered ConfigMap or chart-managed Secret.

| Literal value | Secret reference |
| --- | --- |
| `dashboard.config.auth.clientSecret` | `dashboard.config.auth.clientSecretRef` |
| `backend.split.management.config.stuns[].password` | `backend.split.management.config.stuns[].passwordRef` |
| `backend.split.management.config.turnConfig.turns[].password` | `backend.split.management.config.turnConfig.turns[].passwordRef` |
| `backend.split.management.config.turnConfig.secret` | `backend.split.management.config.turnConfig.secretRef` |
| `backend.split.management.config.signal.password` | `backend.split.management.config.signal.passwordRef` |
| `backend.split.management.config.dataStoreEncryptionKey` | `backend.split.management.config.dataStoreEncryptionKeyRef` |
| `backend.split.management.config.storeConfig.dsn` | `backend.split.management.config.storeConfig.dsnRef` |
| `backend.split.management.config.embeddedIdp.storage.config.dsn` | `backend.split.management.config.embeddedIdp.storage.config.dsnRef` |
| `backend.split.management.config.embeddedIdp.sessionCookieEncryptionKey` | `backend.split.management.config.embeddedIdp.sessionCookieEncryptionKeyRef` |
| `backend.split.management.config.embeddedIdp.owner.password` | `backend.split.management.config.embeddedIdp.owner.passwordRef` |
| `backend.split.relay.config.authSecret` | `backend.split.relay.config.authSecretRef` |

The initial-owner `passwordRef` must contain the bcrypt hash consumed by management, not plaintext. Inline `owner.password` remains a convenience input that Helm hashes. Management always receives the relay reference configured under `backend.split.relay.config`, so management and relay cannot drift to different authentication secrets.

Changing the data in an external Secret does not change the rendered Pod template. Restart the affected Deployment, or use a Secret-reload controller, after rotating an externally managed value.

## Chart-managed credentials

The chart manages two Secret identities:

- `<fullname>-management-credentials`
  - `datastore-encryption-key`
  - `relay-auth-secret`, a copy of the relay secret, so management works in another namespace
  - `idp-session-cookie-encryption-key`, when the embedded IdP is enabled
  - `store-dsn`, when `storeConfig.engine` is `postgres`
  - optional `stun-password-<index>`, `turn-password-<index>`, `turn-secret`, `signal-password` and `idp-storage-dsn`
  - optional `owner-password-checksum`
  - optional `owner-password-hash`
- `<fullname>-relay-credentials`
  - `relay-auth-secret`

Management and relay both read the same `relay-auth-secret`, keeping advertised credentials aligned with relay runtime authentication.

The chart does not generate credentials. The datastore encryption key, the relay authentication secret and, when the embedded IdP is enabled, the session-cookie key each need an inline value or a reference; otherwise the render fails. Rendering is therefore the same with `helm install`, `helm template`, Tanka, Argo CD and Flux.

Inline values are written to the chart-managed Secret and replaced by an environment placeholder in `management.json`; they never appear in the ConfigMap. An inline value that is already a placeholder, such as `"{{ .TURN_SERVER_PASSWORD }}"`, is left in `management.json` unchanged. A configured reference is used directly, and the corresponding key is omitted from the chart-managed Secret. If every key for one of the chart-managed Secrets is external, that Secret is not rendered. For GitOps, set references and keep the values in your secret store.

Environment variables in `env`, `envRaw` and `envFromSecret` must not repeat each other or a variable that the chart sets, such as `NB_RELAY_AUTH_SECRET`; the render fails on a collision.

A configured datastore encryption key must be a base64-encoded 32-byte value. Do not rotate datastore or session-cookie keys without planning for data and sessions encrypted by the old key.

The inline initial-owner password is plaintext in Helm input and release values. Only its bcrypt hash is written to the workload Secret. Without cluster access (for example `helm template`), bcrypt makes a new salt on each render, so the stored hash changes while it still matches the same password. Tools that render with `helm template`, such as Argo CD, therefore see the credentials Secret change on every render and never settle. Use `owner.passwordRef` with those tools, and wherever the render must be stable. `owner.passwordRef` instead references a precomputed bcrypt hash, keeping the plaintext out of Helm values. The owner is seeded when the embedded identity-provider database is first created; changing either value later does not reset that account.

## Management raw configuration override

Only management supports a raw file override:

```yaml
backend:
  split:
    management:
      overrideConfig: |-
        {
          "datadir": "/var/lib/netbird",
          "storeConfig": {
            "engine": "sqlite"
          }
        }
```

The override is mounted verbatim as `management.json` and replaces the structured management output. The chart cannot infer Secret placeholders used by arbitrary content, so provide required variables through `env`, `envRaw`, or `envFromSecret`.

Signal and relay do not accept `overrideConfig`; use their typed settings and append extra portable arguments through `container.cmd.args`.

## Persistence and network exposure

Management persists data through `backend.split.management.persistence`. Keep its mount path aligned with `backend.split.management.config.datadir`. SQLite installations should use one replica with a `ReadWriteOnce` claim.

When persistence is enabled, management uses the `Recreate` strategy, because a `ReadWriteOnce` volume cannot attach to the old and the new pod at the same time. Set `backend.split.management.strategy` to change it. The claim has `helm.sh/resource-policy: keep`, so `helm uninstall` does not delete the data; delete the claim manually when you no longer need it.

For PostgreSQL, set `storeConfig.engine: postgres` and `storeConfig.dsnRef` (or the inline `dsn`). The chart provides the DSN as `NB_STORE_ENGINE_POSTGRES_DSN`; the render fails when it is missing. NetBird 0.82.0 removed the MySQL store, and the chart fails to render with `engine: mysql`: [migrate to PostgreSQL](https://docs.netbird.io/selfhosted/migration/mysql-to-postgresql) on 0.81.x before upgrading.

Management keeps its activity events (the audit log) apart from its main store. `backend.split.management.activityEventStore.engine` decides where: `sqlite` in the data directory, or `postgres` in the main store's database, which needs `storeConfig.engine: postgres`. Empty, the default, means `postgres` with `enterprise.highAvailability.enabled` and management's own default, SQLite, otherwise. With persistence off, SQLite events live in an `emptyDir` and are lost on every restart, so a release on PostgreSQL without persistence should set `postgres`. Events already in SQLite are not moved; see [Turn HA on for a running release](ha.md#turn-ha-on-for-a-running-release) for the migration.

Management and signal each serve gRPC and HTTP/1.1 on one port. Their main Services, `<fullname>-management` and `<fullname>-signal`, carry both and set no `appProtocol` (`service.appProtocol`, empty by default), so any controller can use them and their type and addresses stay yours.

Controllers that read `appProtocol`, such as Gateway API implementations and Istio, choose the upstream protocol by port, not by request. Each component therefore has two more ClusterIP Services on the same port, one per protocol:

- `<fullname>-<component>-grpc` sets `appProtocol: kubernetes.io/h2c`, so gRPC goes upstream as HTTP/2 cleartext.
- `<fullname>-<component>-http` sets none, so the rest stays HTTP/1.1. A WebSocket upgrade cannot cross HTTP/2: on an h2c port, the backend answers 426 and a gateway such as Envoy Gateway 502.

Route each path to the Service for its protocol:

| Path | Service |
| --- | --- |
| `/api`, `/oauth2`, `/ws-proxy/management` | `<fullname>-management-http` |
| `/management.ManagementService`, `/management.ProxyService` | `<fullname>-management-grpc` |
| `/signalexchange.SignalExchange` | `<fullname>-signal-grpc` |
| `/ws-proxy/signal` | `<fullname>-signal-http` |
| `/relay` | `<fullname>-relay` |
| everything else | `<fullname>-dashboard` |

`/ws-proxy/management` and `/ws-proxy/signal` are the WebSocket proxies browser clients reach management and signal through, such as the dashboard's in-browser SSH and RDP. Native clients use gRPC. The chart's ingresses follow the table with their default `hosts`. A `hosts` list of your own replaces the default one, paths included, so repeat every path above that the ingress should carry, such as `/ws-proxy/management`. The HTTP ingresses, `<fullname>-management` and `<fullname>-signal-http`, point at the `-http` Services, and the gRPC ingresses, `<fullname>-management-grpc` and `<fullname>-signal`, at the `-grpc` ones. ingress-nginx ignores `appProtocol` and takes the protocol from its `backend-protocol` annotation instead.

`service.annotations` annotates the main Service only. Settings your ingress controller reads from the backend Service, such as GKE's `cloud.google.com/backend-config`, go in `service.grpcAnnotations` and `service.httpAnnotations`, which annotate the `-grpc` and `-http` Services.

For a `NodePort` STUN Service, `backend.split.relay.stunService.nodePorts` fixes the node port for each STUN port, for example `{"3478": 30478}`. STUN cannot go through a gateway UDP proxy, because peers would learn the proxy address as their reflexive address.

HTTP and gRPC ingresses are separate because ingress controllers often require different upstream protocol settings. Kubernetes Ingress does not expose UDP; enable both relay `config.stun.enabled` and `stunService.enabled`, then choose a suitable `LoadBalancer` or `NodePort` when clients need the chart's STUN endpoint.

### Metrics

With `metrics.enabled` (`config.metrics.enabled` for the relay), a component gets a ClusterIP Service of its own for its metrics, `<fullname>-<component>-metrics`, with one port named `metrics`. The main Services carry only the component's traffic, so a main Service of type `LoadBalancer` never publishes metrics. The chart's ServiceMonitors (`metrics.serviceMonitor.enabled`) scrape the `metrics` port, which only these Services have. The relay's health endpoint (`config.health.port`) is for the pod alone; no Service carries it.

### One load balancer for the relay

Peers reach the relay over WebSocket on TCP and, when the relay serves its own TLS, over QUIC on UDP at the same port. `relay.service.quic: true` adds that UDP port to the relay Service, and `relay.service.stun: true` adds the STUN ports, so one `LoadBalancer` and one address carry all three:

```yaml
backend:
  split:
    relay:
      config:
        exposedAddress: rels://relay.netbird.example.com:443
        tls:
          certFile: /certs/tls.crt
          keyFile: /certs/tls.key
        stun:
          enabled: true
      service:
        type: LoadBalancer
        port: 443
        quic: true
        stun: true
      volumes:
        - name: tls
          secret:
            secretName: relay-tls
      volumeMounts:
        - name: tls
          mountPath: /certs
          readOnly: true
```

That Service exposes TCP 443, UDP 443 and UDP 3478, and nothing else: metrics have a Service of their own (see [Metrics](#metrics)). `service.stun` fails the render without `config.stun.enabled`, and together with `stunService.enabled`, which would expose STUN twice. `quic` fails the render without `config.tls` or `config.letsencrypt`, because the relay starts no QUIC listener without TLS, and with an address that has a path, such as `rels://relay.netbird.example.com:443/relay`: the client reads everything after `rels://` as the host and port when it dials QUIC, so it fails and falls back to WebSocket. WebSocket always connects to `/relay`, whatever path the address has. Clients set to `NB_RELAY_TRANSPORT=prefer-quic` try QUIC first on every relay dial, so with `quic` off they wait about 5 seconds and log an error each time before falling back to WebSocket; the default, `auto`, tries both at once and has no delay. A Service that mixes TCP and UDP needs Kubernetes 1.26 or later and a load balancer that supports it. In per-pod mode each pod's Service gets the same ports.

To turn `quic` on or off for an existing release, upgrade with `--force` on Helm 3, or with `--server-side=true --force-conflicts` on Helm 4. A plain Helm 3 upgrade patches the live Service and the relay's workload (a Deployment, or a StatefulSet in per-pod mode) with a strategic merge, which tells ports apart by number only, so the TCP and UDP ports on the same number collapse:

- Turning `quic` on exits 0 but leaves the UDP port out of the Service and the workload. The relay listens for QUIC, nothing routes UDP to it, and clients stay on WebSocket without an error. Running the upgrade again changes nothing.
- Turning it off fails with `spec.ports: Required value`, and leaves the workload with no port on `container.port`. In per-pod mode the rollout stalls at the highest-numbered relay, which stops being ready; the others keep serving on the old revision. With one relay, the rollout stalls: the new pod never becomes ready, and the old one keeps serving.

Helm 3's `--force` replaces the objects in place, which keeps the Service's UID, cluster IP, load balancer address and TCP node port. The UDP node port changes each time `quic` is turned back on. `--force` also repairs a release that a plain upgrade left in either state.

With the default SQLite persistence, `--force` fails on management's PersistentVolumeClaim (`spec is immutable after creation`), and the release is marked failed. Point management at the claim the chart created, which keeps it and its data, in the same upgrade:

```bash
helm upgrade netbird charts/netbird --namespace netbird --reuse-values --force \
  --set backend.split.management.persistence.existingClaim=<fullname>-management \
  --set backend.split.relay.service.quic=true
```

Keep `existingClaim` set in your values from then on. The chart annotates the claim with `helm.sh/resource-policy: keep`, so Helm leaves it in place when it stops managing it. After a failed upgrade, Helm 3's `--reuse-values` takes the values of the last successful revision, not the failed one, so repeat the `quic` setting: without it, `--force` puts the Service back without the UDP port.

Then check the Service's ports:

```bash
kubectl get svc <fullname>-relay --namespace netbird -o jsonpath='{range .spec.ports[*]}{.name}={.port}/{.protocol} {end}'
```

In per-pod mode there is no `<fullname>-relay`: check each pod's Service, `<fullname>-relay-0`, `<fullname>-relay-1` and so on. `<fullname>-relay-headless` has only the TCP port, whatever `quic` is.

With `quic` on, it lists `http=<port>/TCP quic=<port>/UDP`, with `service.port` as `<port>`; with `quic` off, `http=<port>/TCP` and no `quic`. With `service.stun`, the `stun-<n>` ports follow in both cases. Upgrades that don't change `quic` are not affected.

`service.loadBalancerClass` (and `stunService.loadBalancerClass`) names the load balancer implementation, for a controller that only serves Services of its own class; it needs `type: LoadBalancer`.

#### AWS Load Balancer Controller

With an NLB from the [AWS Load Balancer Controller](https://kubernetes-sigs.github.io/aws-load-balancer-controller/), two annotations are needed for QUIC and STUN to work:

```yaml
backend:
  split:
    relay:
      service:
        type: LoadBalancer
        port: 443
        quic: true
        stun: true
        loadBalancerClass: service.k8s.aws/nlb
        annotations:
          service.beta.kubernetes.io/aws-load-balancer-scheme: internet-facing
          service.beta.kubernetes.io/aws-load-balancer-nlb-target-type: ip
          # TCP and UDP on 443 as one TCP_UDP listener.
          service.beta.kubernetes.io/aws-load-balancer-enable-tcp-udp-listener: "true"
          # Health checks on a TCP port the pod serves.
          service.beta.kubernetes.io/aws-load-balancer-healthcheck-port: "9090"
```

- Without `aws-load-balancer-enable-tcp-udp-listener`, the controller keeps one listener per port and drops the other protocol without an error: the NLB gets TCP 443 only, and peers fall back from QUIC to WebSocket. The controller's `EnableTCPUDPListener` feature gate does the same for every Service.
- The NLB health-checks a UDP target group over TCP on the traffic port. The relay serves no TCP on its STUN ports, so the STUN targets never become healthy and get no traffic. `aws-load-balancer-healthcheck-port` moves every target group's check to a TCP port the pod serves: the relay's metrics port (9090 by default) answers whether or not `config.metrics.enabled` renders its Service.
- `loadBalancerClass: service.k8s.aws/nlb` is needed when the controller's Service mutator webhook is off; with it on, the webhook sets the class.

### Probes and TLS

The default probes open a TCP connection to each component's main port. For management that is also a readiness check: it opens its port only once it has started, with its store, the IdP and its gRPC server ready.

With the embedded IdP, management's readiness probe can instead request the IdP's discovery document, which checks that the server answers. A probe you set is merged into the default, so set `tcpSocket: null` to leave one handler:

```yaml
backend:
  split:
    management:
      readinessProbe:
        tcpSocket: null
        httpGet:
          path: /oauth2/.well-known/openid-configuration
          port: http
```

When a component serves TLS itself, every TCP probe ends in a closed handshake, which the Go HTTP server logs as `TLS handshake error ... EOF`. The lines are harmless. To avoid them:

- **Management with a static certificate** (`--cert-file`, or `httpConfig.certFile`) and the embedded IdP: the request above with `scheme: HTTPS` under `httpGet`. It completes the handshake; the kubelet does not verify the certificate.
- **Management with Let's Encrypt** (`--letsencrypt-domain`, or `httpConfig.letsEncryptDomain`): keep the TCP readiness probe. The kubelet connects to the pod's address and sends no server name, which the automatic certificate manager refuses, so an HTTPS probe never passes.
- **Liveness, and signal's probes:** the `metrics` port, which every component serves over plain HTTP. The probe then checks that the process is up, not that its main port accepts connections; management serves metrics before its API, so a readiness probe there turns ready a little early.

```yaml
backend:
  split:
    management:
      livenessProbe:
        tcpSocket:
          port: metrics
```

The relay's `/health` endpoint is not a probe target: it dials the relay's public address, so a load balancer or DNS outage would fail it.

## Multiple relays

A relay only forwards traffic between peers connected to the same relay process. When several relay pods share one address, two peers can land on different pods and never reach each other, so the render fails when `backend.split.relay.replicaCount` is above 1 and `config.exposedAddressTemplate` is unset.

Setting `config.exposedAddressTemplate` switches the relay to per-pod mode. Each pod advertises the template with `%d` replaced by its ordinal:

```yaml
backend:
  split:
    relay:
      replicaCount: 3
      config:
        exposedAddressTemplate: rels://relay-%d.netbird.example.com:443
      ingress:
        enabled: true
        className: nginx
        tls:
          - secretName: relay-tls
            hosts:
              - relay-0.netbird.example.com
              - relay-1.netbird.example.com
              - relay-2.netbird.example.com
```

In per-pod mode the chart renders:

| Object | Name | Notes |
| --- | --- | --- |
| StatefulSet | `<fullname>-relay` | Replaces the Deployment. `podManagementPolicy: Parallel`. The ordinal comes from the `apps.kubernetes.io/pod-index` label, which needs Kubernetes 1.28 or later |
| Service, headless | `<fullname>-relay-headless` | The StatefulSet's governing Service; `http` port only |
| Service per pod | `<fullname>-relay-<ordinal>` | Selects one pod by `statefulset.kubernetes.io/pod-name`; takes `service.type` and `annotations`, so each can be its own `LoadBalancer`; `externalIPs` only with one replica |
| Ingress | `<fullname>-relay` | When `ingress.enabled`: one rule per pod, for that pod's hostname and path `/relay`. `ingress.hosts` is ignored; `className`, `annotations` and `tls` apply |
| PodDisruptionBudget | `<fullname>-relay` | `maxUnavailable: 1` when `replicaCount` is above 1; `podDisruptionBudget.enabled: false` turns it off |

The shared `<fullname>-relay` Service is not rendered in per-pod mode. Metrics go through the one `<fullname>-relay-metrics` Service, which selects every relay pod, so a ServiceMonitor scrapes each pod once. Update anything outside the chart that targets it, such as your own routes.

Management advertises every pod's address: `backend.split.management.config.relay.addresses` is replaced by the template rendered for ordinals `0` to `replicaCount - 1`. A client connects to the first relay that answers as its home relay, and dials a peer's relay when it differs from its own. When management runs in another release, set its `addresses` to the same list yourself.

Without `topologySpreadConstraints`, relay pods spread softly (`ScheduleAnyway`) over zones and nodes, so a node drain takes down one relay at a time. Setting `topologySpreadConstraints` replaces those defaults, in per-pod mode and otherwise. Management and signal get the same defaults with more than one replica; see [High availability](ha.md#spread-and-disruption-budgets).

`%d` must be in the hostname. Clients connect to `wss://<host>/relay` whatever path the address carries, and every pod serves the same port, so `rels://netbird.example.com:443/relay-%d` or `rels://netbird.example.com:44%d` would send every peer to any pod; the render rejects both. Leave the path out: with `service.quic`, an address with a path fails the render (see [One load balancer for the relay](#one-load-balancer-for-the-relay)). For the same reason, `service.externalIPs` is rejected with more than one per-pod relay: every per-pod Service would claim the same IP and port.

Each address needs a DNS name and a TLS certificate that cover it, for example a wildcard such as `*.netbird.example.com`. Switching an existing release to per-pod mode replaces the relay Deployment with the StatefulSet, so relayed connections drop once while clients reconnect to the new addresses. The STUN Service still selects every relay pod, because STUN holds no per-peer state.
