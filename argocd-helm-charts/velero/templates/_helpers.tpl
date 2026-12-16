{{/*
Shared body for every Schedule in velero-schedules.yaml. Takes the root context plus
this schedule's ttl and, optionally, a storageLocation - so adding a schedule there is
a few lines rather than another copy of this block.
*/}}
{{- define "velero.scheduleTemplate" -}}
template:
  hooks: {}
  resourcePolicy:
    kind: configmap
    name: cnpg-skip-volumes
  csiSnapshotTimeout: {{ .root.Values.schedule.csiSnapshotTimeout | default "40m" }}
  itemOperationTimeout: 300m
  includedNamespaces:
  {{- if .root.Values.schedule.includedNamespaces }}
  {{- toYaml .root.Values.schedule.includedNamespaces | nindent 4 }}
  {{- else }}
    - "*"
  {{- end }}
  {{- if .root.Values.schedule.excludedResources }}
  excludedResources:
  {{- toYaml .root.Values.schedule.excludedResources | nindent 4 }}
  {{- end }}
  {{- if .storageLocation }}
  storageLocation: {{ .storageLocation }}
  {{- end }}
  ttl: {{ .ttl }}
  metadata:
    labels:
      argocd.argoproj.io/instance: velero
{{- end -}}

{{/*
Init containers for the plugins named by this cluster's backup and snapshot locations,
images from velero.pluginImages; fails the render for a provider without an image.
Called through the velero subchart's initContainers tpl, so . is the subchart's
context and .Values is the velero: block.
*/}}
{{- define "velero.pluginInitContainers" -}}
{{- $providers := dict }}
{{- range concat (.Values.configuration.backupStorageLocation | default list) (.Values.configuration.volumeSnapshotLocation | default list) }}
{{- with .provider }}
{{- $_ := set $providers (trimPrefix "velero.io/" .) true }}
{{- end }}
{{- end }}
{{- range $provider, $_ := $providers }}
{{- $image := get $.Values.pluginImages $provider }}
{{- if not $image }}
{{- fail (printf "velero: no plugin image for provider %q; add it under velero.pluginImages or set velero.initContainers" $provider) }}
{{- end }}
- name: velero-plugin-for-{{ $provider }}
  image: {{ $image }}
  imagePullPolicy: IfNotPresent
  volumeMounts:
    - mountPath: /target
      name: plugins
{{- end }}
{{- end -}}
