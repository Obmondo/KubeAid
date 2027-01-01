{{/*
F3 MVP: RBAC-authorized uninstall lift of the exec restart fence (off by default).
Only the transient pre-delete hook ServiceAccount can create the cluster-scoped
FenceRetirement request <namespace>.<release>. node-agent reads it, binds it to this
install (namespace UID, DaemonSet UID, the release revision in <release>-fence-release)
and only then retires its node's fence. Each node retires independently, before it
reports Retired (that report can fail), and retirement is never rolled back: a failed
hook can leave some or all nodes retired, and a node reporting Failed (or nothing) is in
an unknown state. Deleting the request after a failure is best effort; the hook Job and
its log (the per-node results) are kept.
*/}}

{{/*
Interface with node-agent (the retire consumer and the fence-retire-hook subcommand).
Every name node-agent must agree on is here, in one place.
*/}}
{{- define "fenceRetirement.interface" -}}
agentEnvRequestName: FENCE_RETIREMENT_NAME
agentEnvReleaseName: FENCE_RELEASE_NAME
agentEnvObjectSHA256Prefix: FENCE_OBJECT_SHA256_
fenceArches: [amd64, arm64]
agentEnvFenceGate: EXEC_RESTART_FENCE
hookEnvRequestName: FENCE_RETIREMENT_NAME
hookEnvReleaseName: FENCE_RELEASE_NAME
hookEnvReleaseNamespace: FENCE_RELEASE_NAMESPACE
hookEnvReleaseRevision: RELEASE_REVISION
hookCommand: ["/usr/bin/node-agent", "fence-retire-hook"]
hookUser: 65532
revisionKey: releaseRevision
objectKey: fenceObjectSHA256
objectKeyPrefix: fenceObjectSHA256.
daemonSetName: node-agent
minAgentVersion: "0.3.395"
{{- end -}}

{{/*
With the fence active, node-agent provisions its fence node-locally: it runs /usr/bin/fence-provision from its own
image before it opens the fence, and the graph's record is per boot on the host /run
(/run/kubescape/fence-enrollment-v1, IG restartfence NodeEnrollmentDir). It needs only the host /run at /run,
the host bpffs at /sys/fs/bpf and the host root at /host, which node-agent mounts anyway. The chart mounts no
enrollment ConfigMap and no /etc/kubescape/fence-retirement: that directory is the fleet-wide qualification
enrollment, and this chart's node-local provisioning does not use it.

fenceObjectSHA256 maps each node architecture (amd64, arm64) to the SHA-256 of the fence object (ELF) embedded
in nodeAgent.image for that architecture; each key is optional, at least one is required. The chart cannot read it
from the image: it is a declaration (node-agent compares it with the object it embeds at start and reports
ExecFenceObjectMismatch). It is stored in <release>-fence-release, and an upgrade
that changes an architecture's digest renders only when acknowledgeNodeCycling maps that architecture to the new
digest (fenceRetirement.objectGuard).
*/}}

{{/*
fenceObjectSHA256 as YAML without null entries (helm --set <arch>=null unsets one). A value that is not a map is
passed through unchanged as "invalid: true" so that fenceRetirement.enabled refuses it.
*/}}
{{- define "fenceRetirement.digests" -}}
{{- $raw := .Values.nodeAgent.sandboxPolicy.fenceRetirement.fenceObjectSHA256 -}}
{{- if kindIs "map" $raw -}}
{{- $d := dict -}}
{{- range $arch, $digest := $raw -}}
{{- if not (kindIs "invalid" $digest) -}}{{- $_ := set $d $arch $digest -}}{{- end -}}
{{- end -}}
{{- toYaml $d -}}
{{- else -}}
invalid: true
{{- end -}}
{{- end -}}

{{/*
"true" when fence retirement is enabled and its render-time guards hold, "" when it is
off. Fails rendering for every unsupported combination. Needs .Values and .Release.
*/}}
{{- define "fenceRetirement.enabled" -}}
{{- $sandbox := .Values.nodeAgent.sandboxPolicy | default dict -}}
{{- $s := index $sandbox "fenceRetirement" | default dict -}}
{{- if not (kindIs "map" $s) -}}
  {{- fail "fenceRetirement must be a map" -}}
{{- end -}}
{{- $enabled := index $s "enabled" | default false -}}
{{- if not (kindIs "bool" $enabled) -}}
  {{- fail "fenceRetirement.enabled must be a Boolean" -}}
{{- end -}}
{{- if $enabled -}}
  {{- $i := fromYaml (include "fenceRetirement.interface" .) -}}
  {{- if not (and (kindIs "bool" $sandbox.enabled) $sandbox.enabled) -}}
    {{- fail "fenceRetirement requires sandboxPolicy.enabled" -}}
  {{- end -}}
  {{- if .Values.nodeAgent.multipleDaemonSets.enabled -}}
    {{- fail "fenceRetirement cannot be used with nodeAgent.multipleDaemonSets.enabled: the uninstall hook covers only the single node-agent DaemonSet" -}}
  {{- end -}}
  {{- if .Values.nodeAgent.autoscaler.enabled -}}
    {{- fail "fenceRetirement cannot be used with nodeAgent.autoscaler.enabled: the uninstall hook covers only the single node-agent DaemonSet" -}}
  {{- end -}}
  {{- if .Values.capabilities.testing.nodeAgentMultiplication.enabled -}}
    {{- fail "fenceRetirement cannot be used with capabilities.testing.nodeAgentMultiplication.enabled: node-agent must run as the node-agent DaemonSet" -}}
  {{- end -}}
  {{- if ne .Values.nodeAgent.name $i.daemonSetName -}}
    {{- fail (printf "fenceRetirement requires nodeAgent.name %s" $i.daemonSetName) -}}
  {{- end -}}
  {{- if ne .Values.ksNamespace .Release.Namespace -}}
    {{- fail "fenceRetirement requires ksNamespace to equal the release namespace" -}}
  {{- end -}}
  {{- /* fenceBuild is deprecated and ignored: every node-agent image from v0.3.395 carries the fence
       (dormant unless this chart enables it). The version guard below replaces it. */ -}}
  {{- if not (empty (index $s "enrollmentConfigMap")) -}}
    {{- fail "nodeAgent.sandboxPolicy.fenceRetirement.enrollmentConfigMap is no longer supported: node-agent provisions its fence node-locally and the chart no longer mounts the fleet-wide qualification enrollment. Remove the value. On each node provisioned from that enrollment, remove (or archive) the host directory /etc/kubescape/fence-retirement and then reboot, or replace the node: node-local provisioning refuses (fleet-managed) while that directory exists (README, Changing the fence object)" -}}
  {{- end -}}
  {{- $digests := fromYaml (include "fenceRetirement.digests" .) -}}
  {{- if or (hasKey $digests "invalid") (eq (len $digests) 0) -}}
    {{- fail "fenceRetirement requires nodeAgent.sandboxPolicy.fenceRetirement.fenceObjectSHA256: a map from node architecture (amd64, arm64) to the SHA-256 (64 lowercase hex characters) of the fence object embedded in nodeAgent.image for it, for example {amd64: <digest>} (README, Changing the fence object)" -}}
  {{- end -}}
  {{- range $arch, $digest := $digests -}}
    {{- if not (has $arch $i.fenceArches) -}}
      {{- fail (printf "nodeAgent.sandboxPolicy.fenceRetirement.fenceObjectSHA256: unknown architecture %q (amd64, arm64)" $arch) -}}
    {{- end -}}
    {{- if not (and (kindIs "string" $digest) (regexMatch "^[a-f0-9]{64}$" (toString $digest))) -}}
      {{- fail (printf "nodeAgent.sandboxPolicy.fenceRetirement.fenceObjectSHA256.%s must be the SHA-256 (64 lowercase hex characters) of the %s fence object embedded in nodeAgent.image (README, Changing the fence object)" $arch $arch) -}}
    {{- end -}}
  {{- end -}}
  {{- /* get, not default: default would turn false, 0 or an empty list into "" and let them pass. */ -}}
  {{- $ack := get $s "acknowledgeNodeCycling" -}}
  {{- if or (kindIs "invalid" $ack) (and (kindIs "string" $ack) (eq $ack "")) -}}{{- $ack = dict -}}{{- end -}}
  {{- if not (kindIs "map" $ack) -}}
    {{- fail "nodeAgent.sandboxPolicy.fenceRetirement.acknowledgeNodeCycling must be empty or a map from architecture (amd64, arm64) to the new fenceObjectSHA256 of that architecture (64 lowercase hex characters)" -}}
  {{- end -}}
  {{- range $arch, $digest := $ack -}}
    {{- if kindIs "invalid" $digest -}}{{- continue -}}{{- end -}}
    {{- if not (and (has $arch $i.fenceArches) (kindIs "string" $digest) (regexMatch "^[a-f0-9]{64}$" (toString $digest))) -}}
      {{- fail "nodeAgent.sandboxPolicy.fenceRetirement.acknowledgeNodeCycling must be empty or a map from architecture (amd64, arm64) to the new fenceObjectSHA256 of that architecture (64 lowercase hex characters)" -}}
    {{- end -}}
  {{- end -}}
  {{- $selector := index $sandbox "fenceSelector" | default dict -}}
  {{- if and (kindIs "map" $selector) (eq (index $selector "enabled") true) -}}
    {{- fail "fenceRetirement cannot be used with fenceSelector: fenceSelector mounts the fleet-wide fence enrollment, which makes node-agent refuse its node-local fence record" -}}
  {{- end -}}
  {{- if gt (len .Release.Name) 50 -}}
    {{- fail "fenceRetirement requires a release name of at most 50 characters" -}}
  {{- end -}}
  {{- $repo := toString .Values.nodeAgent.image.repository -}}
  {{- $tag := toString .Values.nodeAgent.image.tag -}}
  {{- if not (and (regexMatch "^[a-z0-9][a-z0-9._:/-]*$" $repo) (regexMatch "^[A-Za-z0-9_][A-Za-z0-9_.-]*@sha256:[a-f0-9]{64}$" $tag)) -}}
    {{- fail "fenceRetirement requires a digest-pinned node-agent image: nodeAgent.image.tag must have the form <tag>@sha256:<64 lowercase hex characters>" -}}
  {{- end -}}
  {{- /* A version tag must be at least minAgentVersion: the first release that reads FENCE_OBJECT_SHA256_<ARCH>
       and ships the fence for every architecture in fenceArches. A non-version tag (a custom build) is not checked
       here, the declared fenceObjectSHA256 and node-agent's start check cover it. */ -}}
  {{- $version := regexFind "^v?[0-9]+\\.[0-9]+\\.[0-9]+" (first (splitList "@" $tag)) -}}
  {{- if and $version (semverCompare (printf "<%s" $i.minAgentVersion) $version) -}}
    {{- fail (printf "fenceRetirement requires node-agent v%s or later (nodeAgent.image.tag %s): earlier images lack the per-architecture exec restart fence" $i.minAgentVersion (first (splitList "@" $tag))) -}}
  {{- end -}}
true
{{- end -}}
{{- end -}}

{{/* Object names (design section 1.3). Needs .Values and .Release. */}}
{{- define "fenceRetirement.names" -}}
{{- $i := fromYaml (include "fenceRetirement.interface" .) -}}
request: {{ printf "%s.%s" .Release.Namespace .Release.Name | quote }}
release: {{ .Release.Name | quote }}
namespace: {{ .Release.Namespace | quote }}
account: {{ printf "%s-fence-retire" .Release.Name | quote }}
clusterRole: {{ printf "%s:%s:fence-retire-hook" .Release.Namespace .Release.Name | quote }}
role: {{ printf "%s-fence-retire" .Release.Name | quote }}
job: {{ printf "%s-fence-retire" .Release.Name | quote }}
configMap: {{ printf "%s-fence-release" .Release.Name | quote }}
daemonSet: {{ $i.daemonSetName | quote }}
{{- end -}}

{{/*
node-agent env. The request and release names are static per release. FENCE_OBJECT_SHA256_<ARCH> (one per
fenceObjectSHA256 entry) changes only with fenceObjectSHA256, that is with a new nodeAgent.image, which rolls the
DaemonSet anyway; node-agent compares its own architecture's entry with the fence object it embeds. The version
guard (minAgentVersion) admits only node-agent releases that read these per-architecture names.
*/}}
{{- define "fenceRetirement.agentEnv" -}}
{{- if include "fenceRetirement.enabled" . }}
{{- $i := fromYaml (include "fenceRetirement.interface" .) }}
{{- $n := fromYaml (include "fenceRetirement.names" .) }}
- name: {{ $i.agentEnvRequestName }}
  value: {{ $n.request | quote }}
- name: {{ $i.agentEnvReleaseName }}
  value: {{ $n.release | quote }}
{{- $digests := fromYaml (include "fenceRetirement.digests" .) }}
{{- range $arch := $i.fenceArches }}
{{- if hasKey $digests $arch }}
- name: {{ printf "%s%s" $i.agentEnvObjectSHA256Prefix (upper $arch) }}
  value: {{ index $digests $arch | quote }}
{{- end }}
{{- end }}
- name: {{ $i.agentEnvFenceGate }}
  value: "enabled"
{{- end }}
{{- end -}}

{{/* node-agent ClusterRole rules (row 5): read and status-patch of the one request; no write of the main resource. */}}
{{- define "fenceRetirement.agentRules" -}}
{{- if include "fenceRetirement.enabled" . }}
{{- $n := fromYaml (include "fenceRetirement.names" .) }}
- apiGroups: ["kubescape.io"]
  resources: ["fenceretirements"]
  resourceNames: [{{ $n.request | quote }}]
  verbs: ["get", "list", "watch"]
- apiGroups: ["kubescape.io"]
  resources: ["fenceretirements/status"]
  resourceNames: [{{ $n.request | quote }}]
  verbs: ["patch"]
{{- end }}
{{- end -}}

{{/*
Pre-upgrade guard of the fence object (owner decision 3, 2026-12-01). A node-agent whose embedded fence object
differs from the one that created this boot's graph cannot adopt it (IG refuses unadoptable-graph): from the
moment the old agent stops, every exec in a Strict pod on that node is denied until the node reboots or is
replaced. So a change of fenceObjectSHA256 against the digest stored in the live <release>-fence-release renders
only when acknowledgeNodeCycling is the new digest (a stale acknowledgement of an earlier change does not match).
A live ConfigMap without a valid stored digest (written by a chart before this guard) counts as a change.
lookup returns nothing under `helm template` and a client-side --dry-run, and on a first install: the guard
then passes. It does not run on `helm rollback` (no render). Needs .Values and .Release.
*/}}
{{- define "fenceRetirement.objectGuard" -}}
{{- $i := fromYaml (include "fenceRetirement.interface" .) -}}
{{- $n := fromYaml (include "fenceRetirement.names" .) -}}
{{- $s := .Values.nodeAgent.sandboxPolicy.fenceRetirement -}}
{{- $ack := get $s "acknowledgeNodeCycling" -}}
{{- if not (kindIs "map" $ack) -}}{{- $ack = dict -}}{{- end -}}
{{- $digests := fromYaml (include "fenceRetirement.digests" .) -}}
{{- $live := lookup "v1" "ConfigMap" .Release.Namespace $n.configMap -}}
{{- if $live -}}
  {{- range $arch := $i.fenceArches -}}
    {{- if hasKey $digests $arch -}}
      {{- $new := index $digests $arch | toString -}}
      {{- $old := dig "data" (printf "%s%s" $i.objectKeyPrefix $arch) "" $live | toString -}}
      {{- /* A release from before the per-architecture map stored one amd64 digest under objectKey. */ -}}
      {{- if and (eq $old "") (eq $arch "amd64") -}}
        {{- $old = dig "data" $i.objectKey "" $live | toString -}}
      {{- end -}}
      {{- if ne $old $new -}}
        {{- if ne (toString (get $ack $arch)) $new -}}
          {{- $was := ternary $old "unknown (not recorded)" (regexMatch "^[a-f0-9]{64}$" $old) -}}
          {{- fail (printf "fenceRetirement: the %s fence object changes (%s -> %s). node-agent cannot adopt the fence graph the previous object created, so after this upgrade every exec in a Strict pod is denied on each %s node until that node reboots or is replaced. Plan a node-group roll (README, Changing the fence object), then set nodeAgent.sandboxPolicy.fenceRetirement.acknowledgeNodeCycling.%s=%s" $arch $was $new $arch $arch $new) -}}
        {{- end -}}
      {{- end -}}
    {{- else -}}
      {{- /* Removing a stored architecture keeps its nodes' fence (node-agent reports ExecFenceObjectMismatch) but ends the guard's coverage of that architecture's object. */ -}}
      {{- $old := dig "data" (printf "%s%s" $i.objectKeyPrefix $arch) "" $live | toString -}}
      {{- if and (eq $old "") (eq $arch "amd64") -}}
        {{- $old = dig "data" $i.objectKey "" $live | toString -}}
      {{- end -}}
      {{- if and (regexMatch "^[a-f0-9]{64}$" $old) (ne (toString (get $ack $arch)) $old) -}}
        {{- fail (printf "fenceRetirement: the %s entry of fenceObjectSHA256 is removed (stored %[2]s). node-agent on %[1]s nodes keeps its fence but reports Degraded ExecFenceObjectMismatch, and this chart no longer guards a change of the %[1]s fence object: an unguarded change leaves each %[1]s node's armed graph unadoptable, so every exec in a Strict pod is denied until that node reboots. Keep the entry, or set nodeAgent.sandboxPolicy.fenceRetirement.acknowledgeNodeCycling.%[1]s=%[2]s (the removed digest)" $arch $old) -}}
      {{- end -}}
    {{- end -}}
  {{- end -}}
{{- end -}}
{{- end -}}

{{/* Hook annotations. The weight -10 identity and RBAC carry hook-succeeded: Helm v3.22.1 deletes them once they completed, also when the weight 0 Job then fails while watched (the failed Job is kept: it has no hook-failed). hook-failed covers their own failure; if the Job cannot even be created they stay, and before-hook-creation replaces them on the next attempt. */}}
{{- define "fenceRetirement.hookAnnotations" -}}
helm.sh/hook: pre-delete
helm.sh/hook-weight: {{ . | quote }}
{{- if eq . "-10" }}
helm.sh/hook-delete-policy: before-hook-creation,hook-succeeded,hook-failed
{{- else }}
helm.sh/hook-delete-policy: before-hook-creation,hook-succeeded
{{- end }}
{{- end -}}
