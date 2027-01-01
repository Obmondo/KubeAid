# Hetzner cloud controller manager

The [Hetzner cloud controller manager](https://github.com/hetznercloud/hcloud-cloud-controller-manager) sets the
provider ID, addresses and labels of nodes, for Hetzner Cloud servers and for bare-metal servers from Hetzner Robot. It
also creates Hetzner Cloud load balancers for Services of type `LoadBalancer`.

## Install

ClusterAid installs it in `kube-system`. A cluster can have it once or twice, depending on its mode:

| Application | Clusters | Takes care of |
|---|---|---|
| `ccm-hetzner` | bare metal, hybrid | Bare-metal nodes |
| `ccm-hcloud` | Hetzner Cloud, hybrid | Hetzner Cloud nodes, load balancers and network routes |

On a hybrid cluster both run at the same time. `ccm-hetzner` is then limited to the node controllers, so that only
`ccm-hcloud` manages load balancers.

Both read the Secret `cloud-credentials` in `kube-system`, which ClusterAid creates:

| Key | Content | Needed for |
|---|---|---|
| `hcloud` | Hetzner Cloud API token | all |
| `robot-user`, `robot-password` | Robot web service user | bare metal, hybrid |
| `network` | Name of the Hetzner Cloud network | when `networking.enabled` is `true` |

## Configuration

Upstream values go under `ccm-hetzner:`, for both Applications.

| Key | `ccm-hetzner` | `ccm-hcloud` |
|---|---|---|
| `nameOverride` | `ccm-hetzner` | `ccm-hcloud` |
| `robot.enabled` | `true` | `false` |
| `args.controllers` | `cloud-node,cloud-node-lifecycle` on hybrid | not set |
| `networking.enabled` | `false` | `true` on hybrid clusters and with private nodes |

For `ccm-hcloud`, ClusterAid also sets the load balancer network zone. With private nodes, load balancers reach them over
the private network. On a workload cluster behind a VPN, load balancers get no public address either.

The controller runs on control-plane nodes only. ClusterAid gives it a toleration for
`node.kubernetes.io/not-ready:NoSchedule`, the same one that the bootstrap sets. Keep it: a new node stays tainted until
this controller has initialised it.

## Upgrade from the Syself fork

This chart used to install `syself/hetzner-cloud-controller-manager`. The upstream project replaced it when it gained
Robot support. The new Deployment has the same name, so it replaces the old one.

The old ClusterRoleBinding from `ccm-hetzner` to `cluster-admin` stays until Argo CD prunes it. Sync the Application with
pruning to remove it.
