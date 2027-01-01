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

Keep `instanceName` as it is once this runs. Another name creates a second, empty Redis, and a sync with prune
deletes the first one.

Clients connect through the Services that the operator creates:

| Service | Port | Use |
|---|---|---|
| `<instanceName>-redis-sentinel` | 26379 | Clients with Sentinel support. The master name is `myMaster`. |
| `<instanceName>-redis-master` | 6379 | Clients without Sentinel support. After a failover, the operator moves it to the new primary. |

Before you turn it on:

- Each Redis pod needs a node of its own, and so does each Sentinel. With the defaults that is at least three nodes.
  Both have a PodDisruptionBudget.
- Create the Secret named in `existingSecret` first. Its key must be `password`. Redis and the Sentinels both ask for it,
  so give it to your client for both.
- Keep `maxmemory` below `resources.limits.memory`. If not, the container runs out of memory before Redis evicts keys.
- With `global.netpol.enabled` and `global.redis.netpol`, only the Redis pods, the Sentinels, the redis-operator and the
  pods in `clients` can reach Redis and the Sentinels. If the operator does not run in the namespace `redis-operator`,
  set `global.redis.operator.selectorLabels`.

A change to `additionalConfig` restarts the Redis pods.
