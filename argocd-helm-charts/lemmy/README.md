# Lemmy

[Lemmy](https://join-lemmy.org) is a link sharing and discussion server that federates with other servers.

## What KubeAid adds

A CloudNativePG database, `lemmy-pgsql`.

## Install

[Add the Argo CD app](../Readme.md#add-an-app). The `cloudnative-pg` chart must be installed first.

## Configuration

```yaml
lemmy:
  serverName: lemmy.example.com
  admin:
    username: admin
    email: admin@example.com
  ingress:
    enabled: true
    className: traefik
    annotations:
      cert-manager.io/cluster-issuer: letsencrypt-prod
    tls:
      - secretName: lemmy-tls
        hosts:
          - lemmy.example.com
```

The Ingress always serves `serverName`. `ingress.hosts` takes more names, as a list of plain strings.

Choose `serverName` before the first start. Other servers know yours by that name.

The chart makes up the admin password. Read it right after the first sync, because Argo CD renders a new one each
time. That also changes the API key for images, and restarts the Lemmy pod after each sync. The `lemmy-pictrs` pod
keeps the old key, so purging images fails until you restart it too:

```bash
kubectl get secret -n <namespace> lemmy -o jsonpath='{.data.admin_password}' | base64 -d
```

`admin.existingSecret` doesn't work with Argo CD: the chart looks the Secret up in the cluster and fails to render.

Database backups are off. Images are in the `lemmy-pictrs` volume.
