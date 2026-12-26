// kubeadm binds the etcd metrics listener to 127.0.0.1, where Prometheus can't
// reach it. With a proxyImage, a kube-rbac-proxy DaemonSet on the control plane
// nodes serves it on the node IP, and the Service finds the proxies itself.
// Without one, the Service points at the static etcdMetrics.endpoints, which
// only works where etcd listens on those addresses.
function(etcdMetrics, proxyImage=null)
  local labels = {
    'app.kubernetes.io/name': etcdMetrics.serviceName,
    'app.kubernetes.io/managed-by': 'kubeaid',
  };
  local proxyName = etcdMetrics.serviceName + '-metrics-proxy';
  local proxyLabels = labels { 'app.kubernetes.io/name': proxyName };
  local proxyMetadata = {
    name: proxyName,
    namespace: etcdMetrics.namespace,
    labels: proxyLabels,
  };

  local service = {
    apiVersion: 'v1',
    kind: 'Service',
    metadata: {
      name: etcdMetrics.serviceName,
      namespace: etcdMetrics.namespace,
      labels: labels,
    },
    spec: {
      clusterIP: 'None',
    },
  };

  local serviceMonitor = {
    apiVersion: 'monitoring.coreos.com/v1',
    kind: 'ServiceMonitor',
    metadata: {
      name: etcdMetrics.serviceName,
      namespace: etcdMetrics.serviceMonitorNamespace,
      labels: labels,
    },
    spec: {
      jobLabel: 'app.kubernetes.io/name',
      namespaceSelector: {
        matchNames: [etcdMetrics.namespace],
      },
      selector: {
        matchLabels: labels,
      },
    },
  };

  if proxyImage == null then {
    service: service {
      spec+: {
        ports: [{
          name: 'metrics',
          port: etcdMetrics.port,
          targetPort: etcdMetrics.port,
          protocol: 'TCP',
        }],
      },
    },

    endpointSlice: {
      apiVersion: 'discovery.k8s.io/v1',
      kind: 'EndpointSlice',
      metadata: {
        name: etcdMetrics.serviceName,
        namespace: etcdMetrics.namespace,
        labels: labels {
          'kubernetes.io/service-name': etcdMetrics.serviceName,
        },
      },
      addressType: etcdMetrics.addressType,
      endpoints: [
        {
          addresses: [endpoint],
        }
        for endpoint in etcdMetrics.endpoints
      ],
      ports: [{
        name: 'metrics',
        port: etcdMetrics.port,
        protocol: 'TCP',
      }],
    },

    serviceMonitor: serviceMonitor {
      spec+: {
        endpoints: [{
          port: 'metrics',
          interval: etcdMetrics.interval,
          scheme: etcdMetrics.scheme,
          path: etcdMetrics.path,
        }],
      },
    },
  } else {
    service: service {
      spec+: {
        selector: proxyLabels,
        ports: [{
          name: 'https',
          port: etcdMetrics.proxyPort,
          targetPort: 'https',
          protocol: 'TCP',
        }],
      },
    },

    serviceMonitor: serviceMonitor {
      spec+: {
        endpoints: [{
          port: 'https',
          interval: etcdMetrics.interval,
          scheme: 'https',
          path: etcdMetrics.path,
          bearerTokenFile: '/var/run/secrets/kubernetes.io/serviceaccount/token',
          tlsConfig: {
            insecureSkipVerify: true,
          },
          relabelings: [{
            action: 'replace',
            sourceLabels: ['__meta_kubernetes_pod_node_name'],
            targetLabel: 'instance',
          }],
        }],
      },
    },

    proxyServiceAccount: {
      apiVersion: 'v1',
      kind: 'ServiceAccount',
      metadata: proxyMetadata,
      automountServiceAccountToken: false,
    },

    // kube-rbac-proxy checks each scrape's token, and that its owner may get
    // /metrics, which Prometheus' ClusterRole allows.
    proxyClusterRole: {
      apiVersion: 'rbac.authorization.k8s.io/v1',
      kind: 'ClusterRole',
      metadata: {
        name: proxyName,
        labels: proxyLabels,
      },
      rules: [
        {
          apiGroups: ['authentication.k8s.io'],
          resources: ['tokenreviews'],
          verbs: ['create'],
        },
        {
          apiGroups: ['authorization.k8s.io'],
          resources: ['subjectaccessreviews'],
          verbs: ['create'],
        },
      ],
    },

    proxyClusterRoleBinding: {
      apiVersion: 'rbac.authorization.k8s.io/v1',
      kind: 'ClusterRoleBinding',
      metadata: {
        name: proxyName,
        labels: proxyLabels,
      },
      roleRef: {
        apiGroup: 'rbac.authorization.k8s.io',
        kind: 'ClusterRole',
        name: proxyName,
      },
      subjects: [{
        kind: 'ServiceAccount',
        name: proxyName,
        namespace: etcdMetrics.namespace,
      }],
    },

    proxyDaemonSet: {
      apiVersion: 'apps/v1',
      kind: 'DaemonSet',
      metadata: proxyMetadata,
      spec: {
        selector: {
          matchLabels: proxyLabels,
        },
        template: {
          metadata: {
            labels: proxyLabels,
          },
          spec: {
            nodeSelector: {
              'kubernetes.io/os': 'linux',
              'node-role.kubernetes.io/control-plane': '',
            },
            tolerations: [{
              operator: 'Exists',
            }],
            containers: [
              (import 'kube-prometheus/components/kube-rbac-proxy.libsonnet')({
                name: 'kube-rbac-proxy',
                image: proxyImage,
                upstream: 'http://127.0.0.1:%d/' % etcdMetrics.port,
                secureListenAddress: '[$(IP)]:%d' % etcdMetrics.proxyPort,
                ports: [{
                  name: 'https',
                  containerPort: etcdMetrics.proxyPort,
                  hostPort: etcdMetrics.proxyPort,
                }],
              }) + {
                env: [{
                  name: 'IP',
                  valueFrom: { fieldRef: { fieldPath: 'status.podIP' } },
                }],
              },
            ],
            automountServiceAccountToken: true,
            serviceAccountName: proxyName,
            hostNetwork: true,
            priorityClassName: 'system-cluster-critical',
          },
        },
      },
    },
  }
