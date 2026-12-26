# Enterprise edition

`edition: enterprise` runs NetBird enterprise on the same chart. It changes only what the enterprise build needs:

| Component  | Image                                                    | Environment                                                         |
|------------|----------------------------------------------------------|---------------------------------------------------------------------|
| management | `ghcr.io/netbirdio/management-cloud:0.85.2-enterprise.1` | `NB_SINGLE_INSTANCE_MODE=true`, `NETBIRD_ENCRYPTION_KEY` ([see below](#encryption-key)) |
| signal     | `ghcr.io/netbirdio/signal-cloud:0.85.2-enterprise.1`     | `SINGLE_NODE_MODE=true`                                             |
| relay      | `netbirdio/relay:0.85.2` (no enterprise build)           | —                                                                   |
| dashboard  | `ghcr.io/netbirdio/dashboard-cloud:v2.103.0`             | —                                                                   |
| flow receiver | `ghcr.io/netbirdio/flow-receiver-cloud:0.85.2-enterprise.1` | new; see [Traffic flow](#traffic-flow)                           |
| flow enricher | `ghcr.io/netbirdio/flow-enricher-cloud:0.85.2-enterprise.1` | new; see [Traffic flow](#traffic-flow)                           |

Management, signal and both flow services also get `NB_LICENSE_KEY` from `enterprise.licenseKey`.

The enterprise edition runs single instance by default: one replica of management and of signal. The chart fails to render with `replicaCount` above 1 on either, unless [high availability](ha.md) is on (`enterprise.highAvailability.enabled`), which shares their state through PostgreSQL, Redis and NATS you host. High availability is optional; traffic flow and the license work without it. With a PostgreSQL store, the enterprise integrations store uses the same database (`NETBIRD_CLOUD_POSTGRES_DSN`); with SQLite it stays in management's data directory. To give it a database of its own, set `NETBIRD_CLOUD_POSTGRES_DSN` in `env`, `envRaw` or `envFromSecret`, and the chart leaves it to you.

Every other value works as in the community edition, so the [installation](installation.md) and [configuration](configuration.md) guides apply as written.

## Values

Everything the enterprise edition adds is under `enterprise`, read only with `edition: enterprise`:

```yaml
edition: enterprise
enterprise:
  licenseKey:              # required; set exactly one
    value: ""
    secretKeyRef: {}       # {name, key}
  nats:                    # traffic flow (JetStream) and high availability
    urls: []
    urlsRef: {}            # {name, key}, comma-separated URLs
  highAvailability:
    enabled: false
    redis:
      url: ""
      urlRef: {}
  flowReceiver:
    enabled: true          # a component like the others: replicaCount, image, resources, ingress...
    config:
      address: ""          # required while enabled, such as https://netbird.example.com:443
      interval: 60s
  flowEnricher:
    enabled: true
```

Inline values (`licenseKey.value`, `nats.urls`, `highAvailability.redis.url`) go into the `<fullname>-enterprise` Secret, rendered in every namespace an enterprise component runs in. The flow services read the credentials they share with management from it too: the store DSN, the datastore key and the relay secret, when those are inline. Each namespace's copy holds only the keys of the components that run there, so a signal namespace of its own gets the license and the NATS URLs, never the store DSN or the datastore key. A `*Ref` Secret must exist in each namespace whose components read it.

## Install

1. Add the license key to the credentials Secret from the [installation guide](installation.md), for example as `license-key`.
2. Traffic flow is on by default. It needs NATS with JetStream and the PostgreSQL store; add their addresses to the Secret (see [Traffic flow](#traffic-flow)), or turn it off.
3. Add to your values file:

   ```yaml
   edition: enterprise
   enterprise:
     licenseKey:
       secretKeyRef:
         name: netbird-external-credentials
         key: license-key
     nats:
       urlsRef:
         name: netbird-external-credentials
         key: nats-urls
     flowReceiver:
       config:
         address: https://netbird.example.com:443
   ```

   Without traffic flow, replace `nats` and `flowReceiver` with:

   ```yaml
     flowReceiver:
       enabled: false
     flowEnricher:
       enabled: false
   ```

Then install with the guide's command:

```bash
helm upgrade --install netbird charts/netbird --namespace netbird --create-namespace --values values-production.yaml --wait
```

An `image.repository` or `image.tag` you set wins over the edition's default, for example to pull from a mirror. Leave both empty to follow the edition. A community repository or tag (`netbirdio/management`, `0.85.2`) fails the render, since it would keep the community build or ask the enterprise repository for a tag it does not have. So does a plain release tag on management or signal (`0.83.0`, `v0.83.0`), such as an older release left pinned in the values. Other tags, such as CI or development builds, pass unchecked, and an `image.digest` pins the image regardless of its tag.

`global.imageRegistry` is prefixed to the full repository, so a mirror serves the enterprise images under `<registry>/ghcr.io/netbirdio/` and the community ones under `<registry>/netbirdio/`. That matches a pull-through cache per upstream registry. To use one flat layout instead, set each component's `image.repository`.

## Encryption key

Management encrypts the enterprise integrations store with `NETBIRD_ENCRYPTION_KEY`. It must equal the datastore encryption key, so the chart reads it from the same place: `config.dataStoreEncryptionKey` or `config.dataStoreEncryptionKeyRef`. Never rotate it.

With `overrideConfig` the chart sets no credentials, so set `NETBIRD_ENCRYPTION_KEY` yourself; the render fails without it:

```yaml
backend:
  split:
    management:
      envFromSecret:
        NETBIRD_ENCRYPTION_KEY: netbird-external-credentials/datastore-encryption-key
```

## License

`enterprise.licenseKey` is required: set `value`, or `secretKeyRef` to a key in a Secret you manage. The render fails when neither is set, or both. The chart passes it as `NB_LICENSE_KEY` to management, signal and both flow services, and the variable is reserved: an `NB_LICENSE_KEY` in any component's `env`, `envRaw` or `envFromSecret` fails the render, naming where it is set. Move it to `enterprise.licenseKey`.

Every service validates the key against `https://license.netbird.io` and needs egress to it; `NETBIRD_LICENSE_SERVER_BASE_URL` in each service's `env` overrides the address. Until the key validates, management keeps the paid modules off, signal relays no messages between [HA](ha.md) replicas, and the flow services reject and skip events.

## Traffic flow

Peers report their connections to the flow receiver, which queues the events in NATS JetStream. The flow enricher reads them, adds the peers' and resources' details from the management database, and stores them there; management shows them in the dashboard. Both run by default; set `enterprise.flowReceiver.enabled` and `enterprise.flowEnricher.enabled` to `false` to opt out.

| Needs | Why |
|-------|-----|
| NATS with JetStream (`nats-server --jetstream`), in `enterprise.nats` | The receiver creates the `NETBIRD_FLOW_EVENTS` stream (`flowReceiver.config.natsStream`) and the enricher consumes it. One cluster serves this and high availability. |
| `storeConfig.engine: postgres` | The enricher reads and writes the management database, and management opens its traffic event store there at start-up whenever it advertises the receiver. With `overrideConfig`, set `NB_TRAFFIC_EVENT_POSTGRES_DSN` in management's `env` or `envFromSecret`; the render fails without it. |
| `flowReceiver.config.address`, routed to the receiver's Service | Required while the receiver is enabled. Management gives peers this address (`NB_TRAFFIC_FLOW_ADDRESS`) and `flowReceiver.config.interval` (`NB_TRAFFIC_FLOW_INTERVAL`, default `60s`); without an interval peers get no flow configuration. Route the gRPC path `/flow.FlowService` on it, like signal's: `flowReceiver.ingress` does it with an Ingress. |

The receiver checks peers' tokens with the relay secret (`backend.split.relay.config.authSecret` or `authSecretRef`), which management signs them with. The enricher decrypts the management store with the datastore encryption key, so it uses management's (`backend.split.management.config.dataStoreEncryptionKey` or its `Ref`). When management runs outside this release, set the same key in `enterprise.flowEnricher.config.dataStoreEncryptionKey` or `dataStoreEncryptionKeyRef`; the render fails without one, and when both inline keys are set and differ.

Both services scale on their own with `replicaCount`, without high availability: receivers share no state, and enricher replicas share one JetStream consumer, so each event is stored once. With more than one replica they get the same spread and disruption budget defaults as management ([Spread and disruption budgets](ha.md#spread-and-disruption-budgets)). `flowEnricher.config.retentionPeriod` sets how long events are kept (the enricher's default is 24h).

The receiver creates the stream with one replica (JetStream R1), on whichever NATS server takes it. NATS clustered for high availability keeps serving, but events still queued on that server are lost if it goes down before the enricher reads them.

### Receivers and enrichers in different clusters

The receiver and the enricher only share the NATS stream, so they can run in different releases or clusters. Management only needs the receiver's public address, so it can run without either one:

- **Management** advertises `flowReceiver.config.address` and `config.interval` whenever the address is set, even with `flowReceiver.enabled: false` in its release, and then needs the PostgreSQL store for traffic events.
- **Receivers** need the same NATS cluster and stream name (`config.natsStream`) as the enrichers, and the same relay secret as management, which signs the peers' tokens with it.
- **Enrichers** need the same NATS cluster and stream name, management's store DSN, and management's datastore key (`flowEnricher.config.dataStoreEncryptionKey` when management is not in their release).

Run at least one enricher somewhere: with receivers only, flow events build up in NATS and never reach the dashboard. An enricher that starts before any receiver has created the stream restarts until one does.

### Ingress for the receiver

The receiver speaks gRPC over HTTP/2 cleartext. Its Service sets `appProtocol: kubernetes.io/h2c`, which Gateway API implementations read, but most ingress controllers ignore it and call the receiver over HTTP/1.1: peers then log `flow receiver sent no headers`, and the controller answers 500. Tell the controller explicitly:

```yaml
enterprise:
  flowReceiver:
    # Traefik: on the Service.
    service:
      annotations:
        traefik.ingress.kubernetes.io/service.serversscheme: h2c
    # ingress-nginx: on the Ingress.
    ingress:
      enabled: true
      annotations:
        nginx.ingress.kubernetes.io/backend-protocol: GRPC
```

## Switch a community release to enterprise

A community release becomes enterprise with one `helm upgrade` of the same release. The chart renders the same resources under the same names and selectors, so Helm patches them in place: management keeps its volume or database, the credentials Secrets keep their values, and connected peers stay enrolled. The enterprise tables are created when management-cloud first starts. There is no separate schema migration.

The end-to-end suite runs this switch: `NB_E2E_FROM_EDITION=community task chart:e2e EDITION=enterprise`.

### Before you start

- **Back up first**, before the version upgrade below. Going back to the community edition after the switch is not supported; restoring this backup is the way back. Back up both management databases:
  - **Store:** with the default SQLite store, snapshot the management volume (`<release>-management` PersistentVolumeClaim). With Postgres, dump the database.
  - **Embedded IdP:** by default it keeps `idp.db` on the same volume, even when the store is on Postgres, so snapshot the volume too. With `embeddedIdp.storage.type: postgres`, dump that database instead.
- **Same backend version.** Management and signal must run the version the enterprise build is based on: `0.85.2` for `0.85.2-enterprise.1`. If your release pins an older version, upgrade it on the community edition first. A pinned `image.digest` wins over the tag, so clear it too:

  ```bash
  helm upgrade netbird charts/netbird --namespace netbird --reuse-values \
    --set backend.split.management.image.tag=0.85.2 \
    --set backend.split.management.image.digest=null \
    --set backend.split.signal.image.tag=0.85.2 \
    --set backend.split.signal.image.digest=null
  kubectl get deployments --namespace netbird \
    -o custom-columns='NAME:.metadata.name,IMAGE:.spec.template.spec.containers[0].image'
  ```

  Management and signal must both show `0.85.2`. If your release runs a newer version than the enterprise default, wait for a chart release at that version; never move the store to an older management.
- **No MySQL.** NetBird 0.82.0 removed the MySQL store: management refuses to start with it, and the chart refuses to render it. On MySQL, [migrate to PostgreSQL](https://docs.netbird.io/selfhosted/migration/mysql-to-postgresql) while still on 0.81.x, with the tool from the [v0.81.5 release](https://github.com/netbirdio/netbird/releases/tag/v0.81.5), before the upgrade above.
- **Single instance.** Set `replicaCount` to 1 for management and signal. Turn on [high availability](ha.md) after the switch, if you want it.
- **License and traffic flow.** Add the `enterprise` block from [Install](#install) to the values you upgrade with: the license key, and either NATS on a PostgreSQL store for traffic flow or both flow services turned off.

### Switch

1. Export the release's values:

   ```bash
   helm get values netbird --namespace netbird --output yaml > netbird-values.yaml
   ```

2. Delete the `repository`, `tag` and `digest` of every `image` block under `dashboard` and `backend.split.management` and `signal`. Values you set win over the edition's, so a leftover community `repository` or `tag` stops the render, and a leftover `digest` pins the enterprise repository to a community image that does not exist there. The relay's image stays as it is. If you skip this, the render stops with `... is the community image`. `helm upgrade --reuse-values --set edition=enterprise` keeps them and stops the same way.

3. Keep the release name, the namespace and `dataStoreEncryptionKey` (or `dataStoreEncryptionKeyRef`) unchanged. `NETBIRD_ENCRYPTION_KEY` is read from that key, and changing it makes the existing store unreadable.

4. Check what changes. Put the `enterprise` block in `enterprise-values.yaml`. Expect new images and the enterprise environment, and no resource deleted; the only new resources are the flow services and the `<fullname>-enterprise` Secret:

   ```bash
   helm get manifest netbird --namespace netbird > before.yaml
   helm template netbird charts/netbird --namespace netbird -f netbird-values.yaml -f enterprise-values.yaml --set edition=enterprise > after.yaml
   diff before.yaml after.yaml
   ```

5. Upgrade the release:

   ```bash
   helm upgrade netbird charts/netbird --namespace netbird -f netbird-values.yaml -f enterprise-values.yaml --set edition=enterprise --wait --timeout 10m
   ```

   Management restarts; peers reconnect once it is ready.

### Verify

```bash
kubectl --namespace netbird get deployments -o custom-columns=NAME:.metadata.name,IMAGE:.spec.template.spec.containers[0].image
kubectl --namespace netbird logs deployment/netbird-management | grep "Starting CloudServer"
```

Management, signal and the dashboard run the `-cloud` images, the relay keeps `netbirdio/relay`, and management logs `Starting CloudServer`. Your peers are still listed in the dashboard.
