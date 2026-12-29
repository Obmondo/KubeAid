# Hetzner Cloud Floating IP controller

[hcloud-fip-controller](https://github.com/cbeneke/hcloud-fip-controller) keeps a Hetzner Cloud Floating IP on a working
node. Its pods elect a leader, and the leader assigns the address to its own node. When that node fails, a new leader
takes the address over, after about 15 seconds by default.

Use it for a service on the host network that needs a fixed public address and can't sit behind a load balancer. In
KubeAid that is Coturn, which NetBird uses for STUN and TURN: UDP 3478 and 5349, and the relay ports 49152 to 65535.

## Install

ClusterAid installs it in `kube-system` on Hetzner Cloud VPN clusters with several control-plane nodes. It creates the
Floating IP, writes it to the values and seals the token. See
[VPN cluster with a highly available control plane](../../docs/operations/vpn-cluster-ha-control-plane.md).

To install it yourself you need two things the chart doesn't do:

- A Secret with the API token in the key `HCLOUD_API_TOKEN`. Create it as a SealedSecret. Don't use the value
  `hcloudApiToken`, which would put the token in Git.
- The Floating IP configured on the network card of every node that may take it over, with cloud-init or netplan. The
  controller changes only the assignment at Hetzner. On clusters from [`capi-cluster`](../capi-cluster/README.md), list
  the address under `hetzner.controlPlane.hcloud.floatingIPs` there.

## Configuration

```yaml
hcloud-fip-controller:
  floatingIPs:
    - 192.0.2.50
  existingSecretName: hcloud-fip-controller-token
```

It runs three replicas, but nothing keeps them on different nodes. Add a pod anti-affinity, otherwise all three can be on
the node that fails.

ClusterAid runs Coturn on the control-plane nodes. If you have the choice, put it on a separate worker: a public UDP
relay with 16,000 open ports is better kept away from etcd and the API server.
