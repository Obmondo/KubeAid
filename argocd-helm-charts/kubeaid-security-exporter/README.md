# KubeAid security exporter

The security exporter collects the security state of the cluster and serves it at `/api/v1/security-posture`. KubeAid
Agent reads it there. The exporter sends nothing out of the cluster itself.

## Install

This chart is a subchart of [`kubeaid-agent`](../kubeaid-agent/), and that's the usual way to install it. It's off by
default, because it needs read access to the whole cluster. Turn it on in the values of `kubeaid-agent`:

```yaml
kubeaid-security-exporter:
  enabled: true
  exporter:
    interval: 12h
```

It needs no Secret. The chart includes a `ServiceMonitor` and one alert, `ImageOutdatedAndVulnerable`. Turn them off
with `serviceMonitor.enabled` and `prometheusRule.enabled`.

## Check it works

```bash
kubectl port-forward -n <namespace> svc/kubeaid-security-exporter 8080:80
curl http://localhost:8080/api/v1/security-posture
```
