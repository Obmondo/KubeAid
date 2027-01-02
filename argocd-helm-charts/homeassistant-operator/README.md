# Home Assistant operator

The [Home Assistant operator](https://przemekhys.github.io/homeassistant-operator/) manages
[Home Assistant](https://www.home-assistant.io) servers and their automations, dashboards, scenes and integrations as
Kubernetes resources.

## Install

[Add the Argo CD app](../Readme.md#add-an-app). The chart installs the operator, a validating webhook
and the CRDs, but no Home Assistant server.

## Configuration

## Security adjustments (optional)

KubeAid changes nothing, the defaults are upstream's. The operator watches all namespaces. To limit it:

```yaml
homeassistant-operator:
  watchNamespaces:
    - home-assistant
```

Create these namespaces before you sync. The chart puts a `RoleBinding` in each one.

Then create a `HomeAssistant` resource. The upstream documentation has examples, and this command lists the fields:

```bash
kubectl explain homeassistant.spec
```

I've followed the upstream guide https://przemekhys.github.io/homeassistant-operator/tutorials/first-instance/ - and shared what you actually need to do it with KubeAid - with easy recoverability.

- step 1 from the above guide - simply by adding in kubeaid-config/k8s/<clustername>/argocd-apps/templates/homeassistant-operator.yaml - with a corresponding (none-empty !) values file and sync the operator.

- step 2 from the above guide - set a password in $HA_PASSWORD - but run this command instead to generate it as encrypted secret in gitops (see more details in https://github.com/Obmondo/KubeAid/tree/master/argocd-helm-charts/sealed-secrets ):
```bash
kubectl create secret generic ha-admin \
  --from-literal=username=admin \
  --from-literal=password="$HA_PASSWORD" \
  -n default  --dry-run=client -o yaml > mysecret.yaml
```
and then run step 2, 3 and 4 from: https://github.com/Obmondo/KubeAid/tree/master/argocd-helm-charts/sealed-secrets#create-a-sealed-secret

- step 3 from above guide

## Check it works

```bash
kubectl get homeassistants -A
```
