# NetBird on OpenShift

This example runs NetBird on OpenShift with the Red Hat certified UBI images, under the default `restricted-v2` SCC. It was tested on OpenShift 4.17.

| Host | Component | Route |
| --- | --- | --- |
| `netbird-dashboard.<apps domain>` | dashboard | edge, from the chart's Ingress |
| `netbird.<apps domain>` | management: API, `/oauth2`, gRPC | passthrough, from [`routes.yaml`](routes.yaml) |
| `netbird-signal.<apps domain>` | signal: gRPC | passthrough, from [`routes.yaml`](routes.yaml) |
| `netbird-relay-<n>.<apps domain>` | relay, one host per pod | edge, from the chart's Ingress |
| `netbird-flow.<apps domain>` | flow receiver: gRPC, enterprise edition only | edge with its own certificate, from the chart's Ingress |

## Why management and signal use passthrough Routes

NetBird clients and the dashboard reach management and signal over gRPC, which needs HTTP/2. The OpenShift router does not offer HTTP/2 to a Route that uses the router's default certificate, or that uses a certificate shared with another Route. An edge Route for gRPC therefore answers HTTP/1.1, and clients fail.

The example avoids this: management and signal terminate TLS with their own certificate, and the router passes the TLS connection through. The dashboard and relays need only HTTP/1.1 and WebSocket, so they use edge Routes on the router's default certificate.

## Before you start

You need a TLS certificate that covers `netbird.<apps domain>` and `netbird-signal.<apps domain>`, and `netbird-flow.<apps domain>` for the enterprise edition, for example a wildcard for the apps domain. Management and signal serve it to clients, so clients must trust it.

The dashboard and relays use the router's default certificate, so clients must trust that one too. On a default install the ingress operator signs it with a cluster CA that clients do not trust; [replace the default ingress certificate](https://docs.redhat.com/en/documentation/openshift_container_platform/4.17/html/security_and_compliance/configuring-certificates#replacing-default-ingress) with a trusted one first.

## Install

1. Find the apps domain:

   ```bash
   APPS=$(oc get ingresses.config cluster -o jsonpath='{.spec.domain}')
   ```

2. Create the namespace, the TLS Secret and the credentials Secret:

   ```bash
   oc create namespace netbird
   oc create secret tls netbird-tls -n netbird --cert=tls.crt --key=tls.key
   oc create secret generic netbird-credentials -n netbird \
     --from-literal=datastore-encryption-key="$(openssl rand -base64 32)" \
     --from-literal=session-cookie-key="$(openssl rand -base64 32)" \
     --from-literal=relay-auth-secret="$(openssl rand -base64 32)"
   ```

   Keep `datastore-encryption-key`. Management cannot read its store without it.

3. Replace `apps.example.com` with your apps domain, then create the Routes and install the chart:

   ```bash
   sed "s/apps\.example\.com/$APPS/g" charts/netbird/examples/openshift/values.yaml > openshift-values.yaml
   sed "s/apps\.example\.com/$APPS/g" charts/netbird/examples/openshift/routes.yaml | oc apply -n netbird -f -

   helm upgrade --install netbird charts/netbird --namespace netbird \
     --values openshift-values.yaml \
     --set backend.split.management.config.embeddedIdp.owner.email=admin@example.com \
     --set-string backend.split.management.config.embeddedIdp.owner.password='<password>'
   ```

   The owner is the first user of the embedded identity provider. To keep the password out of the release values, set `owner.passwordRef` to a Secret key that holds a bcrypt hash. Use `passwordRef` as well for a password that contains a backslash or a comma: `--set-string` treats both specially and would store a different password.

4. Open `https://netbird-dashboard.<apps domain>` and log in as the owner.

## Enterprise edition

The [enterprise edition](../../docs/enterprise.md) needs more than `edition: enterprise`: a license key, and for traffic flow a PostgreSQL store and NATS with JetStream. Set them as [`docs/enterprise.md`](../../docs/enterprise.md) describes. `values.yaml` already routes the flow receiver.

Peers send traffic flow to the receiver over gRPC. The receiver cannot terminate TLS itself, so it cannot use a passthrough Route like management and signal. It uses an edge Route instead, which carries gRPC only when all of these hold:

- HTTP/2 is turned on for the router. It is off by default. This setting affects every Route on the router that has its own certificate:

  ```bash
  oc -n openshift-ingress-operator annotate ingresscontrollers/default \
    ingress.operator.openshift.io/default-enable-http2=true
  ```

- The Route has its own certificate. `values.yaml` gives the receiver's Ingress `netbird-tls`, which must also cover `netbird-flow.<apps domain>`.
- The receiver's Service sets `appProtocol: h2c`, so the router speaks HTTP/2 to it. `values.yaml` sets it.

Without HTTP/2 on the router, the receiver's Route answers HTTP/1.1, and peers send no traffic flow. Nothing else fails. To check, this request must answer HTTP/2:

```bash
curl -s --http2 -o /dev/null -w '%{http_version}\n' -X POST -H 'content-type: application/grpc' \
  "https://netbird-flow.$APPS/flow.FlowService/Events"
```

## Notes

- `routes.yaml` names the Services `netbird-management` and `netbird-signal`. These names come from `fullnameOverride: netbird`. If you change `fullnameOverride`, change the Service names in `routes.yaml` to match.
- The relays run in per-pod mode with three replicas, and each pod gets its own hostname. Change `replicaCount` to run more or fewer relays. The Routes follow.
- The relays carry traffic over WebSocket only. QUIC needs UDP to the relay pods, and the router carries TCP only.
- A TCP probe on a TLS port logs a handshake error each time. Management's readiness probe requests the embedded IdP over HTTPS instead, and its liveness probe and both of signal's use the plain-HTTP metrics port. See "Probes and TLS" in [`docs/configuration.md`](../../docs/configuration.md#probes-and-tls).
