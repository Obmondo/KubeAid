# Home Assistant operator

The [Home Assistant operator](https://przemekhys.github.io/homeassistant-operator/) manages
[Home Assistant](https://www.home-assistant.io) servers and their automations, dashboards, scenes and integrations as
Kubernetes resources.

## Install

[Add the Argo CD app](../Readme.md#add-an-app). The chart installs the operator, a validating webhook
and the CRDs, but no Home Assistant server.

## Configuration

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

## Check it works

```bash
kubectl get homeassistants -A
```
