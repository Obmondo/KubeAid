# NVIDIA GPU Operator

The [GPU Operator](https://docs.nvidia.com/datacenter/cloud-native/gpu-operator/overview.html) installs what NVIDIA
nodes need to run GPU pods: driver, container toolkit, device plugin and metrics exporter. Install it on clusters with
NVIDIA GPUs.

## Install

[Add the Argo CD app](../Readme.md#add-an-app). The usual namespace is `gpu-operator`. The driver and
toolkit pods are privileged, so the namespace must allow that.

## Configuration

KubeAid changes nothing, the defaults are upstream's. If the driver is already installed on the nodes, turn it off
here:

```yaml
gpu-operator:
  driver:
    enabled: false
```

Turn off `toolkit.enabled` too if the nodes already have the NVIDIA container toolkit.

## Check it works

```bash
kubectl get clusterpolicies.nvidia.com
kubectl describe node <gpu-node> | grep nvidia.com/gpu
```

The policy is `ready`, and the node lists `nvidia.com/gpu` under its capacity.
