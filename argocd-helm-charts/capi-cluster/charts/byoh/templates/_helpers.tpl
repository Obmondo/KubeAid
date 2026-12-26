{{/*
byoh.poolLabel is the ByoHost label kubeaid-cli puts on every host it
installs the BYOH agent on. Its value is the pool: "control-plane" or the
node group's name.
*/}}
{{- define "byoh.poolLabel" -}}
kubeaid.io/byoh-pool
{{- end -}}

{{/*
byoh.hostSelector renders a ByoMachineTemplate selector.
Input: dict "selector" (the user's hostSelector, may be nil) "pool" (string).
*/}}
{{- define "byoh.hostSelector" -}}
{{- if .selector -}}
{{- toYaml .selector -}}
{{- else -}}
matchLabels:
  {{ include "byoh.poolLabel" . }}: {{ .pool | quote }}
{{- end -}}
{{- end -}}

{{/*
byoh.bundleRepo is the installer's bundle registry. Platform9 appends the
bundle name (byoh-bundle-<os>_<arch>_k8s) to it.
*/}}
{{- define "byoh.bundleRepo" -}}
{{- .Values.bundleRegistry | default "quay.io/platform9" -}}
{{- end -}}

{{/*
byoh.nodeRegistration is shared by kubeadm init and join on every host.
The `{{ .ByoHostName }}` placeholder is filled in by the BYOH agent on the
host, so Helm must emit it literally.
Input: dict "taints" (list, may be nil) "kubelet" (the chart's kubelet values, may be nil).
*/}}
{{- define "byoh.nodeRegistration" -}}
name: {{ "\"{{ .ByoHostName }}\"" }}
criSocket: /var/run/containerd/containerd.sock
# Same list as Platform9's own templates and our 24.04 / 26.04 labs:
# kube-vip's manifest is written before kubeadm runs, and the BYOH installer
# leaves a kubelet.conf behind on a reused host.
ignorePreflightErrors:
  - Swap
  - SystemVerification
  - DirAvailable--etc-kubernetes-manifests
  - FileAvailable--etc-kubernetes-kubelet.conf
kubeletExtraArgs:
  - name: cgroup-driver
    value: systemd
  {{- with .kubelet }}
  {{- with .maxPods }}
  - name: max-pods
    value: {{ . | quote }}
  {{- end }}
  {{- range $flag, $values := dict "system-reserved" .systemReserved "kube-reserved" .kubeReserved "eviction-hard" .evictionHard }}
  {{- if $values }}
  {{- $pairs := list }}
  {{- range $key, $value := $values }}
  {{- $pairs = append $pairs (printf "%s%s%s" $key (ternary "<" "=" (eq $flag "eviction-hard")) $value) }}
  {{- end }}
  - name: {{ $flag }}
    value: {{ join "," $pairs | quote }}
  {{- end }}
  {{- end }}
  {{- end }}
{{- if .taints }}
taints:
  {{- toYaml .taints | nindent 2 }}
{{- end }}
{{- end -}}


{{/*
byoh.additionalUsers creates global.additionalUsers on the host, with their SSH key, before
kubeadm runs. BYOH runs a subset of cloud-init that skips `users:`, so these are commands. Safe to
run again.
Input: the users list (may be nil).
*/}}
{{- define "byoh.additionalUsers" -}}
{{- range . }}
- |
  id -u {{ .name }} >/dev/null 2>&1 || useradd --create-home --shell /bin/bash {{ .name }}
  install -d -m 700 -o {{ .name }} -g {{ .name }} /home/{{ .name }}/.ssh
  touch /home/{{ .name }}/.ssh/authorized_keys
  grep -qxF {{ .sshPublicKey | squote }} /home/{{ .name }}/.ssh/authorized_keys ||
    echo {{ .sshPublicKey | squote }} >> /home/{{ .name }}/.ssh/authorized_keys
  chown {{ .name }}:{{ .name }} /home/{{ .name }}/.ssh/authorized_keys
  chmod 600 /home/{{ .name }}/.ssh/authorized_keys
{{- end }}
{{- end -}}


{{/*
byoh.kubeadmConfigTemplateSpec is a node group's KubeadmConfigTemplate .spec.template.spec. Its
hash names the template (see MachineDeployment.yaml).
Input: dict "Values" (the chart values) "nodeGroup" (one entry of nodeGroups).
*/}}
{{- define "byoh.kubeadmConfigTemplateSpec" -}}
{{- with ((.Values.global).additionalUsers) }}
preKubeadmCommands:
  {{- include "byoh.additionalUsers" . | trim | nindent 2 }}
{{- end }}
joinConfiguration:
  nodeRegistration:
    {{- include "byoh.nodeRegistration" (dict "taints" .nodeGroup.taints "kubelet" .Values.kubelet) | nindent 4 }}
{{- end -}}
