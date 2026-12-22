{{/*
Node Agent shared template definitions.
This is the single source of truth for node-agent DaemonSet configuration.
Used by: daemonset.yaml, daemonsets.yaml, and template-configmap.yaml
*/}}

{{/*
Node Agent Resources
Parameters:
  - autoscalerMode: boolean - if true, outputs Go template placeholders
  - resources: the resources object to use (when autoscalerMode is false)
*/}}
{{- define "node-agent.resources" -}}
{{- if .autoscalerMode }}
requests:
  cpu: "{{`{{ .Resources.Requests.CPU }}`}}"
  memory: "{{`{{ .Resources.Requests.Memory }}`}}"
limits:
  cpu: "{{`{{ .Resources.Limits.CPU }}`}}"
  memory: "{{`{{ .Resources.Limits.Memory }}`}}"
{{- else }}
{{- $resources := deepCopy (default dict .resources) }}
{{- /* Sandbox policy: the chart's default CPU limit is raised (see node-agent.sandboxCPU); any other value is kept. */}}
{{- if and (include "node-agent.sandboxCPU" .) (kindIs "map" $resources.limits) (eq (toString (get (default dict $resources.limits) "cpu")) "500m") }}
{{- $_ := set $resources.limits "cpu" "1000m" }}
{{- end }}
{{ toYaml $resources | trim }}
{{- end }}
{{- end -}}

{{/*
"true" with sandbox policy or the gateway on: node-agent then needs CPU headroom, or CFS throttling
fails its gateway health probe (400 ms) and /livez. Raises only chart defaults, never the request.
*/}}
{{- define "node-agent.sandboxCPU" -}}
{{- if or (dig "sandboxPolicy" "enabled" false (default dict .Values.nodeAgent)) (eq (toString .Values.capabilities.sandboxGateway) "enable") }}true{{- end }}
{{- end -}}

{{/*
Node Agent Environment Variables
Parameters:
  - Values: .Values
  - components: $components
  - no_proxy_envar_list: the no_proxy list
  - autoscalerMode: boolean
  - testingMode: boolean - for MULTIPLY env var
*/}}
{{- define "node-agent.env" -}}
{{- if .autoscalerMode }}
- name: GOMEMLIMIT
  value: "{{`{{ .GoMemLimit }}`}}"
{{- else }}
{{- $memory := .Values.nodeAgent.resources.limits.memory -}}
{{- if .resources -}}
{{- if .resources.limits -}}
{{- if .resources.limits.memory -}}
{{- $memory = .resources.limits.memory -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- if $memory }}
- name: GOMEMLIMIT
  value: {{ include "kubescape-operator.gomemlimit" (dict "memory" $memory "percentage" .Values.nodeAgent.gomemlimitPercentage) | quote }}
{{- end }}
{{- end }}
- name: HOST_ROOT
  value: "/host"
- name: KS_LOGGER_LEVEL
  value: "{{ .Values.logger.level }}"
- name: KS_LOGGER_NAME
  value: "{{ .Values.logger.name }}"
{{- if .Values.configurations.otelUrl }}
- name: OTEL_COLLECTOR_SVC
  value: {{ .Values.configurations.otelUrl }}
{{- end }}
{{- if eq .Values.nodeAgent.config.prometheusExporter "enable" }}
- name: OTEL_METRICS_EXPORTER
  value: "prometheus"
{{- end }}
{{- if .components.sbomScanner.enabled }}
- name: SBOM_SCANNER_SOCKET
  value: "/sbom-comm/scanner.sock"
- name: SCANNER_MEMORY_LIMIT
  value: "{{ .Values.nodeAgent.sbomScanner.resources.limits.memory }}"
{{- end }}
{{- if ne .Values.global.overrideRuntimePath "" }}
- name: RUNTIME_PATH
  value: "{{ .Values.global.overrideRuntimePath }}"
{{- end }}
{{- if ne .Values.global.httpsProxy "" }}
- name: HTTPS_PROXY
  value: "{{ .Values.global.httpsProxy }}"
- name: no_proxy
  value: "{{ .no_proxy_envar_list }}"
{{- end }}
{{- if .Values.nodeAgent.config.skipKernelVersionCheck }}
- name: SKIP_KERNEL_VERSION_CHECK
  value: "true"
{{- end }}
{{- if .Values.nodeAgent.config.malwareScanAllFiles }}
- name: MALWARE_SCAN_ALL_FILES
  value: "true"
{{- end }}
- name: NODE_NAME
  valueFrom:
    fieldRef:
      fieldPath: spec.nodeName
- name: POD_NAME
  valueFrom:
    fieldRef:
      fieldPath: metadata.name
- name: NAMESPACE_NAME
  valueFrom:
    fieldRef:
      fieldPath: metadata.namespace
{{- /*
CPU_LIMIT_MILLIS exposes this container's own declared CPU limit, in integer
millicores, so node-agent can scale Syft's cataloger parallelism for the host
root-filesystem SBOM scan to max(1, CPU_LIMIT_MILLIS / 1000) instead of Syft's
uncapped runtime.NumCPU() * 4 default (which CFS-throttled node-agent's
liveness endpoint enough for kubelet to kill the container). When this env var
is absent, node-agent falls back to serial parallelism (1) with a WARN log.

The downward API is used instead of reading the cgroup CPU quota in-process
because node-agent bind-mounts the host's /sys/fs/cgroup over its own, so a
cgroup read inside the container returns the node's quota, not the container's.
When no CPU limit is set, kubelet substitutes the node's allocatable CPU here.
*/}}
- name: CPU_LIMIT_MILLIS
  valueFrom:
    resourceFieldRef:
      resource: limits.cpu
      divisor: "1m"
- name: KUBELET_ROOT
  value: "/var/lib/kubelet"
{{- if and .testingMode .Values.capabilities.testing.nodeAgentMultiplication.enabled }}
- name: MULTIPLY
  value: "true"
{{- end }}
- name: AGENT_VERSION
  value: "{{ .Values.nodeAgent.image.tag | toString | splitList "@" | first }}"
{{- include "fenceSelector.env" . }}
{{- include "fenceRetirement.agentEnv" . }}
{{- if .Values.server }}
- name: API_URL
  value: "https://{{ .Values.server }}"
{{- end }}
{{- range .Values.nodeAgent.env }}
{{- if .autoscalerMode }}
- {{ toYaml . | nindent 2 | trim }}
{{- else }}
- name: {{ .name }}
{{- if not (kindIs "invalid" .value) }}
  value: {{ include "kubescape-operator.envValue" .value }}
{{- end }}
{{- if .valueFrom }}
  valueFrom:
{{ toYaml .valueFrom | indent 4 }}
{{- end }}
{{- end }}
{{- end }}
{{- end -}}

{{/*
Node Agent Volume Mounts
Parameters:
  - Values: .Values
  - components: $components
*/}}
{{- define "node-agent.volumeMounts" -}}
{{- include "apiauth.callerVolumeMount" . }}
{{- if .Values.nodeAgent.gVisorStart.enabled }}
- name: gvisor-start
  mountPath: {{ .Values.nodeAgent.gVisorStart.socketDirectory | quote }}
  readOnly: false
{{- end }}
{{- if .Values.namespaceFilters.enabled }}
- name: namespace-filters
  mountPath: /etc/namespace-filters
  readOnly: true
{{- end }}
{{- $sandboxPolicy := dig "sandboxPolicy" "enabled" false .Values.nodeAgent }}
{{- range $mounts := list (.Values.volumeMounts | default list) (.Values.nodeAgent.volumeMounts | default list) }}
{{- range $mounts }}
{{- $mount := . }}
{{- if and $sandboxPolicy (has $mount.mountPath (list "/host" "/run")) (not $mount.mountPropagation) }}
{{- /* merge keeps existing keys: a user-set mountPropagation always wins */ -}}
{{- $mount = merge (dict "mountPropagation" "HostToContainer") $mount }}
{{- end }}
{{ list $mount | toYaml | trim }}
{{- end }}
{{- end }}
{{- if include "sandboxGateway.netnsUpstream" . }}
{{- /* Symlink links need no propagation. /var/run/netns is read through /host. */}}
- name: sandbox-gateway-netns-links
  mountPath: {{ include "sandboxGateway.netnsLinkDir" . }}
{{- end }}
{{- include "fenceSelector.volumeMounts" . }}
{{- if .components.sbomScanner.enabled }}
- name: sbom-comm
  mountPath: /sbom-comm
{{- end }}
- name: {{ .components.cloudSecret.name }}
  mountPath: /etc/credentials
  readOnly: true
- name: {{ .Values.global.cloudConfig }}
  mountPath: /etc/config/clusterData.json
  readOnly: true
  subPath: "clusterData.json"
- name: config
  mountPath: /etc/config/config.json
  readOnly: true
  subPath: "config.json"
{{- if ne .Values.global.proxySecretFile "" }}
- name: proxy-secret
  mountPath: /etc/ssl/certs/proxy.crt
  subPath: proxy.crt
  readOnly: true
{{- end }}
{{- if .Values.global.overrideDefaultCaCertificates.enabled }}
- name: custom-ca-certificates
  mountPath: /etc/ssl/certs/ca-certificates.crt
  subPath: ca-certificates.crt
  readOnly: true
{{- end }}
{{- if .Values.global.extraCaCertificates.enabled }}
{{- range $key, $value := (lookup "v1" "Secret" .Values.ksNamespace .Values.global.extraCaCertificates.secretName).data }}
- name: extra-ca-certificates
  mountPath: /etc/ssl/certs/{{ $key }}
  subPath: {{ $key }}
  readOnly: true
{{- end }}
{{- end }}
{{- end -}}

{{/*
Node Agent Container
Parameters:
  - Values: .Values
  - components: $components
  - no_proxy_envar_list: the no_proxy list
  - autoscalerMode: boolean
  - testingMode: boolean
  - resources: resources object (when autoscalerMode is false)
  - indent: base indentation level
*/}}
{{- define "node-agent.container" -}}
- name: {{ .Values.nodeAgent.name }}
  image: "{{ .Values.nodeAgent.image.repository }}:{{ .Values.nodeAgent.image.tag }}"
  imagePullPolicy: {{ .Values.nodeAgent.image.pullPolicy }}
  livenessProbe:
    httpGet:
      path: /livez
      port: 7888
    periodSeconds: 3
  readinessProbe:
    httpGet:
      path: /readyz
      port: 7888
    periodSeconds: 3
  startupProbe:
    httpGet:
      path: /readyz
      port: 7888
    periodSeconds: 10
    failureThreshold: 30
    timeoutSeconds: 1
  resources:
    {{- include "node-agent.resources" (dict "autoscalerMode" .autoscalerMode "resources" .resources "Values" .Values) | nindent 4 }}
  env:
    {{- include "node-agent.env" (dict "Values" .Values "Release" .Release "components" .components "no_proxy_envar_list" .no_proxy_envar_list "autoscalerMode" .autoscalerMode "testingMode" .testingMode "resources" .resources) | nindent 4 }}
  securityContext:
    runAsUser: 0
    privileged: {{ .Values.nodeAgent.privileged }}
    capabilities:
      add:
        - SYS_ADMIN
        - SYS_PTRACE
        - NET_ADMIN
        - SYSLOG
        - SYS_RESOURCE
        - IPC_LOCK
        - NET_RAW
        {{- /* open_by_handle_at on cgroup v2 handles: the fence GC (only a fence build runs it) and the NRI start gate's
             cgroup-gone check, whose self-test refuses to enable the gate without it (node-agent cgroupgone_linux.go). */}}
        {{- $dacSandboxPolicy := default dict .Values.nodeAgent.sandboxPolicy }}
        {{- $dacStartGate := default dict $dacSandboxPolicy.startGate }}
        {{- if or (include "fenceRetirement.enabled" .) (index (fromYaml (include "fenceSelector.config" .)) "enabled") (and $dacSandboxPolicy.enabled $dacStartGate.enabled) }}
        - DAC_READ_SEARCH
        {{- end }}
    seLinuxOptions:
      {{- if .autoscalerMode }}
      type: "{{`{{ .SELinuxType }}`}}"
      {{- else }}
      type: {{ .Values.nodeAgent.seLinuxType }}
      {{- end }}
  volumeMounts:
    {{- include "node-agent.volumeMounts" (dict "Values" .Values "Release" .Release "components" .components) | nindent 4 }}
{{- end -}}

{{/*
SBOM Scanner Sidecar Container (optional)
Parameters:
  - Values: .Values
  - components: $components
  - no_proxy_envar_list: the no_proxy list
*/}}
{{- define "node-agent.sbomScannerContainer" -}}
{{- if .components.sbomScanner.enabled }}
- name: {{ .Values.nodeAgent.sbomScanner.name }}
  image: "{{ .Values.nodeAgent.sbomScanner.image.repository }}:{{ .Values.nodeAgent.sbomScanner.image.tag | default .Values.nodeAgent.image.tag }}"
  imagePullPolicy: {{ .Values.nodeAgent.sbomScanner.image.pullPolicy }}
  {{- if .Values.nodeAgent.sbomScanner.command }}
  command: {{ toYaml .Values.nodeAgent.sbomScanner.command | nindent 4 }}
  {{- end }}
  securityContext:
    runAsUser: 0
    runAsGroup: 0
    allowPrivilegeEscalation: false
    readOnlyRootFilesystem: true
    capabilities:
      drop: ["ALL"]
  resources:
{{ toYaml .Values.nodeAgent.sbomScanner.resources | indent 4 }}
  env:
    {{- if .Values.nodeAgent.sbomScanner.resources.limits.memory }}
    - name: GOMEMLIMIT
      value: {{ include "kubescape-operator.gomemlimit" (dict "memory" .Values.nodeAgent.sbomScanner.resources.limits.memory "percentage" .Values.nodeAgent.gomemlimitPercentage) | quote }}
    {{- end }}
    - name: SOCKET_PATH
      value: "/sbom-comm/scanner.sock"
    - name: HOST_ROOT
      value: "/host"
    {{- /*
    CPU_LIMIT_MILLIS exposes THIS container's own declared CPU limit, in integer
    millicores, so the sbom-scanner can scale Syft's cataloger parallelism to
    max(1, CPU_LIMIT_MILLIS / 1000) instead of Syft's uncapped
    runtime.NumCPU() * 4 default (which CFS-throttles scans against this
    container's quota). When this env var is absent, sbom-scanner falls back to
    serial parallelism (1) with a WARN log; when no CPU limit is set, kubelet
    substitutes the node's allocatable CPU here.

    This is the sbom-scanner's own copy of the variable, resolved from its own
    resource limits. node-agent's identical variable lives in the node-agent
    container's env block and resolves to a different value; a container's
    resourceFieldRef only ever sees its own spec, so both are required.
    */}}
    - name: CPU_LIMIT_MILLIS
      valueFrom:
        resourceFieldRef:
          resource: limits.cpu
          divisor: "1m"
    {{- if .Values.configurations.otelUrl }}
    - name: OTEL_COLLECTOR_SVC
      value: {{ .Values.configurations.otelUrl }}
    {{- end }}
    - name: NODE_NAME
      valueFrom:
        fieldRef:
          fieldPath: spec.nodeName
    - name: POD_NAME
      valueFrom:
        fieldRef:
          fieldPath: metadata.name
    - name: NAMESPACE
      valueFrom:
        fieldRef:
          fieldPath: metadata.namespace
    - name: CLUSTER_NAME
      value: "{{ .Values.clusterName }}"
    {{- if ne .Values.global.httpsProxy "" }}
    - name: HTTPS_PROXY
      value: "{{ .Values.global.httpsProxy }}"
    - name: no_proxy
      value: "{{ .no_proxy_envar_list }}"
    {{- end }}
  volumeMounts:
  {{- if .Values.nodeAgent.sbomScanner.volumeMounts }}
    {{- toYaml .Values.nodeAgent.sbomScanner.volumeMounts | nindent 4 }}
  {{- end }}
  {{- if ne .Values.global.proxySecretFile "" }}
    - name: proxy-secret
      mountPath: /etc/ssl/certs/proxy.crt
      subPath: proxy.crt
      readOnly: true
  {{- end }}
  {{- if .Values.global.overrideDefaultCaCertificates.enabled }}
    - name: custom-ca-certificates
      mountPath: /etc/ssl/certs/ca-certificates.crt
      subPath: ca-certificates.crt
      readOnly: true
  {{- end }}
  {{- if .Values.global.extraCaCertificates.enabled }}
  {{- range $key, $value := (lookup "v1" "Secret" .Values.ksNamespace .Values.global.extraCaCertificates.secretName).data }}
    - name: extra-ca-certificates
      mountPath: /etc/ssl/certs/{{ $key }}
      subPath: {{ $key }}
      readOnly: true
  {{- end }}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Node Agent Init Containers
Parameters:
  - Values: .Values
  - components: $components
  - no_proxy_envar_list: the no_proxy list
*/}}
{{- define "node-agent.initContainers" -}}
{{- if .Values.nodeAgent.startupJitterContainer.enabled }}
- name: startup-jitter
  image: {{ .Values.nodeAgent.startupJitterContainer.image.repository | default "busybox" }}:{{ .Values.nodeAgent.startupJitterContainer.image.tag | default "latest" }}
  command:
  - /bin/sh
  - -c
  - |
    SLEEP_TIME=$(( $RANDOM % {{ .Values.nodeAgent.startupJitterContainer.maxStartupJitter }} ))
    echo "Pod $(hostname) will sleep for $SLEEP_TIME seconds"
    sleep $SLEEP_TIME
    echo "Pod $(hostname) finished sleeping after $SLEEP_TIME seconds"
{{- end }}
{{- end -}}

{{/*
Node Agent Volumes
Parameters:
  - Values: .Values
  - components: $components
*/}}
{{- define "node-agent.volumes" -}}
{{- $filters := fromYaml (include "namespaceFilters.config" .) -}}
{{- include "apiauth.callerVolume" . }}
{{- if .Values.nodeAgent.gVisorStart.enabled }}
- name: gvisor-start
  hostPath:
    path: {{ .Values.nodeAgent.gVisorStart.socketDirectory | quote }}
    type: Directory
{{- end }}
{{- if $filters.enabled }}
- name: namespace-filters
  configMap:
    name: {{ $filters.name | quote }}
    optional: false
    items:
    - key: namespaceFilters.json
      path: namespaceFilters.json
{{- end }}
{{- if include "sandboxGateway.netnsUpstream" . }}
- name: sandbox-gateway-netns-links
  hostPath:
    path: {{ include "sandboxGateway.netnsLinkDir" . }}
    type: DirectoryOrCreate
{{- end }}
{{- include "fenceSelector.volumes" . }}
{{- if .Values.nodeAgent.volumes }}
{{ toYaml .Values.nodeAgent.volumes | trim }}
{{- end }}
{{- if .Values.volumes }}
{{ toYaml .Values.volumes | trim }}
{{- end }}
{{- if .components.sbomScanner.enabled }}
{{- if .Values.nodeAgent.sbomScanner.volumes }}
{{ toYaml .Values.nodeAgent.sbomScanner.volumes | trim }}
{{- end }}
{{- end }}
- name: {{ .components.cloudSecret.name }}
  secret:
    secretName: {{ .components.cloudSecret.name }}
- name: {{ .Values.global.cloudConfig }}
  configMap:
    name: {{ .Values.global.cloudConfig }}
    items:
      - key: "clusterData"
        path: "clusterData.json"
- name: config
  configMap:
    name: {{ .Values.nodeAgent.name }}
    items:
      - key: "config.json"
        path: "config.json"
{{- if ne .Values.global.proxySecretFile "" }}
- name: proxy-secret
  secret:
    secretName: {{ .Values.global.proxySecretName }}
{{- end }}
{{- if .Values.global.overrideDefaultCaCertificates.enabled }}
- name: custom-ca-certificates
  secret:
    secretName: {{ .components.customCaCertificates.name }}
{{- end }}
{{- if .Values.global.extraCaCertificates.enabled }}
- name: extra-ca-certificates
  secret:
    secretName: {{ .Values.global.extraCaCertificates.secretName }}
{{- end }}
{{- end -}}

{{/*
Node Agent Pod Template Metadata Annotations
Parameters:
  - Values: .Values
  - checksums: $checksums
  - Capabilities: .Capabilities
  - autoscalerMode: boolean
  - nodeGroupLabel: string (for autoscaler mode)
*/}}
{{- define "node-agent.podAnnotations" -}}
{{- include "kubescape-operator.annotations" (dict "Values" .Values) }}
{{- with .Values.nodeAgent.podAnnotations }}
{{ toYaml . }}
{{- end }}
checksum/node-agent-config: {{ .checksums.nodeAgentConfig }}
checksum/cloud-secret: {{ .checksums.cloudSecret }}
checksum/cloud-config: {{ .checksums.cloudConfig }}
{{- if ne .Values.global.proxySecretFile "" }}
checksum/proxy-config: {{ .checksums.proxySecret }}
{{- end }}
{{- if lt (.Capabilities.KubeVersion.Minor | int) 30 }}
container.apparmor.security.beta.kubernetes.io/{{ .Values.nodeAgent.name }}: unconfined
{{- end }}
{{- if eq .Values.configurations.prometheusAnnotations "enable" }}
prometheus.io/path: /metrics
prometheus.io/port: "8080"
prometheus.io/scrape: "true"
{{- end }}
{{- $sandboxPolicy := default dict .Values.nodeAgent.sandboxPolicy }}
{{- $startGate := default dict $sandboxPolicy.startGate }}
{{- if and $sandboxPolicy.enabled $startGate.enabled $startGate.exemptionAnnotation }}
{{- $selfExempt := printf "%s/pod" $startGate.exemptionAnnotation }}
{{- /* containerd reads <key>/container.<name> before <key>/pod, then <key>: any of them in podAnnotations or additionalAnnotations (both land on node-agent's pod) could override the self-exemption. */}}
{{- range $source := list (list "nodeAgent.podAnnotations" .Values.nodeAgent.podAnnotations) (list "additionalAnnotations" .Values.additionalAnnotations) }}
{{- range $k, $_ := (default dict (index $source 1)) }}
{{- if or (eq $k $startGate.exemptionAnnotation) (eq $k $selfExempt) (hasPrefix (printf "%s/container." $startGate.exemptionAnnotation) $k) }}
{{- fail (printf "%s must not set %s: the chart sets %s on node-agent's own pod when nodeAgent.sandboxPolicy.startGate.exemptionAnnotation is set, and the runtime reads <key>, <key>/pod and <key>/container.<name> for the same toleration" (index $source 0) $k $selfExempt) }}
{{- end }}
{{- end }}
{{- end }}
{{- /* node-agent is the plugin the runtime's required_plugins names: its own pod must tolerate the plugin's absence, or it can never start. */}}
{{ $selfExempt }}: "true"
{{- end }}
{{- end -}}

{{/*
Node Agent Pod Template Metadata Labels
Parameters:
  - Chart: .Chart
  - Release: .Release
  - Values: .Values
  - components: $components
  - autoscalerMode: boolean
  - nodeGroupLabel: string (for autoscaler mode)
*/}}
{{- define "node-agent.podLabels" -}}
{{- include "kubescape-operator.labels" (dict "Chart" .Chart "Release" .Release "Values" .Values "app" .Values.nodeAgent.name "tier" .Values.global.namespaceTier) }}
{{- with .Values.nodeAgent.podLabels }}
{{ toYaml . }}
{{- end }}
{{- if .Values.nodeAgent.gke.allowlist.enabled }}
cloud.google.com/matching-allowlist: {{ .Values.nodeAgent.gke.allowlist.name }}
{{- end }}
kubescape.io/tier: "core"
{{- if .autoscalerMode }}
kubescape.io/node-group: "{{`{{ .NodeGroupLabel }}`}}"
{{- end }}
{{- if .Values.configurations.otelUrl }}
otel: enabled
{{- end }}
{{- end -}}

{{/*
Node Agent Pod Spec
Parameters:
  - Values: .Values
  - Chart: .Chart
  - Release: .Release
  - Capabilities: .Capabilities
  - components: $components
  - checksums: $checksums
  - no_proxy_envar_list: the no_proxy list
  - autoscalerMode: boolean
  - testingMode: boolean (for MULTIPLY env var and testing features)
  - resources: resources object (when autoscalerMode is false)
  - nodeSelector: optional custom nodeSelector
  - includeSbomScanner: boolean - whether to include SBOM scanner sidecar container
*/}}
{{- define "node-agent.podSpec" -}}
securityContext:
  {{- if ge (.Capabilities.KubeVersion.Minor | int) 30 }}
  appArmorProfile:
    type: Unconfined
  {{- end }}
{{- if .Values.imagePullSecrets }}
{{ include "kubescape-operator.imagePullSecrets" . }}
{{- end }}
{{- if .Values.nodeAgent.priorityClassName }}
priorityClassName: {{ .Values.nodeAgent.priorityClassName }}
{{- else if .Values.configurations.priorityClass.enabled }}
priorityClassName: kubescape-critical
{{- else if .Values.customScheduling.priorityClassName }}
priorityClassName: {{ .Values.customScheduling.priorityClassName }}
{{- end }}
serviceAccountName: {{ .Values.nodeAgent.name }}
automountServiceAccountToken: true
hostPID: true
{{- $initContainers := include "node-agent.initContainers" (dict "Values" .Values "components" .components "no_proxy_envar_list" .no_proxy_envar_list) | trim }}
{{- if $initContainers }}
initContainers:
{{ $initContainers | nindent 0 }}
{{- end }}
volumes:
{{ include "node-agent.volumes" (dict "Values" .Values "Release" .Release "components" .components) | trim | nindent 0 }}
containers:
{{- if .includeSbomScanner }}
{{ include "node-agent.sbomScannerContainer" (dict "Values" .Values "components" .components "no_proxy_envar_list" .no_proxy_envar_list) | trim | nindent 0 }}
{{- end }}
{{ include "node-agent.container" (dict "Values" .Values "Release" .Release "components" .components "no_proxy_envar_list" .no_proxy_envar_list "autoscalerMode" .autoscalerMode "testingMode" .testingMode "resources" .resources) | trim | nindent 0 }}
nodeSelector:
{{- if .autoscalerMode }}
  kubernetes.io/os: linux
{{`{{- if not .IsDefaultGroup }}`}}
  {{`{{ .NodeGroupLabelKey }}`}}: "{{`{{ .NodeGroupLabel }}`}}"
{{`{{- end }}`}}
{{- else if .nodeSelector }}
{{ toYaml .nodeSelector | nindent 2 }}
{{- else if .Values.nodeAgent.nodeSelector }}
{{ toYaml .Values.nodeAgent.nodeSelector | nindent 2 }}
{{- else if .Values.customScheduling.nodeSelector }}
{{ toYaml .Values.customScheduling.nodeSelector | nindent 2 }}
{{- end }}
affinity:
{{- if .autoscalerMode }}
{{- /* In autoscaler mode the default group (nodes missing the grouping label) must
       be targeted with a "DoesNotExist" node affinity, since a nodeSelector cannot
       match an absent label. Every other group's OS requirement is already enforced
       by the nodeSelector, so non-default groups keep honouring any user-provided
       affinity instead of being overridden. */}}
{{`{{- if .IsDefaultGroup }}`}}
  nodeAffinity:
    requiredDuringSchedulingIgnoredDuringExecution:
      nodeSelectorTerms:
      - matchExpressions:
        - key: {{`{{ .NodeGroupLabelKey }}`}}
          operator: DoesNotExist
{{`{{- else }}`}}
{{- if .Values.nodeAgent.affinity }}
{{ toYaml .Values.nodeAgent.affinity | nindent 2 }}
{{- else if .Values.customScheduling.affinity }}
{{ toYaml .Values.customScheduling.affinity | nindent 2 }}
{{- end }}
{{`{{- end }}`}}
{{- else if .Values.nodeAgent.affinity }}
{{ toYaml .Values.nodeAgent.affinity | nindent 2 }}
{{- else if .Values.customScheduling.affinity }}
{{ toYaml .Values.customScheduling.affinity | nindent 2 }}
{{- end }}
tolerations:
{{- if .Values.nodeAgent.tolerations }}
{{ toYaml .Values.nodeAgent.tolerations | nindent 2 }}
{{- else if .Values.customScheduling.tolerations }}
{{ toYaml .Values.customScheduling.tolerations | nindent 2 }}
{{- end }}
{{- $sandboxPolicy := default dict .Values.nodeAgent.sandboxPolicy }}
{{- $startGate := default dict $sandboxPolicy.startGate }}
{{- $startupTaint := default dict $startGate.startupTaint }}
{{- if and $sandboxPolicy.enabled $startupTaint.enabled }}
{{- /* node-agent must run on a node that still carries the startup taint: it is what removes it. Appended, so user tolerations are kept. */}}
  - key: {{ $startupTaint.key | toJson }}
    operator: Exists
    effect: NoSchedule
{{- end }}
{{- end -}}

{{/*
Full Node Agent DaemonSet Spec (selector + template)
Parameters:
  - all parameters from node-agent.podSpec plus:
  - selectorLabels: additional selector labels (for autoscaler mode)
*/}}
{{- define "node-agent.daemonsetSpec" -}}
{{- if or .autoscalerMode (not .Values.capabilities.testing.nodeAgentMultiplication.enabled) }}
{{- $strategy := default dict .Values.nodeAgent.updateStrategy }}
{{- if and (not (kindIs "invalid" $strategy.maxSurge)) (not (has (toString $strategy.maxSurge) (list "0" "0%"))) }}
{{- fail (printf "nodeAgent.updateStrategy.maxSurge must be 0 (node-agent requires one node-agent per node at a time; see docs/features/sandbox-policy.md, \"do not set maxSurge above 0\"), got %v" $strategy.maxSurge) }}
{{- end }}
{{- if and (not (kindIs "invalid" $strategy.type)) (ne (toString $strategy.type) "RollingUpdate") }}
{{- fail (printf "nodeAgent.updateStrategy.type is always RollingUpdate (with maxSurge 0), got %v" $strategy.type) }}
{{- end }}
{{- $maxUnavailable := $strategy.maxUnavailable }}
{{- if kindIs "invalid" $maxUnavailable }}
{{- $maxUnavailable = 1 }}
{{- end }}
{{- if or (kindIs "int" $maxUnavailable) (kindIs "int64" $maxUnavailable) (kindIs "float64" $maxUnavailable) }}
{{- if or (lt (float64 $maxUnavailable) 1.0) (gt (float64 $maxUnavailable) 2147483647.0) (ne (float64 $maxUnavailable) (float64 (int64 $maxUnavailable))) }}
{{- fail (printf "nodeAgent.updateStrategy.maxUnavailable must be an integer from 1 to 2147483647 or a percentage from 1%% to 100%%, got %v" $maxUnavailable) }}
{{- end }}
{{- $maxUnavailable = int64 $maxUnavailable }}
{{- else if not (and (kindIs "string" $maxUnavailable) (regexMatch "^([1-9][0-9]?|100)%$" $maxUnavailable)) }}
{{- fail (printf "nodeAgent.updateStrategy.maxUnavailable must be an integer from 1 to 2147483647 or a percentage from 1%% to 100%%, got %v" $maxUnavailable) }}
{{- end -}}
updateStrategy:
  type: RollingUpdate
  rollingUpdate:
    maxSurge: 0
    maxUnavailable: {{ $maxUnavailable | toJson }}
{{- end }}
selector:
  matchLabels:
    {{- include "kubescape-operator.selectorLabels" (dict "Chart" .Chart "Release" .Release "Values" .Values "app" .Values.nodeAgent.name) | nindent 4 }}
    {{- if .autoscalerMode }}
    kubescape.io/node-group: "{{`{{ .NodeGroupLabel }}`}}"
    {{- end }}
template:
  metadata:
    annotations:
      {{- include "node-agent.podAnnotations" (dict "Values" .Values "checksums" .checksums "Capabilities" .Capabilities "autoscalerMode" .autoscalerMode) | nindent 6 }}
    labels:
      {{- include "node-agent.podLabels" (dict "Chart" .Chart "Release" .Release "Values" .Values "components" .components "autoscalerMode" .autoscalerMode) | nindent 6 }}
  spec:
    {{- include "node-agent.podSpec" (dict "Values" .Values "Chart" .Chart "Release" .Release "Capabilities" .Capabilities "components" .components "checksums" .checksums "no_proxy_envar_list" .no_proxy_envar_list "autoscalerMode" .autoscalerMode "testingMode" .testingMode "resources" .resources "nodeSelector" .nodeSelector "includeSbomScanner" .includeSbomScanner) | nindent 4 }}
{{- end -}}

