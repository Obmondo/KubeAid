# kube2iam

[kube2iam](https://github.com/jtblin/kube2iam) gives pods on AWS temporary credentials for an IAM role. It intercepts
calls to the EC2 metadata endpoint on each node and answers with the credentials of the role named in the pod's
annotation, instead of those of the node.

## Install

ClusterAid installs it in the namespace `aws` on AWS clusters with disaster recovery. Velero and the sealed-secrets
backup use it to write to S3.

The IAM role of the nodes must be allowed to assume the pod roles (`sts:AssumeRole`), and each pod role must trust the
role of the nodes.

## Configuration

Upstream values go under `kube2iam:`. The network interface must match the network plugin. The chart's default is for
Calico. With Cilium, set the value that ClusterAid writes:

```yaml
kube2iam:
  host:
    interface: lxc+
```

## Give a pod a role

KubeAid turns on namespace restrictions, so two annotations are needed. The namespace lists the roles its pods may use:

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: my-app
  annotations:
    iam.amazonaws.com/allowed-roles: |
      ["arn:aws:iam::111122223333:role/my-app-backup"]
```

The pod names the one it wants. In a Deployment or CronJob this goes in the pod template:

```yaml
metadata:
  annotations:
    iam.amazonaws.com/role: arn:aws:iam::111122223333:role/my-app-backup
```

If either is missing, or they don't match, the pod gets no credentials.

## Troubleshooting

The logs show each request with the pod and the role it was refused:

```sh
kubectl -n aws logs -l app.kubernetes.io/name=kube2iam
```
