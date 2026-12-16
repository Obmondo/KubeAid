# Redis with Sentinel

Part of [kubeaid-addons](../README.md).

`global.redis` creates a Redis primary with replicas (`RedisReplication`) and three Sentinels
(`RedisSentinel`) through the `redis-operator`. All options are in [`values.yaml`](../values.yaml).

```yaml
global:
  redis:
    enabled: true
    instanceName: my-app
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
- **No password.** Every pod that can reach the Services can use Redis.
- **Keep `maxmemory` below `resources.limits.memory`.** If not, the container runs out of memory
  before Redis evicts keys.
- **A change to `additionalConfig` restarts the Redis pods.**
