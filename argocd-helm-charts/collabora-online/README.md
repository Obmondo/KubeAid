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

The chart runs one replica. Everyone who edits the same document must reach the same pod, so to run
more, turn on `reverseProxy.enabled` together with a higher `replicaCount`. It routes by document.

Prometheus monitoring is off. Turn it on with `prometheus.servicemonitor.enabled` and `prometheus.rules.enabled`.
