{{- /*
Wazuh 5.0 manager StatefulSet, shared by the master and the workers.
Usage: include "wazuh.manager.statefulset" (dict "root" . "type" "master"|"worker")

Follows wazuh/wazuh-kubernetes v5.0.0 (wazuh-master-sts.yaml, wazuh-worker-sts.yaml):
- the manager lives in /var/wazuh-manager and its configuration in /etc/wazuh-manager;
- an init container seeds /etc/wazuh-manager and /var/wazuh-manager/data on an empty claim,
  and installs the TLS files as regular files root:wazuh-manager 0640;
- the same init container installs the agent group files (wazuh.agentGroupConf) owned by
  wazuh-manager, as the image ships shared/default: remoted writes merged.mg next to them;
- no fsGroup: the manager refuses a group-writable configuration directory;
- credentials come from the environment, which the credential resolver reads first
  and the entrypoint unsets once they are stored.
*/ -}}
{{- define "wazuh.manager.statefulset" -}}
{{- $root := .root -}}
{{- $type := .type -}}
{{- $v := index $root.Values.wazuh $type -}}
{{- $fullname := include "wazuh.fullname" $root -}}
{{- $name := printf "%s-manager-%s" $fullname $type -}}
{{- $image := printf "%s:%s" $root.Values.wazuh.images.repository $root.Values.wazuh.images.tag -}}
{{- $statusProbe := dict "exec" (dict "command" (list "/bin/sh" "-c" "/var/wazuh-manager/bin/wazuh-manager-control status 2>/dev/null | grep -qE 'not running|failed to start|refused its configuration' && exit 1 || exit 0")) "periodSeconds" 15 "timeoutSeconds" 5 "failureThreshold" 5 -}}
{{- include "wazuh.requireRoot" (list (printf "wazuh.%s.securityContext" $type) $v.securityContext) }}
{{- if $root.Values.wazuh.syslog_enable }}
{{- fail "wazuh.syslog_enable: Wazuh 5.0 has no syslog listener in the manager (remote takes https and legacy agents only)" }}
{{- end }}
{{- range $root.Values.wazuh.agentGroupConf }}
{{- if not (regexMatch "^[A-Za-z0-9._-]+$" (toString .name)) }}
{{- fail (printf "wazuh.agentGroupConf: group name %q may only contain letters, digits, '.', '_' and '-'" (toString .name)) }}
{{- end }}
{{- end }}
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: {{ $name }}
  namespace: {{ $root.Release.Namespace }}
  labels:
    app: {{ $fullname }}-manager
    node-type: {{ $type }}
  {{- with $v.annotations }}
  annotations:
    {{- toYaml . | nindent 4 }}
  {{- end }}
spec:
  {{- with $v.extraSpec.statefulSet }}
  {{- toYaml . | nindent 2 }}
  {{- end }}
  replicas: {{ if eq $type "master" }}1{{ else }}{{ $v.replicas }}{{ end }}
  selector:
    matchLabels:
      app: {{ $fullname }}-manager
      node-type: {{ $type }}
  serviceName: {{ $fullname }}-manager-cluster
  podManagementPolicy: Parallel
  updateStrategy:
    type: RollingUpdate
  template:
    metadata:
      labels:
        app: {{ $fullname }}-manager
        node-type: {{ $type }}
        {{- with $v.extraPodLabels }}
        {{- toYaml . | nindent 8 }}
        {{- end }}
      annotations:
        {{- if $root.Values.autoreload.enabled }}
        checksum/configmap: {{ include (print $root.Template.BasePath "/manager/configmap.yaml") $root | sha256sum }}
        checksum/credentials: {{ include (print $root.Template.BasePath "/secret-credentials.yaml") $root | sha256sum }}
        checksum/certificate: {{ include (print $root.Template.BasePath "/certs/manager/certificate.yaml") $root | sha256sum }}
        {{- end }}
        {{- with $v.annotations }}
        {{- toYaml . | nindent 8 }}
        {{- end }}
    spec:
      serviceAccountName: {{ include "wazuh.manager.serviceAccountName" $root }}
      {{- with $v.extraSpec.pod }}
      {{- toYaml . | nindent 6 }}
      {{- end }}
      {{- with $root.Values.wazuh.nodeSelector }}
      nodeSelector:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with $v.tolerations }}
      tolerations:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- if or $v.affinity $v.podAntiAffinity }}
      affinity:
        {{- with $v.affinity }}
        {{- toYaml . | nindent 8 }}
        {{- end }}
        {{- if eq ($v.podAntiAffinity | default "") "hard" }}
        podAntiAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
            - topologyKey: {{ $v.podAntiAffinityTopologyKey }}
              labelSelector:
                matchExpressions:
                  - {key: app, operator: In, values: [{{ $name }}]}
        {{- else if eq ($v.podAntiAffinity | default "") "soft" }}
        podAntiAffinity:
          preferredDuringSchedulingIgnoredDuringExecution:
            - weight: 100
              podAffinityTerm:
                topologyKey: {{ $v.podAntiAffinityTopologyKey }}
                labelSelector:
                  matchExpressions:
                    - {key: app, operator: In, values: [{{ $name }}]}
        {{- end }}
      {{- end }}
      {{- with $v.dnsPolicy }}
      dnsPolicy: {{ . }}
      {{- end }}
      {{- with $v.dnsConfig }}
      dnsConfig:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- if $root.Values.wazuh.images.imagePullSecrets.enabled }}
      imagePullSecrets:
      {{- range $root.Values.wazuh.images.imagePullSecrets.secret }}
        - name: {{ . }}
      {{- end }}
      {{- end }}
      volumes:
        - name: config
          configMap:
            name: {{ $fullname }}-manager-config
        - name: manager-tls-raw
          secret:
            secretName: {{ $fullname }}-manager-tls
            defaultMode: 0400
        - name: manager-certs
          emptyDir: {}
        {{- if and (eq $type "master") (include "wazuh.api.certificate.enabled" $root) }}
        # wazuh.api.certificate: the API serves its own certificate.
        - name: api-tls-raw
          secret:
            secretName: api-tls
            defaultMode: 0400
        {{- end }}
        {{- if and (eq $type "master") $root.Values.wazuh.manager.enrollmentPassword }}
        - name: wazuh-authd-pass
          secret:
            secretName: {{ include "wazuh.credentials.secretName" $root }}
            defaultMode: 0400
            items:
              - key: WAZUH_ENROLLMENT_PASSWORD
                path: authd.pass
        {{- end }}
        {{- with $v.additionalVolumes }}
        {{- toYaml . | nindent 8 }}
        {{- end }}
      initContainers:
        - name: init-manager
          image: {{ $image | quote }}
          imagePullPolicy: {{ $root.Values.wazuh.images.pullPolicy }}
          command:
            - /bin/sh
            - -c
            - |
              set -e
              # /. keeps the directory's own root:wazuh-manager 0770.
              if [ -z "$(ls -A /pvc-etc)" ]; then
                cp -a /etc/wazuh-manager/. /pvc-etc/
              fi
              # data/ is not in the image's permanent-data snapshot.
              if [ -z "$(ls -A /pvc-data)" ]; then
                cp -a /var/wazuh-manager/data/. /pvc-data/
              fi
              {{- with $root.Values.wazuh.agentGroupConf }}
              # Agent groups: remoted runs as wazuh-manager and writes merged.mg into each group
              # directory, so they get the owner and modes the image gives shared/default
              # (wazuh-manager 0770, agent.conf 0660); a copy through /wazuh-config-mount is made
              # by root and leaves them root-owned. Installed on every start: the ConfigMap wins.
              {{- range . }}
              install -d -o 101 -g 101 -m 0770 "/pvc-etc/shared/{{ .name }}"
              install -o 101 -g 101 -m 0660 "/chart-conf/{{ .name }}-agent.conf" "/pvc-etc/shared/{{ .name }}/agent.conf"
              {{- end }}
              {{- end }}
              # Trust material as regular files, root:wazuh-manager 0640, as the manager
              # requires. One chart CA signs the manager and the indexer certificates.
              {{- if and (eq $type "master") $root.Values.wazuh.manager.enrollmentPassword }}
              # 4.x agent enrollment password: authd runs as wazuh-manager and reads it, so
              # root:wazuh-manager 0640 (a copy through /wazuh-config-mount keeps the Secret's mode).
              install -o 0 -g 101 -m 0640 /authd/authd.pass /pvc-etc/authd.pass
              {{- end }}
              c=/certs-final
              # A certificate from another CA (e.g. a CA Secret left from an earlier install)
              # makes the manager refuse to start later with a less obvious error.
              openssl verify -CAfile /certs-raw/ca.crt /certs-raw/tls.crt >/dev/null || {
                echo "manager certificate not issued by its ca.crt: delete Secret {{ $fullname }}-manager-tls so cert-manager reissues it" >&2; exit 1; }
              install -o 0 -g 101 -m 0640 /certs-raw/ca.crt "$c/ca-root-ca.pem"
              install -o 0 -g 101 -m 0640 /certs-raw/ca.crt "$c/root-ca.pem"
              install -o 0 -g 101 -m 0640 /certs-raw/ca.crt "$c/indexer-ca.pem"
              install -o 0 -g 101 -m 0640 /certs-raw/tls.crt "$c/remoted.pem"
              install -o 0 -g 101 -m 0640 /certs-raw/tls.key "$c/remoted-key.pem"
              api=/certs-raw
              [ -d /certs-api ] && api=/certs-api
              install -o 0 -g 101 -m 0640 "$api/tls.crt" "$c/apid.pem"
              install -o 0 -g 101 -m 0640 "$api/tls.key" "$c/apid-key.pem"
          securityContext:
            allowPrivilegeEscalation: false
          resources:
            {{- toYaml $root.Values.wazuh.initContainer.resources | nindent 12 }}
          volumeMounts:
            - name: {{ $name }}
              mountPath: /pvc-etc
              subPath: wazuh/etc/wazuh-manager
            - name: {{ $name }}
              mountPath: /pvc-data
              subPath: wazuh/var/wazuh-manager/data
            {{- if $root.Values.wazuh.agentGroupConf }}
            - name: config
              mountPath: /chart-conf
              readOnly: true
            {{- end }}
            - name: manager-tls-raw
              mountPath: /certs-raw
              readOnly: true
            - name: manager-certs
              mountPath: /certs-final
            {{- if and (eq $type "master") $root.Values.wazuh.manager.enrollmentPassword }}
            - name: wazuh-authd-pass
              mountPath: /authd
              readOnly: true
            {{- end }}
            {{- if and (eq $type "master") (include "wazuh.api.certificate.enabled" $root) }}
            - name: api-tls-raw
              mountPath: /certs-api
              readOnly: true
            {{- end }}
        {{- with $root.Values.wazuh.extraInitContainers }}
        {{- toYaml . | nindent 8 }}
        {{- end }}
      containers:
        - name: wazuh-manager
          {{- with $v.extraSpec.container }}
          {{- toYaml . | nindent 10 }}
          {{- end }}
          image: {{ $image | quote }}
          imagePullPolicy: {{ $root.Values.wazuh.images.pullPolicy }}
          {{- with $v.resources }}
          resources:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          startupProbe:
            {{- toYaml (merge (dict "periodSeconds" 10 "failureThreshold" 30) (omit $statusProbe "periodSeconds" "failureThreshold")) | nindent 12 }}
          livenessProbe:
            {{- toYaml ($v.livenessProbe | default $statusProbe) | nindent 12 }}
          readinessProbe:
            {{- toYaml ($v.readinessProbe | default $statusProbe) | nindent 12 }}
          {{- with $v.securityContext }}
          securityContext:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          volumeMounts:
            # Configuration, copied into /etc/wazuh-manager by the entrypoint
            - name: config
              mountPath: /wazuh-config-mount/etc/wazuh-manager.conf
              subPath: {{ $type }}.conf
              readOnly: true
            # Persistent data (permanent_data.env of the 5.0 image, plus data/)
            - name: {{ $name }}
              mountPath: /etc/wazuh-manager
              subPath: wazuh/etc/wazuh-manager
            - name: {{ $name }}
              mountPath: /var/wazuh-manager/api/configuration
              subPath: wazuh/var/wazuh-manager/api/configuration
            - name: {{ $name }}
              mountPath: /var/wazuh-manager/logs
              subPath: wazuh/var/wazuh-manager/logs
            - name: {{ $name }}
              mountPath: /var/wazuh-manager/queue
              subPath: wazuh/var/wazuh-manager/queue
            - name: {{ $name }}
              mountPath: /var/wazuh-manager/var/multigroups
              subPath: wazuh/var/wazuh-manager/var/multigroups
            - name: {{ $name }}
              mountPath: /var/wazuh-manager/data
              subPath: wazuh/var/wazuh-manager/data
            # TLS: agent listener and enrollment (remoted), API (apid), CAs
            {{- range $file, $target := dict "ca-root-ca.pem" "ca/root-ca.pem" "root-ca.pem" "certs/root-ca.pem" "indexer-ca.pem" "certs/indexer-ca.pem" "remoted.pem" "certs/remoted.pem" "remoted-key.pem" "certs/remoted-key.pem" "apid.pem" "certs/apid.pem" "apid-key.pem" "certs/apid-key.pem" }}
            - name: manager-certs
              mountPath: /etc/wazuh-manager/{{ $target }}
              subPath: {{ $file }}
            {{- end }}
            {{- with $v.additionalVolumeMounts }}
            {{- toYaml . | nindent 12 }}
            {{- end }}
          ports:
            {{- range $v.service.ports }}
            - containerPort: {{ .targetPort | default .port }}
              name: {{ .name }}
            {{- end }}
            - containerPort: {{ $root.Values.wazuh.service.port }}
              name: cluster
          env:
            - name: WAZUH_NODE_TYPE
              value: {{ $type }}
            {{- if eq $type "master" }}
            - name: WAZUH_NODE_NAME
              value: master
            {{- end }}
            # The entrypoint rewrites the listener and cluster bind addresses from these.
            - name: WAZUH_REMOTE_BIND_ADDR
              value: {{ if ((($root.Values.global).dualStack).enabled | default false) }}"::"{{ else }}"0.0.0.0"{{ end }}
            - name: WAZUH_CLUSTER_BIND_ADDR
              value: {{ if ((($root.Values.global).dualStack).enabled | default false) }}"::"{{ else }}"0.0.0.0"{{ end }}
            - name: WAZUH_INDEXER_HOSTS
              value: {{ include "wazuh.manager.indexerUrl" $root | quote }}
            - name: WAZUH_CLUSTER_NODES
              value: {{ printf "%s-manager-master-0.%s-manager-cluster" $fullname $fullname | quote }}
            # From the credentials Secret. The passwords are stored on first start
            # (keystore, rbac.db) and the entrypoint unsets them afterwards.
            {{- $keys := list "WAZUH_CLUSTER_KEY" "WAZUH_INDEXER_MANAGER_PASSWORD" }}
            {{- if eq $type "master" }}
            {{- $keys = concat $keys (list "WAZUH_MANAGER_API_PASSWORD" "WAZUH_MANAGER_WUI_PASSWORD") }}
            {{- end }}
            {{- range $keys }}
            - name: {{ . }}
              valueFrom:
                secretKeyRef:
                  name: {{ include "wazuh.credentials.secretName" $root | quote }}
                  key: {{ . }}
            {{- end }}
            {{- with $v.additionalEnv }}
            {{- toYaml . | nindent 12 }}
            {{- end }}
  volumeClaimTemplates:
    - apiVersion: v1
      kind: PersistentVolumeClaim
      metadata:
        name: {{ $name }}
        {{- with $v.pvc.extraLabels }}
        labels:
          {{- toYaml . | nindent 10 }}
        {{- end }}
        {{- with $v.pvc.extraAnnotations }}
        annotations:
          {{- toYaml . | nindent 10 }}
        {{- end }}
      spec:
        accessModes:
          - ReadWriteOnce
        resources:
          requests:
            storage: {{ $v.storageSize }}
        {{- with $v.storageClass }}
        storageClassName: {{ if eq "-" . }}""{{ else }}{{ . }}{{ end }}
        {{- end }}
{{- end -}}
