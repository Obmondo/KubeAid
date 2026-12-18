{{- define "stalwart-wrapper.name" -}}
{{- default .Chart.Name .Values.stalwart.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
Same name as the HelmForge chart gives its StatefulSet and Services.
*/}}
{{- define "stalwart-wrapper.fullname" -}}
{{- if .Values.stalwart.fullnameOverride -}}
{{- .Values.stalwart.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- else if contains (include "stalwart-wrapper.name" .) .Release.Name -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .Release.Name (include "stalwart-wrapper.name" .) | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}

{{- define "stalwart-wrapper.labels" -}}
app.kubernetes.io/name: {{ include "stalwart-wrapper.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/version: {{ .Values.stalwart.image.tag | quote }}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end -}}

{{- define "stalwart-wrapper.redisName" -}}
{{- printf "%s-redis" (include "stalwart-wrapper.fullname" .) -}}
{{- end -}}

{{- define "stalwart-wrapper.redisUrl" -}}
{{- if .Values.redis.url -}}
{{- .Values.redis.url -}}
{{- else -}}
{{- printf "redis://%s:6379" (include "stalwart-wrapper.redisName" .) -}}
{{- end -}}
{{- end -}}

{{- define "stalwart-wrapper.dbHost" -}}
{{- .Values.database.host | default (printf "%s-pgsql-rw" .Values.global.postgresql.instanceName) -}}
{{- end -}}

{{- define "stalwart-wrapper.dbSecret" -}}
{{- .Values.database.existingSecret | default (printf "%s-pgsql-app" .Values.global.postgresql.instanceName) -}}
{{- end -}}

{{/*
config.json: only the DataStore. The password comes from the CNPG app secret
through stalwart.extraEnvFrom (prefix STALWART_DB_).
*/}}
{{- define "stalwart-wrapper.configJson" -}}
{{- $cfg := dict
  "@type" "PostgreSql"
  "host" (include "stalwart-wrapper.dbHost" .)
  "port" (int .Values.database.port)
  "database" .Values.global.postgresql.database
  "authUsername" .Values.global.postgresql.owner
  "authSecret" (dict "@type" "EnvironmentVariable" "variableName" "STALWART_DB_password")
-}}
{{- toPrettyJson $cfg -}}
{{- end -}}

{{/*
NDJSON plan applied by stalwart-cli. One operation per line, ordered so that
in-plan references (#id) are defined before use and the in-memory store is set
before the coordinator (the server refuses the reverse order).
*/}}
{{- define "stalwart-wrapper.plan" -}}
{{- $ops := list -}}
{{- /* Logs to stdout so `kubectl logs` works (the default Log tracer writes to a missing dir). */ -}}
{{- $ops = append $ops (dict "@type" "upsert" "object" "Tracer" "matchOn" (list "@type") "value" (dict "tr-stdout" (dict "@type" "Stdout" "level" .Values.plan.logLevel "ansi" false) "tr-log" (dict "@type" "Log" "path" "/var/log/stalwart" "enable" false))) -}}
{{- /* Shared stores: required before replicaCount > 1. */ -}}
{{- if .Values.global.redis.enabled }}
{{- /* myMaster is the master name that the RedisSentinel CRD sets by default. */ -}}
{{- $sentinel := printf "redis://%s-redis-sentinel:26379" .Values.global.redis.instanceName -}}
{{- $password := dict "@type" "EnvironmentVariable" "variableName" "STALWART_REDIS_password" -}}
{{- $ops = append $ops (dict "@type" "update" "object" "InMemoryStore" "value" (dict "@type" "RedisSentinel" "urls" (dict $sentinel true) "serviceName" "myMaster" "authSecret" $password "sentinelSecret" $password)) -}}
{{- else }}
{{- $ops = append $ops (dict "@type" "update" "object" "InMemoryStore" "value" (dict "@type" "Redis" "url" (include "stalwart-wrapper.redisUrl" .))) -}}
{{- end }}
{{- $ops = append $ops (dict "@type" "update" "object" "Coordinator" "value" (dict "@type" "Default")) -}}
{{- if .Values.s3.enabled }}
{{- $s3 := dict
  "@type" "S3"
  "bucket" (required "s3.bucket is required" .Values.s3.bucket)
  "region" (dict "@type" "Custom" "url" (required "s3.endpoint is required" .Values.s3.endpoint) "region" .Values.s3.region)
  "accessKeyId" (dict "@type" "EnvironmentVariable" "variableName" "STALWART_S3_AWS_ACCESS_KEY_ID")
  "secretKey" (dict "@type" "EnvironmentVariable" "variableName" "STALWART_S3_AWS_SECRET_ACCESS_KEY")
-}}
{{- with .Values.s3.keyPrefix }}{{- $_ := set $s3 "keyPrefix" . -}}{{- end }}
{{- $ops = append $ops (dict "@type" "update" "object" "BlobStore" "value" $s3) -}}
{{- else }}
{{- $ops = append $ops (dict "@type" "update" "object" "BlobStore" "value" (dict "@type" "Default")) -}}
{{- end }}
{{- $ops = append $ops (dict "@type" "update" "object" "SearchStore" "value" (dict "@type" "Default")) -}}
{{- /* Domains and server identity. */ -}}
{{- if .Values.domains }}
{{- $doms := dict -}}
{{- range $i, $d := .Values.domains }}
{{- $dom := dict "name" $d -}}
{{- if kindIs "map" $d }}
{{- $dom = dict "name" (required "domains[].name is required" $d.name) -}}
{{- with $d.aliases }}{{- $a := dict -}}{{- range . }}{{- $_ := set $a . true -}}{{- end }}{{- $_ := set $dom "aliases" $a -}}{{- end }}
{{- end }}
{{- $_ := set $doms (printf "dom-%d" $i) $dom -}}
{{- end }}
{{- $ops = append $ops (dict "@type" "upsert" "object" "Domain" "matchOn" (list "name") "value" $doms) -}}
{{- $ops = append $ops (dict "@type" "update" "object" "SystemSettings" "value" (dict "defaultHostname" .Values.hostname "defaultDomainId" "#dom-0")) -}}
{{- else }}
{{- $ops = append $ops (dict "@type" "update" "object" "SystemSettings" "value" (dict "defaultHostname" .Values.hostname)) -}}
{{- end }}
{{- /* TLS certificate read from the mounted cert-manager secret; matched by its file path. */ -}}
{{- if .Values.tls.enabled }}
{{- $ops = append $ops (dict "@type" "upsert" "object" "Certificate" "matchOn" (list "certificate") "value" (dict "cert-main" (dict "certificate" (dict "@type" "File" "filePath" "/etc/stalwart/tls/tls.crt") "privateKey" (dict "@type" "File" "filePath" "/etc/stalwart/tls/tls.key")))) -}}
{{- end }}
{{- /* Keycloak. The OAuthClient with the same id keeps Stalwart's own
       authorization server (recovery admin) working once the WebUI uses a
       static client id. */ -}}
{{- if .Values.oidc.enabled }}
{{- $cid := .Values.oidc.webuiClientId -}}
{{- $aud := dict $cid true -}}
{{- range .Values.oidc.acceptedAudiences }}{{- $_ := set $aud . true -}}{{- end }}
{{- $dir := dict
  "@type" "Oidc"
  "description" .Values.oidc.description
  "issuerUrl" (required "oidc.issuerUrl is required" .Values.oidc.issuerUrl)
  "claimUsername" .Values.oidc.claimUsername
  "acceptedAudiences" $aud
-}}
{{- with .Values.oidc.usernameDomain }}{{- $_ := set $dir "usernameDomain" . -}}{{- end }}
{{- with .Values.oidc.claimGroups }}{{- $_ := set $dir "claimGroups" . -}}{{- end }}
{{- with .Values.oidc.unscopedTokens }}{{- $_ := set $dir "unscopedTokens" . -}}{{- end }}
{{- if .Values.oidc.allowIdTokenClaims }}{{- $_ := set $dir "allowIdTokenClaims" true -}}{{- end }}
{{- $webHosts := list .Values.hostname -}}
{{- if .Values.stalwart.ingress.enabled }}
{{- range .Values.stalwart.ingress.hosts }}{{- $webHosts = append $webHosts .host -}}{{- end }}
{{- end }}
{{- $redirects := dict -}}
{{- range $webHosts }}
{{- $_ := set $redirects (printf "https://%s/admin/oauth/callback" .) true -}}
{{- $_ := set $redirects (printf "https://%s/account/oauth/callback" .) true -}}
{{- end }}
{{- $ops = append $ops (dict "@type" "upsert" "object" "OAuthClient" "matchOn" (list "clientId") "value" (dict "oc-webui" (dict "clientId" $cid "description" "Stalwart WebUI" "redirectUris" $redirects "scopes" (dict "full" true)))) -}}
{{- $ops = append $ops (dict "@type" "upsert" "object" "Application" "matchOn" (list "description") "value" (dict "app-webui" (dict "description" "Stalwart Web Interface" "oauthClientId" $cid "oauthScopes" (dict "urn:stalwart:oauth:scope:full" true)))) -}}
{{- $ops = append $ops (dict "@type" "upsert" "object" "Directory" "matchOn" (list "description") "value" (dict "dir-oidc" $dir)) -}}
{{- $ops = append $ops (dict "@type" "update" "object" "Authentication" "value" (dict "directoryId" "#dir-oidc")) -}}
{{- end }}
{{- /* Built-in DNSBL servers to turn off; upsert by name keeps their zone and tag rules. */ -}}
{{- with .Values.spamFilter.disabledDnsbl }}
{{- $dnsbl := dict -}}
{{- range $i, $d := . }}{{- $_ := set $dnsbl (printf "dnsbl-%d" $i) (dict "@type" $d.type "name" $d.name "enable" false) -}}{{- end }}
{{- $ops = append $ops (dict "@type" "upsert" "object" "SpamDnsblServer" "matchOn" (list "name") "value" $dnsbl) -}}
{{- end }}
{{- range .Values.plan.extra }}{{- $ops = append $ops . -}}{{- end }}
{{- /* apply only stores the plan. ReloadSettings loads it into the running
       server, and UpdateApps rebuilds the WebUI pages with oauthClientId. */ -}}
{{- $ops = append $ops (dict "@type" "create" "object" "Action" "value" (dict "act-reload" (dict "@type" "ReloadSettings"))) -}}
{{- $ops = append $ops (dict "@type" "create" "object" "Action" "value" (dict "act-apps" (dict "@type" "UpdateApps"))) -}}
{{- range $ops }}
{{ toJson . }}
{{- end }}
{{- end -}}

{{/*
The HelmForge chart takes Secret names and mounts as fixed values. Fail the
render when they no longer match the values this chart reads.
*/}}
{{- define "stalwart-wrapper.validate" -}}
{{- $sub := .Values.stalwart -}}
{{- if ne $sub.config.source "existingConfigMap" -}}
{{- fail "stalwart.config.source must be existingConfigMap: this chart writes config.json" -}}
{{- end -}}
{{- $envFrom := dict -}}
{{- range $sub.extraEnvFrom -}}
{{- if and .prefix .secretRef -}}{{- $_ := set $envFrom .prefix .secretRef.name -}}{{- end -}}
{{- end -}}
{{- $db := include "stalwart-wrapper.dbSecret" . -}}
{{- if ne (get $envFrom "STALWART_DB_") $db -}}
{{- fail (printf "stalwart.extraEnvFrom needs an entry with prefix STALWART_DB_ and secretRef.name %s" $db) -}}
{{- end -}}
{{- if .Values.global.redis.enabled -}}
{{- $redis := required "global.redis.existingSecret is required" .Values.global.redis.existingSecret -}}
{{- if ne (get $envFrom "STALWART_REDIS_") $redis -}}
{{- fail (printf "stalwart.extraEnvFrom needs an entry with prefix STALWART_REDIS_ and secretRef.name %s" $redis) -}}
{{- end -}}
{{- end -}}
{{- if and .Values.s3.enabled (not (hasKey $envFrom "STALWART_S3_")) -}}
{{- fail "stalwart.extraEnvFrom needs an entry with prefix STALWART_S3_ for the S3 Secret" -}}
{{- end -}}
{{- if .Values.tls.enabled -}}
{{- $volume := "" -}}
{{- range $sub.extraVolumes -}}
{{- if and .secret (eq .secret.secretName $.Values.tls.secretName) -}}{{- $volume = .name -}}{{- end -}}
{{- end -}}
{{- $mounted := false -}}
{{- range $sub.extraVolumeMounts -}}
{{- if and $volume (eq .name $volume) (eq .mountPath "/etc/stalwart/tls") -}}{{- $mounted = true -}}{{- end -}}
{{- end -}}
{{- if not $mounted -}}
{{- fail (printf "stalwart.extraVolumes and stalwart.extraVolumeMounts must mount the Secret %s at /etc/stalwart/tls" .Values.tls.secretName) -}}
{{- end -}}
{{- end -}}
{{- $names := list -}}
{{- $aliases := list -}}
{{- range .Values.domains -}}
{{- if kindIs "map" . -}}
{{- $names = append $names .name -}}
{{- with .aliases -}}{{- $aliases = concat $aliases . -}}{{- end -}}
{{- else -}}
{{- $names = append $names . -}}
{{- end -}}
{{- end -}}
{{- range $aliases -}}
{{- if has . $names -}}
{{- fail (printf "domains: %s is listed as a domain and as an alias" .) -}}
{{- end -}}
{{- end -}}
{{- end -}}
