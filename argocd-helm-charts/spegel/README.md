# Spegel

[Spegel](https://github.com/spegel-org/spegel) lets the nodes share container images. When a node pulls an image, it
gets the layers from other nodes that already have them, and uses the registry only when none does. That makes rollouts
and new nodes faster, and helps with registry rate limits.

## Install

Check that containerd on your nodes has the settings from Spegel's
[getting started](https://spegel.dev/docs/getting-started/) guide. It also has notes for each Kubernetes distribution.
Then install the chart as described in [adding an application](../Readme.md).

## Configuration

KubeAid changes nothing: all values are the upstream defaults. Spegel's own options are under a second `spegel:` key:

```yaml
spegel:
  serviceMonitor:
    enabled: true
  spegel:
    mirroredRegistries:
      - https://docker.io
      - https://ghcr.io
```

| Key | Default | Meaning |
|---|---|---|
| `spegel.spegel.mirroredRegistries` | `[]` | Registries to mirror. Empty mirrors all of them. |
| `spegel.spegel.containerdRegistryConfigPath` | `/etc/containerd/certs.d` | Must be the same as `config_path` in containerd. |
| `spegel.spegel.prependExisting` | `false` | Keep the mirrors already configured on the node, after Spegel's. |
| `spegel.serviceMonitor.enabled` | `false` | Create a ServiceMonitor. |
| `spegel.grafanaDashboard.enabled` | `false` | Create a Grafana dashboard. |
| `spegel.resources` | 128Mi memory request and limit | |
