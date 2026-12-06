{{- define "core-ui.jwksSecret" -}}
{{ default "core-ui-jwks-secret" .Values.jwks.existingSecret }}
{{- end -}}

{{/*
Name of the Secret holding the database credentials: the consumer's own when
db.existingSecret is set, otherwise the one this chart creates, whose name
overrides.dbSecret may change.
*/}}
{{- define "core-ui.dbSecret" -}}
{{ .Values.db.existingSecret | default .Values.overrides.dbSecret | default "core-ui-db-secret" }}
{{- end -}}

{{/*
Non-empty when core-ui talks to a database, either because databases.* is
configured or because a Secret was handed to it.
*/}}
{{- define "core-ui.dbEnabled" -}}
{{- if or (include "core-ui.hasDatabases" .) .Values.db.existingSecret }}true{{ end }}
{{- end -}}

{{- define "core-ui.env" -}}
- name: BIND_ADDR
  value: {{ .Values.bindAddr | default "::" | quote }}
- name: PORT
  value: {{ .Values.containerPort | default 8080 | quote }}
- name: METRICS_PORT
  value: {{ .Values.metricsPort | default 9090 | quote }}
- name: LOG_LEVEL
  value: {{ .Values.logLevel | quote }}
- name: ORIGINS
  value: {{ .Values.origins | quote }}
- name: EXPOSE_API_DOCS
  value: {{ .Values.exposeApiDocs | quote }}
- name: CONFIG_PATH
  value: "/app/config"
{{- with .Values.proxy.https }}
- name: HTTPS_PROXY
  value: {{ . | quote }}
{{- end }}
{{- with .Values.proxy.noProxy }}
- name: NO_PROXY
  value: {{ . | quote }}
{{- end }}
- name: JWKS_CERT_PATH
  value: "/app/jwks-cert"
- name: JWKS_ENABLED
  value: {{ .Values.jwks.enabled | quote }}
{{- if .Values.jwks.enabled }}
- name: JWKS_ISSUER
  value: {{ .Values.jwks.issuer | default .Values.istio.hostname | quote }}
- name: JWT_CAPABILITIES
  value: {{ .Values.jwt.capabilities | quote }}
- name: JWT_ALGORITHM
  value: {{ .Values.jwt.algorithm | quote }}
- name: JWT_EXPIRATION
  value: {{ .Values.jwt.expiration | quote }}
- name: APP_ROOT
  value: {{ include "ox-common.appsuite.appRoot" . | default "" | quote }}
- name: APP_SUITE_API
  value: {{ .Values.appsuite.api | default .Values.istio.hostname | quote }}
- name: APP_SUITE_APP_ID
  value: {{ .Values.appsuite.appId | quote }}
{{- end -}}
{{- if include "core-ui.dbEnabled" . }}
{{- $secret := include "core-ui.dbSecret" . }}
{{- $keys := .Values.db.existingSecretKeys | default dict }}
- name: DATABASES
  valueFrom:
    secretKeyRef:
      name: {{ $secret | quote }}
      key: {{ $keys.databases | default "DATABASES" }}
- name: DB_BIMI_HOST
  valueFrom:
    secretKeyRef:
      name: {{ $secret | quote }}
      key: {{ $keys.bimiHost | default "DB_BIMI_HOST" }}
- name: DB_BIMI_PORT
  valueFrom:
    secretKeyRef:
      name: {{ $secret | quote }}
      key: {{ $keys.bimiPort | default "DB_BIMI_PORT" }}
- name: DB_BIMI_NAME
  valueFrom:
    secretKeyRef:
      name: {{ $secret | quote }}
      key: {{ $keys.bimiName | default "DB_BIMI_NAME" }}
- name: DB_BIMI_USER
  valueFrom:
    secretKeyRef:
      name: {{ $secret | quote }}
      key: {{ $keys.bimiUser | default "DB_BIMI_USER" }}
- name: DB_BIMI_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ $secret | quote }}
      key: {{ $keys.bimiPassword | default "DB_BIMI_PASSWORD" }}
{{- end -}}
{{- end -}}

{{- define "core-ui.volumes" -}}
- name: config
  configMap:
    name: {{ include "ox-common.names.fullname" . }}-config
{{- if .Values.jwks.enabled }}
- name: jwks-cert
  secret:
    secretName: {{ include "core-ui.jwksSecret" . }}
{{- end }}
{{- if and .Values.mailAssets .Values.mailAssets.configMapName }}
- name: mail-assets
  configMap:
    name: {{ .Values.mailAssets.configMapName | quote }}
{{- end }}
{{- end -}}

{{- define "core-ui.volumeMounts" -}}
- name: config
  mountPath: /app/config
  readOnly: true
{{- if .Values.jwks.enabled }}
- name: jwks-cert
  mountPath: /app/jwks-cert
  readOnly: true
{{- end }}
{{- if and .Values.mailAssets .Values.mailAssets.configMapName }}
- name: mail-assets
  mountPath: /etc/mail-assets
  readOnly: true
{{- end }}
{{- end -}}

{{/*
Return non-empty when databases are configured.
*/}}
{{- define "core-ui.hasDatabases" -}}
{{- if and .Values.databases (gt (len .Values.databases) 0) }}true{{ end }}
{{- end -}}
