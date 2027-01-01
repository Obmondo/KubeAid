{{/*
Expand the name of the chart.
*/}}
{{- define "openobserve-collector.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "openobserve-collector.fullname" -}}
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
{{- define "openobserve-collector.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "openobserve-collector.labels" -}}
helm.sh/chart: {{ include "openobserve-collector.chart" . }}
{{ include "openobserve-collector.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "openobserve-collector.selectorLabels" -}}
app.kubernetes.io/name: {{ include "openobserve-collector.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "openobserve-collector.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "openobserve-collector.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Fail on custom values left over from the batch processor (removed in chart 0.12.0), since
both cases otherwise deploy without an error from Helm:
- a pipeline lists "batch" but no batch processor is defined: the collector fails to start.
- <component>.processors.batch is set but no pipeline uses it: the settings are ignored and
  the exporter batches with its own sending_queue.batch sizes.
Defining a batch processor and listing it in a pipeline is still allowed.
Usage: include "openobserve-collector.validateBatch" (dict "component" "agent" "values" .Values.agent)
*/}}
{{- define "openobserve-collector.validateBatch" -}}
{{- $component := .component }}
{{- $processors := .values.processors | default dict }}
{{- $pipelines := (.values.service | default dict).pipelines | default dict }}
{{- $defined := hasKey $processors "batch" }}
{{- $used := false }}
{{- range $name, $pipeline := $pipelines }}
{{- if has "batch" (($pipeline | default dict).processors | default list) }}
{{- $used = true }}
{{- if not $defined }}
{{- fail (printf "%s.service.pipelines.%s.processors lists \"batch\", but the batch processor was removed in openobserve-collector 0.12.0 and the collector would fail to start. Remove \"batch\" from the list; batching now happens in exporters.<name>.sending_queue.batch. See UPGRADING.md." $component $name) }}
{{- end }}
{{- end }}
{{- end }}
{{- if and $defined (not $used) }}
{{- fail (printf "%s.processors.batch is set, but no pipeline uses it (the batch processor was removed in openobserve-collector 0.12.0), so these settings would be ignored. Move them to exporters.<name>.sending_queue.batch (send_batch_size -> min_size, send_batch_max_size -> max_size, timeout -> flush_timeout) and remove %s.processors.batch. See UPGRADING.md." $component $component) }}
{{- end }}
{{- end }}

{{/*
Fail when an exporter's batch.min_size is larger than its queue_size in the same unit, because
the collector rejects that config and does not start. The usual cause is an override that sets
only queue_size and inherits sizer: items. Unset keys count as the collector's own defaults.
Usage: include "openobserve-collector.validateQueue" .Values.exporters
*/}}
{{- define "openobserve-collector.validateQueue" -}}
{{- range $name, $exporter := . }}
{{- $queue := ($exporter | default dict).sending_queue | default dict }}
{{- $batch := $queue.batch | default dict }}
{{- if and (kindIs "map" $queue.batch) (ne (toString $queue.enabled) "false") (ne (toString $batch.enabled) "false") }}
{{- $sizer := $queue.sizer | default "requests" }}
{{- $size := hasKey $queue "queue_size" | ternary $queue.queue_size 1000 }}
{{- $min := hasKey $batch "min_size" | ternary $batch.min_size 8192 }}
{{- /* A string, such as "${env:QUEUE_SIZE}", is only known to the collector. */}}
{{- $known := not (or (kindIs "string" $size) (kindIs "string" $min)) }}
{{- if and $known (eq $sizer ($batch.sizer | default $queue.sizer | default "items")) (gt (int64 $min) (int64 $size)) }}
{{- fail (printf "exporters.%s.sending_queue: batch.min_size (%d) is larger than queue_size (%d), and both are counted in %s, so the collector would fail to start. Since openobserve-collector 0.12.0 the default sizer is items: set queue_size in records, or set sizer: requests to keep counting requests. See UPGRADING.md." $name (int64 $min) (int64 $size) $sizer) }}
{{- end }}
{{- end }}
{{- end }}
{{- end }}
