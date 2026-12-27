{{/*
Create cacheservice-configmap name.
*/}}
{{- define "core-cacheservice.configmap" -}}
{{- printf "%s-%s" (include "ox-common.names.fullname" . | trunc 53 | trimSuffix "-") "cacheservice-configmap" }}
{{- end -}}

{{/*
Create fileItemStore name.
*/}}
{{- define "core-cacheservice.fileItemStore" -}}
  {{- printf "%s-%s" (include "ox-common.names.fullname" . | trunc 53 | trimSuffix "-") "fileitemstore" }}
{{- end -}}
