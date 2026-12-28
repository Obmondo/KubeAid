# Cal.com

[Cal.com](https://cal.com) is a scheduling and booking app. This chart wraps
[Obmondo's calcom chart](https://obmondo.github.io/calcom-helm/).

> [!NOTE]
> The image is in Obmondo's private registry, `harbor.obmondo.com`. Without access to it, the pod can't start.

## What KubeAid adds

A CloudNativePG database named `calcom-pgsql`. The app reads its connection string from the `calcom-pgsql-app` Secret.

## Install

[Add the Argo CD app](../Readme.md#add-an-app). The `cloudnative-pg` chart must be installed first.
Create a Secret named `calcom` with at least these keys:

| Key | Value |
| --- | --- |
| `NEXTAUTH_SECRET` | Random string |
| `CALENDSO_ENCRYPTION_KEY` | Random string of 32 characters, from `openssl rand -base64 24` |
| `NEXT_PUBLIC_WEBAPP_URL` | Public URL, such as `https://cal.example.com` |

The other settings are optional keys in the same Secret.

## Configuration

```yaml
calcom:
  ingress:
    className: traefik
    annotations:
      cert-manager.io/cluster-issuer: letsencrypt-prod
    hosts:
      - host: cal.example.com
        paths:
          - path: /
            pathType: Prefix
    tls:
      - secretName: calcom-tls
        hosts:
          - cal.example.com
```

Sign-up is off by default (`NEXT_PUBLIC_DISABLE_SIGNUP` in `calcom.extraEnv`). Database backups are off. Turn them on
under `global.postgresql.backups`, as described for
[CloudNativePG](../cloudnative-pg/readme.md#physical-backups-with-kubeaid-addons). Set `schedule` too: it has six
fields, the first is seconds, and the chart's own value runs every hour.
