# High availability

`enterprise.highAvailability.enabled` runs management and signal as several replicas on the [enterprise edition](enterprise.md). The community edition has no HA: its management and signal keep their peers' state in each process, with no event bus between replicas, so the chart runs one replica of each and fails the render with more. The replicas share their state through services you host; the chart installs none of them and takes only their addresses:

| Service    | What for                                              | Requirement                                                   |
|------------|-------------------------------------------------------|---------------------------------------------------------------|
| PostgreSQL | The store, the activity events, the enterprise integrations and the embedded IdP | Every replica reaches the same databases                       |
| Redis      | Management's shared cache                             | One standalone server: no Redis Cluster or Sentinel            |
| NATS       | Network map updates between management replicas, and peer messages between signal replicas | At least 3 nodes. JetStream on when traffic flow runs (the default) |

This follows NetBird's [self-hosted enterprise guide](https://docs.netbird.io/selfhosted/enterprise). This version runs the separate management and signal images; the combined `netbird-server-cloud` image comes later.

## Install

1. Create the databases: one for the store and one for the embedded IdP (Dex keeps its own tables), for example `netbird` and `idp`.

2. Put the connection details in a Secret, in the namespace of management and signal:

   ```bash
   kubectl --namespace netbird create secret generic netbird-ha \
     --from-literal=store-dsn='host=postgres.example.internal user=netbird password=... dbname=netbird port=5432 sslmode=require' \
     --from-literal=idp-dsn='postgres://netbird:...@postgres.example.internal:5432/idp?sslmode=require' \
     --from-literal=redis-url='rediss://:...@redis.example.internal:6379/0' \
     --from-literal=nats-urls='nats://nats-0.example.internal:4222,nats://nats-1.example.internal:4222,nats://nats-2.example.internal:4222' \
     --from-literal=license-key='...'
   ```

   `redis-url` is one `redis://` or `rediss://` URL, password included. `nats-urls` lists the NATS servers, comma-separated.

3. Follow the [installation guide](installation.md), and layer [`examples/ha`](../examples/ha/values.yaml) over your values. It sets `edition: enterprise` and the license, turns `highAvailability` on, runs two replicas of management, signal and the flow receiver on PostgreSQL, and two per-pod relays. Change `exposedAddressTemplate` to your relay hostnames and `flowReceiver.config.address` to your domain:

   ```bash
   helm upgrade --install netbird charts/netbird --namespace netbird \
     --values values-production.yaml --values charts/netbird/examples/ha/values.yaml --wait
   ```

Every replica must use the same `dataStoreEncryptionKey` and IdP `sessionCookieEncryptionKey`. The chart already reads both from one place, `config` or its `*Ref`, so nothing changes there.

## Values

```yaml
edition: enterprise
enterprise:
  nats:
    urls: []           # or urlsRef: {name, key}, comma-separated
    urlsRef: {}
  highAvailability:
    enabled: true
    redis:
      url: ""          # or urlRef: {name, key}
      urlRef: {}
```

`enterprise.nats` is shared with [traffic flow](enterprise.md#traffic-flow). Inline `redis.url` and `nats.urls` go into the `<fullname>-enterprise` Secret, which management and signal read; a `urlRef` or `urlsRef` Secret must exist in the namespace of every component that reads it.

## What it renders

The variables are the ones the combined enterprise server sets from its own `server.ha` settings, so both run management and signal the same way:

| Component  | Variable                          | From                                   |
|------------|-----------------------------------|----------------------------------------|
| management | `NB_SINGLE_INSTANCE_MODE=false`   | `highAvailability.enabled` (`true` without HA) |
| management | `NB_CACHE_REDIS_ADDRESS`          | `highAvailability.redis.url` or `urlRef` |
| management | `NB_NATS_ENDPOINTS`               | `enterprise.nats.urls` or `urlsRef`    |
| management | `NB_ACTIVITY_EVENT_STORE_ENGINE=postgres`, `NB_ACTIVITY_EVENT_POSTGRES_DSN` | the store DSN; also without HA with `activityEventStore.engine: postgres` |
| management | `NETBIRD_CLOUD_POSTGRES_DSN`      | the store DSN; set on every enterprise release with a PostgreSQL store, HA or not, unless you set it yourself |
| signal     | `SINGLE_NODE_MODE=false`          | `highAvailability.enabled` (`true` without HA) |
| signal     | `NATS_ENDPOINTS`                  | `enterprise.nats.urls` or `urlsRef`    |

Management runs without its volume: each replica keeps only the geolocation databases, downloaded at start into an `emptyDir` (about 460 MB while unpacking), so leave room for that in any `ephemeral-storage` limit.

The render fails, naming the value to change, when:

- `edition` is not `enterprise`;
- Redis or NATS is not set;
- `storeConfig.engine` is not `postgres`, or the embedded IdP's `storage.type` is not `postgres` (with its own `dsn` or `dsnRef`);
- `management.persistence.enabled` is on: a `ReadWriteOnce` volume cannot be shared by the replicas;
- `management.overrideConfig` is set;
- `management.activityEventStore.engine` is `sqlite`.

Without `highAvailability.enabled`, the enterprise edition still fails to render with `replicaCount` above 1 on management or signal.

## Spread and disruption budgets

With `replicaCount` above 1, management, signal and the flow services get the same defaults as per-pod relays:

- **`topologySpreadConstraints`:** when empty, pods spread softly (`ScheduleAnyway`) over zones, then nodes. Setting it replaces those defaults with your list, as written.
- **`podDisruptionBudget`:** `maxUnavailable: 1`, so a node drain evicts one replica at a time. `podDisruptionBudget.enabled: false` turns it off.

## Relays and the load balancer

Relays share no state, so they scale differently: each pod gets its own address, never one address shared behind a load balancer. `examples/ha` runs two with `exposedAddressTemplate`; see [Multiple relays](configuration.md#multiple-relays).

Management's gRPC and HTTP and signal's gRPC go through your ingress or load balancer, which needs HTTP/2 and gRPC, as without HA. Peers reach any replica; Redis and NATS make the replicas agree.

## Limits

- **Rollouts drop connections.** Peers on a replaced management or signal pod reconnect to another replica; management does not drain its gRPC streams first.
- **Every management replica runs the IdP and EDR syncs.**
- **No Let's Encrypt in management or signal.** Each replica keeps its own ACME state: the CA's challenge reaches a random replica, and every restart requests a new certificate, which runs into Let's Encrypt's rate limits. Terminate TLS at your ingress or load balancer, or give the replicas a static certificate (for example from cert-manager, through `--cert-file`).
- **Readiness is a TCP check by default.** Management opens its port only once it has started; with the embedded IdP, the probe can request `/oauth2/.well-known/openid-configuration` instead (see [Probes and TLS](configuration.md#probes-and-tls)).

## Turn HA on for a running release

HA keeps nothing on the management volume, so everything there moves to PostgreSQL first. Back up as for [the switch to enterprise](enterprise.md#before-you-start), then:

1. **Relay addresses.** Create the DNS records and certificates for the per-pod relay hostnames in `exposedAddressTemplate`. Management advertises them as soon as it restarts, and relayed peers cannot connect until they resolve.

2. **Migrate every SQLite file** with [Migrate from SQLite to PostgreSQL](https://docs.netbird.io/selfhosted/maintenance/scaling/migrate-sqlite-to-postgresql). The enterprise edition keeps more files than the guide lists:

   | File | Goes to | Read from PostgreSQL |
   |------|---------|----------------------|
   | `store.db` | the store database | once `storeConfig.engine` is `postgres` |
   | `integrations.db` (SCIM, EDR and other integrations) | the store database | once `storeConfig.engine` is `postgres` |
   | `access_logs.db` | the store database | once `storeConfig.engine` is `postgres` |
   | `events.db` (activity) | the store database | with HA, or `activityEventStore.engine: postgres` |
   | `idp.db` (embedded IdP) | the IdP database | once `embeddedIdp.storage.type` is `postgres` |

   Load `store.db` before `integrations.db`. Both have an `extra_settings` table, with different columns, and both go to the store database. In the reverse order, the row with the account's traffic flow settings is lost.

   Compare the row count of every table after the copy. A tool such as pgloader can fail a table and still exit 0; on `integrations.db` it rejects the `falcon_edrs` booleans (`22P02 invalid input syntax for type numeric: "true"`) unless the boolean columns are cast explicitly. With the casts, pgloader still logs `42P16 multiple primary keys` for `aws_marketplace_subscriptions` and `aws_marketplace_products`. While both tables are empty, the errors are harmless; check their row counts like the others.

3. **Activity events.** If you move the store to PostgreSQL before turning HA on, set `backend.split.management.activityEventStore.engine: postgres` in the same upgrade. Without it, activity stays in `events.db` until HA switches it, and events written in between are not in the PostgreSQL copy.

4. **Turn HA on with one replica** of management on a freshly migrated database: two replicas starting together both create the missing schema, and one crashes once (`already exists`, `SQLSTATE 42710`) before recovering. Layer `examples/ha` and set `backend.split.management.replicaCount: 1`, wait for it to be ready, then upgrade again with the example's replica count.

5. **To go back**, run `helm upgrade` with the pre-HA values, not `helm rollback`. The management volume claim stays on the cluster (`helm.sh/resource-policy: keep`) while HA runs without it, and `helm rollback` fails on it: Helm 3 stops at the claim, and Helm 4 fails partway with the release back on one replica.

## Test

The end-to-end suite installs PostgreSQL, Redis and a 3-node NATS cluster with JetStream next to the chart, then runs `examples/ha`: `task chart:e2e HA=true`. The flow receiver (two replicas) and the enricher come up; with the suite's placeholder license they reject events, so no flow events are checked. Peers enroll through random replicas, connect directly and through the relay, enroll again while a management and a signal replica are replaced, and stay listed after every management replica restarts.
