# GitLab Runner

Runs CI jobs for an existing GitLab server as Pods in the cluster, with the
[GitLab Runner](https://docs.gitlab.com/runner/) chart. KubeAid adds an optional namespace and service account for jobs
that [deploy to the cluster](#let-jobs-deploy-to-the-cluster).

## Install

1. In GitLab, create a runner and copy its authentication token, which starts with `glrt-`.

2. Store it in the Secret `gitlab-runner`, in the namespace you install into. Both keys must exist:

   ```sh
   kubectl create secret generic gitlab-runner --namespace gitlab --dry-run=client -o yaml \
     --from-literal=runner-token=<token> \
     --from-literal=runner-registration-token="" \
     | kubeseal --controller-name sealed-secrets-controller \
       --controller-namespace sealed-secrets -o yaml > gitlab-runner.yaml
   ```

   With an old registration token, put it in `runner-registration-token` and leave `runner-token` empty.

3. Add the Application as described in [adding an application](../Readme.md), with these values:

   ```yaml
   gitlab-runner:
     gitlabUrl: https://gitlab.example.com/
     runners:
       config: |
         [[runners]]
           [runners.kubernetes]
             namespace = "{{ .Release.Namespace }}"
             image = "alpine"
             privileged = false
   ```

Set `runners.config` yourself. The default in this chart has Docker settings that the Kubernetes executor doesn't use.
Set `privileged = true` only when jobs need it, for Docker-in-Docker for example: such a job can take over its node. The
chart value `runners.privileged` has no effect, only the line in `config` does.

With a `glrt-` token, set tags and "run untagged jobs" on the runner in GitLab. The chart ignores its own values for
them.

## Let jobs deploy to the cluster

```yaml
runner:
  nameSpace:
    create: true
    name: my-ci
  serviceAccount:
    create: true
    name: my-ci
```

This creates the namespace `my-ci`, and a service account that can manage the workloads, Secrets and Ingresses in it.
The chart doesn't create a token for the account. Do that with a Secret:

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: my-ci-token
  namespace: my-ci
  annotations:
    kubernetes.io/service-account.name: my-ci
type: kubernetes.io/service-account-token
```

Then make a kubeconfig from it:

```bash
#!/bin/bash
# usage: ./ci-kubeconfig.sh <cluster-name> <service-account> <namespace> <secret>
set -euo pipefail

cluster=$1 account=$2 namespace=$3 secret=$4
config=$(mktemp)
ca=$(mktemp)
trap 'rm -f "$config" "$ca"' EXIT

kubectl -n "$namespace" get secret "$secret" -o jsonpath='{.data.ca\.crt}' | base64 -d > "$ca"
token=$(kubectl -n "$namespace" get secret "$secret" -o jsonpath='{.data.token}' | base64 -d)

export KUBECONFIG=$config
kubectl config set-cluster "$cluster" --embed-certs=true \
  --server=https://kubernetes.default.svc --certificate-authority="$ca" >&2
kubectl config set-credentials "$account" --token="$token" >&2
kubectl config set-context "$cluster" --cluster="$cluster" --user="$account" --namespace="$namespace" >&2
kubectl config use-context "$cluster" >&2

base64 --wrap=0 "$config"
```

Save the output as a masked CI/CD variable in GitLab. The server address works from jobs that run in this cluster. For a
runner elsewhere, use the address of the API server.
