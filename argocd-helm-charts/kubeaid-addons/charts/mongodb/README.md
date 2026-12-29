# MongoDB

Part of [kubeaid-addons](../../README.md).

`global.mongodb` creates a MongoDB replica set through the MongoDB Community operator, with a
logical backup.

```yaml
global:
  mongodb:
    enabled: true
    instanceName: my-app-mongodb
    dataVolume: { size: 5Gi }
    logsVolume: { size: 1Gi }
    users:
      - name: app-user
        db: app
        passwordSecretRef:
          name: my-app-mongodb-user-password
        roles:
          - name: readWrite
            db: app
        scramCredentialsSecretName: app-user-scram
```

MongoDB TLS (cert-manager, self-signed CA scoped to the instance) is opt-in via
`global.mongodb.tls.enabled: true`. More than one independent replica set in
the same release — e.g. one app needing several databases — goes under
`global.mongodb.instances: [...]`, one full instance config per entry; see
[`values.yaml`](../../values.yaml) for the complete shape of both.

`global.mongodb.logicalbackup` dumps the database to S3 or Azure. Each instance has its own folder, see
[Backup folders](../../README.md#backup-folders).
