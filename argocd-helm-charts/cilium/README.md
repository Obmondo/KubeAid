# Cilium

[Cilium](https://cilium.io) is the network plugin of KubeAid clusters. It connects pods, balances Services in place of
kube-proxy, enforces network policies, and shows traffic in the Hubble UI.

## What KubeAid adds

- kube-proxy replacement is on, so no kube-proxy runs on the nodes.
- Pod traffic between nodes goes through a VXLAN tunnel, so the cloud network needs no pod routes.
- Service translation at the socket happens in the host namespace only (`socketLB.hostNamespaceOnly`). Traffic that a pod
  forwards for others, such as the NetBird router, still reaches Service addresses. Otherwise it gets lost on the node.
- Hubble Relay and the Hubble UI are on.
- A [host firewall](#host-firewall) policy and a [load balancer address pool](#load-balancer-addresses), both off by
  default.

The network policies for the applications themselves come from [`kubeaid-addons`](../kubeaid-addons/README.md).

## Install

ClusterAid installs Cilium in the namespace `cilium` while it creates the cluster, on every cluster except local ones. It
writes the address of the API server, and on Hetzner also the network devices and the source addresses for the host
firewall.

## Configuration

Upstream values go under `cilium:`. `hostNetworkPolicy` and `loadBalancerIPPool` are at the top level.

### Host firewall

`hostNetworkPolicy` creates a policy named `kubeaid-host-firewall` that closes every node to the outside, except for what
you list. Use it on bare metal, where no cloud firewall protects the public network card.

On Hetzner bare metal and hybrid clusters, ClusterAid offers to turn it on at the end of the bootstrap. To do it by hand,
follow the [host firewall guide](../../docs/guides/cilium-host-firewall.md). A mistake can lock you out of every node.

```yaml
hostNetworkPolicy:
  enabled: true
  allowSshFrom: ["203.0.113.0/24"]
  apiserverSourceCIDRs: ["198.51.100.10", "198.51.100.11"]
  dhcpServerCIDRs: ["10.0.0.1"]
  privateCIDRs: ["10.0.1.0/24"]
```

| Key | Meaning |
|---|---|
| `allowSshFrom` | Who may use SSH. Empty means everyone. |
| `apiserverSourceCIDRs` | Who may reach the API server (6443) and etcd (2379-2380) from outside the cluster. Empty means nobody. |
| `publicPorts` | TCP ports open to everyone. Default 80 and 443. |
| `dhcpServerCIDRs` | DHCP servers whose replies are let in. |
| `privateCIDRs` | Private subnets of the nodes. Opens only 8472/UDP, 10250, 4240, 6443 and 2379-2380. |

Traffic between the nodes and pods of the cluster is always allowed, and so is ping.

> [!WARNING]
> Set `dhcpServerCIDRs` on every cluster whose nodes get their address by DHCP, such as Hetzner Cloud nodes on a private
> network, where it is the first address of the network. Without it, the first restart of `systemd-networkd` (after an
> unattended upgrade, for example) leaves the node unable to renew its lease. It loses its address when the lease runs
> out, after 24 hours on Hetzner.

Set `privateCIDRs` to the subnet the nodes share, such as the Hetzner vSwitch. Cilium trusts the addresses of a node only
after the cloud controller manager has published them. Until then, a node that already uses its private address looks
like an outsider to the others, and a joining control-plane node can stay unreachable although it is `Ready`.

### Load balancer addresses

On bare metal without a cloud load balancer, list the addresses that Services of type `LoadBalancer` may get:

```yaml
loadBalancerIPPool:
  - 192.0.2.240/29
```

This only assigns the addresses. Your network must route them to the nodes, or Cilium must announce them with
`l2announcements` or `bgpControlPlane`, which are off.

## Check it works

```sh
kubectl -n cilium get pods
kubectl -n cilium exec ds/cilium -- cilium status --brief
```

Argo CD doesn't show `CiliumIdentity`, `CiliumEndpoint` and `CiliumEndpointSlice` resources. The
[`argo-cd`](../argo-cd) chart excludes them, because they change all the time. Use `kubectl` to see them.
