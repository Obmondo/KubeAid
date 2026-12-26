{{/* Either Cluster AutoScaler or the AWS MachinePools feature should be enabled. */}}

{{/* Worker kubeadm bootstrap spec, shared by the KubeadmConfigTemplate that
     MachineDeployments use and the KubeadmConfig that MachinePools use. */}}
{{- define "aws.workerKubeadmConfigSpec" -}}
joinConfiguration:
  nodeRegistration:
    kubeletExtraArgs:
      - name: cloud-provider
        value: external
    name: '{{"{{"}} ds.meta_data.local_hostname {{"}}"}}'
    {{- if .nodeGroup.taints }}
    taints: {{- toYaml .nodeGroup.taints | nindent 4 }}
    {{- end }}
{{- if (gt (len .root.Values.global.additionalUsers) 0) }}
users:
  {{- range $additionalUser := .root.Values.global.additionalUsers }}
  - name: {{ $additionalUser.name }}
    sshAuthorizedKeys:
      - {{ $additionalUser.sshPublicKey }}
  {{- end }}
{{- end }}
{{- end }}
