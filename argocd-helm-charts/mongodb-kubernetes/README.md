# MongoDB operator

[MongoDB Controllers for Kubernetes](https://github.com/mongodb/mongodb-kubernetes) (MCK) runs MongoDB replica sets from
`MongoDBCommunity` resources. It replaces the MongoDB Community Operator (MCO), which KubeAid shipped as
`mongodb-operator`. To change over, see [Migration](#migration-from-the-community-operator).

## Install

[Add the Argo CD app](../Readme.md) with these values:

```yaml
mongodb-kubernetes:
  operator:
    watchNamespace: "*"
```

Without `watchNamespace`, the operator only looks at its own namespace and ignores the databases of your apps.

> [!CAUTION]
> The CRDs belong to this app in Argo CD. If you delete the app with cascade, the CRDs go, and every MongoDB in the
> cluster with them. Always delete it with the non-cascading option.

All other values are in the [upstream chart](./charts/mongodb-kubernetes/values.yaml).

## Create a database

Apps in KubeAid get their MongoDB from [`global.mongodb`](../kubeaid-addons/charts/mongodb/README.md) in
`kubeaid-addons`. [Graylog](../graylog/README.md#connecting-mongodb) uses it.

## Backup and restore

`global.mongodb.logicalbackup` in the values of the app adds a CronJob `<instanceName>-backup`, which runs `mongodump` and
uploads the dump to S3 or Azure, into `mongodb/<namespace>/<instanceName>/logical_backups`. Run it once by hand after
you set it up:

```bash
kubectl create job -n <namespace> --from=cronjob/<instance>-backup manual-backup
kubectl logs -n <namespace> job/manual-backup
```

The job doesn't delete old dumps. Set a lifecycle rule on the bucket.

To restore, download the file you want. Its name is the time of the backup, `<date>_<time>_UTC.gz`, and it is a tar
archive of the dump directory:

```bash
aws s3 cp s3://<bucket>/<path>/<file>_UTC.gz dump.tgz
tar tzf dump.tgz | head
```

> [!CAUTION]
> `mongorestore --drop` deletes each collection in the target that is also in the dump, and puts the dump's version in its
> place. Everything written after the backup is lost. Stop the app first, and make a fresh dump of the target if it still
> works.

```bash
kubectl cp -c mongod dump.tgz <namespace>/<instance>-0:/tmp/dump.tgz
kubectl exec -it -n <namespace> <instance>-0 -c mongod -- bash
mkdir -p /tmp/restore && tar xzf /tmp/dump.tgz -C /tmp/restore
find /tmp/restore -name '*.bson*' | head        # shows the directory of your database
HOME=/tmp mongorestore --uri '<connection string>' --drop --db <database> <directory of your database>
```

The connection string is in the Secret `<instance>-<database>-<user>`, under `connectionString.standard`. Graylog has a
[complete example](../graylog/README.md#backup-and-restore-source---target-migration-runbook).

## Migration from the Community Operator

The new operator takes over the `MongoDBCommunity` resources that you have. The databases stay, but their pods restart
one by one.

> [!CAUTION]
> The order matters. If the CRD `mongodbcommunity.mongodbcommunity.mongodb.com` is deleted on the way, Kubernetes deletes
> every MongoDB with it. Back up the databases first.

1. Check that the CRD is protected:

   ```bash
   kubectl get crd mongodbcommunity.mongodbcommunity.mongodb.com -o yaml | grep 'helm.sh/resource-policy'
   ```

   The output must be `helm.sh/resource-policy: keep`. If it's empty, add the annotation. It protects against
   `helm uninstall`, but not against a cascading delete in Argo CD.

2. Turn off auto-sync and prune for the old Argo CD app.

3. Stop the old operator, so that the two don't work on the same databases. The databases keep running:

   ```bash
   kubectl scale deployment mongodb-kubernetes-operator --replicas=0 -n <operator-namespace>
   ```

   If the name is different in your cluster, look it up with `kubectl get deployment -n <operator-namespace>`.

4. Delete the old Argo CD app without cascade. In the UI, choose the propagation policy **Non-cascading**. With the
   CLI, use `argocd app delete <app> --cascade=false`.

5. Delete the old Deployment. The new one has the same name but another selector, which can't be changed in place. If
   you skip this, the sync fails with `spec.selector: Invalid value: ... field is immutable`.

   ```bash
   kubectl delete deployment mongodb-kubernetes-operator -n <operator-namespace>
   ```

6. Add the app for `mongodb-kubernetes` in the same namespace, with `watchNamespace: "*"` as above, and sync it without
   prune.

7. Watch the operator take over the databases. All their pods must be ready again at the end:

   ```bash
   kubectl logs -f deployment/mongodb-kubernetes-operator -n <operator-namespace>
   kubectl get mongodbcommunity -A
   kubectl get pods -n <database-namespace> -w
   ```
