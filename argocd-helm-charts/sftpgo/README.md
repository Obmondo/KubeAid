# SFTPGo

[SFTPGo](https://sftpgo.com) is a file server for SFTP, FTP and WebDAV, with a web interface.

## What KubeAid adds

FTP, WebDAV and a data volume are on. Upstream has only SFTP and the web interface on.

## Install

[Add the Argo CD app](../Readme.md#add-an-app). No Secret has to be created.

## Configuration

```yaml
sftpgo:
  config:
    data_provider:
      users_base_dir: /var/lib/sftpgo/users
  ftpd:
    enabled: false
  webdavd:
    enabled: false
  services:
    public:
      type: LoadBalancer
      ports:
        sftp:
          port: 22
  persistence:
    pvc:
      storageClassName: <storage-class>
      resources:
        requests:
          storage: 50Gi
  ui:
    ingress:
      enabled: true
      className: traefik
      annotations:
        cert-manager.io/cluster-issuer: letsencrypt-prod
      hosts:
        - host: files.example.com
          paths:
            - path: /
              pathType: Prefix
      tls:
        - secretName: sftpgo-tls
          hosts:
            - files.example.com
```

Only `/var/lib/sftpgo` is on the volume. With `users_base_dir`, new users get a home directory there. If you enter
another path for a user, such as `/srv/sftpgo`, the uploads are lost when the pod is replaced.

Set `storageClassName`. The default is an empty string, which means no storage class, and the volume stays `Pending`.

Turn FTP and WebDAV off if you don't need them. Both send passwords in clear text. `services.public` is a second Service
with only SFTP. Don't make the main Service a `LoadBalancer`: it also has the web interface and the metrics, without TLS.

Create the first admin at `/web/admin` right after the install, before anyone else can.
