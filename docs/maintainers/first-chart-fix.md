# Your first chart fix

This walks you through a small change, from a clone to a pull request. You change the number of replicas of `whoami`, a
tiny web server, and try it on a cluster on your own machine. It takes about 15 minutes.

The change is only for practice, so don't send it. For real work, look for
[good first issues](https://github.com/Obmondo/KubeAid/labels/good%20first%20issue).

## What you need

- Git and [Helm](https://helm.sh/docs/intro/install/)
- [Docker](https://docs.docker.com/get-started/get-docker/), [k3d](https://k3d.io) and
  [kubectl](https://kubernetes.io/docs/tasks/tools/), for the cluster

On Windows, use WSL. Some charts have symbolic links, which a normal Windows checkout breaks.

## 1. Get the code

[Fork the repository](https://github.com/Obmondo/KubeAid/fork), then:

```sh
git clone https://github.com/<your-username>/KubeAid.git
cd KubeAid
git switch -c practice/whoami-replicas
```

## 2. Look at the chart

```text
argocd-helm-charts/whoami/
├── Chart.yaml      names the upstream chart and its version
├── values.yaml     KubeAid's defaults, the file you change
└── charts/         the upstream chart, copied in. Never edit it
```

`charts/whoami/values.yaml` lists every setting the upstream chart has. Search it for `replicaCount`:

```sh
grep -n replicaCount argocd-helm-charts/whoami/charts/whoami/values.yaml
```

## 3. Make the change

First save what the chart renders today, so you can compare:

```sh
helm template whoami argocd-helm-charts/whoami > /tmp/before.yaml
```

Then open `argocd-helm-charts/whoami/values.yaml` and add the setting below the first line. Upstream settings always go
under the name of the upstream chart:

```yaml
whoami:
  replicaCount: 2
```

See what it does:

```sh
helm template whoami argocd-helm-charts/whoami > /tmp/after.yaml
diff /tmp/before.yaml /tmp/after.yaml
```

```text
<   replicas: 1
---
>   replicas: 2
```

If there is no difference, the setting is in the wrong place. Helm ignores a name it doesn't know and gives no error.

Helm also logs `found symbolic link in path`. That's fine: the chart shares `kubeaid-addons` with other charts.

## 4. Try it on a cluster

```sh
k3d cluster create kubeaid-test
helm install whoami argocd-helm-charts/whoami --namespace whoami --create-namespace --wait
kubectl get pods -n whoami
```

k3d makes the new cluster your current one, so the commands go there and not to another cluster you use. Two pods should
be `Running`. Send the app a request:

```sh
kubectl port-forward -n whoami svc/whoami 8080:80
```

In a second terminal, `curl http://localhost:8080` answers with the name of the pod.

Delete the cluster when you're done:

```sh
k3d cluster delete kubeaid-test
```

Not every chart installs this easily. Many need an operator or a Secret first, and their README says so.

## 5. Run the checks

These are the main ones for a chart. [Run the checks](../../CONTRIBUTING.md#run-the-checks) lists the others:

```sh
helm lint argocd-helm-charts/whoami
./bin/verify-helm-chart.sh ./argocd-helm-charts/whoami
```

## 6. Commit and open a pull request

With a real fix, you would now commit it with a sign-off (`-s`) and push:

```sh
git add argocd-helm-charts/<chart>
git commit -s -m "fix(<chart>): <what you fixed>"
git push -u origin <your-branch>
```

Git prints a link that opens the pull request. Say what was wrong and how you tested it. A maintainer reviews it.

To throw away the practice change:

```sh
git restore argocd-helm-charts/whoami
git switch master
```

## Next

- [Contributing](../../CONTRIBUTING.md) has the rules for commits and all checks
- [Add or update a chart](./manage-helm-charts.md) is about new versions and new charts
- Stuck? Ask in [`#clusteraid`](https://cloud-native.slack.com/archives/C0BLNEHJY8K) on the CNCF Slack
