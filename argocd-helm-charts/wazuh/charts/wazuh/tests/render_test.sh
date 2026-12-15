#!/usr/bin/env bash
# Render tests for the dashboard Gateway API resources (HTTPRoute / ListenerSet /
# BackendTLSPolicy / Certificate) and for the config templating fix (#173).
#
# Usage: charts/wazuh/tests/render_test.sh
# Requires: helm on PATH. No cluster access needed (pure `helm template`).
# Fetches the chart's dependencies (cert-manager) on every run, so it works
# from a clean checkout without a manual `helm dependency build` step.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CHART_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
RELEASE=test

helm dependency build "$CHART_DIR" >/dev/null

pass=0
fail=0

render() {
  helm template "$RELEASE" "$CHART_DIR" "$@"
}

# render_only <template-path> [helm template args...]
# Renders a single template's manifest, so assertions can't accidentally
# match an unrelated resource elsewhere in the chart's output.
render_only() {
  local tmpl="$1"; shift
  render --show-only "$tmpl" "$@"
}

expect_success() {
  local name="$1"; shift
  if "$@" >/dev/null 2>/tmp/wazuh-render-test.err; then
    echo "PASS: $name"
    pass=$((pass + 1))
  else
    echo "FAIL: $name (expected helm template to succeed)"
    cat /tmp/wazuh-render-test.err
    fail=$((fail + 1))
  fi
}

expect_failure() {
  local name="$1"; shift
  if "$@" >/dev/null 2>/tmp/wazuh-render-test.err; then
    echo "FAIL: $name (expected helm template to fail, it succeeded)"
    fail=$((fail + 1))
  else
    echo "PASS: $name"
    pass=$((pass + 1))
  fi
}

assert_contains() {
  local name="$1" haystack="$2" needle="$3"
  if grep -qF -- "$needle" <<<"$haystack"; then
    echo "PASS: $name"
    pass=$((pass + 1))
  else
    echo "FAIL: $name (expected to find: $needle)"
    fail=$((fail + 1))
  fi
}

assert_not_contains() {
  local name="$1" haystack="$2" needle="$3"
  if grep -qF -- "$needle" <<<"$haystack"; then
    echo "FAIL: $name (expected NOT to find: $needle)"
    fail=$((fail + 1))
  else
    echo "PASS: $name"
    pass=$((pass + 1))
  fi
}

assert_eq() {
  local name="$1" got="$2" want="$3"
  if [ "$got" = "$want" ]; then
    echo "PASS: $name"
    pass=$((pass + 1))
  else
    echo "FAIL: $name (got: $got, want: $want)"
    fail=$((fail + 1))
  fi
}

LISTENERSET=templates/dashboard/listenerset.yaml
HTTPROUTE=templates/dashboard/httproute.yaml
BACKENDTLSPOLICY=templates/dashboard/backendtlspolicy.yaml
GATEWAY_CERTIFICATE=templates/dashboard/certificate.yaml
INGRESS=templates/dashboard/ingress.yaml
INDEXER_SECURITYCONFIG=templates/indexer/secret-securityconfig.yaml

echo "== dashboard Service labels =="
out=$(render_only templates/dashboard/service.yaml)
assert_eq "default labels render without an extra mapping" \
  "$(yq -o=json -I=0 '.metadata.labels' <<<"$out")" '{"app":"test-wazuh-dashboard"}'
out=$(render_only templates/dashboard/service.yaml \
  --set-string 'dashboard.service.labels.example\.com/team=security' \
  --set-string dashboard.service.labels.app=custom)
assert_eq "custom dashboard Service label is rendered" \
  "$(yq '.metadata.labels."example.com/team"' <<<"$out")" "security"
assert_eq "custom labels preserve the built-in dashboard Service app label" \
  "$(yq '.metadata.labels.app' <<<"$out")" "test-wazuh-dashboard"

echo "== default server images match the Wazuh appVersion =="
app_version=$(yq '.appVersion' "$CHART_DIR/Chart.yaml")
assert_eq "chart appVersion is 4.14.11" "$app_version" "4.14.11"
for workload in templates/indexer/statefulset.yaml templates/indexer/job.yaml; do
  out=$(render_only "$workload")
  assert_eq "$workload: wazuh-indexer uses the default server version" \
    "$(yq '.spec.template.spec.containers[] | select(.name == "wazuh-indexer") | .image' <<<"$out")" \
    "wazuh/wazuh-indexer:$app_version"
done
out=$(render_only templates/dashboard/deployment.yaml)
assert_eq "dashboard: wazuh-dashboard uses the default server version" \
  "$(yq '.spec.template.spec.containers[] | select(.name == "wazuh-dashboard") | .image' <<<"$out")" \
  "wazuh/wazuh-dashboard:$app_version"
for workload in templates/manager/master/statefulset.yaml templates/manager/worker/statefulset.yaml; do
  out=$(render_only "$workload")
  assert_eq "$workload: wazuh-manager uses the default server version" \
    "$(yq '.spec.template.spec.containers[] | select(.name == "wazuh-manager") | .image' <<<"$out")" \
    "wazuh/wazuh-manager:$app_version"
done

echo "== Gateway disabled (default): no Gateway API resource is rendered =="
expect_failure "no ListenerSet by default" render_only "$LISTENERSET"
expect_failure "no HTTPRoute by default" render_only "$HTTPROUTE"
expect_failure "no BackendTLSPolicy by default" render_only "$BACKENDTLSPOLICY"

echo "== Gateway enabled without parentRef.name must fail fast =="
expect_failure "missing parentRef.name" render --set dashboard.gateway.enabled=true

echo "== HTTP backend, attached via a chart-managed ListenerSet =="
gw_args=(--set dashboard.gateway.enabled=true --set dashboard.gateway.parentRef.name=my-gw)
out=$(render_only "$LISTENERSET" "${gw_args[@]}")
assert_contains "listener protocol is HTTP" "$out" "protocol: HTTP"
out=$(render_only "$HTTPROUTE" "${gw_args[@]}")
assert_contains "HTTPRoute parentRef targets the ListenerSet" "$out" "kind: ListenerSet"

echo "== Gateway enabled with edge TLS disabled never needs tls.secretName =="
expect_success "tls.enabled=false, certificate.create=false, no secretName" \
  render_only "$LISTENERSET" "${gw_args[@]}" --set dashboard.gateway.tls.enabled=false --set dashboard.gateway.tls.certificate.create=false

echo "== HTTPS backend (dashboard.enable_ssl) requires backendTLS.caCertificateRef.name =="
expect_failure "missing backendTLS.caCertificateRef.name" render "${gw_args[@]}" --set dashboard.enable_ssl=true

backend_tls_args=("${gw_args[@]}" --set dashboard.enable_ssl=true --set dashboard.gateway.backendTLS.caCertificateRef.name=dashboard-ca-bundle)
out=$(render_only "$BACKENDTLSPOLICY" "${backend_tls_args[@]}")
assert_contains "BackendTLSPolicy CA ref is a ConfigMap" "$out" "kind: ConfigMap"
assert_contains "BackendTLSPolicy CA ref name is passed through" "$out" "name: dashboard-ca-bundle"
assert_contains "BackendTLSPolicy hostname matches the dashboard certificate SAN" "$out" "hostname: test-wazuh-dashboard"

echo "== Edge TLS: a generated Certificate requires tls.issuerRef.name =="
expect_failure "missing tls.issuerRef.name" render "${gw_args[@]}" --set dashboard.gateway.tls.enabled=true

edge_tls_args=("${gw_args[@]}" --set dashboard.gateway.tls.enabled=true --set dashboard.gateway.tls.issuerRef.name=my-issuer)
out=$(render_only "$GATEWAY_CERTIFICATE" "${edge_tls_args[@]}")
assert_contains "gateway edge Certificate is rendered" "$out" "name: test-wazuh-dashboard-letsencrypt"
out=$(render_only "$LISTENERSET" "${edge_tls_args[@]}")
assert_contains "listener uses HTTPS" "$out" "protocol: HTTPS"

echo "== Edge TLS: certificate.create=false requires tls.secretName =="
expect_failure "missing tls.secretName" render "${gw_args[@]}" --set dashboard.gateway.tls.enabled=true --set dashboard.gateway.tls.certificate.create=false

echo "== Edge TLS: an existing Secret skips Certificate creation =="
existing_secret_args=("${gw_args[@]}" --set dashboard.gateway.tls.enabled=true --set dashboard.gateway.tls.certificate.create=false --set dashboard.gateway.tls.secretName=my-existing-secret)
out=$(render_only "$LISTENERSET" "${existing_secret_args[@]}")
assert_contains "listener references the existing secret" "$out" "name: my-existing-secret"
expect_failure "no Certificate is generated" render_only "$GATEWAY_CERTIFICATE" "${existing_secret_args[@]}"

echo "== Direct Gateway attachment (dashboard.gateway.listenerSet.enabled=false) =="
direct_attach_args=("${gw_args[@]}" --set dashboard.gateway.listenerSet.enabled=false)
expect_failure "no ListenerSet is rendered" render_only "$LISTENERSET" "${direct_attach_args[@]}"
out=$(render_only "$HTTPROUTE" "${direct_attach_args[@]}")
assert_contains "HTTPRoute parentRef targets the Gateway directly" "$out" "kind: Gateway"
assert_contains "HTTPRoute parentRef name is the parent Gateway" "$out" "name: my-gw"

echo "== Ingress and Gateway can coexist =="
coexist_args=(--set dashboard.ingress.enabled=true "${gw_args[@]}")
out=$(render_only "$INGRESS" "${coexist_args[@]}")
assert_contains "Ingress is still rendered" "$out" "kind: Ingress"
out=$(render_only "$HTTPROUTE" "${coexist_args[@]}")
assert_contains "HTTPRoute is rendered alongside the Ingress" "$out" "kind: HTTPRoute"

sso_args=(
  --set dashboard.sso.oidc.enabled=true
  --set dashboard.sso.oidc.existingSecret=my-oidc-secret
  --set dashboard.sso.oidc.url=https://issuer.example.com/auth
  --set dashboard.sso.oidc.logoutUrl=https://issuer.example.com/logout
  --set dashboard.sso.saml.enabled=true
  --set dashboard.sso.saml.metadataUrl=https://idp.example.com/metadata
  --set dashboard.sso.saml.idpEntityId=https://idp.example.com/entity
  --set dashboard.sso.saml.exchangeKey=exchange-key
)

echo "== SSO callback URLs are derived from the selected public dashboard endpoint =="
out=$(render_only "$INDEXER_SECURITYCONFIG" "${gw_args[@]}" "${sso_args[@]}" --set dashboard.gateway.host=gw.example.org --set dashboard.gateway.tls.enabled=false)
assert_contains "SAML uses http:// when Gateway TLS is disabled" "$out" "kibana_url: http://gw.example.org"
out=$(render_only "$INDEXER_SECURITYCONFIG" "${gw_args[@]}" "${sso_args[@]}" --set dashboard.gateway.host=gw.example.org --set dashboard.gateway.tls.enabled=true --set dashboard.gateway.tls.issuerRef.name=my-issuer)
assert_contains "SAML uses https:// when Gateway TLS is enabled" "$out" "kibana_url: https://gw.example.org"
out=$(render_only "templates/dashboard/configmap.yaml" "${gw_args[@]}" "${sso_args[@]}" --set dashboard.gateway.host=gw.example.org --set dashboard.gateway.tls.enabled=false)
assert_contains "OIDC uses http:// when Gateway TLS is disabled" "$out" "base_redirect_url: http://gw.example.org"
out=$(render_only "templates/dashboard/configmap.yaml" "${gw_args[@]}" "${sso_args[@]}" --set dashboard.gateway.host=gw.example.org --set dashboard.gateway.tls.enabled=true --set dashboard.gateway.tls.issuerRef.name=my-issuer)
assert_contains "OIDC uses https:// when Gateway TLS is enabled" "$out" "base_redirect_url: https://gw.example.org"
expect_failure "empty Gateway host fails rendering" \
  render_only "$INDEXER_SECURITYCONFIG" "${gw_args[@]}" "${sso_args[@]}" --set-string dashboard.gateway.host=''
out=$(render_only "$INDEXER_SECURITYCONFIG" "${gw_args[@]}" "${sso_args[@]}" --set dashboard.gateway.host=gw.example.org --set dashboard.sso.oidc.baseRedirectUrl=https://override.example.org --set dashboard.sso.saml.kibanaUrl=https://override.example.org)
assert_contains "explicit SSO URLs take precedence over derived URLs" "$out" "kibana_url: https://override.example.org"
out=$(render_only "templates/dashboard/configmap.yaml" "${gw_args[@]}" "${sso_args[@]}" --set dashboard.gateway.host=gw.example.org --set dashboard.sso.oidc.baseRedirectUrl=https://override.example.org --set dashboard.sso.saml.kibanaUrl=https://override.example.org)
assert_contains "explicit SSO URLs take precedence over derived URLs" "$out" "base_redirect_url: https://override.example.org"
out=$(render_only "$INDEXER_SECURITYCONFIG" --set dashboard.ingress.enabled=true --set dashboard.ingress.host=ing.example.org --set dashboard.gateway.enabled=true --set dashboard.gateway.parentRef.name=my-gw --set dashboard.gateway.host=gw.example.org --set dashboard.gateway.tls.enabled=false "${sso_args[@]}")
assert_contains "Ingress host wins and keeps the existing HTTPS fallback" "$out" "kibana_url: https://ing.example.org"
out=$(render_only "templates/dashboard/configmap.yaml" --set dashboard.ingress.enabled=true --set dashboard.ingress.host=ing.example.org --set dashboard.gateway.enabled=true --set dashboard.gateway.parentRef.name=my-gw --set dashboard.gateway.host=gw.example.org --set dashboard.gateway.tls.enabled=false "${sso_args[@]}")
assert_contains "Ingress host wins and keeps the existing HTTPS fallback" "$out" "base_redirect_url: https://ing.example.org"
out=$(render_only "$INDEXER_SECURITYCONFIG" "${sso_args[@]}")
assert_contains "SAML keeps the legacy HTTPS fallback when no frontend is enabled" "$out" "kibana_url: https://wazuh.example.com"
out=$(render_only "templates/dashboard/configmap.yaml" "${sso_args[@]}")
assert_contains "OIDC gets a complete legacy HTTPS fallback when no frontend is enabled" "$out" "base_redirect_url: https://wazuh.example.com"
expect_failure "direct Gateway attachment without explicit SSO URLs must fail" \
  render_only "$INDEXER_SECURITYCONFIG" "${gw_args[@]}" "${sso_args[@]}" --set dashboard.gateway.listenerSet.enabled=false

echo "== #173: single-quoted include() inside a templated config block renders through tpl =="
cat >/tmp/wazuh-render-test-173-values.yaml <<'EOF'
indexer:
  config:
    internalUsers: |-
      ---
      _meta:
        type: "internalusers"
        config_version: 2

      admin:
        hash: '{{ include "wazuh.indexer.passwordHash" . }}'
        reserved: true
        backend_roles:
          - "admin"
        description: "Admin user"
EOF
out=$(render_only "$INDEXER_SECURITYCONFIG" -f /tmp/wazuh-render-test-173-values.yaml)
assert_contains "internalUsers.hash is templated to the actual password hash" "$out" \
  "hash: '\$2a\$12\$zGWIT7wkPKT/zww3bmMyp.KuWXH4RzgxiB91Q8NGFcqpyPy.R2Rcq'"
rm -f /tmp/wazuh-render-test-173-values.yaml

MANAGER_CONFIGMAP=templates/manager/configmap.yaml
MASTER_STS=templates/manager/master/statefulset.yaml
WORKER_STS=templates/manager/worker/statefulset.yaml
FILEBEAT_MOUNT=/var/ossec/data_tmp/exclusion/etc/filebeat/filebeat.yml

echo "== bundled internal options include the Wazuh 4.14.10 rule-tree memory defaults =="
internal_options=$(render_only "$MANAGER_CONFIGMAP" | yq '.data."internal_options.conf"')
assert_eq "rule-tree memory warning defaults to 25%" \
  "$(grep -Fx 'analysisd.rule_tree_memory_warning=25%' <<<"$internal_options")" \
  'analysisd.rule_tree_memory_warning=25%'
assert_eq "rule-tree memory limit defaults to 0" \
  "$(grep -Fx 'analysisd.rule_tree_memory_limit=0' <<<"$internal_options")" \
  'analysisd.rule_tree_memory_limit=0'
assert_eq "rootcheck.max_pid defaults to 32768 (Wazuh 4.14.11)" \
  "$(grep -Fx 'rootcheck.max_pid=32768' <<<"$internal_options")" \
  'rootcheck.max_pid=32768'
custom_internal_options=$'analysisd.rule_tree_memory_warning=10%\nanalysisd.rule_tree_memory_limit=20%'
out=$(render_only "$MANAGER_CONFIGMAP" --set-string "wazuh.internalOptions=$custom_internal_options" | yq '.data."internal_options.conf"')
assert_eq "wazuh.internalOptions remains an exact full-file override" "$out" "$custom_internal_options"

echo "== #174: archives disabled (default) leaves the image's filebeat.yml alone =="
out=$(render_only "$MANAGER_CONFIGMAP")
assert_contains "logall_json stays off on the master" "$out" '<logall_json>no</logall_json>'
assert_not_contains "no filebeat.yml is added to the ConfigMap" "$out" "filebeat.yml:"
for sts in "$MASTER_STS" "$WORKER_STS"; do
  out=$(render_only "$sts")
  assert_not_contains "no filebeat.yml mount in ${sts##*/manager/}" "$out" "$FILEBEAT_MOUNT"
done

echo "== #174: wazuh.archives.enabled turns on both halves at once =="
archives_args=(--set wazuh.archives.enabled=true)
out=$(render_only "$MANAGER_CONFIGMAP" "${archives_args[@]}")
assert_not_contains "logall_json is on for master and worker alike" "$out" '<logall_json>no</logall_json>'
assert_contains "filebeat ships the archives fileset" "$out" 'archives:\n      enabled: true'
assert_contains "the alerts fileset is left enabled" "$out" 'alerts:\n      enabled: true'
# The entrypoint seds these lines in place; without them filebeat ships nothing.
for placeholder in "hosts: ['https://wazuh.indexer:9200']" '#username:' '#password:' \
                   '#ssl.verification_mode:' '#ssl.certificate_authorities:' '#ssl.certificate:' '#ssl.key:'; do
  assert_contains "entrypoint placeholder is preserved: $placeholder" "$out" "$placeholder"
done
for sts in "$MASTER_STS" "$WORKER_STS"; do
  out=$(render_only "$sts" "${archives_args[@]}")
  assert_contains "filebeat.yml is mounted in ${sts##*/manager/}" "$out" "$FILEBEAT_MOUNT"
done

echo "== #174: the new nested sections are optional (helm upgrade --reuse-values) =="
# A release upgraded with --reuse-values carries the old release's values, which have no
# wazuh.archives and no wazuh.filebeat at all. Absent must read as false / "", not explode.
absent_args=(--set wazuh.archives=null --set wazuh.filebeat=null)
expect_success "chart renders with both sections absent" render "${absent_args[@]}"
out=$(render_only "$MANAGER_CONFIGMAP" "${absent_args[@]}")
assert_contains "absent wazuh.archives reads as disabled" "$out" '<logall_json>no</logall_json>'
assert_not_contains "absent wazuh.filebeat adds no filebeat.yml" "$out" "filebeat.yml:"
out=$(render_only "$MASTER_STS" "${absent_args[@]}")
assert_not_contains "absent sections mount nothing" "$out" "$FILEBEAT_MOUNT"
expect_success "archives still works with only wazuh.filebeat absent" \
  render --set wazuh.filebeat=null --set wazuh.archives.enabled=true

echo "== #174: full-file overrides win over wazuh.archives.enabled =="
# Documented precedence: an override replaces the generated file, so it takes the archives
# setting with it. Each half can be left off, which ships no archives without failing.
out=$(render_only "$MANAGER_CONFIGMAP" --set wazuh.archives.enabled=true --set 'wazuh.masterConf=<ossec_config></ossec_config>')
assert_contains "masterConf wins: master.conf is the override verbatim" "$out" 'master.conf: "<ossec_config></ossec_config>"'
assert_contains "the worker is still generated, so it keeps logall_json" "$out" '<logall_json>yes</logall_json>'
out=$(render_only "$MANAGER_CONFIGMAP" --set wazuh.archives.enabled=true --set 'wazuh.workerConf=<ossec_config></ossec_config>')
assert_contains "workerConf wins: worker.conf is the override verbatim" "$out" 'worker.conf: "<ossec_config></ossec_config>"'
out=$(render_only "$MANAGER_CONFIGMAP" --set wazuh.archives.enabled=true --set 'wazuh.filebeat.config=# mine')
assert_contains "filebeat.config wins over the archives fileset" "$out" 'filebeat.yml: "# mine"'
assert_not_contains "the generated filebeat config is dropped entirely" "$out" 'filebeat.modules'
assert_contains "but logall_json is still set, so managers write archives nobody ships" "$out" '<logall_json>yes</logall_json>'

echo "== #174: wazuh.filebeat.config replaces the file without enabling archives =="
override_args=(--set 'wazuh.filebeat.config=# my own filebeat')
out=$(render_only "$MANAGER_CONFIGMAP" "${override_args[@]}")
assert_contains "the override replaces the generated config" "$out" '# my own filebeat'
assert_not_contains "the generated config is not also emitted" "$out" 'filebeat.modules'
assert_contains "an override alone does not enable archives" "$out" '<logall_json>no</logall_json>'
out=$(render_only "$MASTER_STS" "${override_args[@]}")
assert_contains "an override alone still mounts filebeat.yml" "$out" "$FILEBEAT_MOUNT"

echo "== wazuh.syslog.allowedIps restricts the workers' syslog listener =="
out=$(render_only "$MANAGER_CONFIGMAP")
assert_contains "default keeps allowed-ips any" "$out" '<allowed-ips>any</allowed-ips>'
out=$(render_only "$MANAGER_CONFIGMAP" --set 'wazuh.syslog.allowedIps={10.0.0.0/8,192.168.1.10}')
assert_contains "one allowed-ips per entry (first)" "$out" '<allowed-ips>10.0.0.0/8</allowed-ips>'
assert_contains "one allowed-ips per entry (second)" "$out" '<allowed-ips>192.168.1.10</allowed-ips>'
assert_not_contains "any is gone once restricted" "$out" '<allowed-ips>any</allowed-ips>'
expect_failure "an empty or blank allowedIps fails fast" render_only "$MANAGER_CONFIGMAP" --set 'wazuh.syslog.allowedIps={}'
out=$(render_only "$MANAGER_CONFIGMAP" --set wazuh.syslog=null)
assert_contains "absent wazuh.syslog (--reuse-values) keeps any" "$out" '<allowed-ips>any</allowed-ips>'
out=$(render_only "$MANAGER_CONFIGMAP" --set wazuh.syslog_enable=false --set 'wazuh.syslog.allowedIps={}')
assert_not_contains "syslog_enable=false renders no syslog remote" "$out" '<connection>syslog</connection>'

echo "== global.networkPolicy.dns drives the DNS egress of every NetworkPolicy =="
DNS_PORTS='- protocol: UDP|          port: 53|        - protocol: TCP|          port: 53|'
for np in templates/dashboard/networkpolicy.yaml templates/indexer/networkpolicy.yaml \
          templates/manager/master/networkpolicy.yaml templates/manager/worker/networkpolicy.yaml; do
  out=$(render_only "$np" | tr '\n' '|')
  assert_contains "$np: default allows udp and tcp 53 to kube-dns/coredns" "$out" \
    "${DNS_PORTS}      to:|        - namespaceSelector:|            matchLabels:|              kubernetes.io/metadata.name: kube-system|          podSelector:|            matchLabels:|              k8s-app: kube-dns|"
  assert_contains "$np: default keeps coredns" "$out" 'k8s-app: coredns|'
  out=$(render_only "$np" --set-json 'global.networkPolicy.dns.to=[{"ipBlock":{"cidr":"169.254.25.10/32"}}]' | tr '\n' '|')
  assert_contains "$np: custom peers replace the defaults" "$out" "${DNS_PORTS}      to:|        - ipBlock:|            cidr: 169.254.25.10/32|"
  assert_not_contains "$np: custom peers drop kube-dns" "$out" 'k8s-app: kube-dns'
  out=$(render_only "$np" --set-json 'global.networkPolicy.dns.to=[]' | tr '\n' '|')
  assert_contains "$np: an empty list allows 53 anywhere" "$out" "$DNS_PORTS"
  assert_not_contains "$np: an empty list renders no to" "$out" "${DNS_PORTS}      to:"
  out=$(render_only "$np" --set global.networkPolicy=null | tr '\n' '|')
  assert_contains "$np: absent global.networkPolicy (--reuse-values) keeps kube-dns" "$out" "k8s-app: kube-dns|"
done
expect_failure "the schema rejects an unknown DNS peer type" render_only templates/manager/worker/networkpolicy.yaml \
  --set-json 'global.networkPolicy.dns.to=[{"toFQDNs":"x"}]'
echo "== #185: wazuh.syslog.protocols drives the listener, the ports and the NetworkPolicy =="
WORKER_SVC=templates/manager/worker/service.yaml
WORKER_NETPOL=templates/manager/worker/networkpolicy.yaml
MANAGER_LB=templates/manager/load-balancer.yaml
# Joins the lines with '|', so a multi-line YAML snippet is matched as one needle
# (grep -F would otherwise treat each line of the needle as a separate pattern).
flat() { "$@" | tr '\n' '|'; }
assert_count() {
  local name="$1" haystack="$2" needle="$3" want="$4" got
  got=$(grep -oF -- "$needle" <<<"$haystack" | wc -l | tr -d ' ')
  if [ "$got" = "$want" ]; then
    echo "PASS: $name"
    pass=$((pass + 1))
  else
    echo "FAIL: $name (expected $want x '$needle', got $got)"
    fail=$((fail + 1))
  fi
}
SYSLOG_TCP_REMOTE='<connection>syslog</connection>\n    <port>514</port>\n    <protocol>tcp</protocol>'
SYSLOG_UDP_REMOTE='<connection>syslog</connection>\n    <port>514</port>\n    <protocol>udp</protocol>'
NETPOL_TCP_514='- protocol: TCP|          port: 514|'
NETPOL_UDP_514='- protocol: UDP|          port: 514|'

out=$(render_only "$MANAGER_CONFIGMAP")
assert_count "default renders a single syslog remote" "$out" '<connection>syslog</connection>' 1
assert_contains "default listener is tcp" "$out" "$SYSLOG_TCP_REMOTE"
out=$(flat render_only "$WORKER_SVC")
assert_contains "default worker Service exposes syslog-tcp on the named port" "$out" \
  '- name: syslog-tcp|      protocol: TCP|      port: 514|      targetPort: syslog-tcp|'
assert_not_contains "default worker Service has no udp syslog" "$out" 'syslog-udp'
out=$(flat render_only "$WORKER_STS")
assert_contains "default worker container port is syslog-tcp/TCP" "$out" \
  '- containerPort: 514|              name: syslog-tcp|              protocol: TCP|'
assert_not_contains "default worker has no syslog-udp port" "$out" 'syslog-udp'
out=$(flat render_only "$WORKER_NETPOL")
assert_contains "default NetworkPolicy allows tcp/514" "$out" "$NETPOL_TCP_514"
assert_not_contains "default NetworkPolicy no longer opens udp/514" "$out" "$NETPOL_UDP_514"
out=$(render_only "$MANAGER_LB" --set wazuh.loadBalancer.enabled=true)
assert_not_contains "default loadBalancer.ports filter leaves syslog out" "$out" 'port: 514'
out=$(render_only "$MANAGER_CONFIGMAP" --set wazuh.syslog=null)
assert_contains "absent wazuh.syslog (--reuse-values) keeps the tcp listener" "$out" "$SYSLOG_TCP_REMOTE"

udp_args=(--set-json 'wazuh.syslog.protocols=["udp"]')
out=$(render_only "$MANAGER_CONFIGMAP" "${udp_args[@]}")
assert_count "udp only renders a single syslog remote" "$out" '<connection>syslog</connection>' 1
assert_contains "udp only listener is udp" "$out" "$SYSLOG_UDP_REMOTE"
out=$(flat render_only "$WORKER_SVC" "${udp_args[@]}")
assert_contains "udp only worker Service exposes syslog-udp" "$out" \
  '- name: syslog-udp|      protocol: UDP|      port: 514|      targetPort: syslog-udp|'
assert_not_contains "udp only worker Service has no tcp syslog" "$out" 'syslog-tcp'
out=$(flat render_only "$WORKER_STS" "${udp_args[@]}")
assert_contains "udp only worker container port is syslog-udp/UDP" "$out" \
  '- containerPort: 514|              name: syslog-udp|              protocol: UDP|'
out=$(flat render_only "$WORKER_NETPOL" "${udp_args[@]}")
assert_contains "udp only NetworkPolicy allows udp/514" "$out" "$NETPOL_UDP_514"
assert_not_contains "udp only NetworkPolicy does not open tcp/514" "$out" "$NETPOL_TCP_514"

both_args=(--set-json 'wazuh.syslog.protocols=["udp","tcp"]' --set-json 'wazuh.syslog.allowedIps=["10.0.0.0/8","192.168.1.10"]')
out=$(render_only "$MANAGER_CONFIGMAP" "${both_args[@]}")
assert_count "both renders one syslog remote per protocol" "$out" '<connection>syslog</connection>' 2
assert_contains "both has a udp remote" "$out" "$SYSLOG_UDP_REMOTE"
assert_contains "both has a tcp remote" "$out" "$SYSLOG_TCP_REMOTE"
assert_count "allowedIps are repeated in each remote" "$out" \
  '<allowed-ips>10.0.0.0/8</allowed-ips>\n    <allowed-ips>192.168.1.10</allowed-ips>\n    <local_ip>0.0.0.0</local_ip>' 2
out=$(render_only "$MANAGER_CONFIGMAP" "${both_args[@]}" --set global.dualStack.enabled=true)
assert_count "dual-stack applies to each syslog remote" "$out" \
  '<allowed-ips>192.168.1.10</allowed-ips>\n    <local_ip>::</local_ip>\n    <ipv6>yes</ipv6>' 2
out=$(flat render_only "$WORKER_STS" "${both_args[@]}")
assert_count "both declares two worker container ports" "$out" '- containerPort: 514|' 2
out=$(flat render_only "$WORKER_SVC" "${both_args[@]}")
assert_count "both worker Service exposes 514 twice" "$out" 'port: 514|' 2
out=$(flat render_only "$WORKER_NETPOL" "${both_args[@]}")
assert_contains "both NetworkPolicy opens udp and tcp/514 in one rule" "$out" "- ports:|        $NETPOL_UDP_514        $NETPOL_TCP_514"
lb_args=(--set wazuh.loadBalancer.enabled=true --set-json 'wazuh.loadBalancer.ports=[]')
out=$(flat render_only "$MANAGER_LB" "${both_args[@]}" "${lb_args[@]}")
assert_contains "empty loadBalancer.ports exposes syslog-udp, targeting the workers' named port" "$out" \
  '- name: syslog-udp|      protocol: UDP|      port: 514|      targetPort: syslog-udp|'
assert_contains "empty loadBalancer.ports exposes syslog-tcp, targeting the workers' named port" "$out" \
  '- name: syslog-tcp|      protocol: TCP|      port: 514|      targetPort: syslog-tcp|'
out=$(render_only "$MANAGER_LB" "${both_args[@]}" --set wazuh.loadBalancer.enabled=true \
  --set-json 'wazuh.loadBalancer.ports=["registration","syslog-udp"]')
assert_contains "loadBalancer.ports can pick syslog-udp" "$out" 'name: syslog-udp'
assert_not_contains "and leave syslog-tcp out" "$out" 'syslog-tcp'
out=$(render_only "$MANAGER_LB" "${both_args[@]}" "${lb_args[@]}" --set wazuh.worker.enabled=false)
assert_not_contains "workers disabled: no syslog on the LoadBalancer" "$out" 'port: 514'
assert_contains "workers disabled: the master ports stay" "$out" 'name: registration'
expect_failure "workers disabled: no worker Service" render_only "$WORKER_SVC" "${both_args[@]}" --set wazuh.worker.enabled=false
out=$(render_only "$MANAGER_LB" "${lb_args[@]}" --set wazuh.syslog_enable=false)
assert_not_contains "syslog_enable=false: no syslog on the LoadBalancer" "$out" 'port: 514'
out=$(render_only "$WORKER_NETPOL" --set wazuh.syslog_enable=false)
assert_not_contains "syslog_enable=false: the NetworkPolicy does not open 514" "$out" 'port: 514'

echo "== wazuh.syslog.networkPolicyFrom restricts who reaches the workers' 514 =="
out=$(flat render_only "$WORKER_NETPOL")
assert_contains "default: the syslog rule has no from (any source)" "$out" "${NETPOL_TCP_514}    - ports:|        - protocol: TCP|          port: 1516|"
from_args=(--set-json 'wazuh.syslog.protocols=["udp","tcp"]'
           --set-json 'wazuh.syslog.networkPolicyFrom=[{"namespaceSelector":{"matchLabels":{"kubernetes.io/metadata.name":"otel"}}},{"ipBlock":{"cidr":"10.0.0.0/8"}}]')
out=$(flat render_only "$WORKER_NETPOL" "${from_args[@]}")
assert_contains "the peers are the from of the syslog rule, for every protocol" "$out" \
  "${NETPOL_UDP_514}        ${NETPOL_TCP_514}      from:|        - namespaceSelector:|            matchLabels:|              kubernetes.io/metadata.name: otel|        - ipBlock:|            cidr: 10.0.0.0/8|"
assert_count "the agents and cluster rules keep their own sources" "$out" 'from:|' 2
out=$(flat render_only "$WORKER_NETPOL" --set wazuh.syslog=null)
assert_contains "absent wazuh.syslog (--reuse-values) keeps any source" "$out" "${NETPOL_TCP_514}    - ports:|"
expect_failure "the schema rejects an unknown peer type" render_only "$WORKER_NETPOL" \
  --set-json 'wazuh.syslog.networkPolicyFrom=[{"fromCidr":"10.0.0.0/8"}]'

expect_failure "the schema rejects an unknown protocol" render_only "$MANAGER_CONFIGMAP" --set-json 'wazuh.syslog.protocols=["tls"]'
# The template validates too, for values that never went through the schema.
for bad in '[]' '["tls"]' '["tcp","tcp"]'; do
  expect_failure "the template rejects protocols=$bad" render_only "$MANAGER_CONFIGMAP" --skip-schema-validation \
    --set-json "wazuh.syslog.protocols=$bad"
done

echo "== wazuh.authd.force drives <auth><force> =="
out=$(render_only "$MANAGER_CONFIGMAP")
assert_contains "default force key_mismatch" "$out" '<key_mismatch>yes</key_mismatch>'
assert_contains "default force disconnected_time" "$out" '<disconnected_time enabled=\"yes\">1h</disconnected_time>'
assert_contains "default force after_registration_time" "$out" '<after_registration_time>1h</after_registration_time>'
force_args=(--set wazuh.authd.force.keyMismatch=false --set wazuh.authd.force.disconnectedTime.enabled=false
            --set wazuh.authd.force.disconnectedTime.value=2h --set-string wazuh.authd.force.afterRegistrationTime=0)
out=$(render_only "$MANAGER_CONFIGMAP" "${force_args[@]}")
assert_contains "an explicit false is not swallowed by default" "$out" '<key_mismatch>no</key_mismatch>'
assert_contains "disconnected_time can be disabled and retimed" "$out" '<disconnected_time enabled=\"no\">2h</disconnected_time>'
assert_contains "after_registration_time 0" "$out" '<after_registration_time>0</after_registration_time>'
assert_contains "force stays enabled" "$out" '<enabled>yes</enabled>'
out=$(render_only "$MANAGER_CONFIGMAP" --set wazuh.authd.force.enabled=false)
assert_contains "force can be disabled" "$out" '<force>\n      <enabled>no</enabled>'
out=$(render_only "$MANAGER_CONFIGMAP" --set wazuh.authd.force=null)
assert_contains "absent wazuh.authd.force (--reuse-values) keeps the defaults" "$out" '<after_registration_time>1h</after_registration_time>'

# --- ruleset reload (#184) ---
RR=(--set autoreload.enabled=true --set wazuh.rulesetReload.enabled=true)
expect_success "ruleset reload disabled by default renders" render
# --reuse-values from a chart without the block (e.g. 2.2.0): the release values have no rulesetReload.
expect_success "ruleset reload block absent renders" render --set wazuh.rulesetReload=null
out=$(render --set wazuh.rulesetReload=null 2>/dev/null)
assert_not_contains "no ruleset reload objects when the block is absent" "$out" "ruleset-reload"
out=$(render 2>/dev/null)
assert_not_contains "no ruleset reload objects by default" "$out" "ruleset-reload"
expect_failure "ruleset reload without autoreload fails" render --set wazuh.rulesetReload.enabled=true
err=$(render --set wazuh.rulesetReload.enabled=true 2>&1 >/dev/null)
assert_contains "guard message names autoreload" "$err" "wazuh.rulesetReload.enabled requires autoreload.enabled"
expect_success "ruleset reload with autoreload renders" render "${RR[@]}"
expect_failure "ruleset reload without the master fails" render "${RR[@]}" --set wazuh.master.enabled=false
err=$(render "${RR[@]}" --set wazuh.master.enabled=false 2>&1 >/dev/null)
assert_contains "guard message names the master" "$err" "wazuh.rulesetReload.enabled requires wazuh.master.enabled"
expect_failure "schema rejects unknown rulesetReload key" render --set wazuh.rulesetReload.bogus=1

RR_JOB=templates/manager/ruleset-reload/job.yaml
job_env() { yq ".spec.template.spec.containers[0].env[] | select(.name == \"$1\") | .value"; }
out=$(render_only "$RR_JOB" "${RR[@]}")
assert_contains "job helm hook" "$out" "helm.sh/hook: post-install,post-upgrade,post-rollback"
assert_contains "job helm hook delete policy" "$out" "helm.sh/hook-delete-policy: before-hook-creation,hook-succeeded"
assert_contains "job argo hook" "$out" "argocd.argoproj.io/hook: PostSync"
assert_contains "job argo hook delete policy" "$out" "argocd.argoproj.io/hook-delete-policy: BeforeHookCreation,HookSucceeded"
assert_eq "hooks on the Job metadata, not the pod template" "$(yq '.spec.template.metadata.annotations["helm.sh/hook"] // "none"' <<<"$out")" "none"
assert_eq "job backoffLimit 0" "$(yq '.spec.backoffLimit' <<<"$out")" "0"
assert_eq "job deadline = timeout + 50" "$(yq '.spec.activeDeadlineSeconds' <<<"$out")" "290"
assert_eq "job timeout default" "$(job_env TIMEOUT_SECONDS <<<"$out")" "240"
assert_eq "job container drops all capabilities" "$(yq '.spec.template.spec.containers[0].securityContext.capabilities.drop[0]' <<<"$out")" "ALL"
assert_eq "job container read-only root" "$(yq '.spec.template.spec.containers[0].securityContext.readOnlyRootFilesystem' <<<"$out")" "true"
assert_eq "job container no privilege escalation" "$(yq '.spec.template.spec.containers[0].securityContext.allowPrivilegeEscalation' <<<"$out")" "false"
assert_eq "job container securityContext can be overridden" "$(render_only "$RR_JOB" "${RR[@]}" --set wazuh.rulesetReload.securityContext.readOnlyRootFilesystem=false | yq '.spec.template.spec.containers[0].securityContext.readOnlyRootFilesystem')" "false"
assert_eq "job uses the manager image" "$(yq '.spec.template.spec.containers[0].image' <<<"$out")" "wazuh/wazuh-manager:4.14.11"
assert_eq "job api url" "$(job_env WAZUH_API_URL <<<"$out")" "https://test-wazuh:55000"
assert_eq "expected nodes, 2 workers" "$(render_only "$RR_JOB" "${RR[@]}" --set wazuh.worker.replicas=2 | job_env EXPECTED_NODES)" "test-wazuh-manager-master-0,test-wazuh-manager-worker-0,test-wazuh-manager-worker-1"
assert_eq "expected nodes, workers disabled" "$(render_only "$RR_JOB" "${RR[@]}" --set wazuh.worker.enabled=false | job_env EXPECTED_NODES)" "test-wazuh-manager-master-0"
assert_eq "worker sts empty when workers disabled" "$(render_only "$RR_JOB" "${RR[@]}" --set wazuh.worker.enabled=false | job_env WORKER_STS)" ""
out=$(render_only "$RR_JOB" "${RR[@]}" --set wazuh.apiCred.existingSecret=my-api)
assert_contains "job reads the existing api secret" "$out" "name: my-api"
assert_not_contains "job does not read the default api secret" "$out" "wazuh-api-cred"
out=$(render_only templates/manager/ruleset-reload/role.yaml "${RR[@]}")
assert_contains "role limited to the master sts" "$out" "- test-wazuh-manager-master"
assert_contains "role limited to the worker sts" "$out" "- test-wazuh-manager-worker"
assert_not_contains "role grants no exec" "$out" "pods/exec"
out=$(render_only templates/manager/master/networkpolicy.yaml "${RR[@]}")
assert_contains "master netpol lets the job reach the api" "$out" "app: test-wazuh-ruleset-reload"
out=$(render_only templates/manager/master/networkpolicy.yaml)
assert_not_contains "master netpol unchanged when disabled" "$out" "ruleset-reload"
expect_success "ruleset reload with master netpol disabled renders" render "${RR[@]}" --set wazuh.master.networkPolicy.enabled=false

# --- Cluster key: inline (wazuh.key) vs existing Secret ---------------------------
SECRET_CK=templates/manager/secret-cluster-key.yaml
MASTER_STS=templates/manager/master/statefulset.yaml
WORKER_STS=templates/manager/worker/statefulset.yaml
MANAGER_CM=templates/manager/configmap.yaml

out=$(render_only "$SECRET_CK")
assert_contains "default renders the wazuh-cluster-key Secret" "$out" "name: wazuh-cluster-key"
assert_eq "default Secret carries wazuh.key" "$(yq '.data.key' <<<"$out" | base64 -d)" "c98b62a9b6169ac5f67dae55ae4a9088"
out=$(render_only "$MASTER_STS")
assert_contains "master reads the default Secret" "$out" 'name: "wazuh-cluster-key"'
assert_contains "master reads key \"key\" by default" "$out" 'key: "key"'
out=$(render_only "$MANAGER_CM")
assert_contains "ossec.conf carries the cluster key placeholder" "$out" "<key>to_be_replaced_by_cluster_key</key>"
assert_not_contains "ossec.conf does not inline the cluster key" "$out" "c98b62a9b6169ac5f67dae55ae4a9088"

CK=(--set wazuh.clusterKey.existingSecret=my-cluster-key --set wazuh.clusterKey.existingSecretKey=WAZUH_CLUSTER_KEY)
assert_eq "existingSecret: no wazuh-cluster-key Secret rendered" "$(render_only "$SECRET_CK" "${CK[@]}" 2>/dev/null | grep -c 'kind: Secret')" "0"
out=$(render_only "$MASTER_STS" "${CK[@]}")
assert_contains "master reads the existing Secret" "$out" 'name: "my-cluster-key"'
assert_contains "master reads the configured key" "$out" 'key: "WAZUH_CLUSTER_KEY"'
assert_not_contains "master no longer references the default Secret" "$out" "wazuh-cluster-key"
out=$(render_only "$WORKER_STS" "${CK[@]}")
assert_contains "worker reads the existing Secret" "$out" 'name: "my-cluster-key"'
assert_contains "worker reads the configured key" "$out" 'key: "WAZUH_CLUSTER_KEY"'
out=$(render_only "$MASTER_STS" --set wazuh.clusterKey.existingSecret=my-cluster-key)
assert_contains "existingSecretKey defaults to key" "$out" 'key: "key"'

# clusterKey block absent (helm upgrade --reuse-values from 2.3.x)
expect_success "missing clusterKey block: Secret renders" render_only "$SECRET_CK" --set wazuh.clusterKey=null
expect_success "missing clusterKey block: master renders" render_only "$MASTER_STS" --set wazuh.clusterKey=null
expect_success "missing clusterKey block: worker renders" render_only "$WORKER_STS" --set wazuh.clusterKey=null
out=$(render_only "$MASTER_STS" --set wazuh.clusterKey=null)
assert_contains "missing clusterKey block: master reads the default Secret" "$out" 'name: "wazuh-cluster-key"'
assert_contains "missing clusterKey block: master reads key \"key\"" "$out" 'key: "key"'

# autoreload: a new wazuh.key must roll the managers
AR=(--set autoreload.enabled=true)
a=$(render_only "$MASTER_STS" "${AR[@]}" --set wazuh.key=0123456789abcdef0123456789abcdef)
b=$(render_only "$MASTER_STS" "${AR[@]}" --set wazuh.key=fedcba9876543210fedcba9876543210)
assert_contains "autoreload: master carries the cluster key checksum" "$a" "checksum/cluster-key-secret:"
expect_success "autoreload: master pod template changes with wazuh.key" test "$a" != "$b"
a=$(render_only "$WORKER_STS" "${AR[@]}" --set wazuh.key=0123456789abcdef0123456789abcdef)
b=$(render_only "$WORKER_STS" "${AR[@]}" --set wazuh.key=fedcba9876543210fedcba9876543210)
assert_contains "autoreload: worker carries the cluster key checksum" "$a" "checksum/cluster-key-secret:"
expect_success "autoreload: worker pod template changes with wazuh.key" test "$a" != "$b"
out=$(render_only "$MASTER_STS" "${AR[@]}" "${CK[@]}")
assert_not_contains "autoreload: no cluster key checksum with an existing Secret" "$out" "checksum/cluster-key-secret:"
out=$(render_only "$MASTER_STS" --set wazuh.key=0123456789abcdef0123456789abcdef)
assert_not_contains "autoreload off: no cluster key checksum" "$out" "checksum/cluster-key-secret:"

# --- external internal_users.yml ----------------------------------------------
echo "== internal_users.yml stays chart-managed unless an existing Secret is set =="
INDEXER_STS=templates/indexer/statefulset.yaml
INDEXER_JOB=templates/indexer/job.yaml
INTERNAL_USERS_PATH=/usr/share/wazuh-indexer/config/opensearch-security/internal_users.yml
legacy_security=$(render_only "$INDEXER_SECURITYCONFIG")
assert_contains "default Secret includes internal_users.yml" "$legacy_security" '  internal_users.yml: |-'
assert_contains "default internal users still include the demo admin" "$legacy_security" 'description: "Demo admin user"'
out=$(render_only "$INDEXER_SECURITYCONFIG" --set-string indexer.config.internalUsersExistingSecret=)
assert_eq "an empty external Secret name leaves the generated Secret unchanged" "$out" "$legacy_security"
# Helm removes a defaulted key set to null, reproducing old --reuse-values releases without it.
out=$(render_only "$INDEXER_SECURITYCONFIG" --set indexer.config.internalUsersExistingSecret=null)
assert_eq "a missing/null external Secret name keeps the legacy Secret" "$out" "$legacy_security"
out=$(render_only "$INDEXER_SECURITYCONFIG" --set-string 'indexer.config.internalUsers=# custom internal users')
assert_contains "legacy inline internalUsers still overrides the generated file" "$out" '# custom internal users'
assert_not_contains "legacy inline internalUsers does not add demo users" "$out" 'description: "Demo admin user"'
for workload in "$INDEXER_STS" "$INDEXER_JOB"; do
  legacy_workload=$(render_only "$workload")
  assert_not_contains "$workload: no external users volume by default" "$legacy_workload" 'name: indexer-internal-users'
  out=$(flat render_only "$workload")
  assert_contains "$workload: default users mount still uses indexer-security" "$out" \
    "- name: indexer-security|              mountPath: $INTERNAL_USERS_PATH|              subPath: internal_users.yml|              readOnly: true"
  out=$(render_only "$workload" --set indexer.config.internalUsersExistingSecret=null)
  assert_eq "$workload: missing/null new field leaves the workload unchanged" "$out" "$legacy_workload"
done

echo "== an external Secret supplies only internal_users.yml to both indexer workloads =="
external_users_args=(--set indexer.config.internalUsersExistingSecret=external-internal-users)
expect_success "rendering does not require the external Secret to exist" render "${external_users_args[@]}"
out=$(render_only "$INDEXER_SECURITYCONFIG" "${external_users_args[@]}")
assert_not_contains "external mode omits internal_users.yml from the generated Secret" "$out" '  internal_users.yml:'
assert_not_contains "external mode emits no internal-user hashes" "$out" 'hash:'
assert_not_contains "external mode emits no demo user definitions" "$out" 'description: "Demo'
for security_file in roles.yml roles_mapping.yml config.yml; do
  assert_contains "external mode retains $security_file" "$out" "  $security_file: |-"
done
for workload in "$INDEXER_STS" "$INDEXER_JOB"; do
  out=$(render_only "$workload" "${external_users_args[@]}")
  # Normalize indentation and optional YAML quotes to compare the shared mount/volume structure.
  compact=$(sed -e 's/^[[:space:]]*//' -e 's/"//g' <<<"$out" | tr '\n' '|')
  assert_contains "$workload: only the users file uses the external volume" "$compact" \
    "- name: indexer-internal-users|mountPath: $INTERNAL_USERS_PATH|subPath: internal_users.yml|readOnly: true"
  assert_contains "$workload: users volume references the supplied Secret" "$compact" \
    '- name: indexer-internal-users|secret:|secretName: external-internal-users|'
  assert_contains "$workload: external volume projects the fixed users key" "$compact" \
    'items:|- key: internal_users.yml|path: internal_users.yml|'
  external_volume=$(awk '/^- name:/ {capture=($0 == "- name: indexer-internal-users"); volume=0; next} capture && /^secret:$/ {volume=1} capture && volume {print}' \
    <<<"$(sed -e 's/^[[:space:]]*//' -e 's/"//g' <<<"$out")")
  assert_contains "$workload: external Secret keeps restrictive permissions" "$external_volume" 'defaultMode: 0600'
  assert_not_contains "$workload: the external Secret/key is required" "$external_volume" 'optional: true'
  for security_file in roles.yml roles_mapping.yml config.yml; do
    assert_contains "$workload: $security_file stays on indexer-security" "$compact" \
      "- name: indexer-security|mountPath: /usr/share/wazuh-indexer/config/opensearch-security/$security_file|subPath: $security_file|readOnly: true"
  done
  assert_contains "$workload: the remaining files still use the managed Secret" "$out" 'secretName: test-wazuh-securityconfig'
done
out=$(render_only "$INDEXER_JOB" --set-json 'indexer.config.internalUsersExistingSecret="{{ .Release.Name }}-users"')
assert_contains "the external Secret name is literal, not evaluated with tpl" "$out" '{{ .Release.Name }}-users'

echo "== external users retain custom mappings and security-file overrides =="
out=$(render_only "$INDEXER_SECURITYCONFIG" "${external_users_args[@]}" \
  --set dashboard.cred.username=external-dashboard --set dashboard.cred.existingSecret=external-dashboard-credentials)
assert_count "both dashboard role mappings use the explicitly configured username" "$out" '- "external-dashboard"' 2
assert_not_contains "external mode does not map the default dashboard username" "$out" '- "kibanaserver"'
out=$(render_only "$INDEXER_SECURITYCONFIG" "${external_users_args[@]}" \
  --set-string 'indexer.config.roles=# custom roles' \
  --set-string 'indexer.config.rolesMapping=# custom mappings' \
  --set-string 'indexer.config.securityConfig=# custom security config')
for marker in '# custom roles' '# custom mappings' '# custom security config'; do
  assert_contains "external users preserve $marker" "$out" "$marker"
done
out=$(render_only "$INDEXER_STS" "${external_users_args[@]}" --set indexer.fullnameOverride=custom-indexer)
assert_contains "a custom indexer fullname keeps the managed security Secret reference" "$out" 'secretName: custom-indexer-securityconfig'
assert_contains "a custom indexer fullname does not change the external Secret name" "$out" 'external-internal-users'

echo "== external users reject conflicting sources and the chart-managed Secret name =="
expect_failure "external Secret and nonempty internalUsers cannot be combined" render "${external_users_args[@]}" \
  --set-string 'indexer.config.internalUsers=# conflicting inline users'
assert_contains "the conflict error names internalUsers" "$(cat /tmp/wazuh-render-test.err)" 'internalUsers'
assert_contains "the conflict error names internalUsersExistingSecret" "$(cat /tmp/wazuh-render-test.err)" 'internalUsersExistingSecret'
expect_failure "the external Secret cannot be the chart-managed securityconfig Secret" render \
  --set indexer.config.internalUsersExistingSecret=test-wazuh-securityconfig
assert_contains "the same-name error explains the chart-managed Secret conflict" "$(cat /tmp/wazuh-render-test.err)" 'chart-managed'
expect_failure "the same-name guard follows indexer.fullnameOverride" render --set indexer.fullnameOverride=custom-indexer \
  --set indexer.config.internalUsersExistingSecret=custom-indexer-securityconfig
assert_contains "the custom-name error identifies the conflicting setting" "$(cat /tmp/wazuh-render-test.err)" 'internalUsersExistingSecret'

echo "== disabling the indexer renders no external users resources =="
expect_success "external users do not require an enabled indexer" render "${external_users_args[@]}" --set indexer.enabled=false --set externalIndexer.enabled=true
for resource in "$INDEXER_STS" "$INDEXER_JOB" "$INDEXER_SECURITYCONFIG"; do
  expect_failure "indexer disabled: no $resource" render_only "$resource" "${external_users_args[@]}" --set indexer.enabled=false --set externalIndexer.enabled=true
done

# --- securityadmin Job name (pod-name-prefix policy agents) ----------------------
echo "== securityadmin Job is not a name-prefix of the indexer StatefulSet =="
out=$(render_only templates/indexer/job.yaml)
assert_contains "Job is named <fullname>-indexer-securityadmin" "$out" "name: test-wazuh-indexer-securityadmin"
assert_eq "Job pod labels match the Job name" "$(grep -c 'job-name: test-wazuh-indexer-securityadmin$' <<<"$out")" "2"
out=$(render_only templates/indexer/networkpolicy.yaml)
assert_contains "indexer NetworkPolicy admits the renamed Job" "$out" "job-name: test-wazuh-indexer-securityadmin"
LONG_INDEXER=production-eu-central-1-wazuh-search-cluster
out=$(render_only templates/indexer/job.yaml --set indexer.fullnameOverride="$LONG_INDEXER")
long_job=$(awk '/^  name:/ {print $2; exit}' <<<"$out")
expect_success "long fullname: Job name is at most 57 characters" test "${#long_job}" -le 57
expect_success "long fullname: Job name keeps the -indexer-securityadmin suffix" test "${long_job%-indexer-securityadmin}" != "$long_job"
expect_success "long fullname: Job name is not the indexer StatefulSet name" test "$long_job" != "$LONG_INDEXER-indexer"
assert_eq "long fullname: Job pod labels match the Job name" "$(grep -c "job-name: $long_job\$" <<<"$out")" "2"
out=$(render_only templates/indexer/networkpolicy.yaml --set indexer.fullnameOverride="$LONG_INDEXER")
assert_contains "long fullname: indexer NetworkPolicy selects the Job by its name" "$out" "job-name: $long_job"

# --- API certificate and Gateway (wazuh.api) ------------------------------------
echo "== wazuh.api disabled (default): no API certificate, mount or Gateway resource =="
API_CERT=templates/certs/api/certificate.yaml
API_HTTPROUTE=templates/manager/api/httproute.yaml
API_LISTENERSET=templates/manager/api/listenerset.yaml
API_BACKENDTLS=templates/manager/api/backendtlspolicy.yaml
API_EDGE_CERT=templates/manager/api/certificate.yaml
expect_failure "no API Certificate by default" render_only "$API_CERT"
expect_failure "no API HTTPRoute by default" render_only "$API_HTTPROUTE"
expect_failure "no API BackendTLSPolicy by default" render_only "$API_BACKENDTLS"
out=$(render_only "$MASTER_STS")
assert_not_contains "master does not mount api-tls by default" "$out" "name: api-certs"

echo "== wazuh.api.certificate.enabled: chart CA issues api-tls, mounted over the image's file =="
cert_args=(--set wazuh.api.certificate.enabled=true --set wazuh.api.certificate.dnsNames[0]=api.internal.example)
out=$(render_only "$API_CERT" "${cert_args[@]}")
assert_contains "Certificate secret is api-tls" "$out" "secretName: api-tls"
assert_contains "Certificate carries the master Service name" "$out" '- "test-wazuh.default.svc.cluster.local"'
assert_contains "Certificate carries the extra dnsName" "$out" '- "api.internal.example"'
assert_contains "Certificate is signed by the chart CA issuer" "$out" "name: test-wazuh-ca-issuer"
for sts in "$MASTER_STS" "$WORKER_STS"; do
  out=$(render_only "$sts" "${cert_args[@]}")
  assert_contains "$sts mounts server.crt from api-tls" "$out" "mountPath: /wazuh-config-mount/api/configuration/ssl/server.crt"
  assert_contains "$sts mounts server.key from api-tls" "$out" "mountPath: /wazuh-config-mount/api/configuration/ssl/server.key"
done
expect_failure "chart CA issuer needs certificates.enabled" render_only "$API_CERT" "${cert_args[@]}" --set certificates.enabled=false
out=$(render_only "$API_CERT" "${cert_args[@]}" --set certificates.enabled=false --set wazuh.api.certificate.issuerRef.name=le --set wazuh.api.certificate.issuerRef.kind=ClusterIssuer)
assert_contains "a custom issuerRef works without the chart CA" "$out" "kind: ClusterIssuer"

echo "== wazuh.api.gateway: HTTPRoute + BackendTLSPolicy, certificate implied =="
expect_failure "gateway without parentRef.name must fail" render --set wazuh.api.gateway.enabled=true --set wazuh.api.gateway.backendTLS.caCertificateRef.name=ca
expect_failure "gateway without a CA ConfigMap or System CAs must fail" render --set wazuh.api.gateway.enabled=true --set wazuh.api.gateway.parentRef.name=my-gw
api_gw_args=(--set wazuh.api.gateway.enabled=true --set wazuh.api.gateway.parentRef.name=my-gw --set wazuh.api.gateway.host=wazuh-api.example.com --set wazuh.api.gateway.backendTLS.caCertificateRef.name=wazuh-ca)
out=$(render_only "$API_CERT" "${api_gw_args[@]}")
assert_contains "gateway implies the API certificate, with the gateway host as a SAN" "$out" '- "wazuh-api.example.com"'
out=$(render_only "$API_LISTENERSET" "${api_gw_args[@]}")
assert_contains "ListenerSet listens for the API host over HTTP" "$out" "protocol: HTTP"
out=$(render_only "$API_HTTPROUTE" "${api_gw_args[@]}")
assert_contains "HTTPRoute attaches to the ListenerSet" "$out" "kind: ListenerSet"
assert_contains "HTTPRoute targets the master Service on the API port" "$out" "port: 55000"
out=$(render_only "$API_BACKENDTLS" "${api_gw_args[@]}")
assert_contains "BackendTLSPolicy validates the Gateway host" "$out" 'hostname: "wazuh-api.example.com"'
assert_contains "BackendTLSPolicy references the CA ConfigMap" "$out" "name: wazuh-ca"
out=$(render_only "$API_HTTPROUTE" "${api_gw_args[@]}" --set wazuh.api.gateway.listenerSet.enabled=false)
assert_contains "direct attachment targets the Gateway" "$out" "kind: Gateway"
expect_failure "direct attachment renders no ListenerSet" render_only "$API_LISTENERSET" "${api_gw_args[@]}" --set wazuh.api.gateway.listenerSet.enabled=false

echo "== wazuh.api.gateway with a public issuer: System CAs, edge TLS =="
api_pub_args=(--set wazuh.api.gateway.enabled=true --set wazuh.api.gateway.parentRef.name=my-gw --set wazuh.api.gateway.host=wazuh-api.example.com --set wazuh.api.gateway.backendTLS.wellKnownCACertificates=System --set wazuh.api.certificate.issuerRef.name=le --set wazuh.api.certificate.issuerRef.kind=ClusterIssuer --set wazuh.api.gateway.tls.enabled=true --set wazuh.api.gateway.tls.issuerRef.name=le)
out=$(render_only "$API_BACKENDTLS" "${api_pub_args[@]}")
assert_contains "BackendTLSPolicy validates the gateway host" "$out" 'hostname: "wazuh-api.example.com"'
assert_contains "BackendTLSPolicy uses the system CAs" "$out" "wellKnownCACertificates: System"
assert_not_contains "no CA ConfigMap with System CAs" "$out" "caCertificateRefs"
out=$(render_only "$API_BACKENDTLS" "${api_pub_args[@]}" --set 'wazuh.api.gateway.backendTLS.options.kgateway\.dev/min-tls-version=1.3')
assert_contains "backendTLS.options are rendered as spec.options" "$out" 'kgateway.dev/min-tls-version: "1.3"'
out=$(render_only "$API_BACKENDTLS" "${api_pub_args[@]}")
assert_not_contains "no options block by default" "$out" "options:"
out=$(render_only "$API_LISTENERSET" "${api_pub_args[@]}")
assert_contains "edge TLS listener on 443" "$out" "port: 443"
assert_contains "edge TLS secret defaults to <fullname>-api-letsencrypt" "$out" "name: test-wazuh-api-letsencrypt"
out=$(render_only "$API_EDGE_CERT" "${api_pub_args[@]}")
assert_contains "edge Certificate for the API host" "$out" '- "wazuh-api.example.com"'
expect_failure "edge TLS without an issuer must fail" render_only "$API_EDGE_CERT" "${api_pub_args[@]}" --set wazuh.api.gateway.tls.issuerRef.name=

echo "== public CA: serviceNames=false keeps the in-cluster names off the certificate =="
pub_cert_args=("${api_pub_args[@]}" --set wazuh.api.certificate.serviceNames=false --set wazuh.api.certificate.dnsNames[0]=api.example.net)
out=$(render_only "$API_CERT" "${pub_cert_args[@]}")
assert_contains "CN is the gateway host" "$out" 'commonName: "wazuh-api.example.com"'
assert_contains "extra public name is kept" "$out" '- "api.example.net"'
assert_not_contains "no Service name SAN" "$out" "test-wazuh.default.svc"
assert_not_contains "no fullname SAN" "$out" '- "test-wazuh"'
expect_failure "serviceNames=false without any public name must fail" render_only "$API_CERT" --set wazuh.api.certificate.enabled=true --set wazuh.api.certificate.serviceNames=false --set wazuh.api.certificate.issuerRef.name=le
out=$(render_only "$API_BACKENDTLS" "${api_gw_args[@]}" --set wazuh.api.certificate.serviceNames=false)
assert_contains "caCertificateRef mode works without Service names (Gateway host is validated)" "$out" 'hostname: "wazuh-api.example.com"'

echo "== Gateway peers on the master NetworkPolicy =="
MASTER_NETPOL=templates/manager/master/networkpolicy.yaml
out=$(render_only "$MASTER_NETPOL")
assert_not_contains "no Gateway rule without the Gateway" "$out" "Gateway data plane"
out=$(render_only "$MASTER_NETPOL" "${api_gw_args[@]}")
assert_contains "Gateway enabled opens the API port" "$out" "Gateway data plane"
out=$(render_only "$MASTER_NETPOL" "${api_gw_args[@]}" --set 'wazuh.api.gateway.networkPolicyFrom[0].namespaceSelector.matchLabels.kubernetes\.io/metadata\.name=gw-ns')
assert_contains "Gateway peers are rendered as from" "$out" "kubernetes.io/metadata.name: gw-ns"
# --set on a list index drops the other entries, so the Service ports come from a values file.
cat >/tmp/wazuh-render-test-api-ports.yaml <<'EOF'
wazuh:
  master:
    service:
      ports:
        - name: registration
          protocol: TCP
          port: 1515
          targetPort: 1515
        - name: api
          protocol: TCP
          port: 443
          targetPort: 55000
EOF
port_args=("${api_gw_args[@]}" -f /tmp/wazuh-render-test-api-ports.yaml)
out=$(render_only "$API_HTTPROUTE" "${port_args[@]}")
assert_contains "HTTPRoute targets the Service port" "$out" "port: 443"
out=$(render_only "$MASTER_NETPOL" "${port_args[@]}" | grep -A3 'Gateway data plane')
assert_contains "NetworkPolicy opens the pod port behind the Service" "$out" "port: 55000"
assert_not_contains "NetworkPolicy does not open the Service port" "$out" "port: 443"

echo "== --reuse-values from a chart without wazuh.api: absent reads as off =="
expect_success "render with wazuh.api=null" render --set wazuh.api=null
expect_failure "no API Certificate with wazuh.api=null" render_only "$API_CERT" --set wazuh.api=null
expect_failure "no API HTTPRoute with wazuh.api=null" render_only "$API_HTTPROUTE" --set wazuh.api=null
out=$(render_only "$MASTER_STS" --set wazuh.api=null)
assert_not_contains "master does not mount api-tls with wazuh.api=null" "$out" "name: api-certs"
out=$(render_only "$MASTER_NETPOL" --set wazuh.api=null)
assert_not_contains "no Gateway rule with wazuh.api=null" "$out" "Gateway data plane"

echo
echo "==================================="
echo "PASS: $pass  FAIL: $fail"
[ "$fail" -eq 0 ]
