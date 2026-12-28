# Funkwhale

[Funkwhale](https://www.funkwhale.audio) is a music and podcast server that can share its library with other servers.

## What KubeAid adds

- a CloudNativePG database, `funkwhale-pgsql`
- a Redis instance, `funkwhale-redis`, with its settings under `externalRedis`

## Install

[Add the Argo CD app](../Readme.md#add-an-app). The `cloudnative-pg` and `redis-operator` charts must be
installed first. Create a Secret named `funkwhale-django` with a long random string in the key `DJANGO_SECRET_KEY`.

## Configuration

```yaml
funkwhale:
  djangoSecret: unused
  extraEnvVars:
    - name: DJANGO_SECRET_KEY
      valueFrom:
        secretKeyRef:
          name: funkwhale-django
          key: DJANGO_SECRET_KEY
  ingress:
    host: music.example.com
    tls:
      - secretName: funkwhale-tls
        hosts:
          - music.example.com
```

Funkwhale uses the key from the Secret. `djangoSecret` still needs a fixed value: if it's empty, Argo CD renders a new
one each time and restarts the pods.

Database backups are off. Turn them on under `global.postgresql.backups`. Music files are in the `funkwhale` volume.
