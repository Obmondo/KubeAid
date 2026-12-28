# DokuWiki

[DokuWiki](https://www.dokuwiki.org) is a wiki that keeps its pages in text files, so it needs no database. This chart
wraps the Bitnami chart.

> [!WARNING]
> The default image, `docker.io/bitnami/dokuwiki`, is no longer on Docker Hub, so a new install ends in
> `ImagePullBackOff`. Set `dokuwiki.image.registry`, `repository` and `tag` to a copy you have.

## Install

[Add the Argo CD app](../Readme.md#add-an-app). Create a Secret with the admin password in the key
`dokuwiki-password`, and name it in `existingSecret`. Without it the chart makes up a new password on every render.

## Configuration

```yaml
dokuwiki:
  existingSecret: dokuwiki-admin
  dokuwikiUsername: admin
  dokuwikiEmail: admin@example.com
  dokuwikiWikiName: Example wiki
  service:
    type: ClusterIP
  ingress:
    hostname: wiki.example.com
    annotations:
      kubernetes.io/ingress.class: traefik
      cert-manager.io/cluster-issuer: letsencrypt-prod
```

Always set `ingress.hostname`, the default isn't yours. It also sets the old
`kubernetes.io/ingress.class` annotation to `traefik-cert-manager`; override it if your cluster has no such class.

The Service is a `LoadBalancer` by default. In a cloud, that gives the wiki a public address of its own, next to the
Ingress.

## Backup

All pages and settings are in the `dokuwiki` volume. Back it up with Velero.
