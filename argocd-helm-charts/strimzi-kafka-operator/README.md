# Strimzi Kafka operator

[Strimzi](https://strimzi.io/) runs Apache Kafka in KRaft mode, without ZooKeeper. This chart installs the operator, and
creates a Kafka cluster with its topics and users from the values.

## Install

[Add the Argo CD app](../Readme.md) in the namespace where Kafka should run. The operator only looks at its own
namespace. For more, set `strimzi-kafka-operator.watchNamespaces`.

Without any values, you get a cluster `strimzi-kafka` with one node, one topic and one user. It has no copies of the
data, so it is only for a test. For anything else, set your own `kafka`, `kafkaTopics` and `kafkaUser`:

| Key | Creates, per entry |
|---|---|
| `kafka` | A `Kafka` and its `KafkaNodePool` |
| `kafkaTopics` | A `KafkaTopic` |
| `kafkaUser` | A `KafkaUser` |

They are lists, so your value replaces the default. Copy the entries from [`values.yaml`](./values.yaml) and change them.
Topics and users name their cluster in `cluster`.

The nodes are both controllers and brokers. Set their number with `kafka.replicas` and their volume with
`kafka.storage`, inside the entry. With three nodes, also raise `min.insync.replicas` and the replication factors under
`kafka.config`. The node pool is always called `kafka`, so use one Kafka cluster per namespace. The pods are
`<cluster>-kafka-0` and so on.

Two examples: a [user with a password (SCRAM)](./examples/kafka-scram-sha-512-authentication-values.yaml), and
[access from outside the cluster](./examples/kafka-nginx-ingress-listener-values.yaml). The second uses the listener type
`ingress`, which Strimzi has deprecated. It needs the Ingress NGINX controller, which is no longer maintained, with TLS
passthrough.

## Check it works

```bash
kubectl get kafka,kafkanodepool,kafkatopic,kafkauser -n <namespace>
```

`Kafka`, `KafkaTopic` and `KafkaUser` must show `READY` as `True`.

## Connect a client

The address inside the cluster is `<cluster>-kafka-bootstrap.<namespace>.svc:<port>`, by default with TLS on port 9094.
The operator puts the credentials in Secrets in the same namespace:

| Secret | Keys | Content |
|---|---|---|
| `<cluster>-cluster-ca-cert` | `ca.crt` | The CA that signed the certificates of the brokers |
| `<user>`, for a TLS user | `user.crt`, `user.key` | Client certificate and key |
| `<user>`, for a SCRAM user | `password` | The password. The user name is `<user>` |

Leave the hostname check on in the client. The certificates have the names of the Services in them, and the hosts of an
`ingress` listener.

Strimzi's docs cover the
[client settings](https://strimzi.io/docs/operators/latest/deploying#deploy-client-access-str) and
[authentication](https://strimzi.io/docs/operators/latest/deploying#con-securing-client-authentication-str).
