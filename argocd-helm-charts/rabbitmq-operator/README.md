# RabbitMQ operator

This chart installs the two [RabbitMQ operators](https://www.rabbitmq.com/kubernetes/operator/operator-overview). The
cluster operator runs RabbitMQ clusters from `RabbitmqCluster` resources. The messaging topology operator creates users,
queues and permissions in them from resources such as `User` and `Queue`.

It wraps the Bitnami chart, with the images from `bitnamilegacy`, which no longer gets updates.

## Install

Install [`cert-manager`](../cert-manager) first, the webhook certificate comes from it. Then
[add the Argo CD app](../Readme.md).

## Create a cluster

For an app in KubeAid, let [`kubeaid-addons`](../kubeaid-addons/README.md) create the cluster:

```yaml
global:
  rabbitmq:
    enabled: true
    instanceName: my-app-rabbitmq
    replicas: 3
```

It puts each replica on its own node, sets resources, and excludes the cluster from Velero.

To write the resource yourself, use three replicas and set the anti-affinity, which the operator doesn't do:

```yaml
apiVersion: rabbitmq.com/v1beta1
kind: RabbitmqCluster
metadata:
  name: my-app-rabbitmq
  namespace: my-app
  labels:
    velero.io/exclude-from-backup: "true"
spec:
  replicas: 3
  resources:
    requests:
      cpu: 500m
      memory: 1Gi
    limits:
      memory: 1Gi
  affinity:
    podAntiAffinity:
      requiredDuringSchedulingIgnoredDuringExecution:
        - labelSelector:
            matchExpressions:
              - key: app.kubernetes.io/name
                operator: In
                values:
                  - my-app-rabbitmq
          topologyKey: kubernetes.io/hostname
```

These resources fit a cluster with little traffic. For a busy one, start from the upstream
[production example](https://github.com/rabbitmq/cluster-operator/tree/main/docs/examples/production-ready). There are
also examples for [network policies](https://github.com/rabbitmq/cluster-operator/tree/main/docs/examples/network-policies)
and [JSON logs](https://github.com/rabbitmq/cluster-operator/tree/main/docs/examples/json-log).

Add a disruption budget, so that a node drain takes down one replica at a time:

```yaml
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: my-app-rabbitmq
  namespace: my-app
spec:
  maxUnavailable: 1
  selector:
    matchLabels:
      app.kubernetes.io/component: rabbitmq
      app.kubernetes.io/name: my-app-rabbitmq
```

### Velero

The operator copies the label `velero.io/exclude-from-backup` to everything it creates, so Velero skips it. Argo CD can
create those objects again from Git. The PVCs come from the StatefulSet and don't get the label, so Velero still backs
them up. Objects from the messaging topology operator don't get it either.

## Open the management UI

The admin user name and password are in the Secret `<cluster>-default-user`:

```bash
kubectl get secret my-app-rabbitmq-default-user -n my-app -o jsonpath='{.data.password}' | base64 -d
kubectl port-forward -n my-app svc/my-app-rabbitmq 15672
```

Or add an ingress, here behind [`traefik-forward-auth`](../traefik-forward-auth):

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: my-app-rabbitmq
  namespace: my-app
  annotations:
    cert-manager.io/cluster-issuer: letsencrypt-prod
    traefik.ingress.kubernetes.io/router.middlewares: traefik-traefik-forward-auth@kubernetescrd
spec:
  rules:
    - host: rabbitmq.example.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: my-app-rabbitmq
                port:
                  number: 15672
  tls:
    - hosts:
        - rabbitmq.example.com
      secretName: my-app-rabbitmq-management-tls
```

## Create a RabbitMQ user

```yaml
apiVersion: rabbitmq.com/v1beta1
kind: User
metadata:
  name: my-admin
  namespace: my-app
spec:
  tags:
    - administrator
  rabbitmqClusterReference:
    name: my-app-rabbitmq
```

The credentials are in the Secret `my-admin-user-credentials`. The tags decide what the user can see in the
[management UI](https://www.rabbitmq.com/docs/management#permissions). To publish and consume, a user also needs a
`Permission` resource.

## Backup

KubeAid has no scheduled backup for RabbitMQ. Two things can be saved by hand, see the
[RabbitMQ docs](https://www.rabbitmq.com/docs/backup).

The definitions are the users, queues, exchanges and policies. Export them from a running node:

```bash
kubectl exec -n my-app my-app-rabbitmq-server-0 -- rabbitmqctl export_definitions /tmp/definitions.json
kubectl cp my-app/my-app-rabbitmq-server-0:/tmp/definitions.json definitions.json
```

The file has the password hashes of all users, so store it like a secret.

The messages are in the data directory of each node.

> [!WARNING]
> Stop RabbitMQ on the node before you copy its data. A copy from a running node is not consistent. While it's stopped,
> clients can't use this node.

```bash
kubectl exec -it -n my-app my-app-rabbitmq-server-0 -- bash
DATA=$(rabbitmqctl eval 'rabbit_mnesia:dir().' | tr -d '"')   # for example /bitnami/rabbitmq/mnesia/rabbit@...
rabbitmqctl stop_app
tar czf /tmp/rabbitmq-backup.tgz "$DATA"
rabbitmqctl start_app
exit
kubectl cp my-app/my-app-rabbitmq-server-0:/tmp/rabbitmq-backup.tgz rabbitmq-backup.tgz
```

The data belongs to the node name in the path. It can only be restored to a node with the same name.
