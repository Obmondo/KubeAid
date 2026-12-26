{{- define "no_proxy_envar_list" -}}
    {{ .Values.kubescape.name }},{{ .Values.kubevuln.name }},{{ .Values.nodeAgent.name }},{{ .Values.operator.name }},kubernetes.default.svc.*,$(KUBERNETES_SERVICE_HOST)
    {{- if ne .Values.global.noProxy "" -}}
        ,{{- .Values.global.noProxy -}}
    {{- end -}}
{{- end -}}
