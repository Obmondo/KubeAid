// Scrapes etcd on kubeadm clusters through a PodMonitor on the etcd static
// pods. They run on the host network, so each pod IP is its node's IP and
// Prometheus finds every control-plane node by itself, with no IP list.
//
// This replaces a Service + EndpointSlice + ServiceMonitor: Argo CD's default
// resource.exclusions skip EndpointSlices, so the slice was never created and
// no etcd target existed.
//
// etcd must listen for metrics beyond 127.0.0.1 (kubeadm's default), e.g.
// listen-metrics-urls: http://0.0.0.0:2381 through
// capi-cluster's controlPlane.etcd.extraArgs.
function(etcdMetrics)
  {
    podMonitor: {
      apiVersion: 'monitoring.coreos.com/v1',
      kind: 'PodMonitor',
      metadata: {
        name: 'etcd',
        namespace: etcdMetrics.podMonitorNamespace,
        labels: {
          'app.kubernetes.io/name': 'etcd',
          'app.kubernetes.io/managed-by': 'kubeaid',
        },
      },
      spec: {
        // job="etcd", from the static pods' component label, so the etcd
        // mixin's job=~".*etcd.*" selector matches.
        jobLabel: 'component',
        namespaceSelector: {
          matchNames: [etcdMetrics.namespace],
        },
        selector: {
          matchLabels: etcdMetrics.podSelector,
        },
        podMetricsEndpoints: [{
          portNumber: etcdMetrics.port,
          interval: etcdMetrics.interval,
          scheme: etcdMetrics.scheme,
          path: etcdMetrics.path,
        }],
      },
    },
  }
