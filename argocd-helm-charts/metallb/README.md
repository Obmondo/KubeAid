# MetalLB

[MetalLB](https://metallb.io/) gives Services of type `LoadBalancer` an address on clusters without a cloud load
balancer. It announces the addresses on the local network (Layer 2) or over BGP.

On clusters with Cilium you may not need it: the [`cilium`](../cilium/README.md#load-balancer-addresses) chart can assign
such addresses too.

## Install

Add the Application as described in [Applications](../Readme.md). ClusterAid doesn't install it. You need a range of free
addresses that is routed to your nodes.

## Configuration

This chart wraps the [Bitnami chart](https://github.com/bitnami/charts/tree/main/bitnami/metallb). Its values go under
`metallb:`.

> [!WARNING]
> The images come from `bitnamilegacy`, because Bitnami removed the free ones from `bitnami`. They stay at MetalLB 0.15.2
> and get no security fixes.

MetalLB needs an address pool before it can give out addresses:

```yaml
ipaddresspool:
  name: public
  addresses:
    - 192.0.2.32/28
  layer: true
```

| Key | Meaning |
|---|---|
| `ipaddresspool.name` | Name of the pool. |
| `ipaddresspool.addresses` | One address range, as a CIDR or as `192.0.2.32-192.0.2.40`. |
| `ipaddresspool.layer` | Announce the pool over Layer 2. Leave it out if you use BGP. |

Give exactly one range. With several, the chart renders an invalid pool. Create further `IPAddressPool` resources next to
your other manifests in kubeaid-config.

BGP peers aren't covered by the chart's values either. See
[MetalLB configuration](https://metallb.io/configuration/) for the resources.
