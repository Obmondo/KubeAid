{{/*
Selector-intent consumer (F3 design r2 section 3, amended 2026-11-25). Off by default.
The chart carries only the long-lived root (owner) Ed25519 public key, its SHA-256
and the delegated-lifecycle profile digest, so the rendered template digest pins
them. Scope, attempt and the one-run delegate key arrive in each intent body as the
root-signed mandate and scope; node-agent verifies root -> scope -> delegate -> body.
*/}}
{{- define "fenceSelector.config" -}}
{{- $sandbox := .Values.nodeAgent.sandboxPolicy | default dict -}}
{{- $s := index $sandbox "fenceSelector" | default dict -}}
{{- if not (kindIs "map" $s) -}}
  {{- fail "fenceSelector must be a map" -}}
{{- end -}}
{{- $enabled := index $s "enabled" | default false -}}
{{- if not (kindIs "bool" $enabled) -}}
  {{- fail "fenceSelector.enabled must be a Boolean" -}}
{{- end -}}
{{- if $enabled -}}
  {{- if not (and (kindIs "bool" $sandbox.enabled) $sandbox.enabled) -}}
    {{- fail "fenceSelector requires sandboxPolicy.enabled" -}}
  {{- end -}}
  {{- range $key := list "rootPublicEd25519" "rootPublicSHA256" "profileSHA256" -}}
    {{- $v := index $s $key -}}
    {{- if not (and (kindIs "string" $v) (regexMatch "^[0-9a-f]{64}$" (toString $v)) (ne (toString $v) (repeat 64 "0"))) -}}
      {{- fail (printf "fenceSelector.%s must be 64 lowercase hex digits" $key) -}}
    {{- end -}}
  {{- end -}}
  {{- if or (eq $s.rootPublicEd25519 $s.rootPublicSHA256) (eq $s.rootPublicEd25519 $s.profileSHA256) (eq $s.rootPublicSHA256 $s.profileSHA256) -}}
    {{- fail "fenceSelector trust-anchor values must be distinct" -}}
  {{- end -}}
  {{- $cm := index $s "enrollmentConfigMap" -}}
  {{- if not (and (kindIs "string" $cm) (regexMatch "^[a-z0-9]([-a-z0-9]*[a-z0-9])?(\\.[a-z0-9]([-a-z0-9]*[a-z0-9])?)*$" (toString $cm)) (le (len (toString $cm)) 253)) -}}
    {{- fail "fenceSelector requires the named enrollment ConfigMap" -}}
  {{- end -}}
  {{- toYaml (dict "enabled" true "rootPublicEd25519" $s.rootPublicEd25519 "rootPublicSHA256" $s.rootPublicSHA256 "profileSHA256" $s.profileSHA256 "enrollmentConfigMap" $cm "agentUser" (printf "system:serviceaccount:%s:%s" .Values.ksNamespace .Values.nodeAgent.name)) -}}
{{- else -}}
  {{- toYaml (dict "enabled" false) -}}
{{- end -}}
{{- end -}}

{{- define "fenceSelector.env" -}}
{{- $s := fromYaml (include "fenceSelector.config" .) -}}
{{- if $s.enabled }}
- name: FENCE_SELECTOR_ROOT_PUBLIC_ED25519
  value: {{ $s.rootPublicEd25519 | quote }}
- name: FENCE_SELECTOR_ROOT_PUBLIC_SHA256
  value: {{ $s.rootPublicSHA256 | quote }}
- name: FENCE_SELECTOR_PROFILE_SHA256
  value: {{ $s.profileSHA256 | quote }}
{{- end }}
{{- end -}}

{{/*
Owner decision 2026-11-25 (gap 2a): the authority directory is mounted read-write (readOnly omitted:
the apiserver drops readOnly: false, so the stored object never carries it)
because IG's selector publisher writes retirement-selector.json there. Stated power
increase: node-agent can also write authority.json.
*/}}
{{- define "fenceSelector.volumeMounts" -}}
{{- $s := fromYaml (include "fenceSelector.config" .) -}}
{{- if $s.enabled }}
- name: fence-authority
  mountPath: /etc/kubescape/fence-retirement
- name: fence-enrollment
  mountPath: /var/run/kubescape-fence-retirement
  readOnly: true
- name: fence-selector-store
  mountPath: /var/lib/kubescape/fence-selector
{{- end }}
{{- end -}}

{{- define "fenceSelector.volumes" -}}
{{- $s := fromYaml (include "fenceSelector.config" .) -}}
{{- if $s.enabled }}
- name: fence-authority
  hostPath:
    path: /etc/kubescape/fence-retirement
    type: Directory
- name: fence-enrollment
  configMap:
    name: {{ $s.enrollmentConfigMap | quote }}
    optional: false
    defaultMode: 0400
    items:
    - key: enrollment.json
      path: enrollment.json
- name: fence-selector-store
  hostPath:
    path: /var/lib/kubescape/fence-selector
    type: DirectoryOrCreate
{{- end }}
{{- end -}}
