{{/*
Deployment of a flow service. Context: root, component, values, port (container
port or ""), env (the service's own entries as YAML), args.
*/}}
{{- define "netbird.enterprise.deployment" -}}
{{- $values := .values -}}
{{- $secretEnv := include "netbird.enterprise.secretEnv" (dict "root" .root "component" .component) | fromJsonArray -}}
{{- $reserved := list -}}
{{- range $secretEnv }}{{- $reserved = append $reserved .env }}{{- end -}}
{{- range (.env | fromYamlArray) }}{{- $reserved = append $reserved .name }}{{- end -}}
{{- $inline := dict -}}
{{- range $secretEnv }}{{- if not .ref }}{{- $_ := set $inline .key .value }}{{- end }}{{- end -}}
apiVersion: apps/v1
kind: Deployment
metadata:
  name: {{ include "netbird.componentName" (dict "root" .root "component" .component) }}
  namespace: {{ include "netbird.componentNamespace" (dict "root" .root "component" .component) }}
  labels:
    {{- include "netbird.labels" (dict "root" .root "component" .component) | nindent 4 }}
  {{- with $values.deployment.annotations }}
  annotations:
    {{- toYaml . | nindent 4 }}
  {{- end }}
spec:
  replicas: {{ $values.replicaCount }}
  selector:
    matchLabels:
      {{- include "netbird.selectorLabels" (dict "root" .root "component" .component) | nindent 6 }}
  template:
    metadata:
      annotations:
        checksum/credentials: {{ include "netbird.credentialsChecksum" (dict "root" .root "data" $inline) }}
        {{- with $values.pod.annotations }}
        {{- toYaml . | nindent 8 }}
        {{- end }}
      labels:
        {{- include "netbird.selectorLabels" (dict "root" .root "component" .component) | nindent 8 }}
    spec:
      {{- with $values.image.pullSecrets }}
      imagePullSecrets:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      serviceAccountName: {{ include "netbird.serviceAccountName" (dict "root" .root "component" .component "values" $values) }}
      automountServiceAccountToken: {{ $values.serviceAccount.automountServiceAccountToken | default false }}
      securityContext:
        {{- include "netbird.securityContext" (dict "root" .root "rootless" $values.rootless "kind" "backendPod" "securityContext" $values.pod.securityContext) | nindent 8 }}
      containers:
        - name: {{ .component }}
          image: {{ include "netbird.image" (dict "root" .root "component" .component "image" $values.image) | quote }}
          imagePullPolicy: {{ $values.image.pullPolicy }}
          securityContext:
            {{- include "netbird.securityContext" (dict "root" .root "rootless" $values.rootless "kind" "backendContainer" "securityContext" $values.container.securityContext) | nindent 12 }}
          env:
            {{- .env | nindent 12 }}
            {{- include "netbird.enterprise.env" (dict "root" .root "entries" $secretEnv) | nindent 12 }}
            {{- include "netbird.env" (dict "values" $values "reserved" $reserved) | nindent 12 }}
          {{- with $values.lifecycle }}
          lifecycle:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          ports:
            {{- with .port }}
            - name: grpc
              containerPort: {{ . }}
              protocol: TCP
            {{- end }}
            - name: metrics
              containerPort: {{ $values.metrics.port }}
              protocol: TCP
          {{- with $values.livenessProbe }}
          livenessProbe:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          {{- with $values.readinessProbe }}
          readinessProbe:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          resources:
            {{- toYaml $values.resources | nindent 12 }}
          {{- with .volumeMounts }}
          volumeMounts:
            {{- . | nindent 12 }}
          {{- end }}
      {{- with .volumes }}
      volumes:
        {{- . | nindent 8 }}
      {{- end }}
      {{- with $values.nodeSelector }}
      nodeSelector:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with $values.affinity }}
      affinity:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with $values.tolerations }}
      tolerations:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with include "netbird.topologySpreadConstraints" (dict "root" .root "component" .component "values" $values "spread" (gt (int $values.replicaCount) 1)) }}
      {{- . | trim | nindent 6 }}
      {{- end }}
{{- end -}}

{{/* ServiceAccount and PodDisruptionBudget of a flow service. Context: root, component, values. */}}
{{- define "netbird.enterprise.podExtras" -}}
{{- if .values.serviceAccount.create }}
---
apiVersion: v1
kind: ServiceAccount
metadata:
  name: {{ include "netbird.serviceAccountName" (dict "root" .root "component" .component "values" .values) }}
  namespace: {{ include "netbird.componentNamespace" (dict "root" .root "component" .component) }}
  labels:
    {{- include "netbird.labels" (dict "root" .root "component" .component) | nindent 4 }}
  {{- with .values.serviceAccount.annotations }}
  annotations:
    {{- toYaml . | nindent 4 }}
  {{- end }}
automountServiceAccountToken: {{ .values.serviceAccount.automountServiceAccountToken | default false }}
{{- end }}
{{- with include "netbird.podDisruptionBudget" . }}
---
{{- . }}
{{- end }}
{{- end -}}
