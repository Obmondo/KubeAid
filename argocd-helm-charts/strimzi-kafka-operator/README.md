# Strimzi Kafka operator

Wraps the [Strimzi](https://strimzi.io/) operator chart. Strimzi runs Apache Kafka on Kubernetes in
KRaft mode and manages clusters, topics and users through custom resources.

## Why it's in KubeAid

It gives clusters a self-hosted Kafka that is declared in Git instead of bought as a managed service.
The operator issues the cluster certificates and the user credentials itself. Besides the operator,
this chart renders Kafka resources from its values, so a Kafka cluster, its topics and its users sit
next to the rest of the cluster's configuration.

## What the values render

| Values key | Renders, per entry |
| --- | --- |
| `kafka` | a `Kafka` and its `KafkaNodePool` |
| `kafkaTopics` | a `KafkaTopic` |
| `kafkaUser` | a `KafkaUser` |

The `name` of a `kafka` entry is the cluster name; topics and users point at it with `cluster`. Each
cluster gets one node pool named `kafka`, whose nodes are both KRaft controllers and brokers, sized by
the entry's `kafka.replicas` and `kafka.storage`. Pods are named `<cluster>-kafka-<n>`. Because the
pool name is fixed, a release runs one Kafka cluster.

The default [values file](./values.yaml) runs a single-node cluster with a TLS listener, one topic,
and a user that authenticates with a client certificate. The [examples](./examples/) show a
SCRAM-SHA-512 user, and an `ingress` listener for clients outside the cluster. Strimzi has deprecated
the `ingress` listener type: it needs the Ingress NGINX Controller, now archived, with TLS passthrough
enabled.

## Check it

```bash
kubectl get kafka,kafkanodepool,kafkatopic,kafkauser -n <namespace>
```

`Kafka`, `KafkaTopic` and `KafkaUser` show `READY` as `True` once the operator has set them up.

## Connect a client

Clients inside the cluster bootstrap from `<cluster>-kafka-bootstrap.<namespace>.svc:<listener port>`.
The operator keeps the credentials in Secrets in the same namespace:

| Secret | Keys | Holds |
| --- | --- | --- |
| `<cluster>-cluster-ca-cert` | `ca.crt` | the CA that signs the broker certificates |
| `<user>`, TLS user | `user.crt`, `user.key` | the client certificate and key |
| `<user>`, SCRAM user | `password` | the password; the username is `<user>` |

Keep hostname verification on. The broker certificates include the bootstrap and broker Service
names, and the hosts set on an `ingress` listener. For client settings, see Strimzi's
[Setting up client access to a Kafka cluster](https://strimzi.io/docs/operators/latest/deploying#deploy-client-access-str)
and [Configuring user authentication](https://strimzi.io/docs/operators/latest/deploying#con-securing-client-authentication-str).
