{{/*
Enabled instances as one list: the single global.mariadb block plus every
enabled entry of global.mariadb.instances.
*/}}
{{- define "kubeaid-addons.mariadb.instances" -}}
{{- $instances := list -}}
{{- if (((.Values.global).mariadb).enabled) -}}
{{- $instances = append $instances .Values.global.mariadb -}}
{{- end -}}
{{- range (((.Values.global).mariadb).instances) -}}
{{- if .enabled -}}
{{- $instances = append $instances . -}}
{{- end -}}
{{- end -}}
{{- $instances | toJson -}}
{{- end -}}

{{/*
Entries with backup.enabled, independent of `enabled`, so a MariaDB that is
managed elsewhere can still be backed up by this chart.
*/}}
{{- define "kubeaid-addons.mariadb.backupTargets" -}}
{{- $targets := list -}}
{{- if (((.Values.global).mariadb).backup).enabled -}}
{{- $targets = append $targets .Values.global.mariadb -}}
{{- end -}}
{{- range (((.Values.global).mariadb).instances) -}}
{{- if (.backup).enabled -}}
{{- $targets = append $targets . -}}
{{- end -}}
{{- end -}}
{{- $targets | toJson -}}
{{- end -}}

{{/*
Pod labels put on logical and physical backup Job pods (Backup and
PhysicalBackup spec.podMetadata). The operator adds no stable labels of its
own to these pods, so the network policies select on these.

Never app.kubernetes.io/instance: <instanceName>. With antiAffinityEnabled the
operator gives the MariaDB pods a required anti-affinity on exactly that label,
so a backup pod carrying it can never run on a node with a MariaDB pod. The
physical backup Job must run on its target pod's node, so replica bootstrap
would stay Pending forever.
*/}}
{{- define "kubeaid-addons.mariadb.backupPodLabels" -}}
app.kubernetes.io/name: mariadb-backup
app.kubernetes.io/part-of: {{ .instanceName }}
{{- end -}}

{{/*
Kubernetes object name for a database or user: underscores are not allowed
in metadata.name, so they become dashes. The SQL name stays in spec.name.
*/}}
{{- define "kubeaid-addons.mariadb.objectName" -}}
{{- . | replace "_" "-" | lower -}}
{{- end -}}
