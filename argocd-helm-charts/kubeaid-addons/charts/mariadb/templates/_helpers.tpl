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
{{- include "kubeaid-addons.mariadb.failOnDuplicates" $instances -}}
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
{{- include "kubeaid-addons.mariadb.failOnDuplicates" $targets -}}
{{- $targets | toJson -}}
{{- end -}}

{{/*
Two entries with one instanceName would render the same objects twice.
*/}}
{{- define "kubeaid-addons.mariadb.failOnDuplicates" -}}
{{- $seen := dict -}}
{{- range . -}}
{{- $name := toString (.instanceName | default "") -}}
{{- if and $name (hasKey $seen $name) -}}
{{- fail (printf "global.mariadb: instanceName %s is used twice" $name) -}}
{{- end -}}
{{- $_ := set $seen $name true -}}
{{- end -}}
{{- end -}}

{{/*
The operator builds object names from instanceName: the backup CronJob
<name>-backup (52 characters at most) and the replica bootstrap Jobs
<name>-pb-scaleout-<timestamp> (63 at most).
*/}}
{{- define "kubeaid-addons.mariadb.checkName" -}}
{{- $max := ((.replicaBootstrap).enabled | default false) | ternary 36 45 -}}
{{- if or (gt (len .instanceName) $max) (not (regexMatch "^[a-z0-9]([-a-z0-9]*[a-z0-9])?$" .instanceName)) -}}
{{- fail (printf "instanceName %s must be lower case letters, digits and -, at most 36 characters (45 without replicaBootstrap)" .instanceName) -}}
{{- end -}}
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
Kubernetes object name for a database, table or user. metadata.name allows
neither "_" nor "*", so "_" becomes "-" and "*" (every database) becomes "all".
The SQL name stays in spec.
*/}}
{{- define "kubeaid-addons.mariadb.objectName" -}}
{{- . | replace "_" "-" | replace "*" "all" | lower -}}
{{- end -}}
