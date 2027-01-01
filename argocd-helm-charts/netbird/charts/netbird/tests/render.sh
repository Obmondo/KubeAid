#!/usr/bin/env bash
# Render-only chart checks. Run: charts/netbird/tests/render.sh
set -euo pipefail
chart="$(cd "$(dirname "$0")/.." && pwd)"
render() { helm template t "$chart" --namespace netbird --skip-tests "$@"; }
fails_with() { local want="$1"; shift; local out; if out="$(render "$@" 2>&1)"; then echo "FAIL: render passed, want error: $want"; exit 1; fi; grep -qiF -- "$want" <<<"$out" || { echo "FAIL: want error '$want', got: $out"; exit 1; }; }
has() { grep -qF -- "$1" <<<"$2" || { echo "FAIL: missing '$1'"; exit 1; }; }
lacks() { ! grep -qF -- "$1" <<<"$2" || { echo "FAIL: unexpected '$1'"; exit 1; }; }

required=(
  --set backend.split.management.config.dataStoreEncryptionKey=datastore-key
  --set backend.split.management.config.embeddedIdp.sessionCookieEncryptionKey=cookie-key
  --set backend.split.relay.config.authSecret=relay-secret
)
# The enterprise edition without traffic flow, which needs NATS and Postgres.
enterprise=(--set edition=enterprise --set enterprise.licenseKey.value=license --set enterprise.flowReceiver.enabled=false --set enterprise.flowEnricher.enabled=false)

# 1. No generation: every required credential needs a value or a ref.
fails_with "backend.split.relay.config.authSecretRef is required" "${required[@]:0:4}"
fails_with "dataStoreEncryptionKeyRef is required" "${required[@]:2:4}"
fails_with "sessionCookieEncryptionKeyRef is required" "${required[@]:0:2}" "${required[@]:4:2}"

# 2. Rendering is deterministic without a cluster.
a="$(render "${required[@]}" --set backend.split.management.config.embeddedIdp.owner.email=a@b.c --set backend.split.management.config.embeddedIdp.owner.password=pw)"
b="$(render "${required[@]}" --set backend.split.management.config.embeddedIdp.owner.email=a@b.c --set backend.split.management.config.embeddedIdp.owner.password=pw | sed '/owner-password-hash/d')"
test "$(sed '/owner-password-hash/d' <<<"$a")" = "$b" || { echo "FAIL: renders differ"; exit 1; }

# 3. The cookie key is not required when the embedded IdP is disabled.
out="$(render "${required[@]:0:2}" "${required[@]:4:2}" --set backend.split.management.config.embeddedIdp.enabled=false)"
lacks NB_IDP_SESSION_COOKIE_ENCRYPTION_KEY "$out"
lacks idp-session-cookie-encryption-key "$out"

# 4. Inline secret fields go to the Secret, never the ConfigMap.
out="$(render "${required[@]}" \
  --set backend.split.management.config.turnConfig.secret=turn-secret-value \
  --set backend.split.management.config.signal.password=signal-password-value \
  --set 'backend.split.management.config.stuns[0].uri=stun:x:3478' --set 'backend.split.management.config.stuns[0].password=stun-password-value' \
  --set 'backend.split.management.config.turnConfig.turns[0].uri=turn:x:3478' --set 'backend.split.management.config.turnConfig.turns[0].password=turn-password-value' \
  --set backend.split.management.config.embeddedIdp.storage.config.dsn=dsn-value)"
configmap="$(awk '/^kind: ConfigMap/,/^---/' <<<"$out")"
for v in turn-secret-value signal-password-value stun-password-value turn-password-value dsn-value; do
  lacks "$v" "$configmap"; has "$v" "$out"
done
for p in NB_MANAGEMENT_TURN_SECRET NB_MANAGEMENT_SIGNAL_PASSWORD NB_MANAGEMENT_STUN_PASSWORD_0 NB_MANAGEMENT_TURN_PASSWORD_0 NB_IDP_STORAGE_DSN; do
  has "{{ .$p }}" "$configmap"
done

# 5. Inline values that are already placeholders stay in the ConfigMap.
out="$(render "${required[@]}" --set-json 'backend.split.management.config.turnConfig.secret="{{ .MY_TURN }}"')"
has '"secret": "{{ .MY_TURN }}"' "$out"
lacks NB_MANAGEMENT_TURN_SECRET "$out"

# 6. References only: the chart renders no Secret.
out="$(render --values "$chart/tests/values/secret-refs.yaml")"
lacks "kind: Secret" "$out"

# 7. A user env var cannot shadow a chart-managed one.
fails_with "NB_AUTH_SECRET is set more than once" "${required[@]}" --set backend.split.relay.envFromSecret.NB_AUTH_SECRET=s/k
fails_with "NB_RELAY_AUTH_SECRET is set more than once" "${required[@]}" --set backend.split.management.env.NB_RELAY_AUTH_SECRET=x

# 8. Selectors keep the v1 form <chart>-<component>, for any release name.
out="$(render "${required[@]}")"
has "app.kubernetes.io/name: netbird-management" "$out"
lacks "app.kubernetes.io/name: t-netbird" "$out"

# 9. A v1 values file (top-level management/signal/relay) is rejected.
fails_with "additional propert" "${required[@]}" --set management.enabled=true
fails_with "imagePullSecrets" "${required[@]}" --set "dashboard.imagePullSecrets[0].name=r"
fails_with "ingress" "${required[@]}" --set backend.split.signal.ingress.enabled=true

# 9b. A long nameOverride keeps the component suffix, so selectors stay distinct.
out="$(render "${required[@]}" --set nameOverride=$(printf 'n%.0s' {1..70}))"
[ "$(grep -o 'app.kubernetes.io/name: .*' <<<"$out" | sort -u | wc -l)" -ge 4 ] || { echo "FAIL: selectors collide with a long nameOverride"; exit 1; }
has "nnnnnn-management" "$out"

# 10. One ServiceMonitor per component with metrics, selecting only that component.
out="$(render "${required[@]}" --set metrics.serviceMonitor.enabled=true --set backend.split.signal.metrics.enabled=true --show-only templates/monitoring/service-monitor.yaml)"
test "$(grep -c "^kind: ServiceMonitor" <<<"$out")" = 1 || { echo "FAIL: want 1 ServiceMonitor"; exit 1; }
has "app.kubernetes.io/name: netbird-signal" "$out"

# 11. Embedded IdP disabled: no embeddedIdp block in management.json.
out="$(render "${required[@]:0:2}" "${required[@]:4:2}" --set backend.split.management.config.embeddedIdp.enabled=false --show-only templates/split/management/configmap.yaml)"
lacks '"embeddedIdp"' "$out"

# 12. Single-account mode is a typed value; "" turns it off, which the embedded IdP does not support.
fails_with "required while the embedded IdP is enabled" "${required[@]}" --set backend.split.management.server.singleAccountModeDomain=
out="$(render "${required[@]:0:2}" "${required[@]:4:2}" --set backend.split.management.config.embeddedIdp.enabled=false --set backend.split.management.server.singleAccountModeDomain= --show-only templates/split/management/deployment.yaml)"
has "--disable-single-account-mode=true" "$out"
lacks "--single-account-mode-domain" "$out"

# 12b. Empty dashboard redirects follow the IdP mode.
out="$(render "${required[@]}" --show-only templates/dashboard/deployment.yaml)"
has '/nb-silent-auth' "$out"
out="$(render "${required[@]:0:2}" "${required[@]:4:2}" --set backend.split.management.config.embeddedIdp.enabled=false --show-only templates/dashboard/deployment.yaml)"
lacks '/nb-auth' "$out"
# A dashboard released without management uses the dashboard defaults, whatever management's IdP flag says.
lacks '/nb-auth' "$(render --set dashboard.config.api.httpEndpoint=https://netbird.example.com --set backend.split.management.enabled=false --set backend.split.signal.enabled=false --set backend.split.relay.enabled=false --show-only templates/dashboard/deployment.yaml)"

# 13. postgres needs a DSN, served from a Secret; mysql is rejected.
fails_with "storeConfig.dsnRef is required" "${required[@]}" --set backend.split.management.config.storeConfig.engine=postgres
fails_with "removed the mysql store" "${required[@]}" --set backend.split.management.config.storeConfig.engine=mysql
out="$(render "${required[@]}" --set backend.split.management.config.storeConfig.engine=postgres --set backend.split.management.config.storeConfig.dsn=dsn-value)"
has NB_STORE_ENGINE_POSTGRES_DSN "$out"
lacks dsn-value "$(awk '/^kind: ConfigMap/,/^---/' <<<"$out")"

# 14. Persistence: Recreate strategy and a kept PVC.
out="$(render "${required[@]}")"
has "type: Recreate" "$out"
has "helm.sh/resource-policy: keep" "$out"

# 15. Per-component enabled and namespace: a relay-only render needs only relay values.
out="$(render --set backend.split.relay.config.authSecret=relay-secret --set dashboard.enabled=false --set backend.split.management.enabled=false --set backend.split.signal.enabled=false --set backend.split.relay.namespace=edge)"
test "$(grep "app.kubernetes.io/component:" <<<"$out" | sort -u | tr -d ' ')" = "app.kubernetes.io/component:relay" || { echo "FAIL: relay-only render has other components"; exit 1; }
test "$(grep "^  namespace:" <<<"$out" | sort -u | tr -d ' ')" = "namespace:edge" || { echo "FAIL: relay namespace"; exit 1; }

# 16. Management keeps its own copy of the relay secret, so namespaces can differ.
out="$(render "${required[@]}" --set backend.split.relay.namespace=edge --show-only templates/split/management/secret.yaml)"
has "relay-auth-secret" "$out"

# 17. appProtocol h2c on the -grpc Services only; the main Services set none, as in 1.x.
out="$(render "${required[@]}")"
test "$(grep -c "appProtocol: kubernetes.io/h2c" <<<"$out")" = 2 || { echo "FAIL: want 2 h2c ports"; exit 1; }
lacks "appProtocol" "$(render "${required[@]}" --show-only templates/split/management/service.yaml --show-only templates/split/signal/service.yaml)"

# 18. Image digest and global registry.
out="$(render "${required[@]}" --set global.imageRegistry=reg.example.com --set backend.split.relay.image.digest=sha256:abc --show-only templates/split/relay/workload.yaml)"
has 'image: "reg.example.com/netbirdio/relay@sha256:abc"' "$out"

# 19. Fixed STUN node ports.
out="$(render "${required[@]}" --set backend.split.relay.config.stun.enabled=true --set backend.split.relay.stunService.enabled=true --set backend.split.relay.stunService.type=NodePort --set-json 'backend.split.relay.stunService.nodePorts={"3478":30478}' --show-only templates/split/relay/stun-service.yaml)"
has "nodePort: 30478" "$out"
out="$(render "${required[@]}" --set backend.split.relay.config.stun.enabled=true --set backend.split.relay.stunService.enabled=true --set backend.split.relay.stunService.type=ClusterIP --set-json 'backend.split.relay.stunService.nodePorts={"3478":30478}' --show-only templates/split/relay/stun-service.yaml)"
lacks "nodePort" "$out"

# 20. rootless is off by default: no security context, port 80.
out="$(render "${required[@]}")"
lacks "runAsNonRoot" "$out"
lacks "readOnlyRootFilesystem" "$out"; lacks "mountPath: /tmp" "$out"
test "$(grep -c "containerPort: 80$" <<<"$out")" = 3 || { echo "FAIL: want port 80 on dashboard, management and signal"; exit 1; }
has 'image: "netbirdio/dashboard:v2.103.0"' "$out"

# 20b. examples/rootless: restricted Pod Security; OpenShift drops the fixed IDs.
rootless=(--values "$chart/examples/rootless/values.yaml")
out="$(render "${required[@]}" "${rootless[@]}")"
test "$(grep -c "runAsNonRoot: true" <<<"$out")" = 4 || { echo "FAIL: want runAsNonRoot on 4 pods"; exit 1; }
test "$(grep -c "allowPrivilegeEscalation: false" <<<"$out")" = 4 || { echo "FAIL: want allowPrivilegeEscalation false on 4 containers"; exit 1; }
test "$(grep -c "runAsUser: 65532" <<<"$out")" = 3 || { echo "FAIL: want runAsUser on 3 backend pods"; exit 1; }
test "$(grep -c "readOnlyRootFilesystem: true" <<<"$out")" = 3 || { echo "FAIL: want a read-only root filesystem on 3 backend containers"; exit 1; }
test "$(grep -c "mountPath: /tmp$" <<<"$out")" = 1 || { echo "FAIL: want /tmp on management only"; exit 1; }
test "$(grep -c "containerPort: 8080$" <<<"$out")" = 2 || { echo "FAIL: want port 8080 on dashboard and management"; exit 1; }
has "containerPort: 10000" "$out"
has 'image: "netbirdio/dashboard:v2.103.0-rootless"' "$out"
! grep -qE "containerPort: (80|443)$" <<<"$out" || { echo "FAIL: privileged container port"; exit 1; }
out="$(render "${required[@]}" "${rootless[@]}" --api-versions security.openshift.io/v1)"
lacks "runAsUser" "$out"; lacks "runAsGroup" "$out"; lacks "fsGroup" "$out"
has "runAsNonRoot: true" "$out"
out="$(render "${required[@]}" "${rootless[@]}" --api-versions security.openshift.io/v1 --set global.compatibility.openshift.adaptSecurityContext=disabled)"
has "runAsUser: 65532" "$out"
lacks "runAsUser" "$(render "${required[@]}" "${rootless[@]}" --set global.compatibility.openshift.adaptSecurityContext=force)"
fails_with "adaptSecurityContext must be auto, force or disabled" "${required[@]}" --set global.compatibility.openshift.adaptSecurityContext=yes

# 20c. rootless per component; user keys replace defaults, null removes one, a numeric port wins.
out="$(render "${required[@]}" --set backend.split.relay.rootless=true)"
test "$(grep -c "runAsNonRoot: true" <<<"$out")" = 1 || { echo "FAIL: want runAsNonRoot on relay only"; exit 1; }
out="$(render "${required[@]}" --set backend.split.signal.rootless=true \
  --set backend.split.signal.pod.securityContext.runAsUser=1000 --set backend.split.signal.pod.securityContext.fsGroup=null \
  --set backend.split.signal.container.port=9999 --show-only templates/split/signal/deployment.yaml)"
has "runAsUser: 1000" "$out"; has "runAsGroup: 65532" "$out"; lacks "fsGroup" "$out"
has "containerPort: 9999" "$out"; has "--port=9999" "$out"
out="$(render "${required[@]}" --set backend.split.management.rootless=true --set backend.split.management.container.securityContext.readOnlyRootFilesystem=null --show-only templates/split/management/deployment.yaml)"
lacks "readOnlyRootFilesystem" "$out"; has "allowPrivilegeEscalation: false" "$out"; lacks "mountPath: /tmp" "$out"
# Management's /tmp follows a read-only root filesystem however it comes about: certified images, or set by hand.
has "mountPath: /tmp" "$(render "${required[@]}" --set global.compatibility.openshift.certifiedImages=true --show-only templates/split/management/deployment.yaml)"
has "mountPath: /tmp" "$(render "${required[@]}" --set backend.split.management.container.securityContext.readOnlyRootFilesystem=true --show-only templates/split/management/deployment.yaml)"
# Your own /tmp, under any name, replaces the chart's; a volume of yours named tmp does not collide with it.
own=(--set backend.split.management.rootless=true --set 'backend.split.management.volumes[0].name=scratch' --set 'backend.split.management.volumes[0].emptyDir.medium=Memory' --set 'backend.split.management.volumeMounts[0].name=scratch' --set 'backend.split.management.volumeMounts[0].mountPath=/tmp/')
out="$(render "${required[@]}" "${own[@]}" --show-only templates/split/management/deployment.yaml)"
test "$(grep -c "mountPath: /tmp" <<<"$out")" = 1 || { echo "FAIL: want only your own /tmp mount"; exit 1; }
lacks "netbird-tmp" "$out"
out="$(render "${required[@]}" --set backend.split.management.rootless=true --set 'backend.split.management.volumes[0].name=tmp' --set 'backend.split.management.volumes[0].emptyDir.medium=Memory' --show-only templates/split/management/deployment.yaml)"
test "$(grep -c "name: tmp$" <<<"$out")" = 1 || { echo "FAIL: want one volume named tmp, yours"; exit 1; }
has "name: netbird-tmp" "$out"
# The data volume mounted at /tmp counts as your own /tmp too.
out="$(render "${required[@]}" --set backend.split.management.rootless=true --set backend.split.management.persistence.mountPath=/tmp --set backend.split.management.config.datadir=/tmp --show-only templates/split/management/deployment.yaml)"
test "$(grep -c "mountPath: /tmp" <<<"$out")" = 1 || { echo "FAIL: want only the data volume at /tmp"; exit 1; }
lacks "netbird-tmp" "$out"

# 20d. A rootless dashboard runs the -rootless variant of the default tag; a tag or digest you set is used as written.
has 'image: "netbirdio/dashboard:v2.103.0-rootless"' "$(render "${required[@]}" --set dashboard.rootless=true --show-only templates/dashboard/deployment.yaml)"
has 'image: "netbirdio/dashboard:build-abc123"' "$(render "${required[@]}" --set dashboard.rootless=true --set dashboard.image.tag=build-abc123 --show-only templates/dashboard/deployment.yaml)"
has 'image: "ghcr.io/netbirdio/dashboard-cloud:v2.103.0-rootless"' "$(render "${required[@]}" "${enterprise[@]}" --set dashboard.rootless=true --show-only templates/dashboard/deployment.yaml)"
out="$(render "${required[@]}" --set dashboard.rootless=true --set dashboard.image.tag=v2.103.0-rootless --show-only templates/dashboard/deployment.yaml)"
has 'image: "netbirdio/dashboard:v2.103.0-rootless"' "$out"
out="$(render "${required[@]}" --set dashboard.rootless=true --set dashboard.image.digest=sha256:abc --show-only templates/dashboard/deployment.yaml)"
has 'image: "netbirdio/dashboard@sha256:abc"' "$out"

# 21. Without persistence, management still gets a writable data directory.
out="$(render "${required[@]}" --set backend.split.management.persistence.enabled=false --show-only templates/split/management/deployment.yaml)"
has "emptyDir: {}" "$out"
has "mountPath: /var/lib/netbird" "$out"

# 22. 0.77.0 fields reach the environment.
out="$(render "${required[@]}" --set-string backend.split.signal.config.pprofAddress=127.0.0.1:6061 --set-string backend.split.relay.config.trustedProxies=10.0.0.0/8)"
grep -A1 "name: NB_PPROF_ADDR" <<<"$out" | grep -qF '"127.0.0.1:6061"' || { echo "FAIL: NB_PPROF_ADDR"; exit 1; }
grep -A1 "name: NB_TRUSTED_PROXIES" <<<"$out" | grep -qF '"10.0.0.0/8"' || { echo "FAIL: NB_TRUSTED_PROXIES"; exit 1; }

# 23. env takes a valueFrom map, for backends and the dashboard, and rejects anything else in a map.
out="$(render "${required[@]}" \
  --set backend.split.management.env.FROM_SECRET.valueFrom.secretKeyRef.name=s \
  --set backend.split.management.env.FROM_SECRET.valueFrom.secretKeyRef.key=k \
  --set dashboard.env.AUTH_AUDIENCE.valueFrom.secretKeyRef.name=dash \
  --set dashboard.env.AUTH_AUDIENCE.valueFrom.secretKeyRef.key=aud)"
grep -A4 "name: FROM_SECRET" <<<"$out" | grep -qF "name: s" || { echo "FAIL: env valueFrom"; exit 1; }
grep -A4 "name: AUTH_AUDIENCE" <<<"$out" | grep -qF "name: dash" || { echo "FAIL: dashboard env valueFrom"; exit 1; }
fails_with "env.BAD must be a string or a map with only valueFrom" "${required[@]}" --set backend.split.signal.env.BAD.value=x

# 24. More than one relay needs a per-pod address; a malformed template is rejected.
fails_with "replicaCount > 1 needs backend.split.relay.config.exposedAddressTemplate" "${required[@]}" --set backend.split.relay.replicaCount=2
fails_with "must contain %d exactly once" "${required[@]}" --set backend.split.relay.config.exposedAddressTemplate=rels://relay.example.com:443/relay
fails_with "must contain %d exactly once" "${required[@]}" --set backend.split.relay.config.exposedAddressTemplate=rels://relay-%d-%d.example.com:443/relay
fails_with "must look like rels://relay-%d.example.com:443," "${required[@]}" --set backend.split.relay.config.exposedAddressTemplate=https://relay-%d.example.com/relay
fails_with "must put %d in the hostname" "${required[@]}" --set backend.split.relay.config.exposedAddressTemplate=rels://netbird.example.com:443/relay-%d
fails_with "must put %d in the hostname" "${required[@]}" --set backend.split.relay.config.exposedAddressTemplate=rels://netbird.example.com:44%d/relay
fails_with "externalIPs cannot be used with more than one per-pod relay" "${required[@]}" --set backend.split.relay.replicaCount=2 --set backend.split.relay.config.exposedAddressTemplate=rels://relay-%d.example.com:443/relay --set "backend.split.relay.service.externalIPs[0]=203.0.113.10"
render "${required[@]}" --set backend.split.relay.config.exposedAddressTemplate=rels://relay-%d.example.com:443/relay --set "backend.split.relay.service.externalIPs[0]=203.0.113.10" >/dev/null
fails_with "shorten fullnameOverride" "${required[@]}" --set backend.split.relay.config.exposedAddressTemplate=rels://relay-%d.x:443/relay --set fullnameOverride=$(printf 'n%.0s' {1..50})

# 25. Per-pod relays: a StatefulSet with one address, Service and ingress rule per pod, all advertised by management.
perPod=(--set backend.split.relay.replicaCount=2 --set backend.split.relay.config.exposedAddressTemplate=rels://relay-%d.example.com:443/relay --set backend.split.relay.ingress.enabled=true)
out="$(render "${required[@]}" "${perPod[@]}")"
workload="$(render "${required[@]}" "${perPod[@]}" --show-only templates/split/relay/workload.yaml)"
has "kind: StatefulSet" "$workload"; lacks "kind: Deployment" "$workload"
has 'exposed-address=rels://relay-$(RELAY_POD_INDEX).example.com:443/relay' "$workload"
has "fieldPath: metadata.labels['apps.kubernetes.io/pod-index']" "$workload"
has "serviceName: t-netbird-relay-headless" "$workload"
has "topologyKey: topology.kubernetes.io/zone" "$workload"
has "statefulset.kubernetes.io/pod-name: t-netbird-relay-1" "$out"
ingress="$(render "${required[@]}" "${perPod[@]}" --show-only templates/split/relay/ingress.yaml)"
has 'host: "relay-1.example.com"' "$ingress"; has "name: t-netbird-relay-1" "$ingress"; lacks 'host: "netbird.example.com"' "$ingress"
has '"rels://relay-0.example.com:443/relay",' "$out"; has '"rels://relay-1.example.com:443/relay"' "$out"
has "kind: PodDisruptionBudget" "$out"
lacks "kind: PodDisruptionBudget" "$(render "${required[@]}" "${perPod[@]}" --set backend.split.relay.podDisruptionBudget.enabled=false)"
lacks "kind: PodDisruptionBudget" "$(render "${required[@]}" "${perPod[@]}" --set backend.split.relay.replicaCount=1)"
fails_with "RELAY_POD_INDEX is set more than once" "${required[@]}" "${perPod[@]}" --set backend.split.relay.env.RELAY_POD_INDEX=x

# 26. Per-pod relays are scraped through the one relay metrics Service, which selects every pod, so a ServiceMonitor scrapes each relay once.
out="$(render "${required[@]}" "${perPod[@]}" --set backend.split.relay.config.metrics.enabled=true --show-only templates/split/relay/service.yaml)"
lacks "name: metrics" "$out"
out="$(render "${required[@]}" "${perPod[@]}" --set backend.split.relay.config.metrics.enabled=true --show-only templates/monitoring/metrics-services.yaml)"
test "$(grep -c "^kind: Service" <<<"$out")" = 1 || { echo "FAIL: want 1 relay metrics Service"; exit 1; }
has "name: t-netbird-relay-metrics" "$out"; lacks "pod-name" "$out"

# 27. Editions: empty image fields take the edition's defaults; the relay has no enterprise build.
out="$(render "${required[@]}")"
has 'image: "netbirdio/management:0.85.2"' "$out"; has 'image: "netbirdio/signal:0.85.2"' "$out"
lacks NB_SINGLE_INSTANCE_MODE "$out"; lacks SINGLE_NODE_MODE "$out"; lacks NETBIRD_ENCRYPTION_KEY "$out"
out="$(render "${required[@]}" "${enterprise[@]}")"
has 'image: "ghcr.io/netbirdio/management-cloud:0.85.2-enterprise.1"' "$out"
has 'image: "ghcr.io/netbirdio/signal-cloud:0.85.2-enterprise.1"' "$out"
has 'image: "ghcr.io/netbirdio/dashboard-cloud:v2.103.0"' "$out"
has 'image: "netbirdio/relay:0.85.2"' "$out"
has 'image: "ghcr.io/netbirdio/dashboard-cloud:v2.103.0-rootless"' "$(render "${required[@]}" "${enterprise[@]}" --set dashboard.rootless=true)"
has 'image: "ghcr.io/netbirdio/management-cloud:0.85.2-enterprise.2"' "$(render "${required[@]}" "${enterprise[@]}" --set backend.split.management.image.tag=0.85.2-enterprise.2)"
has 'image: "mirror.example.com/management-cloud:0.85.2-enterprise.1"' "$(render "${required[@]}" "${enterprise[@]}" --set backend.split.management.image.repository=mirror.example.com/management-cloud)"
fails_with "must be one of" "${required[@]}" --set edition=pro
# A community image left in the values fails under enterprise, instead of keeping
# the community build or asking the enterprise repository for a community tag.
fails_with "backend.split.management.image (repository \"netbirdio/management\", tag \"\") is the community image" "${required[@]}" "${enterprise[@]}" --set backend.split.management.image.repository=netbirdio/management
fails_with "backend.split.signal.image (repository \"\", tag \"0.85.2\") is the community image" "${required[@]}" "${enterprise[@]}" --set backend.split.signal.image.tag=0.85.2
fails_with "dashboard.image (repository \"netbirdio/dashboard\"" "${required[@]}" "${enterprise[@]}" --set dashboard.image.repository=netbirdio/dashboard
# Any other community tag, such as an older release pinned in the values, fails too; a digest pins the image regardless.
fails_with 'backend.split.management.image.tag "0.83.0" is a community release' "${required[@]}" "${enterprise[@]}" --set backend.split.management.image.tag=0.83.0
fails_with 'backend.split.signal.image.tag "v0.83.0" is a community release' "${required[@]}" "${enterprise[@]}" --set backend.split.signal.image.tag=v0.83.0
has "management-cloud:v0.43.0-14672310097" "$(render "${required[@]}" "${enterprise[@]}" --set backend.split.management.image.tag=v0.43.0-14672310097)"
has "management-cloud@sha256:abc" "$(render "${required[@]}" "${enterprise[@]}" --set backend.split.management.image.tag=0.83.0 --set backend.split.management.image.digest=sha256:abc)"
# The dashboard tag is the same in both editions, so a leftover one is fine.
has 'image: "ghcr.io/netbirdio/dashboard-cloud:v2.103.0"' "$(render "${required[@]}" "${enterprise[@]}" --set dashboard.image.tag=v2.103.0 --show-only templates/dashboard/deployment.yaml)"
# A release from before the edition key (helm upgrade --reuse-values) renders as community.
has "image: \"netbirdio/management:0.85.2\"" "$(render "${required[@]}" --set edition=null --show-only templates/split/management/deployment.yaml)"

# 28. Enterprise environment: single instance, and the integrations store shares the datastore key.
grep -A1 "name: NB_SINGLE_INSTANCE_MODE" <<<"$out" | grep -qF '"true"' || { echo "FAIL: NB_SINGLE_INSTANCE_MODE"; exit 1; }
grep -A1 "name: SINGLE_NODE_MODE" <<<"$out" | grep -qF '"true"' || { echo "FAIL: SINGLE_NODE_MODE"; exit 1; }
grep -A4 "name: NETBIRD_ENCRYPTION_KEY" <<<"$out" | grep -qF "key: datastore-encryption-key" || { echo "FAIL: NETBIRD_ENCRYPTION_KEY"; exit 1; }
test "$(grep -c '^  datastore-encryption-key:' <<<"$out")" = 1 || { echo "FAIL: the datastore key is stored once"; exit 1; }
# References only, traffic flow included: no Secret either.
out="$(render --set edition=enterprise --values "$chart/tests/values/secret-refs.yaml")"
lacks "kind: Secret" "$out"; has "name: t-netbird-flow-enricher" "$out"
test "$(grep -A4 -E 'name: (NB_MANAGEMENT_DATASTORE_ENCRYPTION_KEY|NETBIRD_ENCRYPTION_KEY)$' <<<"$out" | grep -E '^ +(name|key): ' | grep -vE 'name: (NB_MANAGEMENT_DATASTORE|NETBIRD)_ENCRYPTION_KEY' | sort -u | grep -c .)" = 2 \
  || { echo "FAIL: NETBIRD_ENCRYPTION_KEY must read dataStoreEncryptionKeyRef"; exit 1; }
fails_with "NB_SINGLE_INSTANCE_MODE is set more than once" "${required[@]}" "${enterprise[@]}" --set backend.split.management.env.NB_SINGLE_INSTANCE_MODE=false
fails_with "NETBIRD_ENCRYPTION_KEY is set more than once" "${required[@]}" "${enterprise[@]}" --set backend.split.management.envFromSecret.NETBIRD_ENCRYPTION_KEY=s/k
fails_with "set NETBIRD_ENCRYPTION_KEY in env or envFromSecret" "${required[@]}" "${enterprise[@]}" --set-string backend.split.management.overrideConfig='{}'
has "name: NETBIRD_ENCRYPTION_KEY" "$(render "${required[@]}" "${enterprise[@]}" --set-string backend.split.management.overrideConfig='{}' --set backend.split.management.envFromSecret.NETBIRD_ENCRYPTION_KEY=s/k)"

# 29. The enterprise edition runs single instance unless high availability is enabled.
fails_with "backend.split.management.replicaCount above 1 needs enterprise.highAvailability.enabled" "${required[@]}" "${enterprise[@]}" --set backend.split.management.replicaCount=2
fails_with "backend.split.signal.replicaCount above 1 needs enterprise.highAvailability.enabled" "${required[@]}" "${enterprise[@]}" --set backend.split.signal.replicaCount=2
# The community edition has no HA at all: one management and one signal replica.
fails_with "backend.split.management.replicaCount above 1 needs enterprise.highAvailability.enabled, which needs edition: enterprise; the community edition" "${required[@]}" --set backend.split.management.replicaCount=2
fails_with "backend.split.signal.replicaCount above 1 needs enterprise.highAvailability.enabled, which needs edition: enterprise; the community edition" "${required[@]}" --set backend.split.signal.replicaCount=2
render "${enterprise[@]}" --values "$chart/examples/kind/values.yaml" >/dev/null

# 30. helm test: a restricted pod curls the dashboard and management Services, from the edition's dashboard image without -rootless.
tests() { helm template t "$chart" --namespace netbird "${required[@]}" --show-only templates/tests/test-connection.yaml "$@"; }
out="$(tests --set dashboard.rootless=true)"
has "helm.sh/hook: test" "$out"; has 'image: "netbirdio/dashboard:v2.103.0"' "$out"
has "http://t-netbird-dashboard.netbird.svc:80/" "$out"; has "http://t-netbird-management.netbird.svc:80/" "$out"
has "runAsNonRoot: true" "$out"; has "runAsUser: 65532" "$out"
lacks "runAsUser" "$(tests --api-versions security.openshift.io/v1)"
has 'image: "netbirdio/dashboard:v2.103.0"' "$(tests --set dashboard.image.tag=v2.103.0-rootless --set dashboard.image.digest=sha256:0000000000000000000000000000000000000000000000000000000000000000)"
has 'image: "ghcr.io/netbirdio/dashboard-cloud:v2.103.0"' "$(tests "${enterprise[@]}" --set backend.split.management.config.dataStoreEncryptionKey=k --set dashboard.enabled=false --set dashboard.image.repository=netbirdio/dashboard)"
has 'image: "ghcr.io/netbirdio/dashboard-cloud:v2.103.0"' "$(tests "${enterprise[@]}")"
lacks "t-netbird-dashboard" "$(tests --set dashboard.enabled=false)"
! tests --set dashboard.enabled=false --set backend.split.management.enabled=false >/dev/null 2>&1 || { echo "FAIL: test pod without dashboard and management"; exit 1; }

# 31. certifiedImages: each edition's Red Hat certified -ubi images, rootless, with no privileged port; a set image still wins.
certified=(--set global.compatibility.openshift.certifiedImages=true --api-versions security.openshift.io/v1)
out="$(render "${required[@]}" "${certified[@]}")"
for i in docker.io/netbirdio/dashboard:v2.103.0-ubi ghcr.io/netbirdio/management:0.85.2-ubi ghcr.io/netbirdio/signal:0.85.2-ubi ghcr.io/netbirdio/relay:0.85.2-ubi; do has "image: \"$i\"" "$out"; done
test "$(grep -c "runAsNonRoot: true" <<<"$out")" = 4 || { echo "FAIL: want runAsNonRoot on 4 pods"; exit 1; }
! grep -qE "containerPort: (80|443)$" <<<"$out" || { echo "FAIL: privileged container port"; exit 1; }
lacks "runAsUser" "$out"
out="$(render "${required[@]}" "${certified[@]}" "${enterprise[@]}" --set dashboard.rootless=true)"
for i in docker.io/netbirdio/dashboard:v2.103.0-ubi ghcr.io/netbirdio/management-cloud:0.85.2-enterprise.1-ubi ghcr.io/netbirdio/signal-cloud:0.85.2-enterprise.1-ubi ghcr.io/netbirdio/relay:0.85.2-ubi; do has "image: \"$i\"" "$out"; done
has 'image: "ghcr.io/netbirdio/management:0.81.0"' "$(render "${required[@]}" "${certified[@]}" --set backend.split.management.image.repository=ghcr.io/netbirdio/management --set backend.split.management.image.tag=0.81.0)"

# 32. examples/openshift: management and signal serve TLS for the passthrough Routes; one relay Route host per pod.
out="$(render --values "$chart/examples/openshift/values.yaml" --api-versions security.openshift.io/v1)"
has "- --cert-file=/certs/tls.crt" "$out"; has "- --cert-key=/certs/tls.key" "$out"
for i in 0 1 2; do has "host: \"netbird-relay-$i.apps.example.com\"" "$out"; done
has "route.openshift.io/termination: edge" "$out"; lacks "runAsUser" "$out"

# 33. Relay QUIC and STUN on the relay Service: TCP and UDP on one port, STUN beside them; QUIC needs relay TLS and an address without a path, which the default address is.
quic=(--set backend.split.relay.service.quic=true --set backend.split.relay.config.tls.certFile=/c/tls.crt --set backend.split.relay.config.tls.keyFile=/c/tls.key --set backend.split.relay.config.exposedAddress=rels://relay.example.com:443)
out="$(render "${required[@]}" "${quic[@]}" --set backend.split.relay.service.stun=true --set backend.split.relay.config.stun.enabled=true --show-only templates/split/relay/service.yaml)"
has "name: quic" "$out"; has "protocol: UDP" "$out"; has "name: stun-3478" "$out"
has "protocol: UDP" "$(render "${required[@]}" "${quic[@]}" --show-only templates/split/relay/workload.yaml)"
fails_with "backend.split.relay.service.stun needs backend.split.relay.config.stun.enabled" "${required[@]}" --set backend.split.relay.service.stun=true
fails_with "backend.split.relay.service.quic needs relay TLS" "${required[@]}" --set backend.split.relay.service.quic=true
fails_with "backend.split.relay.service.quic needs relay TLS" "${required[@]}" --set backend.split.relay.service.quic=true --set backend.split.relay.config.tls.certFile=/c/tls.crt
has "name: quic" "$(render "${required[@]}" --set backend.split.relay.service.quic=true --set backend.split.relay.config.exposedAddress=rels://relay.example.com:443 --set 'backend.split.relay.container.cmd.args={--tls-cert-file=/c/tls.crt,--tls-key-file=/c/tls.key}' --show-only templates/split/relay/workload.yaml)"
fails_with 'backend.split.relay.config.exposedAddress "rels://netbird.example.com:443/relay" has a path, which turns QUIC off' "${required[@]}" "${quic[@]:0:6}" --set backend.split.relay.config.exposedAddress=rels://netbird.example.com:443/relay
fails_with "backend.split.relay.config.exposedAddress \"rels://relay.example.com:443/\" has a path" "${required[@]}" "${quic[@]:0:6}" --set backend.split.relay.config.exposedAddress=rels://relay.example.com:443/
fails_with 'backend.split.relay.config.exposedAddressTemplate "rels://relay-%d.example.com:443/relay" has a path' "${required[@]}" "${quic[@]}" "${perPod[@]}"
has "name: quic" "$(render "${required[@]}" "${quic[@]}" --set backend.split.relay.replicaCount=2 --set backend.split.relay.config.exposedAddressTemplate=rels://relay-%d.example.com:443 --show-only templates/split/relay/workload.yaml)"
lacks "name: quic" "$(render "${required[@]}" --show-only templates/split/relay/service.yaml)"
has "name: quic" "$(render "${required[@]}" "${quic[@]:0:6}" --show-only templates/split/relay/service.yaml)"

# 34. Metrics have ClusterIP Services of their own and health has none, so a main Service of type LoadBalancer publishes neither; load balancer classes and STUN on one Service.
metrics=(--set backend.split.management.metrics.enabled=true --set backend.split.signal.metrics.enabled=true --set backend.split.relay.config.metrics.enabled=true)
out="$(render "${required[@]}" "${metrics[@]}" --set backend.split.relay.service.type=LoadBalancer --show-only templates/split/management/service.yaml --show-only templates/split/signal/service.yaml --show-only templates/split/relay/service.yaml)"
lacks "name: metrics" "$out"; lacks "name: health" "$out"; lacks "9090" "$out"; lacks "9000" "$out"
out="$(render "${required[@]}" "${metrics[@]}" --show-only templates/monitoring/metrics-services.yaml)"
for c in management signal relay; do has "name: t-netbird-$c-metrics" "$out"; has "app.kubernetes.io/component: $c" "$out"; done
test "$(grep -c "type: ClusterIP" <<<"$out")" = 3 || { echo "FAIL: want 3 ClusterIP metrics Services"; exit 1; }
out="$(render "${required[@]}")"; for c in management signal relay; do lacks "name: t-netbird-$c-metrics" "$out"; done
out="$(render "${required[@]}" "${metrics[@]}" --set metrics.serviceMonitor.enabled=true --show-only templates/monitoring/service-monitor.yaml)"
test "$(grep -c "port: metrics" <<<"$out")" = 3 || { echo "FAIL: want 3 ServiceMonitors on the metrics port"; exit 1; }
lb=(--set backend.split.relay.service.type=LoadBalancer --set backend.split.relay.service.loadBalancerClass=service.k8s.aws/nlb)
has 'loadBalancerClass: "service.k8s.aws/nlb"' "$(render "${required[@]}" "${lb[@]}" --show-only templates/split/relay/service.yaml)"
has 'loadBalancerClass: "service.k8s.aws/nlb"' "$(render "${required[@]}" "${lb[@]}" "${perPod[@]}" --show-only templates/split/relay/service.yaml)"
lacks "loadBalancerClass" "$(render "${required[@]}" --show-only templates/split/relay/service.yaml)"
fails_with "backend.split.relay.service.loadBalancerClass needs backend.split.relay.service.type: LoadBalancer" "${required[@]}" --set backend.split.relay.service.loadBalancerClass=service.k8s.aws/nlb
stun=(--set backend.split.relay.config.stun.enabled=true --set backend.split.relay.stunService.enabled=true)
has 'loadBalancerClass: "service.k8s.aws/nlb"' "$(render "${required[@]}" "${stun[@]}" --set backend.split.relay.stunService.loadBalancerClass=service.k8s.aws/nlb --show-only templates/split/relay/stun-service.yaml)"
fails_with "backend.split.relay.stunService.loadBalancerClass needs backend.split.relay.stunService.type: LoadBalancer" "${required[@]}" "${stun[@]}" --set backend.split.relay.stunService.type=NodePort --set backend.split.relay.stunService.loadBalancerClass=x
fails_with "both expose STUN" "${required[@]}" "${stun[@]}" --set backend.split.relay.service.stun=true
has 'loadBalancerClass: "true"' "$(render "${required[@]}" "${lb[@]}" --set-string backend.split.relay.service.loadBalancerClass=true --show-only templates/split/relay/service.yaml)"

# 35. No pod or created ServiceAccount automounts a token, whichever ServiceAccount the pod runs as; the field stays configurable.
out="$(render "${required[@]}")"
test "$(grep -c "^automountServiceAccountToken: false" <<<"$out")" = 4 || { echo "FAIL: want 4 service accounts without an automounted token"; exit 1; }
test "$(grep -c "^      automountServiceAccountToken: false" <<<"$out")" = 4 || { echo "FAIL: want 4 pods without an automounted token"; exit 1; }
out="$(render "${required[@]}" --set backend.split.relay.serviceAccount.create=false --show-only templates/split/relay/workload.yaml)"
has "serviceAccountName: default" "$out"; has "automountServiceAccountToken: false" "$out"
out="$(render "${required[@]}" --set backend.split.relay.serviceAccount.automountServiceAccountToken=null --show-only templates/split/relay/serviceaccount.yaml --show-only templates/split/relay/workload.yaml)"
test "$(grep -c "automountServiceAccountToken: false$" <<<"$out")" = 2 || { echo "FAIL: want a missing value to render false on the relay pod and ServiceAccount"; exit 1; }
out="$(render "${required[@]}" --set backend.split.relay.serviceAccount.automountServiceAccountToken=true --show-only templates/split/relay/serviceaccount.yaml --show-only templates/split/relay/workload.yaml)"
test "$(grep -c "automountServiceAccountToken: true" <<<"$out")" = 2 || { echo "FAIL: want the relay pod and ServiceAccount to mount a token"; exit 1; }

# 36. An air-gapped image keeps its own data directory: no volume, no mount.
out="$(render "${required[@]}" --set backend.split.management.persistence.enabled=false --set backend.split.management.persistence.mount=false --show-only templates/split/management/deployment.yaml)"
lacks "emptyDir: {}" "$out"
lacks "mountPath: /var/lib/netbird" "$out"
lacks "name: data" "$out"
has "mountPath: /etc/netbird/management.json" "$out"
fails_with "persistence.mount cannot be false while persistence.enabled is true" "${required[@]}" --set backend.split.management.persistence.mount=false
# A missing mount (values reused from a chart without it) mounts the claim as before.
out="$(render "${required[@]}" --set backend.split.management.persistence.mount=null --show-only templates/split/management/deployment.yaml)"
has "mountPath: /var/lib/netbird" "$out"; has "persistentVolumeClaim:" "$out"
out="$(render "${required[@]}" --set backend.split.management.persistence.enabled=false --set backend.split.management.persistence.mount=false)"
lacks "kind: PersistentVolumeClaim" "$out"

# 37. Management's config checksum covers the configuration only: a new chart version alone does not restart management.
bumped="$(mktemp -d)"; cp -R "$chart/." "$bumped"; sed -i.orig 's/^version: .*/version: 99.0.0/' "$bumped/Chart.yaml"
a="$(render "${required[@]}" --show-only templates/split/management/deployment.yaml | grep "checksum/config")"
b="$(helm template t "$bumped" --namespace netbird --skip-tests "${required[@]}" --show-only templates/split/management/deployment.yaml | grep "checksum/config")"
rm -rf "$bumped"
test -n "$a" && test "$a" = "$b" || { echo "FAIL: want the config checksum to ignore the chart version"; exit 1; }
c="$(render "${required[@]}" --set backend.split.management.config.relay.credentialsTTL=1h --show-only templates/split/management/deployment.yaml | grep "checksum/config")"
test "$a" != "$c" || { echo "FAIL: want the config checksum to follow the configuration"; exit 1; }

# 38. The install notes warn while management trusts X-Forwarded-For from every client, until trustedPeers names someone.
notes() {
  local copy out status; copy="$(mktemp -d)"; cp -R "$chart/." "$copy"; cp "$copy/templates/NOTES.txt" "$copy/notes-source.txt"
  printf '%s\n' 'apiVersion: v1' 'kind: ConfigMap' 'metadata: {name: notes}' 'data:' '  notes: {{ tpl (.Files.Get "notes-source.txt") . | quote }}' > "$copy/templates/notes-test.yaml"
  out="$(helm template t "$copy" --namespace netbird "$@" --show-only templates/notes-test.yaml)"; status=$?
  rm -rf "$copy"; printf '%s\n' "$out"; return "$status"
}
# A render that fails must not pass for one without the warning.
warns() { local out; out="$(notes "${required[@]}" "$@")" || { echo "FAIL: notes did not render: $*" >&2; exit 1; }; printf '%s\n' "$out"; }
has "trustedPeers is empty" "$(warns)"
out="$(warns --set 'backend.split.management.config.reverseProxy.trustedPeers={10.244.0.0/16}')" || exit 1; lacks "trustedPeers is empty" "$out"
out="$(warns --set 'backend.split.management.config.reverseProxy.trustedPeers={0.0.0.0/0,::/0}')" || exit 1; lacks "trustedPeers is empty" "$out"
out="$(warns --set backend.split.management.enabled=false)" || exit 1; lacks "trustedPeers is empty" "$out"
has '"10.244.0.0/16"' "$(render "${required[@]}" --set 'backend.split.management.config.reverseProxy.trustedPeers={10.244.0.0/16}' --show-only templates/split/management/configmap.yaml)"

# 39. HA: replicas share Postgres, Redis and NATS; nothing stays on a replica's disk.
ha=(--values "$chart/examples/ha/values.yaml")
out="$(render "${required[@]}" "${ha[@]}")"
management="$(render "${required[@]}" "${ha[@]}" --show-only templates/split/management/deployment.yaml)"
signal="$(render "${required[@]}" "${ha[@]}" --show-only templates/split/signal/deployment.yaml)"
has "replicas: 2" "$management"; has "replicas: 2" "$signal"
grep -A1 "name: NB_SINGLE_INSTANCE_MODE" <<<"$management" | grep -qF 'value: "false"' || { echo "FAIL: HA management must not run single instance"; exit 1; }
grep -A1 "name: SINGLE_NODE_MODE" <<<"$signal" | grep -qF 'value: "false"' || { echo "FAIL: HA signal must not run single node"; exit 1; }
grep -A1 "name: NB_ACTIVITY_EVENT_STORE_ENGINE" <<<"$management" | grep -qF "value: postgres" || { echo "FAIL: HA activity store must be postgres"; exit 1; }
for env in NB_STORE_ENGINE_POSTGRES_DSN NETBIRD_CLOUD_POSTGRES_DSN NB_ACTIVITY_EVENT_POSTGRES_DSN; do
  grep -A4 "name: $env\$" <<<"$management" | grep -qF 'key: "store-dsn"' || { echo "FAIL: $env must read the store DSN"; exit 1; }
done
grep -A4 "name: NB_CACHE_REDIS_ADDRESS" <<<"$management" | grep -qF 'key: "redis-url"' || { echo "FAIL: NB_CACHE_REDIS_ADDRESS"; exit 1; }
grep -A4 "name: NB_NATS_ENDPOINTS" <<<"$management" | grep -qF 'key: "nats-urls"' || { echo "FAIL: NB_NATS_ENDPOINTS"; exit 1; }
grep -A4 "name: NATS_ENDPOINTS" <<<"$signal" | grep -qF 'key: "nats-urls"' || { echo "FAIL: signal NATS_ENDPOINTS"; exit 1; }
lacks "kind: PersistentVolumeClaim" "$out"
# Replicas spread softly over zones and nodes and get a PodDisruptionBudget; a raw value replaces the defaults.
for c in management signal; do
  has "topologyKey: topology.kubernetes.io/zone" "$(render "${required[@]}" "${ha[@]}" --show-only templates/split/$c/deployment.yaml)"
  has "kind: PodDisruptionBudget" "$(render "${required[@]}" "${ha[@]}" --show-only templates/split/$c/pdb.yaml)"
done
custom="$(render "${required[@]}" "${ha[@]}" --set 'backend.split.management.topologySpreadConstraints[0].topologyKey=example.com/rack' --set 'backend.split.management.topologySpreadConstraints[0].maxSkew=2' --set 'backend.split.management.topologySpreadConstraints[0].whenUnsatisfiable=DoNotSchedule' --show-only templates/split/management/deployment.yaml)"
has "topologyKey: example.com/rack" "$custom"; lacks "topologyKey: topology.kubernetes.io/zone" "$custom"
out="$(render "${required[@]}" "${ha[@]}" --set backend.split.signal.podDisruptionBudget.enabled=false)"
pdbs="$(awk '/^kind: PodDisruptionBudget/,/^---/' <<<"$out")"
lacks "name: t-netbird-signal" "$pdbs"; has "name: t-netbird-management" "$pdbs"
single="$(render "${required[@]}")"
lacks "topologySpreadConstraints" "$(render "${required[@]}" --show-only templates/split/management/deployment.yaml)"
lacks "name: t-netbird-management" "$(awk '/^kind: PodDisruptionBudget/,/^---/' <<<"$single")"
# Inline URLs go to the <fullname>-enterprise Secret, which management and signal read.
inline=(--set enterprise.highAvailability.redis.urlRef=null --set enterprise.highAvailability.redis.url=redis://:p@redis:6379 --set enterprise.nats.urlsRef=null --set "enterprise.nats.urls={nats://a:4222,nats://b:4222}")
out="$(render "${required[@]}" "${ha[@]}" "${inline[@]}")"
has 'redis-url: "redis://:p@redis:6379"' "$out"; has 'nats-urls: "nats://a:4222,nats://b:4222"' "$out"
grep -A4 "name: NATS_ENDPOINTS" <<<"$(render "${required[@]}" "${ha[@]}" "${inline[@]}" --show-only templates/split/signal/deployment.yaml)" | grep -qF "name: t-netbird-enterprise" || { echo "FAIL: signal reads inline NATS from the enterprise Secret"; exit 1; }
# Prerequisites.
fails_with "enterprise.highAvailability.enabled needs edition: enterprise" "${required[@]}" "${ha[@]}" --set edition=community
fails_with "enterprise.highAvailability.redis.url or enterprise.highAvailability.redis.urlRef is required" "${required[@]}" "${ha[@]}" --set enterprise.highAvailability.redis.urlRef=null
fails_with "enterprise.nats.urls or enterprise.nats.urlsRef is required" "${required[@]}" "${ha[@]}" --set enterprise.nats.urlsRef=null
fails_with "storeConfig.engine: postgres" "${required[@]}" "${ha[@]}" --set backend.split.management.config.storeConfig.engine=sqlite
fails_with "embeddedIdp.storage.type: postgres" "${required[@]}" "${ha[@]}" --set backend.split.management.config.embeddedIdp.storage.type=sqlite3
fails_with "persistence.enabled: false" "${required[@]}" "${ha[@]}" --set backend.split.management.persistence.enabled=true
fails_with "does not support backend.split.management.overrideConfig" "${required[@]}" "${ha[@]}" --set-string backend.split.management.overrideConfig='{}'
fails_with "embeddedIdp.storage.config.dsn or" "${required[@]}" "${ha[@]}" --set backend.split.management.config.embeddedIdp.storage.config.dsnRef=null
# Without HA the store DSN still feeds the enterprise integrations store, and nothing else changes.
out="$(render "${required[@]}" "${enterprise[@]}" --set backend.split.management.config.storeConfig.engine=postgres --set backend.split.management.config.storeConfig.dsn=postgres://x --show-only templates/split/management/deployment.yaml)"
has "name: NETBIRD_CLOUD_POSTGRES_DSN" "$out"; lacks "NB_ACTIVITY_EVENT" "$out"; lacks "NB_CACHE_REDIS_ADDRESS" "$out"
lacks "NETBIRD_CLOUD_POSTGRES_DSN" "$(render "${required[@]}" --set backend.split.management.config.storeConfig.engine=postgres --set backend.split.management.config.storeConfig.dsn=postgres://x)"

# 40. Activity events in the main store's Postgres database without HA, opt-in; sqlite only without HA; a missing value keeps management's default.
pg=(--set backend.split.management.config.storeConfig.engine=postgres --set backend.split.management.config.storeConfig.dsn=postgres://x)
events() { render "${required[@]}" "${pg[@]}" "$@" --show-only templates/split/management/deployment.yaml; }
for edition in community enterprise; do
  args=(--set edition=community); [ "$edition" = enterprise ] && args=("${enterprise[@]}")
  out="$(events "${args[@]}" --set backend.split.management.activityEventStore.engine=postgres)"
  grep -A1 "name: NB_ACTIVITY_EVENT_STORE_ENGINE" <<<"$out" | grep -qF "value: postgres" || { echo "FAIL: $edition activity events on postgres"; exit 1; }
  grep -A4 "name: NB_ACTIVITY_EVENT_POSTGRES_DSN\$" <<<"$out" | grep -qF 'store-dsn' || { echo "FAIL: $edition activity events read the store DSN"; exit 1; }
done
out="$(events --set backend.split.management.activityEventStore.engine=sqlite)"
grep -A1 "name: NB_ACTIVITY_EVENT_STORE_ENGINE" <<<"$out" | grep -qF "value: sqlite" || { echo "FAIL: activity events on sqlite"; exit 1; }
lacks "NB_ACTIVITY_EVENT_POSTGRES_DSN" "$out"
out="$(events --set backend.split.management.activityEventStore=null)" || { echo "FAIL: a missing activityEventStore must render"; exit 1; }
lacks "NB_ACTIVITY_EVENT" "$out"
has "name: NB_ACTIVITY_EVENT_STORE_ENGINE" "$(events --set backend.split.management.env.NB_ACTIVITY_EVENT_STORE_ENGINE=postgres)"
fails_with "is set more than once" "${required[@]}" "${pg[@]}" --set backend.split.management.activityEventStore.engine=postgres --set backend.split.management.env.NB_ACTIVITY_EVENT_STORE_ENGINE=postgres
fails_with "activityEventStore.engine: postgres needs backend.split.management.config.storeConfig.engine: postgres" "${required[@]}" --set backend.split.management.activityEventStore.engine=postgres
fails_with "activityEventStore.engine: sqlite cannot be used with enterprise.highAvailability.enabled" "${required[@]}" "${ha[@]}" --set backend.split.management.activityEventStore.engine=sqlite
fails_with "activityEventStore.engine must be empty, sqlite or postgres" "${required[@]}" --set backend.split.management.activityEventStore.engine=mysql
fails_with "activityEventStore.engine needs the config the chart generates" "${required[@]}" --set backend.split.management.activityEventStore.engine=sqlite --set-string backend.split.management.overrideConfig='{}'

# 41. Management's readiness is a TCP check by default; a request to the embedded IdP replaces it with tcpSocket: null, keeping one handler.
probe() { render "${required[@]}" "$@" --show-only templates/split/management/deployment.yaml | awk '/readinessProbe:/{p=1;next} p&&/^          [a-z]/{exit} p'; }
out="$(probe)"; has "tcpSocket" "$out"; lacks "httpGet" "$out"
out="$(probe --set backend.split.management.readinessProbe.periodSeconds=15)"; has "periodSeconds: 15" "$out"; has "tcpSocket" "$out"
out="$(render --values "$chart/examples/openshift/values.yaml" --api-versions security.openshift.io/v1 --show-only templates/split/management/deployment.yaml | awk '/readinessProbe:/{p=1;next} p&&/^          [a-z]/{exit} p')"
has "scheme: HTTPS" "$out"; has "path: /oauth2/.well-known/openid-configuration" "$out"; lacks "tcpSocket" "$out"

# 42. Values from a chart without the HA blocks (helm upgrade --reuse-values) render, HA off and budgets on.
old=(--set enterprise.nats=null --set enterprise.highAvailability=null --set backend.split.management.podDisruptionBudget=null --set backend.split.signal.podDisruptionBudget=null --set backend.split.management.activityEventStore=null --set backend.split.management.readinessProbe=null)
render "${required[@]}" "${old[@]}" >/dev/null
render "${required[@]}" "${enterprise[@]}" "${old[@]}" >/dev/null
fails_with "enterprise.licenseKey.value or enterprise.licenseKey.secretKeyRef is required" "${required[@]}" --set enterprise=null --set edition=enterprise
# Changing an inline HA URL rolls management; HA by reference, or no HA, leaves the checksum as it was.
sum() { render "${required[@]}" "$@" --show-only templates/split/management/deployment.yaml | grep "checksum/credentials"; }
inline=(--set enterprise.highAvailability.redis.urlRef=null --set enterprise.nats.urlsRef=null --set "enterprise.nats.urls={nats://a:4222}")
test "$(sum "${ha[@]}" "${inline[@]}" --set enterprise.highAvailability.redis.url=redis://:one@r:6379)" != "$(sum "${ha[@]}" "${inline[@]}" --set enterprise.highAvailability.redis.url=redis://:two@r:6379)" || { echo "FAIL: an inline Redis URL change must roll management"; exit 1; }
test "$(sum)" = "$(sum --set enterprise.highAvailability.redis.url=redis://ignored)" || { echo "FAIL: the checksum must not change on the community edition"; exit 1; }
# A NETBIRD_CLOUD_POSTGRES_DSN of your own replaces the chart's, for an integrations database apart.
own="$(render "${required[@]}" "${enterprise[@]}" "${pg[@]}" --set backend.split.management.envFromSecret.NETBIRD_CLOUD_POSTGRES_DSN=integrations/dsn --show-only templates/split/management/deployment.yaml)"
test "$(grep -c "name: NETBIRD_CLOUD_POSTGRES_DSN" <<<"$own")" = 1 || { echo "FAIL: want one NETBIRD_CLOUD_POSTGRES_DSN, yours"; exit 1; }
grep -A4 "name: NETBIRD_CLOUD_POSTGRES_DSN" <<<"$own" | grep -qF "name: integrations" || { echo "FAIL: your NETBIRD_CLOUD_POSTGRES_DSN must win"; exit 1; }

# 43. Each of management and signal has a -grpc (h2c) and an -http (no appProtocol) ClusterIP Service on the main port, which the ingresses point at; the main Services gain no port. The ingresses keep their 1.x names.
lb=(--set backend.split.management.service.type=LoadBalancer --set backend.split.management.service.port=8080 --set backend.split.signal.service.type=LoadBalancer)
out="$(render "${required[@]}" "${lb[@]}" --show-only templates/split/protocol-services.yaml)"
for svc in management-grpc management-http signal-grpc signal-http; do has "name: t-netbird-$svc" "$out"; done
test "$(grep -c "type: ClusterIP" <<<"$out")" = 4 || { echo "FAIL: want 4 ClusterIP protocol Services"; exit 1; }
has "port: 8080" "$out"; has "targetPort: http" "$out"; has "targetPort: grpc" "$out"
grpc="$(awk '/name: t-netbird-management-grpc/,/selector:/' <<<"$out")"; has "appProtocol: kubernetes.io/h2c" "$grpc"
http="$(awk '/name: t-netbird-signal-http/,/selector:/' <<<"$out")"; lacks "appProtocol" "$http"; has "name: http" "$http"
# Their annotations are their own: service.grpcAnnotations and service.httpAnnotations, not the main Service's.
ann=(--set-string backend.split.management.service.annotations.main=m --set-string backend.split.management.service.grpcAnnotations.g=grpc --set-string backend.split.signal.service.httpAnnotations.h=http)
out="$(render "${required[@]}" "${ann[@]}" --show-only templates/split/protocol-services.yaml)"
lacks "main: m" "$out"
has "g: grpc" "$(awk '/name: t-netbird-management-grpc/,/selector:/' <<<"$out")"; lacks "g: grpc" "$(awk '/name: t-netbird-management-http/,/selector:/' <<<"$out")"
has "h: http" "$(awk '/name: t-netbird-signal-http/,/selector:/' <<<"$out")"; test "$(grep -c "annotations:" <<<"$out")" = 2 || { echo "FAIL: want annotations on two protocol Services"; exit 1; }
main="$(render "${required[@]}" "${lb[@]}" --show-only templates/split/management/service.yaml)"
test "$(grep -c -- "- name:" <<<"$main")" = 1 || { echo "FAIL: the main management Service gained a port"; exit 1; }
ingresses=(--set backend.split.management.ingress.http.enabled=true --set backend.split.management.ingress.grpc.enabled=true --set backend.split.signal.ingress.grpc.enabled=true --set backend.split.signal.ingress.http.enabled=true)
out="$(render "${required[@]}" "${ingresses[@]}" --show-only templates/split/management/ingress.yaml)"
grep -qx "  name: t-netbird-management" <<<"$out" || { echo "FAIL: management HTTP Ingress name"; exit 1; }; has "path: /ws-proxy/management" "$out"; has "name: t-netbird-management-http" "$out"
has "name: t-netbird-management-grpc" "$(render "${required[@]}" "${ingresses[@]}" --show-only templates/split/management/ingress-grpc.yaml)"
out="$(render "${required[@]}" "${ingresses[@]}" --show-only templates/split/signal/ingress.yaml)"
grep -qx "  name: t-netbird-signal" <<<"$out" || { echo "FAIL: signal gRPC Ingress name"; exit 1; }; has "path: /signalexchange.SignalExchange" "$out"; has "name: t-netbird-signal-grpc" "$out"; lacks "ws-proxy" "$out"
out="$(render "${required[@]}" "${ingresses[@]}" --show-only templates/split/signal/ingress-http.yaml)"
has "path: /ws-proxy/signal" "$out"; test "$(grep -c "name: t-netbird-signal-http" <<<"$out")" = 2 || { echo "FAIL: want the signal HTTP Ingress and its backend named signal-http"; exit 1; }
# 44. Enterprise: the license key, from exactly one source, on every enterprise service; traffic flow on by default.
flow=(--set edition=enterprise --set enterprise.licenseKey.value=license --set "enterprise.nats.urls={nats://n:4222}" --set enterprise.flowReceiver.config.address=https://netbird.example.com:443 "${pg[@]}")
fails_with "enterprise.licenseKey: set value or secretKeyRef, not both" "${required[@]}" "${flow[@]}" --set enterprise.licenseKey.secretKeyRef.name=s --set enterprise.licenseKey.secretKeyRef.key=k
fails_with "enterprise.licenseKey.value or enterprise.licenseKey.secretKeyRef is required" "${required[@]}" "${flow[@]}" --set enterprise.licenseKey.value=
fails_with "enterprise.licenseKey.secretKeyRef.key is required" "${required[@]}" "${flow[@]}" --set enterprise.licenseKey.value= --set enterprise.licenseKey.secretKeyRef.name=s
fails_with "traffic flow needs NATS with JetStream" "${required[@]}" "${flow[@]}" --set "enterprise.nats.urls=null"
fails_with "enterprise.flowReceiver.config.address needs backend.split.management.config.storeConfig.engine: postgres" "${required[@]}" "${flow[@]}" --set backend.split.management.config.storeConfig.engine=sqlite
fails_with "enterprise.flowEnricher needs backend.split.management.config.storeConfig.engine: postgres" "${required[@]}" "${flow[@]}" --set backend.split.management.config.storeConfig.engine=sqlite --set enterprise.flowReceiver.enabled=false --set enterprise.flowReceiver.config.address=
# No placeholder address: the receiver needs a real one, and an interval, or peers get no flow configuration.
fails_with "enterprise.flowReceiver.config.address is required" "${required[@]}" "${flow[@]}" --set enterprise.flowReceiver.config.address=
fails_with 'enterprise.flowReceiver.config.interval "" is not a duration' "${required[@]}" "${flow[@]}" --set enterprise.flowReceiver.config.interval=
fails_with 'enterprise.flowReceiver.config.interval "60" is not a duration' "${required[@]}" "${flow[@]}" --set enterprise.flowReceiver.config.interval=60
has 'value: "1m30s"' "$(render "${required[@]}" "${flow[@]}" --set enterprise.flowReceiver.config.interval=1m30s --show-only templates/split/management/deployment.yaml)"
# Receivers in another cluster: management still advertises the address, and needs the traffic store, with no receiver here.
management="$(render "${required[@]}" "${flow[@]}" --set enterprise.flowReceiver.enabled=false --show-only templates/split/management/deployment.yaml)"
for env in NB_TRAFFIC_FLOW_ADDRESS NB_TRAFFIC_FLOW_INTERVAL NB_TRAFFIC_EVENT_STORE_ENGINE NB_TRAFFIC_EVENT_POSTGRES_DSN; do has "name: $env" "$management"; done
lacks "flow-receiver" "$(render "${required[@]}" "${flow[@]}" --set enterprise.flowReceiver.enabled=false)"
# A license in a component's env, as other NetBird deployments pass it, names where it belongs.
fails_with "backend.split.management.envFromSecret sets NB_LICENSE_KEY" "${required[@]}" "${flow[@]}" --set backend.split.management.envFromSecret.NB_LICENSE_KEY=s/k
fails_with "backend.split.signal.env sets NB_LICENSE_KEY" "${required[@]}" "${enterprise[@]}" --set enterprise.licenseKey=null --set backend.split.signal.env.NB_LICENSE_KEY=x
# Management opens the traffic store whenever it advertises the receiver, enricher or not; with overrideConfig the DSN comes from the user.
management="$(render "${required[@]}" "${flow[@]}" --set enterprise.flowEnricher.enabled=false --show-only templates/split/management/deployment.yaml)"
has "name: NB_TRAFFIC_EVENT_POSTGRES_DSN" "$management"; grep -A1 "name: NB_TRAFFIC_EVENT_STORE_ENGINE" <<<"$management" | grep -qF "value: postgres" || { echo "FAIL: receiver-only management needs the traffic store"; exit 1; }
override=(--set-string backend.split.management.overrideConfig='{}' --set backend.split.management.envFromSecret.NETBIRD_ENCRYPTION_KEY=s/k)
fails_with "set NB_TRAFFIC_EVENT_POSTGRES_DSN in env or envFromSecret" "${required[@]}" "${flow[@]}" "${override[@]}"
has "name: NB_TRAFFIC_EVENT_POSTGRES_DSN" "$(render "${required[@]}" "${flow[@]}" "${override[@]}" --set backend.split.management.envFromSecret.NB_TRAFFIC_EVENT_POSTGRES_DSN=s/dsn --show-only templates/split/management/deployment.yaml)"
out="$(render "${required[@]}" "${flow[@]}")"
has 'image: "ghcr.io/netbirdio/flow-receiver-cloud:0.85.2-enterprise.1"' "$out"; has 'image: "ghcr.io/netbirdio/flow-enricher-cloud:0.85.2-enterprise.1"' "$out"
test "$(grep -c "name: NB_LICENSE_KEY" <<<"$out")" = 4 || { echo "FAIL: management, signal and both flow services get NB_LICENSE_KEY"; exit 1; }
has 'license-key: "license"' "$out"; has 'relay-auth-secret: "relay-secret"' "$out"
management="$(render "${required[@]}" "${flow[@]}" --show-only templates/split/management/deployment.yaml)"
grep -A1 "name: NB_TRAFFIC_FLOW_ADDRESS" <<<"$management" | grep -qF 'value: "https://netbird.example.com:443"' || { echo "FAIL: management advertises the receiver"; exit 1; }
grep -A1 "name: NB_TRAFFIC_FLOW_INTERVAL" <<<"$management" | grep -qF 'value: "60s"' || { echo "FAIL: management gives peers the flow interval"; exit 1; }
grep -A4 "name: NB_TRAFFIC_EVENT_POSTGRES_DSN" <<<"$management" | grep -qF 'store-dsn' || { echo "FAIL: management reads flow events from the store"; exit 1; }
enricher="$(render "${required[@]}" "${flow[@]}" --show-only templates/enterprise/flow-enricher/deployment.yaml)"
for env in NB_STORE_ENGINE_POSTGRES_DSN NB_MANAGEMENT_POSTGRES_DSN NB_TRAFFIC_EVENT_POSTGRES_DSN; do
  grep -A4 "name: $env\$" <<<"$enricher" | grep -qF 'key: store-dsn' || { echo "FAIL: enricher $env"; exit 1; }
done
grep -A4 "name: NB_MANAGEMENT_STORE_KEY" <<<"$enricher" | grep -qF 'key: datastore-encryption-key' || { echo "FAIL: enricher store key"; exit 1; }
# The enricher's key: management's by default, its own when management runs elsewhere, never missing or different.
nomgmt=(--set backend.split.management.enabled=false --set backend.split.management.config.dataStoreEncryptionKey=)
fails_with "enterprise.flowEnricher needs the datastore encryption key" "${required[@]}" "${flow[@]}" "${nomgmt[@]}"
out="$(render "${required[@]}" "${flow[@]}" "${nomgmt[@]}" --set enterprise.flowEnricher.config.dataStoreEncryptionKeyRef.name=enc --set enterprise.flowEnricher.config.dataStoreEncryptionKeyRef.key=k --show-only templates/enterprise/flow-enricher/deployment.yaml)"
grep -A4 "name: NB_MANAGEMENT_STORE_KEY" <<<"$out" | grep -qF 'name: "enc"' || { echo "FAIL: the enricher reads its own key reference"; exit 1; }
has 'datastore-encryption-key: "own-key"' "$(render "${required[@]}" "${flow[@]}" "${nomgmt[@]}" --set enterprise.flowEnricher.config.dataStoreEncryptionKey=own-key --show-only templates/enterprise/secret.yaml)"
fails_with "enterprise.flowEnricher.config.dataStoreEncryptionKey differs from backend.split.management.config.dataStoreEncryptionKey" "${required[@]}" "${flow[@]}" --set enterprise.flowEnricher.config.dataStoreEncryptionKey=other
fails_with "enterprise.flowEnricher.config: set dataStoreEncryptionKey or dataStoreEncryptionKeyRef, not both" "${required[@]}" "${flow[@]}" --set enterprise.flowEnricher.config.dataStoreEncryptionKey=datastore-key --set enterprise.flowEnricher.config.dataStoreEncryptionKeyRef.name=enc --set enterprise.flowEnricher.config.dataStoreEncryptionKeyRef.key=k
receiver="$(render "${required[@]}" "${flow[@]}" --show-only templates/enterprise/flow-receiver/deployment.yaml)"
grep -A4 "name: NB_FLOW_AUTH_SECRET" <<<"$receiver" | grep -qF 'key: relay-auth-secret' || { echo "FAIL: receiver verifies tokens with the relay secret"; exit 1; }
lacks "kind: PodDisruptionBudget" "$receiver"; lacks "kind: Ingress" "$receiver"
# The receiver scales on its own, with budget and spread; its Ingress routes the gRPC service.
receiver="$(render "${required[@]}" "${flow[@]}" --set enterprise.flowReceiver.replicaCount=3 --set enterprise.flowReceiver.ingress.enabled=true --show-only templates/enterprise/flow-receiver/deployment.yaml)"
has "replicas: 3" "$receiver"; has "kind: PodDisruptionBudget" "$receiver"; has "topologyKey: topology.kubernetes.io/zone" "$receiver"; has "path: /flow.FlowService" "$receiver"
# By reference: the user's Secret on every service, and no enterprise Secret.
out="$(render "${required[@]}" "${flow[@]}" --set enterprise.licenseKey.value= --set enterprise.licenseKey.secretKeyRef.name=lic --set enterprise.licenseKey.secretKeyRef.key=key --set enterprise.nats.urls=null --set enterprise.nats.urlsRef.name=nats --set enterprise.nats.urlsRef.key=urls --set backend.split.management.config.storeConfig.dsn= --set backend.split.management.config.storeConfig.dsnRef.name=db --set backend.split.management.config.storeConfig.dsnRef.key=dsn --set backend.split.management.config.dataStoreEncryptionKey= --set backend.split.management.config.dataStoreEncryptionKeyRef.name=enc --set backend.split.management.config.dataStoreEncryptionKeyRef.key=k --set backend.split.relay.config.authSecret= --set backend.split.relay.config.authSecretRef.name=relay --set backend.split.relay.config.authSecretRef.key=k)"
lacks "name: t-netbird-enterprise" "$out"; test "$(grep -c 'name: "lic"' <<<"$out")" = 4 || { echo "FAIL: the license Secret on four services"; exit 1; }
# The enterprise Secret goes to each namespace a component runs in.
out="$(render "${required[@]}" "${flow[@]}" --set enterprise.flowEnricher.namespace=flows --show-only templates/enterprise/secret.yaml)"
has "namespace: flows" "$out"; has "namespace: netbird" "$out"
# Each namespace's copy holds only what runs there: signal alone gets the license, not the store DSN or datastore key.
out="$(render "${required[@]}" "${flow[@]}" --set backend.split.signal.namespace=edge --show-only templates/enterprise/secret.yaml)"
edge="$(awk 'BEGIN{RS="---"} /namespace: edge/' <<<"$out")"
has 'license-key: "license"' "$edge"; lacks "store-dsn" "$edge"; lacks "datastore-encryption-key" "$edge"; lacks "relay-auth-secret" "$edge"
# Opting out of flow needs neither NATS nor Postgres; the community edition renders none of it.
out="$(render "${required[@]}" "${enterprise[@]}")"
lacks "flow-receiver" "$out"; lacks "NB_TRAFFIC" "$out"; lacks "nats-urls" "$out"
out="$(render "${required[@]}" --set enterprise.licenseKey.value=license)"
lacks "flow-" "$out"; lacks "NB_LICENSE_KEY" "$out"; lacks "t-netbird-enterprise" "$out"
# The HA example runs two receivers.
has "replicas: 2" "$(render "${required[@]}" "${ha[@]}" --show-only templates/enterprise/flow-receiver/deployment.yaml)"

echo "render checks passed"
