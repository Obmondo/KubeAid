{{/* Chart naming. */}}
{{- define "netbird.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "netbird.fullname" -}}
{{- if .Values.fullnameOverride -}}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- $name := default .Chart.Name .Values.nameOverride -}}
{{- if contains $name .Release.Name -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{- define "netbird.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "netbird.namespace" -}}
{{- default .Release.Namespace .Values.global.namespace -}}
{{- end -}}

{{/* Component namespace: <component>.namespace, else global.namespace, else the release namespace. Context: root, component. */}}
{{- define "netbird.componentNamespace" -}}
{{- $values := dict -}}
{{- if eq .component "dashboard" -}}{{- $values = .root.Values.dashboard -}}
{{- else if eq .component "flow-receiver" -}}{{- $values = .root.Values.enterprise.flowReceiver -}}
{{- else if eq .component "flow-enricher" -}}{{- $values = .root.Values.enterprise.flowEnricher -}}
{{- else -}}{{- $values = get .root.Values.backend.split .component -}}
{{- end -}}
{{- default (include "netbird.namespace" .root) $values.namespace -}}
{{- end -}}

{{/* The edition, after checking it is community or enterprise. Context: root.
Unset means community: helm upgrade --reuse-values renders with the old release's
values, which predate the edition key. */}}
{{- define "netbird.edition" -}}
{{- $edition := toString (default "community" .Values.edition) -}}
{{- if not (has $edition (list "community" "enterprise")) -}}
{{- fail (printf "edition must be community or enterprise, not %q" $edition) -}}
{{- end -}}
{{- $edition -}}
{{- end -}}

{{/* "true" when global.compatibility.openshift.certifiedImages selects the Red Hat certified UBI images. Context: root. */}}
{{- define "netbird.certifiedImages" -}}
{{- if .Values.global.compatibility.openshift.certifiedImages -}}true{{- end -}}
{{- end -}}

{{/*
Each edition's default image per component; an empty image.repository or
image.tag takes these. The -ubi sets are the Red Hat certified images, which
must match the repositories registered in Red Hat Partner Connect. The
enterprise edition has no dashboard or relay build of its own: its UBI
dashboard is the community image (same digest as dashboard-cloud), and both
editions run the community relay. Bump them together with Chart.yaml's appVersion.
*/}}
{{- define "netbird.editionImages" -}}
community:
  dashboard: {repository: netbirdio/dashboard, tag: v2.103.0}
  management: {repository: netbirdio/management, tag: 0.85.2}
  signal: {repository: netbirdio/signal, tag: 0.85.2}
  relay: {repository: netbirdio/relay, tag: 0.85.2}
enterprise:
  dashboard: {repository: ghcr.io/netbirdio/dashboard-cloud, tag: v2.103.0}
  management: {repository: ghcr.io/netbirdio/management-cloud, tag: 0.85.2-enterprise.1}
  signal: {repository: ghcr.io/netbirdio/signal-cloud, tag: 0.85.2-enterprise.1}
  relay: {repository: netbirdio/relay, tag: 0.85.2}
  flow-receiver: {repository: ghcr.io/netbirdio/flow-receiver-cloud, tag: 0.85.2-enterprise.1}
  flow-enricher: {repository: ghcr.io/netbirdio/flow-enricher-cloud, tag: 0.85.2-enterprise.1}
community-ubi:
  dashboard: {repository: docker.io/netbirdio/dashboard, tag: v2.103.0-ubi}
  management: {repository: ghcr.io/netbirdio/management, tag: 0.85.2-ubi}
  signal: {repository: ghcr.io/netbirdio/signal, tag: 0.85.2-ubi}
  relay: {repository: ghcr.io/netbirdio/relay, tag: 0.85.2-ubi}
enterprise-ubi:
  dashboard: {repository: docker.io/netbirdio/dashboard, tag: v2.103.0-ubi}
  management: {repository: ghcr.io/netbirdio/management-cloud, tag: 0.85.2-enterprise.1-ubi}
  signal: {repository: ghcr.io/netbirdio/signal-cloud, tag: 0.85.2-enterprise.1-ubi}
  relay: {repository: ghcr.io/netbirdio/relay, tag: 0.85.2-ubi}
  flow-receiver: {repository: ghcr.io/netbirdio/flow-receiver-cloud, tag: 0.85.2-enterprise.1-ubi}
  flow-enricher: {repository: ghcr.io/netbirdio/flow-enricher-cloud, tag: 0.85.2-enterprise.1-ubi}
{{- end -}}

{{/* Image reference: [global.imageRegistry/]repository, then @digest or :tag. tagSuffix is appended to the default tag only (an image tag left empty for the edition to pick): a tag you set is used as written. With component, an empty repository or tag takes the edition's default. Context: root, image, component (optional), tagSuffix (optional). */}}
{{- define "netbird.image" -}}
{{- $image := .image -}}
{{- $tagSet := toString (default "" .image.tag) -}}
{{- with .component -}}
{{- $editions := include "netbird.editionImages" $.root | fromYaml -}}
{{- $edition := include "netbird.edition" $.root -}}
{{- if and (eq $edition "enterprise") (hasKey $editions.community .) -}}
{{- /* A community image left in the values (helm upgrade --reuse-values keeps the old
chart's defaults) would keep the community build, or ask the enterprise repository
for a tag it does not have. */ -}}
{{- $community := index $editions "community" . -}}
{{- $enterprise := index $editions "enterprise" . -}}
{{- if or (and (ne $community.repository $enterprise.repository) (eq (toString $image.repository) $community.repository)) (and (ne $community.tag $enterprise.tag) (eq (toString $image.tag) $community.tag)) -}}
{{- fail (printf "%s.image (repository %q, tag %q) is the community image; with edition: enterprise, clear its repository, tag and digest (see docs/enterprise.md)" (ternary "dashboard" (printf "backend.split.%s" .) (eq . "dashboard")) (toString (default "" $image.repository)) (toString (default "" $image.tag))) -}}
{{- end -}}
{{- /* An older community release pinned in the values: enterprise releases are tagged <version>-enterprise.<n>. Only plain release tags fail, so CI, development and mirrored tags pass. A digest pins the image regardless. */ -}}
{{- if and $tagSet (not $image.digest) (contains "-enterprise" $enterprise.tag) (regexMatch "^v?[0-9]+[.][0-9]+[.][0-9]+$" $tagSet) -}}
{{- fail (printf "backend.split.%s.image.tag %q is a community release; with edition: enterprise, use a <version>-enterprise.<n> tag, pin a digest, or clear the tag for the chart's default" . $tagSet) -}}
{{- end -}}
{{- end -}}
{{- $set := printf "%s%s" $edition (ternary "-ubi" "" (eq (include "netbird.certifiedImages" $.root) "true")) -}}
{{- $default := index $editions $set . -}}
{{- $image = merge (dict "repository" (default $default.repository $image.repository) "tag" (default $default.tag (toString (default "" $image.tag)))) $image -}}
{{- end -}}
{{- $repository := $image.repository -}}
{{- with .root.Values.global.imageRegistry -}}{{- $repository = printf "%s/%s" (trimSuffix "/" .) $repository -}}{{- end -}}
{{- if $image.digest -}}
{{- printf "%s@%s" $repository $image.digest -}}
{{- else -}}
{{- $tag := toString $image.tag -}}
{{- if not $tagSet -}}{{- with .tagSuffix -}}{{- $tag = printf "%s%s" $tag . -}}{{- end -}}{{- end -}}
{{- printf "%s:%s" $repository $tag -}}
{{- end -}}
{{- end -}}

{{/* Restricted Pod Security Standard defaults for rootless components. Context: kind (pod, backendPod, container or backendContainer). */}}
{{- define "netbird.rootlessSecurityContext" -}}
{{- if has .kind (list "container" "backendContainer") -}}
allowPrivilegeEscalation: false
{{- if eq .kind "backendContainer" }}
{{- /* Not the dashboard: its image rewrites the nginx config and html at start-up. */}}
readOnlyRootFilesystem: true
{{- end }}
capabilities:
  drop:
    - ALL
{{- else -}}
runAsNonRoot: true
{{- if eq .kind "backendPod" }}
{{- /* The backend images default to root. */}}
runAsUser: 65532
runAsGroup: 65532
fsGroup: 65532
{{- end }}
seccompProfile:
  type: RuntimeDefault
{{- end -}}
{{- end -}}

{{/*
Security context: the rootless defaults when rootless or certifiedImages is set, then each key of
securityContext replaces its default (null removes it). Pod contexts lose
runAsUser, runAsGroup and fsGroup on OpenShift.
Context: root, rootless, kind (pod, backendPod, container or backendContainer), securityContext.
*/}}
{{- define "netbird.securityContext" -}}
{{- $context := dict -}}
{{- if or .rootless (include "netbird.certifiedImages" .root) -}}
{{- $context = include "netbird.rootlessSecurityContext" . | fromYaml -}}
{{- end -}}
{{- range $key, $value := default dict .securityContext -}}
{{- if kindIs "invalid" $value -}}
{{- $_ := unset $context $key -}}
{{- else -}}
{{- $_ := set $context $key $value -}}
{{- end -}}
{{- end -}}
{{- if not (has .kind (list "container" "backendContainer")) -}}
{{- $mode := .root.Values.global.compatibility.openshift.adaptSecurityContext -}}
{{- if not (has $mode (list "auto" "force" "disabled")) -}}
{{- fail (printf "global.compatibility.openshift.adaptSecurityContext must be auto, force or disabled, got %q" $mode) -}}
{{- end -}}
{{- if or (eq $mode "force") (and (eq $mode "auto") (.root.Capabilities.APIVersions.Has "security.openshift.io/v1")) -}}
{{- $context = omit $context "runAsUser" "runAsGroup" "fsGroup" -}}
{{- end -}}
{{- end -}}
{{- toYaml $context -}}
{{- end -}}

{{/* Container port: container.port, else rootlessPort when rootless or certifiedImages, else 80. Context: root, values, rootlessPort. */}}
{{- define "netbird.containerPort" -}}
{{- if not (kindIs "invalid" .values.container.port) -}}
{{- .values.container.port -}}
{{- else if or .values.rootless (include "netbird.certifiedImages" .root) -}}
{{- .rootlessPort -}}
{{- else -}}
80
{{- end -}}
{{- end -}}

{{/* Generic component metadata. Context: root, component. */}}
{{- define "netbird.componentName" -}}
{{- $prefixLength := sub 62 (len .component) -}}
{{- $prefix := include "netbird.fullname" .root | trunc (int $prefixLength) | trimSuffix "-" -}}
{{- printf "%s-%s" $prefix .component -}}
{{- end -}}

{{/* Selectors are immutable: keep the v1 form <chart name>-<component>, without the release name. */}}
{{- define "netbird.selectorLabels" -}}
app.kubernetes.io/name: {{ printf "%s-%s" (include "netbird.name" .root | trunc (int (sub 62 (len .component))) | trimSuffix "-") .component }}
app.kubernetes.io/instance: {{ .root.Release.Name }}
{{- end -}}

{{- define "netbird.labels" -}}
helm.sh/chart: {{ include "netbird.chart" .root }}
{{ include "netbird.selectorLabels" . }}
{{- if .root.Chart.AppVersion }}
app.kubernetes.io/version: {{ .root.Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .root.Release.Service }}
app.kubernetes.io/component: {{ .component }}
{{- end -}}

{{/* Context: root, component, values. */}}
{{- define "netbird.serviceAccountName" -}}
{{- if .values.serviceAccount.create -}}
{{- default (include "netbird.componentName" (dict "root" .root "component" .component)) .values.serviceAccount.name -}}
{{- else -}}
{{- default "default" .values.serviceAccount.name -}}
{{- end -}}
{{- end -}}

{{/* One env entry: a literal, or a map holding only valueFrom, so a parent chart's default can be replaced per key. Context: name, value. */}}
{{- define "netbird.envEntry" -}}
- name: {{ .name }}
{{- if kindIs "map" .value }}
{{- if or (ne (len .value) 1) (not (hasKey .value "valueFrom")) }}
{{- fail (printf "env.%s must be a string or a map with only valueFrom" .name) }}
{{- end }}
  {{- toYaml .value | nindent 2 }}
{{- else }}
  value: {{ .value | quote }}
{{- end }}
{{- end -}}

{{/* User-supplied environment entries. Context: values, reserved (names the chart sets). */}}
{{- define "netbird.env" -}}
{{- $names := list -}}
{{- range $key := keys .values.env -}}{{- $names = append $names $key -}}{{- end -}}
{{- range .values.envRaw -}}{{- $names = append $names (get . "name") -}}{{- end -}}
{{- range $key := keys .values.envFromSecret -}}{{- $names = append $names $key -}}{{- end -}}
{{- $seen := default list .reserved -}}
{{- range $name := $names -}}
{{- if has $name $seen -}}
{{- fail (printf "environment variable %s is set more than once; it is either set by the chart or repeated across env, envRaw and envFromSecret" $name) -}}
{{- end -}}
{{- $seen = append $seen $name -}}
{{- end -}}
{{- range $key := keys .values.env | sortAlpha }}
{{ include "netbird.envEntry" (dict "name" $key "value" (index $.values.env $key)) }}
{{- end }}
{{- with .values.envRaw }}
{{ toYaml . }}
{{- end }}
{{- range $key := keys .values.envFromSecret | sortAlpha }}
{{- $reference := index $.values.envFromSecret $key -}}
{{- $parts := splitList "/" $reference -}}
{{- if ne (len $parts) 2 -}}
{{- fail (printf "%s envFromSecret reference must use secretName/secretKey" $key) -}}
{{- end }}
- name: {{ $key }}
  valueFrom:
    secretKeyRef:
      name: {{ index $parts 0 }}
      key: {{ index $parts 1 }}
{{- end }}
{{- end -}}

{{/* Validate an optional Secret key selector. Context: ref, value, path. */}}
{{- define "netbird.validateSecretRef" -}}
{{- with .ref -}}
{{- if not (kindIs "map" .) -}}
{{- fail (printf "%s must be an object with name and key" $.path) -}}
{{- end -}}
{{- if not (get . "name") -}}
{{- fail (printf "%s.name is required" $.path) -}}
{{- end -}}
{{- if not (get . "key") -}}
{{- fail (printf "%s.key is required" $.path) -}}
{{- end -}}
{{- if not (empty $.value) -}}
{{- fail (printf "%s and %s are mutually exclusive" (trimSuffix "Ref" $.path) $.path) -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/* Render a validated Secret key selector. Context: ref, value, path. */}}
{{- define "netbird.secretKeyRef" -}}
{{- include "netbird.validateSecretRef" . -}}
name: {{ get .ref "name" | quote }}
key: {{ get .ref "key" | quote }}
{{- end -}}

{{/* Fail unless an inline value or a reference is set. Context: value, ref, path, hint (optional). */}}
{{- define "netbird.requireSecret" -}}
{{- if and (empty .value) (empty .ref) -}}
{{- fail (printf "%s or %sRef is required%s" .path .path (ternary "" (printf "; %s" .hint) (empty .hint))) -}}
{{- end -}}
{{- end -}}

{{/*
Whether a secret field is served from a Secret instead of the ConfigMap.
Inline values that are already management placeholders ({{ .ENV }}) stay inline.
Context: value, ref. Returns "true" or "".
*/}}
{{- define "netbird.externalize" -}}
{{- $value := toString (default "" .value) -}}
{{- if or .ref (and $value (not (regexMatch "^\\s*\\{\\{.*\\}\\}\\s*$" $value))) -}}true{{- end -}}
{{- end -}}

{{/* Pod checksum over values that may hold inline secrets. Context: root, data. */}}
{{- define "netbird.credentialsChecksum" -}}
{{- /* ponytail: release-scoped salt stops precomputed lookups only; weak inline secrets stay guessable, use *Ref for those. */ -}}
{{- printf "%s/%s/%s" (include "netbird.namespace" .root) .root.Release.Name (toJson .data) | sha256sum -}}
{{- end -}}

{{/* The split management embedded-IDP owner field consumes a bcrypt hash. */}}
{{- define "netbird.passwordHash" -}}
{{- $password := toString (default "" .password) -}}
{{- if $password -}}
{{- $checksum := sha256sum $password -}}
{{- $existing := lookup "v1" "Secret" (include "netbird.componentNamespace" (dict "root" .root "component" "management")) .name -}}
{{- if and $existing (hasKey $existing.data .hashKey) (hasKey $existing.data .checksumKey) (eq ((index $existing.data .checksumKey) | b64dec) $checksum) -}}
{{- index $existing.data .hashKey | b64dec -}}
{{- else -}}
{{- htpasswd "netbird" $password | trimPrefix "netbird:" -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
topologySpreadConstraints for a component's pod spec: the user's value, or, when
"spread" is true, a soft spread over zones and nodes. Args: root, component, values, spread.
*/}}
{{- define "netbird.topologySpreadConstraints" -}}
{{- if .values.topologySpreadConstraints }}
topologySpreadConstraints:
  {{- toYaml .values.topologySpreadConstraints | nindent 2 }}
{{- else if .spread }}
topologySpreadConstraints:
  {{- range $key := list "topology.kubernetes.io/zone" "kubernetes.io/hostname" }}
  - maxSkew: 1
    topologyKey: {{ $key }}
    whenUnsatisfiable: ScheduleAnyway
    labelSelector:
      matchLabels:
        {{- include "netbird.selectorLabels" (dict "root" $.root "component" $.component) | nindent 8 }}
  {{- end }}
{{- end }}
{{- end }}

{{/*
PodDisruptionBudget for a component with more than one replica, unless
podDisruptionBudget.enabled is false. Args: root, component, values.
*/}}
{{- define "netbird.podDisruptionBudget" -}}
{{- $pdb := default dict .values.podDisruptionBudget }}
{{- /* A missing block (values reused from a chart without it) means the default: on, one at a time. */}}
{{- if and (ne (toString $pdb.enabled) "false") (gt (int .values.replicaCount) 1) }}
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: {{ include "netbird.componentName" (dict "root" .root "component" .component) }}
  namespace: {{ include "netbird.componentNamespace" (dict "root" .root "component" .component) }}
  labels:
    {{- include "netbird.labels" (dict "root" .root "component" .component) | nindent 4 }}
spec:
  maxUnavailable: {{ ternary $pdb.maxUnavailable 1 (hasKey $pdb "maxUnavailable") }}
  selector:
    matchLabels:
      {{- include "netbird.selectorLabels" (dict "root" .root "component" .component) | nindent 6 }}
{{- end }}
{{- end }}

{{/*
The enterprise values with every key present, as JSON: a release upgraded with
--reuse-values from a chart without them renders with high availability and
traffic flow off. Context: root.
*/}}
{{- define "netbird.enterprise" -}}
{{- $enterprise := default dict .Values.enterprise -}}
{{- $license := default dict $enterprise.licenseKey -}}
{{- $nats := default dict $enterprise.nats -}}
{{- $ha := default dict $enterprise.highAvailability -}}
{{- $redis := default dict $ha.redis -}}
{{- toJson (dict
  "licenseKey" (dict "value" (toString (default "" $license.value)) "secretKeyRef" (default dict $license.secretKeyRef))
  "nats" (dict "urls" (join "," (default list $nats.urls)) "urlsRef" (default dict $nats.urlsRef))
  "ha" (dict "enabled" (eq (toString $ha.enabled) "true") "redis" (dict "url" (default "" $redis.url) "urlRef" (default dict $redis.urlRef)))
  "flowReceiver" (eq (toString (default dict $enterprise.flowReceiver).enabled) "true")
  "flow" (dict "address" (toString (default "" (default dict (default dict $enterprise.flowReceiver).config).address)) "interval" (toString (default "" (default dict (default dict $enterprise.flowReceiver).config).interval)))
  "flowEnricher" (eq (toString (default dict $enterprise.flowEnricher).enabled) "true")
) -}}
{{- end -}}

{{/*
The enterprise credentials a component reads, as a JSON list of {env, key,
value, ref, path}: from the user's Secret when ref is set, else from key in the
<fullname>-enterprise Secret, which holds the inline values. Empty on the
community edition. Context: root, component (management, signal, flow-receiver
or flow-enricher).
*/}}
{{- define "netbird.enterprise.secretEnv" -}}
{{- $entries := list -}}
{{- if eq (include "netbird.edition" .root) "enterprise" -}}
{{- $e := include "netbird.enterprise" .root | fromJson -}}
{{- /* Other NetBird deployments pass the license through env; name its place here instead of a generic error. */ -}}
{{- $values := default dict .root.Values.enterprise -}}
{{- $sources := dict "backend.split.management" .root.Values.backend.split.management "backend.split.signal" .root.Values.backend.split.signal "enterprise.flowReceiver" $values.flowReceiver "enterprise.flowEnricher" $values.flowEnricher -}}
{{- range $path := keys $sources | sortAlpha -}}
{{- $v := default dict (index $sources $path) -}}
{{- $raw := list -}}{{- range (default list $v.envRaw) -}}{{- $raw = append $raw .name -}}{{- end -}}
{{- range $field, $names := dict "env" (keys (default dict $v.env)) "envFromSecret" (keys (default dict $v.envFromSecret)) "envRaw" $raw -}}
{{- if has "NB_LICENSE_KEY" $names -}}
{{- fail (printf "%s.%s sets NB_LICENSE_KEY: the chart sets it on every enterprise service from enterprise.licenseKey; remove it there and set enterprise.licenseKey.value or enterprise.licenseKey.secretKeyRef" $path $field) -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- $license := $e.licenseKey -}}
{{- if and $license.value $license.secretKeyRef -}}
{{- fail "enterprise.licenseKey: set value or secretKeyRef, not both" -}}
{{- end -}}
{{- if not (or $license.value $license.secretKeyRef) -}}
{{- fail "enterprise.licenseKey.value or enterprise.licenseKey.secretKeyRef is required with edition: enterprise" -}}
{{- end -}}
{{- $entries = append $entries (dict "env" "NB_LICENSE_KEY" "key" "license-key" "value" $license.value "ref" $license.secretKeyRef "path" "enterprise.licenseKey.secretKeyRef") -}}
{{- $nats := dict "key" "nats-urls" "value" $e.nats.urls "ref" $e.nats.urlsRef "path" "enterprise.nats.urlsRef" -}}
{{- $needsNats := or (and $e.ha.enabled (has .component (list "management" "signal"))) (has .component (list "flow-receiver" "flow-enricher")) -}}
{{- if $needsNats -}}
{{- include "netbird.requireSecret" (dict "value" $e.nats.urls "ref" $e.nats.urlsRef "path" "enterprise.nats.urls" "hint" (ternary "traffic flow needs NATS with JetStream; set enterprise.flowReceiver.enabled and enterprise.flowEnricher.enabled to false to run without it" "high availability shares state through NATS" (has .component (list "flow-receiver" "flow-enricher")))) -}}
{{- end -}}
{{- if and $e.flowReceiver (not $e.flow.address) -}}
{{- fail "enterprise.flowReceiver.config.address is required: the address peers send flows to, such as https://netbird.example.com:443; set enterprise.flowReceiver.enabled and enterprise.flowEnricher.enabled to false to run without traffic flow" -}}
{{- end -}}
{{- /* Management hands peers the address and interval, wherever the receiver runs. */ -}}
{{- if and $e.flow.address (not (regexMatch "^([0-9]+([.][0-9]+)?(ns|us|µs|ms|s|m|h))+$" $e.flow.interval)) -}}
{{- fail (printf "enterprise.flowReceiver.config.interval %q is not a duration such as 60s or 1m: peers get no flow configuration without one" $e.flow.interval) -}}
{{- end -}}
{{- $config := .root.Values.backend.split.management.config -}}
{{- $store := default dict $config.storeConfig -}}
{{- $flowNeedsPostgres := "traffic flow stores its events in the management database; set enterprise.flowReceiver.enabled and enterprise.flowEnricher.enabled to false to run without it" -}}
{{- $storeDSN := dict "key" "store-dsn" "value" $store.dsn "ref" $store.dsnRef "path" "backend.split.management.config.storeConfig.dsnRef" -}}
{{- if eq .component "management" -}}
{{- /* Management opens the traffic event store at start-up once it advertises a receiver. */ -}}
{{- if and $e.flow.address (not .root.Values.backend.split.management.overrideConfig) (ne (toString $store.engine) "postgres") -}}
{{- fail "enterprise.flowReceiver.config.address needs backend.split.management.config.storeConfig.engine: postgres: management stores traffic events in its database once it advertises a receiver; clear the address and set enterprise.flowReceiver.enabled and enterprise.flowEnricher.enabled to false to run without traffic flow" -}}
{{- end -}}
{{- if $e.ha.enabled -}}
{{- include "netbird.requireSecret" (dict "value" $e.ha.redis.url "ref" $e.ha.redis.urlRef "path" "enterprise.highAvailability.redis.url") -}}
{{- $entries = append $entries (dict "env" "NB_CACHE_REDIS_ADDRESS" "key" "redis-url" "value" $e.ha.redis.url "ref" $e.ha.redis.urlRef "path" "enterprise.highAvailability.redis.urlRef") -}}
{{- $entries = append $entries (merge (dict "env" "NB_NATS_ENDPOINTS") $nats) -}}
{{- end -}}
{{- else if eq .component "signal" -}}
{{- if $e.ha.enabled -}}{{- $entries = append $entries (merge (dict "env" "NATS_ENDPOINTS") $nats) -}}{{- end -}}
{{- else if eq .component "flow-receiver" -}}
{{- $entries = append $entries (merge (dict "env" "NB_FLOW_NATS_ENDPOINTS") $nats) -}}
{{- /* Management signs the peers' flow tokens with the relay secret. */ -}}
{{- $relay := .root.Values.backend.split.relay.config -}}
{{- include "netbird.requireSecret" (dict "value" $relay.authSecret "ref" $relay.authSecretRef "path" "backend.split.relay.config.authSecret") -}}
{{- $entries = append $entries (dict "env" "NB_FLOW_AUTH_SECRET" "key" "relay-auth-secret" "value" $relay.authSecret "ref" $relay.authSecretRef "path" "backend.split.relay.config.authSecretRef") -}}
{{- else if eq .component "flow-enricher" -}}
{{- $entries = append $entries (merge (dict "env" "NB_FLOW_NATS_ENDPOINTS") $nats) -}}
{{- if ne (toString $store.engine) "postgres" -}}
{{- fail (printf "enterprise.flowEnricher needs backend.split.management.config.storeConfig.engine: postgres: %s" $flowNeedsPostgres) -}}
{{- end -}}
{{- include "netbird.requireSecret" (dict "value" $store.dsn "ref" $store.dsnRef "path" "backend.split.management.config.storeConfig.dsn") -}}
{{- range $env := list "NB_STORE_ENGINE_POSTGRES_DSN" "NB_MANAGEMENT_POSTGRES_DSN" "NB_TRAFFIC_EVENT_POSTGRES_DSN" -}}
{{- $entries = append $entries (merge (dict "env" $env) $storeDSN) -}}
{{- end -}}
{{- /* The enricher decrypts the store with management's key: its own when set, else management's. */ -}}
{{- $own := default dict (default dict $values.flowEnricher).config -}}
{{- $key := dict "value" $config.dataStoreEncryptionKey "ref" $config.dataStoreEncryptionKeyRef "path" "backend.split.management.config.dataStoreEncryptionKeyRef" -}}
{{- if or $own.dataStoreEncryptionKey $own.dataStoreEncryptionKeyRef -}}
{{- if and $own.dataStoreEncryptionKey $own.dataStoreEncryptionKeyRef -}}
{{- fail "enterprise.flowEnricher.config: set dataStoreEncryptionKey or dataStoreEncryptionKeyRef, not both" -}}
{{- end -}}
{{- if and $own.dataStoreEncryptionKey $config.dataStoreEncryptionKey (ne (toString $own.dataStoreEncryptionKey) (toString $config.dataStoreEncryptionKey)) -}}
{{- fail "enterprise.flowEnricher.config.dataStoreEncryptionKey differs from backend.split.management.config.dataStoreEncryptionKey: the enricher decrypts management's store and needs the same key" -}}
{{- end -}}
{{- $key = dict "value" $own.dataStoreEncryptionKey "ref" $own.dataStoreEncryptionKeyRef "path" "enterprise.flowEnricher.config.dataStoreEncryptionKeyRef" -}}
{{- end -}}
{{- if not (or $key.value $key.ref) -}}
{{- fail "enterprise.flowEnricher needs the datastore encryption key: set backend.split.management.config.dataStoreEncryptionKey or dataStoreEncryptionKeyRef, or, when management runs outside this release, enterprise.flowEnricher.config.dataStoreEncryptionKey or dataStoreEncryptionKeyRef with the same key" -}}
{{- end -}}
{{- $entries = append $entries (merge (dict "env" "NB_MANAGEMENT_STORE_KEY" "key" "datastore-encryption-key") $key) -}}
{{- end -}}
{{- end -}}
{{- toJson $entries -}}
{{- end -}}

{{/* Env entries for netbird.enterprise.secretEnv. Context: root, entries. */}}
{{- define "netbird.enterprise.env" -}}
{{- range .entries }}
- name: {{ .env }}
  valueFrom:
    secretKeyRef:
      {{- if .ref }}
      {{- include "netbird.secretKeyRef" (dict "ref" .ref "value" .value "path" .path) | nindent 6 }}
      {{- else }}
      name: {{ include "netbird.componentName" (dict "root" $.root "component" "enterprise") }}
      key: {{ .key }}
      {{- end }}
{{- end }}
{{- end -}}

{{/* The enabled enterprise components, each with its values. Context: root. Returns JSON {component: values}. */}}
{{- define "netbird.enterprise.components" -}}
{{- $components := dict -}}
{{- if eq (include "netbird.edition" .) "enterprise" -}}
{{- $split := .Values.backend.split -}}
{{- if $split.management.enabled }}{{- $_ := set $components "management" $split.management }}{{- end -}}
{{- if $split.signal.enabled }}{{- $_ := set $components "signal" $split.signal }}{{- end -}}
{{- $e := include "netbird.enterprise" . | fromJson -}}
{{- if $e.flowReceiver }}{{- $_ := set $components "flow-receiver" .Values.enterprise.flowReceiver }}{{- end -}}
{{- if $e.flowEnricher }}{{- $_ := set $components "flow-enricher" .Values.enterprise.flowEnricher }}{{- end -}}
{{- end -}}
{{- toJson $components -}}
{{- end -}}
