# Redis Cluster example

[`redis-example-with-backup-exclusion.yaml`](./redis-example-with-backup-exclusion.yaml) creates a Redis Cluster with
three shards and persistent volumes.

To keep Velero from backing it up, add the label `velero.io/exclude-from-backup: "true"` under `metadata.labels`, which
the example doesn't have yet. Check that the operator copies it to the StatefulSets and Services it creates:

```bash
kubectl get sts,svc,pvc -n <namespace> -l velero.io/exclude-from-backup=true
```

More examples are in the
[redis-operator repository](https://github.com/OT-CONTAINER-KIT/redis-operator/tree/master/example/v1beta2).
