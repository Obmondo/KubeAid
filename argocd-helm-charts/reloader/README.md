# Reloader

[Reloader](https://github.com/stakater/Reloader) restarts Pods when a ConfigMap or Secret they use changes. Without it,
a new password or setting has no effect until something else restarts the Pod.

## Use it

Install it as described in [adding an application](../Readme.md). It only restarts workloads that ask for it. Put this
annotation on the Deployment, StatefulSet or DaemonSet itself, not on its Pod template:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: my-app
  annotations:
    reloader.stakater.com/auto: "true"
```

Reloader finds the ConfigMaps and Secrets the workload uses in environment variables and volumes, and starts a rolling
update when one of them changes.

To restart only for some of them, name them:

```yaml
metadata:
  annotations:
    configmap.reloader.stakater.com/reload: my-app-config
    secret.reloader.stakater.com/reload: my-app-credentials
```

## What KubeAid sets

- `reloader.reloader.reloadOnCreate: true`: also restarts when a ConfigMap or Secret is created, for example after it
  was deleted and synced again.
- `reloader.reloader.watchGlobally: true`: watches all namespaces.
- `reloader.reloader.serviceMonitor.enabled: true`: Prometheus scrapes its metrics.
- The container runs without capabilities and with a read-only root filesystem.
