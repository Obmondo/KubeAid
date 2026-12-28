# whoami

[whoami](https://github.com/traefik/whoami) is a small web server that answers with the request it received. Use it to
test DNS, Ingress, TLS and login before you install a real app.

## Install

[Add the Argo CD app](../Readme.md#add-an-app). It needs no Secret and no database.

## Configuration

```yaml
whoami:
  ingress:
    ingressClassName: traefik
    annotations:
      cert-manager.io/cluster-issuer: letsencrypt-prod
    hosts:
      - host: whoami.example.com
        paths:
          - /
    tls:
      - secretName: whoami-tls
        hosts:
          - whoami.example.com
```

## Check it works

```bash
curl https://whoami.example.com
```

The answer lists the request headers. `X-Forwarded-For` shows whether the real client address gets through.

The page shows headers to anyone who can open it, so remove the app when you're done.
