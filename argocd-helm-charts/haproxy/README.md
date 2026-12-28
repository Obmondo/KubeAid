# HAProxy

[HAProxy](https://www.haproxy.org) is a TCP and HTTP proxy. KubeAid uses this chart on control plane nodes, to let
Prometheus reach the metrics of the controller manager, the scheduler and etcd, which listen only on `127.0.0.1`. It
isn't an ingress controller.

## What KubeAid adds

The pods run only on nodes with the `node-role.kubernetes.io/control-plane` label.

## Install

[Add the Argo CD app](../Readme.md#add-an-app). The chart has no working proxy configuration by default,
so set one.

## Configuration

This example passes on the scheduler's metrics from every control plane node:

```yaml
haproxy:
  kind: DaemonSet
  daemonset:
    useHostNetwork: true
  tolerations:
    - key: node-role.kubernetes.io/control-plane
      effect: NoSchedule
  containerPorts:
    scheduler: 20259
  extraEnvs:
    - name: NODE_IP
      valueFrom:
        fieldRef:
          fieldPath: status.hostIP
  config: |
    defaults
      mode tcp
      timeout client 60s
      timeout connect 5s
      timeout server 60s

    frontend scheduler
      bind "${NODE_IP}:20259"
      default_backend scheduler-local

    backend scheduler-local
      server local 127.0.0.1:10259
```

Give the frontend and the backend different names, or HAProxy refuses to start. Keep the quotes in the `bind` line:
HAProxy reads environment variables only inside double quotes.
