# Redis with Sentinel

Part of [kubeaid-addons](../README.md).

`global.redis` creates a Redis primary with replicas (`RedisReplication`) and three Sentinels
(`RedisSentinel`) through the `redis-operator`. All options are in [`values.yaml`](../values.yaml).

```yaml
global:
  redis:
    enabled: true
    instanceName: my-app
    existingSecret: my-app-redis
    additionalConfig:
      maxmemory: 128mb
      maxmemory-policy: volatile-lru
```

Clients connect through the Services that the operator creates:

| Service | Port | Use |
|---|---|---|
| `<instanceName>-redis-sentinel` | 26379 | Clients with Sentinel support. The master name is `myMaster`. |
| `<instanceName>-redis-master` | 6379 | Clients without Sentinel support. After a failover, the operator moves it to the new primary. |

Good to know:

- **One node per pod.** Each Redis pod and each Sentinel needs its own node, so the cluster needs at
  least three nodes. Both get a PodDisruptionBudget.
- **Password.** `existingSecret` names a Secret with the key `password`. Redis and the Sentinels
  both ask for it, so give it to your client for both.
- **Network policies.** With `global.netpol.enabled` and `netpol: true`, only the Redis pods, the
  Sentinels, the redis-operator and the pods in `clients` can reach Redis and the Sentinels. If
  the operator does not run in the namespace `redis-operator`, set `operator.selectorLabels`.
- **Keep `maxmemory` below `resources.limits.memory`.** If not, the container runs out of memory
  before Redis evicts keys.
- **A change to `additionalConfig` restarts the Redis pods.**
