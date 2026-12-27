{{/*
Expand the name of the chart.
*/}}
{{- define "openobserve.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "openobserve.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "openobserve.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "openobserve.labels" -}}
helm.sh/chart: {{ include "openobserve.chart" . }}
{{ include "openobserve.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}

{{- $custom := .Values.labels | default dict -}}
{{- range $key, $value := $custom }}
{{ $key | quote }}: {{ $value | quote }}
{{- end }}
{{- end }}

{{/*
{{- end }}

{{/*
Selector labels
*/}}
{{- define "openobserve.selectorLabels" -}}
app.kubernetes.io/name: {{ include "openobserve.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Merge multiple env var lists, with each later list taking precedence over earlier ones.
Usage: include "openobserve.mergeEnv" (list .Values.extraEnv .Values.someComponent.extraEnv)
       include "openobserve.mergeEnv" (list $defaults .Values.extraEnv .Values.someComponent.extraEnv)
*/}}
{{- define "openobserve.mergeEnv" -}}
{{- $merged := list -}}
{{- range . -}}
{{- $override := . | default list -}}
{{- $overrideNames := list -}}
{{- range $override -}}
{{- $overrideNames = append $overrideNames .name -}}
{{- end -}}
{{- $filtered := list -}}
{{- range $merged -}}
{{- if not (has .name $overrideNames) -}}
{{- $filtered = append $filtered . -}}
{{- end -}}
{{- end -}}
{{- $merged = concat $filtered $override -}}
{{- end -}}
{{- if $merged -}}
{{- toYaml $merged -}}
{{- end -}}
{{- end -}}

{{/*
Kubernetes metadata environment variables using the Downward API.
Injects node name, namespace, pod name, and optionally cluster name into containers.
Usage: {{- include "openobserve.k8sMetaEnv" . | nindent 12 }}
*/}}
{{- define "openobserve.k8sMetaEnv" -}}
- name: K8S_NODE_NAME
  valueFrom:
    fieldRef:
      fieldPath: spec.nodeName
- name: K8S_NAMESPACE_NAME
  valueFrom:
    fieldRef:
      fieldPath: metadata.namespace
- name: K8S_POD_NAME
  valueFrom:
    fieldRef:
      fieldPath: metadata.name
- name: K8S_POD_ID
  valueFrom:
    fieldRef:
      fieldPath: metadata.uid
- name: K8S_CONTAINER_IMAGE
  value: {{ if .Values.enterprise.enabled }}"{{ .Values.image.enterprise.repository }}:{{ .Values.image.enterprise.tag | default .Chart.AppVersion }}"{{ else }}"{{ .Values.image.oss.repository }}:{{ .Values.image.oss.tag | default .Chart.AppVersion }}"{{ end }}
{{- if .Values.clusterName }}
- name: K8S_CLUSTER
  value: {{ .Values.clusterName | quote }}
- name: K8S_CLUSTER_NAME
  value: {{ .Values.clusterName | quote }}
{{- end }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "openobserve.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "openobserve.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Name of the Secret that holds ZO_REPORT_SERVER_SECRET: reportServerSecret.existingSecret when set, else the chart's own.
*/}}
{{- define "openobserve.reportServerSecretName" -}}
{{- if (.Values.reportServerSecret).existingSecret -}}
{{- .Values.reportServerSecret.existingSecret -}}
{{- else -}}
{{- printf "%s-report-server" (include "openobserve.fullname" . | trunc 49 | trimSuffix "-") }}
{{- end -}}
{{- end }}

{{/*
Effective ZO_REPORT_SERVER_SECRET: the user's value, else the one in the existing dedicated Secret, else a new random one.
*/}}
{{- define "openobserve.reportServerSecret" -}}
{{- if not .Values.auth.ZO_REPORT_SERVER_SECRET -}}
{{- $existing := lookup "v1" "Secret" .Release.Namespace (include "openobserve.reportServerSecretName" .) | default dict -}}
{{- $stored := dig "data" "ZO_REPORT_SERVER_SECRET" "" $existing | b64dec -}}
{{- /* Cached in .Values so every include in one render (Secret and all checksums) sees the same value. */ -}}
{{- $_ := set .Values.auth "ZO_REPORT_SERVER_SECRET" ($stored | default (randAlphaNum 48)) -}}
{{- end -}}
{{- .Values.auth.ZO_REPORT_SERVER_SECRET -}}
{{- end }}

{{/*
"true" when enterprise.o2ai.extraEnv sets O2_INTERNAL_API_SECRET: O2 AI then reads that value instead of the chart Secret.
*/}}
{{- define "openobserve.o2aiExtraEnvSetsSecret" -}}
{{- range .Values.enterprise.o2ai.extraEnv }}{{ if eq .name "O2_INTERNAL_API_SECRET" }}true{{ end }}{{ end -}}
{{- end }}

{{/*
Effective O2_AI_INTERNAL_SECRET: the user's value; else, with O2 AI on and no externalSecret, the one in the
chart Secret already in the cluster, or a new random one when that Secret has none. Without it, O2 AI and
Enterprise images refuse AI approvals and identity-bound AI actions.
Nothing is generated while the chart Secret is not in the cluster: a first install looks the same here as a
render without a cluster (helm template, Argo CD), where a new value on every render would change every
checksum that carries it and restart the pods on each sync. No new value is generated either when
enterprise.o2ai.extraEnv sets O2_INTERNAL_API_SECRET, because O2 AI would not read it; a stored one is kept.
*/}}
{{- define "openobserve.aiInternalSecret" -}}
{{- if and (not .Values.auth.O2_AI_INTERNAL_SECRET) .Values.enterprise.enabled .Values.enterprise.o2ai.enabled (not .Values.externalSecret.enabled) -}}
{{- with lookup "v1" "Secret" .Release.Namespace (include "openobserve.fullname" .) -}}
{{- $stored := dig "data" "O2_AI_INTERNAL_SECRET" "" . | b64dec -}}
{{- if or $stored (not (include "openobserve.o2aiExtraEnvSetsSecret" $)) -}}
{{- /* Cached in .Values so every include in one render (Secret and all checksums) sees the same value. */ -}}
{{- $_ := set $.Values.auth "O2_AI_INTERNAL_SECRET" ($stored | default (randAlphaNum 48)) -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- .Values.auth.O2_AI_INTERNAL_SECRET -}}
{{- end }}

{{/*
OpenFGA datastore URI, built the same way the OpenFGA Deployment used to inline it. Empty when the
chart has no source for it. With externalSecret, OpenFGA reads OPENFGA_DATASTORE_URI from the
external Secret via envFrom; otherwise nothing sets it, as before.
*/}}
{{- define "openobserve.openfgaDatastoreURI" -}}
{{- if not .Values.externalSecret.enabled -}}
{{- if .Values.postgres.enabled -}}
postgres://openobserve:{{ .Values.postgres.spec.password }}@{{ include "openobserve.fullname" . }}-postgres-rw.{{ .Release.Namespace }}.svc.{{ .Values.clusterDomain }}:5432/app?sslmode=disable
{{- else if .Values.auth.ZO_META_POSTGRES_DSN -}}
{{ .Values.auth.ZO_META_POSTGRES_DSN }}
{{- else if .Values.config.ZO_META_POSTGRES_DSN -}}
{{ .Values.config.ZO_META_POSTGRES_DSN }}
{{- end -}}
{{- end -}}
{{- end }}

{{- define "openobserve.openfgaDatastoreSecretName" -}}
{{- printf "%s-openfga-datastore" (include "openobserve.fullname" . | trunc 45 | trimSuffix "-") }}
{{- end }}

{{/*
OpenFGA refuses to start when the list deadline exceeds the request timeout + 3 s, so fail at render instead.
*/}}
{{- define "openobserve.openfgaValidateTimeouts" -}}
{{- $request := int .Values.enterprise.openfga.requestTimeoutMs -}}
{{- $list := int .Values.enterprise.openfga.listObjectsDeadlineMs -}}
{{- if lt $request 3000 -}}
{{- fail (printf "enterprise.openfga.requestTimeoutMs must be at least 3000 (got %d); 0 is not allowed" $request) -}}
{{- end -}}
{{- if lt $list 3000 -}}
{{- fail (printf "enterprise.openfga.listObjectsDeadlineMs must be at least 3000 (got %d)" $list) -}}
{{- end -}}
{{- if gt $list (add $request 3000) -}}
{{- fail (printf "enterprise.openfga.listObjectsDeadlineMs (%d) must not exceed requestTimeoutMs + 3000 (%d)" $list (add $request 3000)) -}}
{{- end -}}
{{- end }}

{{/*
"true" when the chart deploys OpenFGA: RBAC is on and enterprise.openfga.externalUrl names no other server.
*/}}
{{- define "openobserve.openfgaDeployed" -}}
{{- if and .Values.enterprise.enabled .Values.enterprise.openfga.enabled (not .Values.enterprise.openfga.externalUrl) }}true{{ end -}}
{{- end }}

{{/*
"true" when the chart deploys Dex: SSO is on and enterprise.dex.external is not set.
*/}}
{{- define "openobserve.dexDeployed" -}}
{{- if and .Values.enterprise.enabled .Values.enterprise.dex.enabled (not .Values.enterprise.dex.external) }}true{{ end -}}
{{- end }}

{{/*
Pod annotation that restarts a workload when anything in the chart Secret changes. It hashes the
data of the rendered secret.yaml, so every key is covered, but not its labels, so a chart version
bump alone doesn't restart pods. Empty with externalSecret, where pods don't read the chart Secret.
*/}}
{{- define "openobserve.secretChecksumAnnotation" -}}
{{- if not .Values.externalSecret.enabled -}}
checksum/secret: {{ (include (print .Template.BasePath "/secret.yaml") . | fromYaml).stringData | toJson | sha256sum }}
{{- end -}}
{{- end }}

{{/*
Merge pod label maps, with each later map taking precedence over earlier ones. Keys and values are
quoted, so YAML 1.1 words such as on, yes or null stay strings.
Usage: include "openobserve.podLabels" (list .Values.podLabels .Values.someComponent.podLabels)
*/}}
{{- define "openobserve.podLabels" -}}
{{- $merged := dict -}}
{{- range . -}}
{{- $merged = mergeOverwrite $merged (deepCopy (. | default dict)) -}}
{{- end -}}
{{- range $key, $value := $merged }}
{{ $key | quote }}: {{ $value | quote }}
{{- end }}
{{- end }}

{{/*
Status page custom domains: the effective settings as JSON, the chart defaults under whatever the
release supplies. A release upgraded with --reuse-values has no statusPageDomains block, or only the
keys it set, because Helm reuses the old release's values and not the new chart's defaults; every
template reads the block through this helper so that stays "off" instead of failing. Keep the
defaults equal to values.yaml (the render tests compare them).
Usage: {{- $spd := include "openobserve.statusPageDomainsCfg" . | fromJson }}
*/}}
{{- define "openobserve.statusPageDomainsCfg" -}}
{{- $defaults := dict
  "enabled" false
  "target" ""
  "ports" (dict "https" 5443 "http" 5088 "health" 5089)
  "proxyProtocol" (dict "enabled" false "trustedCidrs" (list))
  "probe" "listener"
  "acmeDirectory" ""
  "allowOrgs" (list)
  "denyOrgs" (list)
  "epoch" 1
  "service" (dict "annotations" (dict) "httpsPort" 443 "httpPort" 80)
  "preStopSeconds" 30
-}}
{{- $c := mustMergeOverwrite $defaults (deepCopy (.Values.statusPageDomains | default dict)) -}}
{{- /* The JSON round trip turns every number into a float64, which holds whole numbers exactly only below 2^53, so an epoch that is exact here travels as a decimal string. Helm reads a --set integer as int64, exact at any size, and a values-file number as float64, already rounded from 2^53 up: that one stays a float64 and statusPageDomainsValidate rejects it. */ -}}
{{- $e := $c.epoch -}}
{{- if or (kindIs "int64" $e) (kindIs "int" $e) -}}
{{- $_ := set $c "epoch" (printf "%d" (int64 $e)) -}}
{{- else if and (kindIs "float64" $e) (eq (floor $e) $e) (lt $e 9007199254740992.0) -}}
{{- $_ := set $c "epoch" (printf "%.0f" $e) -}}
{{- end -}}
{{- $c | toJson -}}
{{- end }}

{{/*
Name of the status page domain Service. A fullname of up to 46 characters is
used as it is. A longer one is cut to exactly 38 characters and followed by "-" and 8 characters of
the hash of the whole fullname. That 47 character form can never equal an unmodified name, which is
at most 46, so a short release cannot take the name of a shortened one, and the result stays within
the 63 characters Kubernetes allows for a Service. Two releases that differ only after the cut get
different hashes.
*/}}
{{- define "openobserve.domainListenerName" -}}
{{- $f := include "openobserve.fullname" . -}}
{{- if le (len $f) 46 -}}
{{- printf "%s-domain-listener" $f -}}
{{- else -}}
{{- printf "%s-%s-domain-listener" ($f | trunc 38) (sha256sum $f | trunc 8) -}}
{{- end -}}
{{- end }}

{{/*
Status page custom domains: fails the render when the feature is on without Enterprise or a target,
or with a setting that Kubernetes or the app would only reject after the install. The chart holds no
domain key: the app reads ZO_STATUS_PAGE_DOMAIN_ENCRYPTION_KEY or derives it from the master key.
Included from configmap.yaml, which every OpenObserve workload hashes.
Usage: {{- include "openobserve.statusPageDomainsValidate" (dict "cfg" $spd "Values" .Values) }}
*/}}
{{- define "openobserve.statusPageDomainsValidate" -}}
{{- $c := .cfg -}}
{{- $values := .Values -}}
{{- if not $values.enterprise.enabled -}}
{{- fail "statusPageDomains.enabled needs enterprise.enabled: the domain listener is part of OpenObserve Enterprise, and without it nothing answers on the listener ports." -}}
{{- end -}}
{{- if eq ($values.enterprise.parameters.O2_SUPER_CLUSTER_ENABLED | toString) "true" -}}
{{- fail "statusPageDomains.enabled is incompatible with enterprise.parameters.O2_SUPER_CLUSTER_ENABLED=true: OpenObserve does not start the domain listener in super-cluster mode." -}}
{{- end -}}
{{- if not (has $c.probe (list "listener" "load_balancer")) -}}
{{- fail (printf "statusPageDomains.probe must be \"listener\" or \"load_balancer\", got %q." (toString $c.probe)) -}}
{{- end -}}
{{- if not $c.target -}}
{{- fail "statusPageDomains.target is required when statusPageDomains.enabled is true: set the hostname customers point their CNAME at." -}}
{{- end -}}
{{- /* Whole numbers only: a lossy conversion would turn 0.5 seconds into 0, or a port into a different one. */ -}}
{{- $ports := dict "ports.https" $c.ports.https "ports.http" $c.ports.http "ports.health" $c.ports.health "service.httpsPort" $c.service.httpsPort "service.httpPort" $c.service.httpPort -}}
{{- range $name, $v := $ports -}}
{{- if not (and (kindIs "float64" $v) (eq (floor $v) $v) (ge $v 1.0) (le $v 65535.0)) -}}
{{- fail (printf "statusPageDomains.%s must be a whole number from 1 to 65535, got %v." $name $v) -}}
{{- end -}}
{{- end -}}
{{- /* The listener shares the pod with the main HTTP and gRPC servers, so these five ports must all differ. */ -}}
{{- $taken := dict -}}
{{- range list
  (list "config.ZO_HTTP_PORT" $values.config.ZO_HTTP_PORT)
  (list "config.ZO_GRPC_PORT" $values.config.ZO_GRPC_PORT)
  (list "statusPageDomains.ports.https" $c.ports.https)
  (list "statusPageDomains.ports.http" $c.ports.http)
  (list "statusPageDomains.ports.health" $c.ports.health)
-}}
{{- $name := index . 0 -}}
{{- $port := index . 1 | int64 | toString -}}
{{- with get $taken $port -}}
{{- fail (printf "%s and %s are both %s: every port of the pod must be different." . $name $port) -}}
{{- end -}}
{{- $_ := set $taken $port $name -}}
{{- end -}}
{{- if eq (int64 $c.service.httpsPort) (int64 $c.service.httpPort) -}}
{{- fail (printf "statusPageDomains.service.httpsPort and statusPageDomains.service.httpPort are both %d: the Service needs two different ports." (int64 $c.service.httpsPort)) -}}
{{- end -}}
{{- /* 3600 seconds is the longest a cloud load balancer keeps a target it is removing. More than that only leaves pods in Terminating. */ -}}
{{- $p := $c.preStopSeconds -}}
{{- if not (and (kindIs "float64" $p) (eq (floor $p) $p) (ge $p 0.0) (le $p 3600.0)) -}}
{{- fail (printf "statusPageDomains.preStopSeconds must be a whole number from 0 to 3600, got %v." $p) -}}
{{- end -}}
{{- /* A whole float64 reaches this point only at 2^53 or more (see statusPageDomainsCfg), where Helm has already rounded it. */ -}}
{{- if and (kindIs "float64" $c.epoch) (eq (floor $c.epoch) $c.epoch) (ge $c.epoch 9007199254740992.0) -}}
{{- fail "statusPageDomains.epoch is 9007199254740992 (2^53) or more and written as a number, which a values file cannot hold exactly: write it in quotes, for example epoch: \"9007199254740993\"." -}}
{{- end -}}
{{- $epoch := toString $c.epoch -}}
{{- if not (regexMatch "^[0-9]+$" $epoch) -}}
{{- fail (printf "statusPageDomains.epoch must be a non-negative whole number, got %v." $c.epoch) -}}
{{- end -}}
{{- /* The setting is a signed 64-bit integer; compare the decimal text, never a float. */ -}}
{{- $digits := regexReplaceAll "^0+" $epoch "" -}}
{{- if or (gt (len $digits) 19) (and (eq (len $digits) 19) (gt $digits "9223372036854775807")) -}}
{{- fail (printf "statusPageDomains.epoch must not exceed 9223372036854775807, got %v." $c.epoch) -}}
{{- end -}}
{{- end }}

{{/*
Container ports of the status page domain listener. The names differ from the main `http` port.
This helper and the two below take the settings from statusPageDomainsCfg:
{{- include "openobserve.statusPageDomainsPorts" $spd }}
*/}}
{{- define "openobserve.statusPageDomainsPorts" -}}
- name: domain-https
  containerPort: {{ int .ports.https }}
- name: domain-http
  containerPort: {{ int .ports.http }}
- name: domain-health
  containerPort: {{ int .ports.health }}
{{- end }}

{{/*
preStop delay of a pod that runs the status page domain listener: it keeps serving until the load
balancer has removed it. statusPageDomainsGracePeriod is the pod grace period that goes with it.
*/}}
{{- define "openobserve.statusPageDomainsLifecycle" -}}
lifecycle:
  preStop:
    exec:
      command: ["/bin/sh", "-c", "sleep {{ int .preStopSeconds }}"]
{{- end }}

{{- define "openobserve.statusPageDomainsGracePeriod" -}}
{{- add (int .preStopSeconds) 30 -}}
{{- end }}
