# Redis operator

The [redis-operator](https://github.com/OT-CONTAINER-KIT/redis-operator) from Opstree runs Redis in Kubernetes. It adds
four kinds of resources:

| Kind | What you get |
|---|---|
| `Redis` | One Redis pod |
| `RedisReplication` | A primary with replicas |
| `RedisSentinel` | Sentinels that watch a `RedisReplication` and fail over |
| `RedisCluster` | Redis Cluster, with the data split over several primaries |

## Install

[Add the Argo CD app](../Readme.md) in the namespace `redis-operator`, and turn on `ServerSideApply=true` in its sync
options. The CRDs are too large for a normal apply. The network policies in `kubeaid-addons` expect the operator in this
namespace.

## Create a Redis

For an app in KubeAid, use `global.redis` in [`kubeaid-addons`](../kubeaid-addons/docs/redis.md). It creates a primary
with replicas, and three Sentinels.

For a `RedisCluster`, start from the [example](./examples/README.md).

## Configuration

Upstream values are nested twice:

```yaml
redisOperator:
  redisOperator:
    webhook: true
  certmanager:
    enabled: true
```

The webhook keeps the primary and the replica of the same shard of a `RedisCluster` on different nodes. It is off by
default, and it only acts on a `RedisCluster` with the annotation
`redisclusters.redis.redis.opstreelabs.in/role-anti-affinity: "true"`. The
`certmanager` key at the top level of this chart's `values.yaml` has no effect.
