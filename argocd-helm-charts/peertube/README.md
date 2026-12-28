# PeerTube

[PeerTube](https://joinpeertube.org) is a video platform that federates with other servers.

## What KubeAid adds

- a CloudNativePG database, `peertube-pgsql`
- a Redis instance, `peertube-redis`

## Install

[Add the Argo CD app](../Readme.md#add-an-app). The `cloudnative-pg` and `redis-operator` charts must be
installed first. Create two Secrets:

| Secret | Key |
| --- | --- |
| `peertube-admin` | `password`: the first password of the `root` user |
| `peertube-secret` | `secret`: a long random string |

## Configuration

```yaml
peertube:
  config:
    serverName: video.example.com
    secret: unused
    admin:
      email: admin@example.com
    mail:
      hostname: smtp.example.com
  extraEnv:
    - name: PEERTUBE_SECRET
      valueFrom:
        secretKeyRef:
          name: peertube-secret
          key: secret
  extraConfig:
    signup:
      enabled: false
  ingress:
    annotations:
      kubernetes.io/ingress.class: traefik
      cert-manager.io/cluster-issuer: letsencrypt-prod
    tls:
      - secretName: peertube-tls
        hosts:
          - video.example.com
```

Sign-up is on by default, so turn it off if the server isn't for everyone. Choose
`serverName` before the first start.

PeerTube uses the key from the Secret. `config.secret` still needs a fixed value, or the chart makes up a new one on
every render.

To use a Redis of your own, set `externalRedis.enabled: false` at the top level and `peertube.externalRedis.host`.
`externalRedis.storage` is the size of the Redis volume.

Videos are in the `peertube` volume. Database backups are off. `enabled: true` isn't enough to turn them on, they also
need a bucket, a schedule and credentials. Set every value listed for
[CloudNativePG](../cloudnative-pg/readme.md#physical-backups-with-kubeaid-addons).
