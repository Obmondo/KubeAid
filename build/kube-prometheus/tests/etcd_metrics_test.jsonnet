// Checks both ways lib/etcd-metrics.libsonnet scrapes etcd: through the
// kube-rbac-proxy DaemonSet, and directly from listed endpoints.
//
// Run with:
//   jsonnet -J libraries/<version>/vendor tests/etcd_metrics_test.jsonnet
local etcdMetrics = import '../lib/etcd-metrics.libsonnet';
local defaults = (import '../lib/default_vars.libsonnet').etcd_metrics;

local test = import 'github.com/yugui/jsonnetunit/jsonnetunit/test.libsonnet';

local image = 'quay.io/brancz/kube-rbac-proxy:v0.0.0';
local proxied = etcdMetrics(defaults, image);
local proxiedAws = etcdMetrics(defaults { port: 9081 }, image);
local static = etcdMetrics(defaults { endpoints: ['10.0.0.3', '10.0.0.7'] });

local proxyContainer(resources) = resources.proxyDaemonSet.spec.template.spec.containers[0];
local hasArg(container, arg) = std.member(container.args, arg);

test.suite({

  testProxy_objects: {
    actual: std.objectFields(proxied),
    expect: [
      'proxyClusterRole',
      'proxyClusterRoleBinding',
      'proxyDaemonSet',
      'proxyServiceAccount',
      'service',
      'serviceMonitor',
    ],
  },

  testProxy_serviceSelectsProxyPods: {
    actual: proxied.service.spec.selector,
    expect: proxied.proxyDaemonSet.spec.template.metadata.labels,
  },

  testProxy_serviceMonitorSelectsService: {
    actual: proxied.serviceMonitor.spec.selector.matchLabels,
    expect: proxied.service.metadata.labels,
  },

  testProxy_jobStaysEtcd: {
    actual: proxied.service.metadata.labels['app.kubernetes.io/name'],
    expect: 'etcd',
  },

  testProxy_scrapesHttpsWithToken: {
    actual: std.objectFields(proxied.serviceMonitor.spec.endpoints[0]),
    expect: ['bearerTokenFile', 'interval', 'path', 'port', 'relabelings', 'scheme', 'tlsConfig'],
  },

  testProxy_listensOnNodeIp: {
    actual: hasArg(proxyContainer(proxied), '--secure-listen-address=[$(IP)]:2382'),
    expect: true,
  },

  testProxy_forwardsToLoopback: {
    actual: hasArg(proxyContainer(proxied), '--upstream=http://127.0.0.1:2381/'),
    expect: true,
  },

  testProxy_forwardsToConfiguredPort: {
    actual: hasArg(proxyContainer(proxiedAws), '--upstream=http://127.0.0.1:9081/'),
    expect: true,
  },

  testProxy_hostPort: {
    actual: proxyContainer(proxied).ports,
    expect: [{ name: 'https', containerPort: 2382, hostPort: 2382 }],
  },

  testProxy_onlyControlPlaneNodes: {
    actual: proxied.proxyDaemonSet.spec.template.spec.nodeSelector['node-role.kubernetes.io/control-plane'],
    expect: '',
  },

  testProxy_hostNetwork: {
    actual: proxied.proxyDaemonSet.spec.template.spec.hostNetwork,
    expect: true,
  },

  testProxy_roleBoundToServiceAccount: {
    actual: proxied.proxyClusterRoleBinding.subjects[0].name,
    expect: proxied.proxyDaemonSet.spec.template.spec.serviceAccountName,
  },

  testStatic_objects: {
    actual: std.objectFields(static),
    expect: ['endpointSlice', 'service', 'serviceMonitor'],
  },

  testStatic_serviceHasNoSelector: {
    actual: std.objectHas(static.service.spec, 'selector'),
    expect: false,
  },

  testStatic_listsEndpoints: {
    actual: [e.addresses[0] for e in static.endpointSlice.endpoints],
    expect: ['10.0.0.3', '10.0.0.7'],
  },

  testStatic_scrapesEtcdPortWithScheme: {
    actual: [static.service.spec.ports[0].port, static.serviceMonitor.spec.endpoints[0].scheme],
    expect: [2381, 'http'],
  },

}).verify
