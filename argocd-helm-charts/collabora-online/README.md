# Collabora Online

[Collabora Online](https://www.collaboraonline.com/code/) edits office documents in the browser. Install it next to an
app that speaks WOPI, such as [Nextcloud](../nextcloud/).

## Install

[Add the Argo CD app](../Readme.md#add-an-app). Create a Secret named `collabora-online-admin` with the
keys `username` and `password`. They are the login for the admin console.

## Configuration

List the apps that may open documents in `aliasgroups`, and add an Ingress. TLS ends at the Ingress.

```yaml
collabora-online:
  collabora:
    aliasgroups:
      - host: https://nextcloud.example.com:443
    server_name: collabora.example.com
  ingress:
    enabled: true
    className: traefik
    annotations:
      cert-manager.io/cluster-issuer: letsencrypt-prod
    hosts:
      - host: collabora.example.com
        paths:
          - path: /
            pathType: ImplementationSpecific
    tls:
      - secretName: collabora-tls
        hosts:
          - collabora.example.com
```

The chart runs one replica. Everyone who edits the same document must reach the same pod. To run more, use the chart's
proxy, which routes by document:

1. Raise `replicaCount` and set `reverseProxy.enabled: true`.
2. Move everything under `ingress` to `reverseProxy.ingress`, and remove `ingress`. If you leave it, the Ingress goes
   past the proxy, and people in the same document can land on different pods.

Prometheus monitoring is off. Turn it on with `prometheus.servicemonitor.enabled` and `prometheus.rules.enabled`. The
rules need at least one label in `prometheus.rules.additionalLabels`, such as `app: collabora`. Without one the chart
doesn't render.
