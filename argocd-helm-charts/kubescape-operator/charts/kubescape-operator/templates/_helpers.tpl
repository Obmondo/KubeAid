{{/*
Expand the name of the chart.
*/}}
{{- define "kubescape-operator.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "kubescape-operator.fullname" -}}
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
{{- define "kubescape-operator.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common annotations
*/}}
{{- define "kubescape-operator.annotations" -}}
{{- if .Values.additionalAnnotations }}
{{ toYaml .Values.additionalAnnotations }}
{{- end }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "kubescape-operator.labels" -}}
helm.sh/chart: {{ include "kubescape-operator.chart" . }}
{{ include "kubescape-operator.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | replace "+" "_" | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/part-of: kubescape
app: {{ .app }}
tier: {{ .tier }}
kubescape.io/ignore: "true"
{{- if .Values.additionalLabels }}
{{ toYaml .Values.additionalLabels }}
{{- end }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "kubescape-operator.selectorLabels" -}}
app.kubernetes.io/name: {{ include "kubescape-operator.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/component: {{ .app }}
{{- end }}

{{/*
Resolve priorityClassName for a component with customScheduling fallback.
Usage: {{ include "kubescape-operator.priorityClassName" (dict "component" .Values.<component> "global" .Values.customScheduling) }}
*/}}
{{- define "kubescape-operator.priorityClassName" -}}
{{- if .component.priorityClassName }}
priorityClassName: {{ .component.priorityClassName }}
{{- else if .global.priorityClassName }}
priorityClassName: {{ .global.priorityClassName }}
{{- end }}
{{- end }}

{{/*
Render imagePullSecrets for a pod spec from .Values.imagePullSecrets, which may be a
single name or a list of names. Names are quoted so a numeric-looking name such as
"123" stays a string.
Usage: {{- if .Values.imagePullSecrets }}{{- include "kubescape-operator.imagePullSecrets" . | nindent <n> }}{{- end }}
*/}}
{{- define "kubescape-operator.imagePullSecrets" -}}
imagePullSecrets:
{{- if kindIs "slice" .Values.imagePullSecrets }}
{{- range .Values.imagePullSecrets }}
- name: {{ . | quote }}
{{- end }}
{{- else }}
- name: {{ .Values.imagePullSecrets | quote }}
{{- end }}
{{- end }}

{{/*
Quote an env value so " and \ are escaped and 1000000 keeps its digits.
*/}}
{{- define "kubescape-operator.envValue" -}}
{{- if kindIs "invalid" . -}}
""
{{- else if kindIs "float64" . -}}
{{- . | toJson | quote -}}
{{- else -}}
{{- . | toString | quote -}}
{{- end -}}
{{- end }}

{{/*
Convert a Kubernetes memory string (e.g. "1Gi", "512Mi", "2147483648") to bytes
as a float. Adapted from traefik.convertMemToBytes — supports SI (k/M/G/T/P/E)
and IEC (Ki/Mi/Gi/Ti/Pi/Ei) prefixes plus the milli (m) suffix and bare numbers.

Usage: {{ include "kubescape-operator.convertMemToBytes" "1Gi" }}
*/}}
{{- define "kubescape-operator.convertMemToBytes" }}
  {{- $mem := . -}}
  {{- if hasSuffix "Ei" $mem -}}
    {{- $mem = mulf (trimSuffix "Ei" $mem | float64) 0x1p60 -}}
  {{- else if hasSuffix "E" $mem -}}
    {{- $mem = mulf (trimSuffix "E" $mem | float64) 1e18 -}}
  {{- else if hasSuffix "Pi" $mem -}}
    {{- $mem = mulf (trimSuffix "Pi" $mem | float64) 0x1p50 -}}
  {{- else if hasSuffix "P" $mem -}}
    {{- $mem = mulf (trimSuffix "P" $mem | float64) 1e15 -}}
  {{- else if hasSuffix "Ti" $mem -}}
    {{- $mem = mulf (trimSuffix "Ti" $mem | float64) 0x1p40 -}}
  {{- else if hasSuffix "T" $mem -}}
    {{- $mem = mulf (trimSuffix "T" $mem | float64) 1e12 -}}
  {{- else if hasSuffix "Gi" $mem -}}
    {{- $mem = mulf (trimSuffix "Gi" $mem | float64) 0x1p30 -}}
  {{- else if hasSuffix "G" $mem -}}
    {{- $mem = mulf (trimSuffix "G" $mem | float64) 1e9 -}}
  {{- else if hasSuffix "Mi" $mem -}}
    {{- $mem = mulf (trimSuffix "Mi" $mem | float64) 0x1p20 -}}
  {{- else if hasSuffix "M" $mem -}}
    {{- $mem = mulf (trimSuffix "M" $mem | float64) 1e6 -}}
  {{- else if hasSuffix "Ki" $mem -}}
    {{- $mem = mulf (trimSuffix "Ki" $mem | float64) 0x1p10 -}}
  {{- else if hasSuffix "k" $mem -}}
    {{- $mem = mulf (trimSuffix "k" $mem | float64) 1e3 -}}
  {{- else if hasSuffix "m" $mem -}}
    {{- $mem = divf (trimSuffix "m" $mem | float64) 1e3 -}}
  {{- end }}
{{- $mem }}
{{- end }}

{{/*
Compute GOMEMLIMIT as a percentage of a memory limit string.
Returns a string formatted as "<N>MiB" suitable for the Go runtime.

Usage:
  {{ include "kubescape-operator.gomemlimit" (dict "memory" .Values.foo.resources.limits.memory "percentage" .Values.foo.gomemlimitPercentage) }}
*/}}
{{- define "kubescape-operator.gomemlimit" }}
{{- $percentage := .percentage -}}
{{- $bytes := include "kubescape-operator.convertMemToBytes" .memory | mulf $percentage -}}
{{- printf "%dMiB" (divf $bytes 0x1p20 | floor | int64) -}}
{{- end }}

{{/*
kubevuln.ephemeralVolume renders a generic ephemeral volume source from a
{storageClassName, accessModes, size, annotations} block
(kubevuln.tmpDirPersistence, kubevuln.grypeDbEphemeral).
*/}}
{{- define "kubevuln.ephemeralVolume" -}}
ephemeral:
  volumeClaimTemplate:
    {{- with .annotations }}
    metadata:
      annotations:
        {{- toYaml . | nindent 8 }}
    {{- end }}
    spec:
      accessModes:
        {{- toYaml .accessModes | nindent 8 }}
      {{- with .storageClassName }}
      storageClassName: {{ . | quote }}
      {{- end }}
      resources:
        requests:
          storage: {{ .size }}
{{- end }}

{{/*
Validate ipBlock.cidr in a NetworkPolicy ingress peer list.
Usage: {{- include "kubescape-operator.validateIngressPeers" (dict "peers" .Values.foo.networkPolicy.ingressFrom "path" "foo.networkPolicy.ingressFrom") }}
The template validates each peer that has an ipBlock.cidr:
- IPv4: validates each octet 0-255 and prefix 0-32
- IPv6: validates charset (hex/colon) and prefix 0-128
- IPv4-mapped IPv6 (e.g. ::ffff:192.0.2.1): validates embedded IPv4 octets
Selector-only peers (no ipBlock) are not checked.
Fails rendering with a descriptive error if validation fails.
*/}}
{{- define "kubescape-operator.validateIngressPeers" -}}
{{- $peers := .peers -}}
{{- $path := .path -}}
{{- $oct := "(25[0-5]|2[0-4][0-9]|1[0-9][0-9]|[1-9]?[0-9])" -}}
{{- $v4pfx := "(3[0-2]|[12][0-9]|[0-9])" -}}
{{- $v6pfx := "(12[0-8]|1[01][0-9]|[1-9]?[0-9])" -}}
{{- $ipv4 := printf "^(%s[.]){3}%s/%s$" $oct $oct $v4pfx -}}
{{- $ipv6hex := printf "^[0-9A-Fa-f:]+/%s$" $v6pfx -}}
{{- $ipv6embed := printf "^[0-9A-Fa-f:]*:(%s[.]){3}%s/%s$" $oct $oct $v6pfx -}}
{{- range $peer := $peers }}
{{- if hasKey $peer "ipBlock" }}
{{- $cidr := $peer.ipBlock.cidr | toString }}
{{- $v6ok := or (regexMatch $ipv6hex $cidr) (regexMatch $ipv6embed $cidr) }}
{{- $ok := ternary $v6ok (regexMatch $ipv4 $cidr) (contains ":" $cidr) }}
{{- if not $ok }}
{{- fail (printf "%s: invalid ipBlock.cidr %q (want valid CIDR, e.g. 10.0.0.0/24 or 2001:db8::/64)" $path $cidr) }}
{{- end }}
{{- end }}
{{- end }}
{{- end }}
