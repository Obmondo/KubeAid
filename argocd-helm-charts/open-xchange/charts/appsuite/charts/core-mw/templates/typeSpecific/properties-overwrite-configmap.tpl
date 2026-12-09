{{/*
Creates a configmap with an input file for the oxprops utilty that, upon being run on container start, modifies the .properties files in /opt/open-xchange/etc. 
Properties configured here will overwrite those properties from values.yaml keys 'properties' and 'propertiesFiles'.
*/}}

{{- define "core-mw.typeSpecific.properties-overwrite-configmap.options" -}}
usedKeys:
  - terminationGracePeriodSeconds
  - preStopSleepSeconds
{{- end -}}

{{- define "core-mw.typeSpecific.properties-overwrite-configmap.template" -}}
{{- $properties := dict }}
{{- /* The drain gets the grace period minus the preStop sleep (only rendered if shorter than the grace period) and a reserve for the remaining shut-down, at least 1 second */}}
{{- $grace := int .Values.terminationGracePeriodSeconds }}
{{- $preStop := int (.Values.preStopSleepSeconds | default 0) }}
{{- if ge $preStop $grace }}
{{-   $preStop = 0 }}
{{- end }}
{{- $_ := set $properties "com.openexchange.connector.awaitShutDownSeconds" (max 1 (sub (sub $grace $preStop) 10)) }}
apiVersion: v1
kind: ConfigMap
metadata:
  name: {{ .ResourceName }}
data:
  997_properties_overwrite.yaml: | 
    {{- if $properties }}
    anywhere:
      {{- range $key, $value := $properties -}}
        {{- printf "%s: %s" $key ($value | quote) | nindent 6  }}
      {{- end }}
    {{- else }}
    anywhere: {}
    {{- end }}
{{- end -}}