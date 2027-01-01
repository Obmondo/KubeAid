# NVIDIA GPU Operator

The [GPU Operator](https://docs.nvidia.com/datacenter/cloud-native/gpu-operator/overview.html) installs what NVIDIA
nodes need to run GPU pods: driver, container toolkit, device plugin and metrics exporter. Install it on clusters with
NVIDIA GPUs.

## Install

[Add the Argo CD app](../Readme.md#add-an-app). The usual namespace is `gpu-operator`. The driver and
toolkit pods are privileged, so the namespace must allow that.

## Configuration

KubeAid changes only the [driver version](#driver-version), the other defaults are upstream's. If the driver is
already installed on the nodes, turn it off here:

```yaml
gpu-operator:
  driver:
    enabled: false
```

Turn off `toolkit.enabled` too if the nodes already have the NVIDIA container toolkit.

### Driver version

KubeAid sets `gpu-operator.driver.version` to `595.112.13`, because the upstream default does not get CVE fixes in
patch releases. Upstream v26.7.3 defaults to `595.91.07`, and Trivy reports 85 critical CVEs with fixes for
`nvcr.io/nvidia/driver:595.91.07-ubuntu26.04`. `595.112.13` is the newest build on the same R595 branch, so the driver
branch and CUDA support do not change. The operator adds the node OS to the version, for example
`595.112.13-ubuntu26.04`.

The gpu-operator maintainers do not change the default driver in patch releases. They closed the upstream bump
([NVIDIA/gpu-operator#3404](https://github.com/NVIDIA/gpu-operator/pull/3404#issuecomment-8156077813)) and said:

> We keep the default driver image version unchanged in GPU Operator patch releases because changing it
> triggers a driver rollout during the Operator upgrade, which can disrupt workloads across the fleet.
>
> Driver images are released independently. Users who need a newer driver, including CVE fixes, can
> explicitly override the driver image version and schedule the rollout to suit their environment.

A change to `gpu-operator.driver.version`, in KubeAid or in your cluster values, rolls out the new driver on every GPU
node, and the GPU pods on each node restart. To choose the time for this, set `gpu-operator.driver.version` in your
cluster values before you upgrade KubeAid.

To find newer driver builds, list the tags of `nvcr.io/nvidia/driver` for your OS, for example on
[NGC](https://catalog.ngc.nvidia.com/orgs/nvidia/containers/driver/tags).

## Check it works

```bash
kubectl get clusterpolicies.nvidia.com
kubectl describe node <gpu-node> | grep nvidia.com/gpu
```

The policy is `ready`, and the node lists `nvidia.com/gpu` under its capacity.
