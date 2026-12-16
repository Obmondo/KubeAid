# stalwart

[Stalwart](https://stalw.art) is an open-source (AGPL-3.0) mail and collaboration server: SMTP,
IMAP, POP3, JMAP, CalDAV/CardDAV and ManageSieve, with built-in spam filtering and DKIM/SPF/DMARC.
It ships as a single binary.

This chart wraps the community `stalwart` chart from HelmForge (`https://repo.helmforge.dev`), under the
`stalwart:` key. HelmForge runs the StatefulSet, the Services and the Ingress. This chart adds what HelmForge
leaves out: `config.json`, the plan (`templates/object.yaml`), the certificate and the stores.

## Layout

| Concern | Backend | Configured in |
| --- | --- | --- |
| Data store (accounts, mailboxes, settings) | CNPG PostgreSQL (`global.postgresql`, via kubeaid-addons) | `config.json` (ConfigMap) |
| Full-text search | Same PostgreSQL (`SearchStore: Default`) | plan |
| Message blobs | Same PostgreSQL by default; S3 with `s3.enabled` | plan |
| In-memory store + cluster coordinator | Redis (opstree `Redis` CR), or Redis with Sentinel (`global.redis`, via kubeaid-addons) | plan |
| Login | Keycloak through an OIDC directory | plan |
| TLS for SMTP/IMAP | cert-manager `Certificate`, mounted at `/etc/stalwart/tls` | plan |

Stalwart reads **only the data store** from `config.json`. Every other setting lives in the
database. The chart therefore renders an NDJSON
[plan](https://stalw.art/docs/management/cli/plan-format) from the values. An Argo CD **PostSync
Job** applies it with `stalwart-cli apply` on every sync.

Every operation in the plan is an `upsert` or an `update`, so re-applying it converges to the same
state.

Because all state is in PostgreSQL, Redis and (optionally) S3, the pods are stateless. Run 2+ replicas once the
shared stores are set (step 4 below).

Network exposure:

- **Mail** (25, 465, 993, 4190) goes through the `<release>-mail` Service, a `LoadBalancer` with
  `externalTrafficPolicy: Local` by default.
- **HTTP** (WebUI `/admin` and `/account`, JMAP, CalDAV/CardDAV, autoconfig) goes through the
  Ingress and the `<release>-http` Service to Stalwart's plain-HTTP listener on 8080. TLS terminates
  at the ingress.

Port 587 and plain IMAP 143 have no listener in Stalwart's default configuration and are not
exposed. Mail clients use 465 (implicit TLS) and 993.

## Prerequisites

- Operators: cloudnative-pg, redis-operator (opstree), cert-manager, and stakater/reloader.
  Reloader restarts the pods when the certificate renews, because Stalwart reads certificate files
  at load time.
- With `s3.enabled: true`, an S3 bucket and a user for it. On RustFS, follow the user == bucket
  layout. The store must answer quickly: every message is written to it before the SMTP session
  gets its reply, so a slow S3 shows up directly as slow sending and receiving.
- Secrets in the namespace. Use SealedSecrets in kubeaid-config:

  | Secret | Keys |
  | --- | --- |
  | `stalwart-admin` | `STALWART_RECOVERY_ADMIN` = `admin:<password>`, for the Stalwart pods. `STALWART_USER` + `STALWART_PASSWORD`, or `STALWART_TOKEN` (API key), for the plan Job (`plan.existingSecret`) |
  | `stalwart-s3` (only with `s3.enabled`) | `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` |
  | `stalwart-redis` (only with `global.redis.enabled`, set `global.redis.existingSecret` to it) | `password`: Redis, the Sentinels and Stalwart use it |

  The Stalwart pods get every key of `stalwart-admin` as an environment variable. The first install
  needs `STALWART_RECOVERY_ADMIN`: the chart always ships a `config.json`, so Stalwart never enters
  bootstrap mode and prints no temporary password.
- Egress from the pods to:
  - `github.com`: the WebUI bundle is downloaded at startup.
  - The Keycloak issuer.
  - The S3 endpoint, if S3 is enabled.
  - Outbound SMTP on port 25.

## Keycloak

Create a **public** client for the WebUI. Keycloak has no Client ID Metadata Document support, so
Stalwart uses a static client id.

1. Create a client with Client ID `stalwart-webui` (`oidc.webuiClientId`):
   - Set **Client authentication** to off.
   - Under **Standard flow**, turn it on.
2. Set **Valid redirect URIs** to:
   - `https://<hostname>/admin/oauth/callback`
   - `https://<hostname>/account/oauth/callback`
3. Under Advanced, set **Proof Key for Code Exchange Code Challenge Method** to `S256`.
4. Add an audience mapper. In client scopes, open `stalwart-webui-dedicated` → Add mapper → By
   configuration → **Audience**:
   - Set Included Client Audience to `stalwart-webui`.
   - Turn **Add to access token** on.

   Stalwart rejects tokens whose `aud` does not match `acceptedAudiences`.
5. Create the client scope that the WebUI requests. Without it, Keycloak rejects the login with
   `Invalid scopes: openid email urn:stalwart:oauth:scope:full`.
   - In Client scopes → Create client scope, set Name to `urn:stalwart:oauth:scope:full` (exactly),
     Type to None, Protocol to OpenID Connect, and turn **Include in token scope** on.
   - On the `stalwart-webui` client, add it as an **Optional** client scope.

   Keep this scope on `stalwart-webui` only. Never make it a realm default: a token carrying it gets
   the account's full permissions, which for an administrator includes managing the server.
6. Optional: add a **Group Membership** mapper with token claim `groups` and Full group path off.
   Then set `oidc.claimGroups: groups`.

Accounts are created on the first Keycloak login. Mail for an address that has never logged in is
rejected until the account exists. Pre-create mailboxes with `plan.extra`, using `Account` upserts.

Mail apps such as Thunderbird and phones cannot obtain Keycloak tokens themselves. Users sign in to
`https://<hostname>/account` through Keycloak and create an **app password** for IMAP and SMTP.

## Rollout

1. Prepare the secrets, and set the values. Example:

   ```yaml
   hostname: mail.example.com
   domains: [example.com]
   oidc:
     enabled: true
     issuerUrl: https://<keycloak>/realms/<realm>
     usernameDomain: example.com
   stalwart:
     ingress:
       ingressClassName: traefik
       hosts:
         - host: mail.example.com
           paths: [{path: /, pathType: Prefix, portName: management}]
       tls:
         - secretName: stalwart-tls
           hosts: [mail.example.com]
   ```

2. Sync with `stalwart.replicaCount: 1`. The PostSync Job applies the plan. Check it with
   `kubectl logs job/stalwart-plan`.
3. Restart once so that the new in-memory store, coordinator and blob store take effect:
   `kubectl rollout restart sts/stalwart`.
4. Set `stalwart.replicaCount: 2` and sync. Every pod reads the same configuration from PostgreSQL. Check
   that they coordinate: `redis-cli PUBSUB NUMSUB stwt.agora` should equal the replica count.
5. Publish DNS: MX, SPF, DKIM (the WebUI shows the records per domain), DMARC, and the PTR of the
   LoadBalancer IP. With external-dns, see [DNS records](#dns-records).
6. Create a permanent admin, or an API key for `plan.existingSecret`. Then drop
   `STALWART_RECOVERY_ADMIN` from the secret, because Stalwart discourages keeping it on
   production.

Do not raise `stalwart.replicaCount` above 1 before step 3. Pods that start before the shared stores exist
would each run with local in-memory state.

Switching `s3.enabled` on a running server does not move existing blobs. Messages stored before
the switch become unreadable, so choose the blob store before real mail arrives.

**Upgrade from v1.1.1.** Back up the database first. Stalwart 1.2.4 migrates configuration records
at startup and adds administrator permissions for branding and messaging gateways. To add them, set
`stalwart.extraEnv: [{name: STALWART_UPDATE_ROLE_PERMISSIONS, value: "true"}]` in the sync that changes
the image. Remove it in the next sync.

**Upgrade from the chart's own StatefulSet.** The StatefulSet and the `<release>-mail` Service keep
their names and update in place. The HTTP Service is now `<release>-http`. Values for the pods, the
Services and the Ingress move under `stalwart:`. `mailService.loadBalancerIP` is gone: request the
address with your load balancer's Service annotation in `stalwart.service.mail.annotations` before
the upgrade, or the mail IP can change.

## Values shared with HelmForge

The HelmForge chart takes names as fixed values, so some names are set in two places. The render
fails when they no longer match:

| This chart | `stalwart:` |
| --- | --- |
| `database.existingSecret`, or `<global.postgresql.instanceName>-pgsql-app` | `extraEnvFrom` entry with prefix `STALWART_DB_` |
| `global.redis.existingSecret` | `extraEnvFrom` entry with prefix `STALWART_REDIS_` |
| `s3.enabled` | `extraEnvFrom` entry with prefix `STALWART_S3_` |
| `tls.secretName` | `extraVolumes` + `extraVolumeMounts` at `/etc/stalwart/tls` |
| `hostname` | `ingress.hosts` |

Helm replaces lists, so to change one `extraEnvFrom` or `extraVolumes` entry, copy the whole list from
`values.yaml`. `extraEnv` is free for your own variables. Reloader restarts the pods when a mounted
or referenced ConfigMap or Secret changes (`reloader.stakater.com/auto`).

## High availability

[`examples/values-ha.yaml`](examples/values-ha.yaml) runs three Stalwart pods, each on its own node,
with PostgreSQL in synchronous replication (`global.postgresql.synchronous`) and Redis with
Sentinel (`global.redis`), both from kubeaid-addons. It needs at least three nodes. Add it after
your own values file. Its pod anti-affinity expects the release name `stalwart`, and Redis expects
the Secret `stalwart-redis` (see [Prerequisites](#prerequisites)).

Roll it out in the order of [Rollout](#rollout):

1. Sync with the file and `stalwart.replicaCount: 1`. The PostSync Job sets the in-memory store to Redis
   Sentinel. On a running server the standalone Redis goes away in the same sync, so Stalwart has
   no in-memory store until the restart.
2. Restart: `kubectl rollout restart sts/stalwart`.
3. Sync with the file's `stalwart.replicaCount: 3`.

Good to know:

- **Writes pause when no standby is in sync.** With `dataDurability: required`, every commit waits
  for one standby. If no standby is available, Stalwart cannot write. That is intended: sending
  servers retry later.
- **Check the connections.** Each Stalwart pod opens its own PostgreSQL connections. At peak,
  `SELECT count(*) FROM pg_stat_activity;` must stay well below `SHOW max_connections;`. If not,
  raise `max_connections` in `global.postgresql.parameters`.
- **Periodic tasks run on every pod.** From the
  [Stalwart topology docs](https://stalw.art/docs/cluster/deployment/topology/): "Each node that runs
  the `taskScheduler` task queues its own copy of every periodic task". This chart sets no node
  roles, so every pod does that.
- **Outbound mail leaves from every pod.** The same page says that SPF and reverse DNS "must
  therefore cover the addresses of every node in the transfer group".
- **Network policies.** With `global.netpol.enabled` and `global.redis.netpol`, only Stalwart, the
  redis-operator and the Redis pods themselves can reach Redis and the Sentinels.

## Spam filter DNS blocklists

Stalwart queries its built-in DNS blocklists (DNSBLs) for every message, through the cluster's
resolver. A list that hangs costs up to the resolver timeout times its attempts, 10s by default, on
every SMTP transaction. `spamFilter.disabledDnsbl` turns such lists off by rule name. By default it
disables `STWT_SURBL_DOMAIN`, because `multi.surbl.org` answers SERVFAIL after about 8s through
public resolvers.

Spamhaus and URIBL also refuse queries that arrive through public resolvers. They answer with their
"blocked" codes (`127.255.255.254`, `127.0.0.1`), which Stalwart ignores, so they do not delay mail
but give no protection either. They need a dedicated recursive resolver.

## Client IP behind the LoadBalancer

SPF checks, DNSBLs and rate limiting need the real client IP. `externalTrafficPolicy: Local`
preserves it with MetalLB, and with any LoadBalancer that forwards packets without proxying them.

Behind a proxying load balancer, such as the Hetzner Cloud LB, enable PROXY protocol on the load
balancer. Also enable it on Stalwart's listeners through a `Listener` upsert in `plan.extra`.

## DNS records

With external-dns in the cluster, list the mail records in `dnsEndpoints`. The chart renders them into one
`DNSEndpoint`. external-dns needs the `crd` source, and `TXT` in `managedRecordTypes` for SPF and DKIM:

```yaml
dnsEndpoints:
  - dnsName: _spf.example.com
    recordType: TXT
    targets:
      - v=spf1 ip4:192.0.2.10 -all
  - dnsName: <selector>._domainkey.example.com
    recordType: TXT
    targets:
      - v=DKIM1; k=rsa; p=<public key from the WebUI>
```

external-dns changes only the records it owns. Records made by hand or owned by another cluster's external-dns,
for example MX and SPF at a zone apex, stay in the DNS provider. Point them at names in this list, such as
`include:_spf.example.com`.

## JMAP for a webmail

A webmail such as [Bulwark](../bulwark-mail/README.md) runs in the browser and calls JMAP. When JMAP is on another
host, Stalwart must send CORS headers. Instead, put JMAP on the webmail's host. `jmapIngress` renders an Ingress
that sends only `/jmap` and `/.well-known/jmap` to Stalwart, so the admin and account WebUI stay on
`stalwart.ingress`:

```yaml
jmapIngress:
  ingressClassName: traefik
  hosts:
    - webmail.example.com
```

Set the webmail's JMAP URL to `https://webmail.example.com`. Without `jmapIngress.tls`, Traefik serves the
certificate that another Ingress loaded for the host, such as the webmail's Ingress. Check that the JMAP session
at `https://webmail.example.com/.well-known/jmap` lists URLs on that host.

## Verified

Tested with Stalwart v1.1.1 and stalwart-cli 2.0.0, as an internal pilot on kcm: two replicas,
CNPG PostgreSQL 17, opstree Redis 7.2, and the WebUI behind traefik-internal. Results:

- **Apply:** the plan applies cleanly, and re-applying creates no duplicates.
- **Coordination:** both pods subscribe to the coordination channel.
- **Keycloak:** WebUI login creates the account on first sign-in.
- **Mail clients:** an app password works for SMTP (465) and IMAP (993) from Thunderbird.
- **Delivery:** mail received on one pod is stored and shows up through the other. A small message
  takes about a second.
- **S3:** blobs on RustFS also work, but a RustFS that takes several seconds per PUT stalls every
  SMTP transaction. kcm therefore keeps blobs in PostgreSQL.

Not yet tested: public exposure on port 25, DKIM signing, and delivery to external domains.
