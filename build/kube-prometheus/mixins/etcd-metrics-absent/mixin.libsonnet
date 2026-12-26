// Added to the upstream etcd mixin in common-template.jsonnet, so it follows
// the 'etcd' toggle. Every etcd alert needs etcd metrics, so when Prometheus
// scrapes no etcd target they all stay silent; this alert says so.
//
// Only kubeadm clusters get it: KubeAid creates the etcd Service, EndpointSlice
// and ServiceMonitor only there. On managed control planes (aks, eks, gke) etcd
// is not reachable, so the alert would fire forever.
{
  _config+:: {
    platform: 'kubeadm',
    etcd_selector: 'job=~".*etcd.*"',
  },

  prometheusAlerts+:: {
    groups+: if $._config.platform != 'kubeadm' then [] else [
      {
        name: 'etcd-metrics-absent',
        rules: [
          {
            alert: 'EtcdMetricsAbsent',
            expr: 'absent(up{%s})' % $._config.etcd_selector,
            'for': '15m',
            labels: {
              severity: 'warning',
              alert_id: 'EtcdMetricsAbsent',
            },
            annotations: {
              summary: 'Prometheus scrapes no etcd targets, so all etcd alerts are silent.',
              description: 'Prometheus {{ $externalLabels.prometheus }} has no etcd target matching {%s}, so no etcd metrics are collected and no etcd alert can fire. On kubeadm clusters, check that an etcd-metrics-proxy pod in kube-system runs on each control plane node, or, where etcd_metrics.endpoints is set in the cluster vars, that it lists the control plane nodes and etcd listens there.' % $._config.etcd_selector,
            },
          },
        ],
      },
    ],
  },
}
