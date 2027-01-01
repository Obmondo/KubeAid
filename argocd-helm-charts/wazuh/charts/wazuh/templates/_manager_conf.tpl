{{- /*
Wazuh 5.0 manager configuration (/etc/wazuh-manager/wazuh-manager.conf).

5.0 replaced <ossec_config> with <wazuh_config> and validates it against
/etc/wazuh-manager/wazuh-manager.schema.json: global, logging, remote (https and
legacy), vulnerability-detection, indexer, auth, cluster, task-manager and wdb.
Rules, decoders, integrations, active response, syscheck and the wodles are not
manager configuration in 5.0.

The entrypoint rewrites node_name, node_type, key, bind_addr and nodes in
<cluster>, and <hosts> in <indexer>, from WAZUH_* environment variables that the
StatefulSets set; the values written here are the same, so the file is also
correct on its own.
*/ -}}
{{- define "wazuh.manager_config" -}}
{{- $root := .root -}}
{{- $type := .type -}}
{{- $dualStack := ((($root.Values.global).dualStack).enabled | default false) -}}
{{- $m := $root.Values.wazuh.manager -}}
<wazuh_config>
  <global>
    <agents_disconnection_time>{{ $m.agentsDisconnectionTime }}</agents_disconnection_time>
  </global>

  <logging>
    <log_format>{{ $m.logFormat }}</log_format>
  </logging>

  <remote>
    <https>
      <port>{{ $m.ports.agentsHttps }}</port>
      <bind_addr>{{ if $dualStack }}::{{ else }}0.0.0.0{{ end }}</bind_addr>
{{- if $dualStack }}
      <dual_stack>yes</dual_stack>
{{- end }}
      <global_prefix>/wazuh-manager/</global_prefix>
      <certificate>/etc/wazuh-manager/certs/remoted.pem</certificate>
      <key>/etc/wazuh-manager/certs/remoted-key.pem</key>
      <ca_certificate>/etc/wazuh-manager/certs/root-ca.pem</ca_certificate>
    </https>

    <legacy>
      <enabled>{{ if $m.legacyAgents }}yes{{ else }}no{{ end }}</enabled>
      <port>{{ $m.ports.agentsEvents }}</port>
      <protocol>tcp</protocol>
      <local_ip>{{ if $dualStack }}::{{ else }}0.0.0.0{{ end }}</local_ip>
{{- if $dualStack }}
      <ipv6>yes</ipv6>
{{- end }}
      <queue_size>131072</queue_size>
    </legacy>

    <agents>
      <allow_higher_versions>no</allow_higher_versions>
    </agents>
  </remote>

  <vulnerability-detection>
    <enabled>{{ if $m.vulnerabilityDetection.enabled }}yes{{ else }}no{{ end }}</enabled>
    <feed-update-interval>{{ $m.vulnerabilityDetection.feedUpdateInterval }}</feed-update-interval>
  </vulnerability-detection>

  <indexer>
    <hosts>
      <host>{{ include "wazuh.manager.indexerUrl" $root }}</host>
    </hosts>
    <ssl>
      <certificate_authorities>
        <ca>/etc/wazuh-manager/certs/indexer-ca.pem</ca>
      </certificate_authorities>
    </ssl>
  </indexer>

  <auth>
    <disabled>no</disabled>
    <port>{{ $m.ports.registration }}</port>
    <use_source_ip>no</use_source_ip>
    <purge>yes</purge>
    <use_password>{{ if $m.enrollmentPassword }}yes{{ else }}no{{ end }}</use_password>
    <ciphers>TLS_AES_256_GCM_SHA384:TLS_CHACHA20_POLY1305_SHA256:TLS_AES_128_GCM_SHA256</ciphers>
    <ssl_verify_host>no</ssl_verify_host>
    <ssl_manager_cert>/etc/wazuh-manager/certs/remoted.pem</ssl_manager_cert>
    <ssl_manager_key>/etc/wazuh-manager/certs/remoted-key.pem</ssl_manager_key>
  </auth>

  <cluster>
    <name>{{ $m.clusterName }}</name>
    <node_name>{{ if eq $type "master" }}master{{ else }}to_be_replaced_by_hostname{{ end }}</node_name>
    <node_type>{{ $type }}</node_type>
    <key></key>
    <port>{{ $root.Values.wazuh.service.port }}</port>
    <bind_addr>{{ if $dualStack }}::{{ else }}0.0.0.0{{ end }}</bind_addr>
    <nodes>
        <node>{{ include "wazuh.fullname" $root }}-manager-master-0.{{ include "wazuh.fullname" $root }}-manager-cluster</node>
    </nodes>
    <hidden>no</hidden>
  </cluster>
{{- with (index $root.Values.wazuh $type).extraConf }}
{{ . }}
{{- end }}
</wazuh_config>
{{- end -}}

{{- /* Indexer URL the managers write to. */ -}}
{{- define "wazuh.manager.indexerUrl" -}}
{{- if .Values.indexer.enabled -}}
https://{{ include "wazuh.indexer.fullname" . }}-indexer:{{ .Values.indexer.service.httpPort }}
{{- else -}}
https://{{ .Values.externalIndexer.host }}:{{ .Values.externalIndexer.port }}
{{- end -}}
{{- end -}}
