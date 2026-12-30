# Cilium host firewall

On bare metal nothing filters traffic to a server's public address unless you do. The Cilium chart in KubeAid has a
`CiliumClusterwideNetworkPolicy` for that, `kubeaid-host-firewall`. It applies to every node and drops all incoming
traffic that it doesn't list. Outgoing traffic isn't filtered.

It's off by default. Use it on Hetzner bare metal and hybrid clusters. On Hetzner Cloud, AWS and Azure, use the
provider's firewall or security groups.

## What it allows

| From | To |
| --- | --- |
| Nodes, pods and the Kubernetes API server of the cluster, as Cilium knows them | everything |
| `allowSshFrom` | SSH (22) |
| `apiserverSourceCIDRs` | Kubernetes API (6443) and etcd (2379, 2380) |
| `dhcpServerCIDRs` | DHCP replies (68/UDP) |
| `privateCIDRs` | node ports only: 8472/UDP, 10250, 4240, 6443, 2379, 2380 |
| Everyone | `publicPorts` (80 and 443) and IPv4 ping. Also SSH, if `allowSshFrom` is empty |

An empty list adds no rule. So with an empty `apiserverSourceCIDRs`, port 6443 is closed for everything outside the
cluster.

## On a ClusterAid cluster

`clusteraid cluster bootstrap` offers this as its last step on Hetzner bare metal and hybrid clusters. `cluster.lockdown`
in the ClusterAid configuration decides: `true` applies it, `false` skips it, and without a value it asks.

It does two things:

1. It applies the policy to the cluster directly, with the public address of every node in `apiserverSourceCIDRs`.
2. It opens a branch `enable-host-firewall-<cluster>` in kubeaid-config that sets `hostNetworkPolicy.enabled: true`.

Merge that pull request before the next sync of the `cilium` application. Until then Git still says "off", and a sync
removes the policy.

ClusterAid's page on the
[network surface of a bare-metal cluster](https://github.com/Obmondo/ClusterAid/blob/main/docs/architecture/hetzner-bare-metal-network-surface.md)
lists every open port.

## Turn it on by hand

> [!CAUTION]
> A mistake here can lock you out of every node at once and stop the kubelets. Have the provider's console ready, keep
> an SSH session open to a control-plane node, and check these first:
>
> - `apiserverSourceCIDRs` has the public address of every node. Kubelets on bare metal reach the API server through
>   the public failover address, so a missing node goes `NotReady`.
> - `allowSshFrom` has the address you connect from.
> - `dhcpServerCIDRs` is set if [any node uses DHCP](#nodes-that-get-their-address-by-dhcp).
> - `privateCIDRs` is set if the nodes share [a private network](#nodes-on-a-private-l2-vswitch).

1. Prepare another way to the API server, because your laptop can't reach port 6443 afterwards. Use NetBird:

   ```sh
   netbird kubernetes write-kubeconfig <cluster>
   ```

   Or an SSH tunnel, in a second terminal:

   ```sh
   ssh -L 6443:127.0.0.1:6443 root@<control-plane-ip>
   kubectl --server https://127.0.0.1:6443 --tls-server-name kubernetes get nodes
   ```

2. Set the values in `values-cilium.yaml` of the cluster:

   ```yaml
   hostNetworkPolicy:
     enabled: true
     allowSshFrom:
       - 203.0.113.0/24        # office
     apiserverSourceCIDRs:     # every node's public address
       - 198.51.100.11
       - 198.51.100.12
       - 198.51.100.13
     publicPorts: [80, 443]
   ```

   An IPv4 address without a mask counts as `/32`. Write IPv6 addresses with their mask, for example `2001:db8::1/128`.

3. Merge it, and sync the `cilium` application.

The policy needs `cilium.hostFirewall.enabled: true`, which is the default in the KubeAid chart.

## Check it works

```sh
kubectl get ciliumclusterwidenetworkpolicy kubeaid-host-firewall
kubectl get nodes          # all still Ready after a few minutes
nc -vz <node-ip> 443       # from outside: open
nc -vz <node-ip> 6443      # from outside: no answer
```

`VALID` must be `True` for the policy. If Cilium rejects it, it enforces nothing. To see what is dropped on a node:

```sh
kubectl -n cilium exec ds/cilium -c cilium-agent -- hubble observe --verdict DROPPED --last 50
```

## Go back

Through the tunnel or NetBird, delete the policy. It takes effect at once:

```sh
kubectl delete ciliumclusterwidenetworkpolicy kubeaid-host-firewall
```

Then set `hostNetworkPolicy.enabled: false` in Git, or the next sync puts it back.

## Nodes on a private L2 (vSwitch)

Cilium trusts a node's address only once the cloud controller manager has published it on the Node object. Until then,
other nodes treat traffic from the node's private address as coming from the outside, and the policy drops it. On a
bare-metal cluster with a vSwitch, a control-plane node that just joined is then unreachable for Cluster API, although
the node is `Ready`.

Put the private subnet in `privateCIDRs`:

```yaml
hostNetworkPolicy:
  enabled: true
  privateCIDRs:
    - 10.0.1.0/24    # the vSwitch subnet shared by all nodes
```

This opens the node ports in the table above. SSH from the private network still follows `allowSshFrom`.

## Nodes that get their address by DHCP

Renewing a DHCP lease works, because the reply belongs to a connection the node opened. A restart of `systemd-networkd`
is different, for example after unattended upgrades: the node starts over with a broadcast, and the policy drops the
server's reply. The node keeps its old address until the lease runs out (24 hours on Hetzner Cloud) and then loses it.
Kubelet, etcd and SSH stop at once. Nodes that were created together also upgrade together, so a whole control plane can
go within minutes.

Put the DHCP servers in `dhcpServerCIDRs`. On a Hetzner Cloud network that is the gateway, the first address of the
network's range:

```yaml
hostNetworkPolicy:
  enabled: true
  dhcpServerCIDRs:
    - 10.0.0.1    # gateway of 10.0.0.0/16
```

ClusterAid doesn't set this value, so add it yourself. To test it, restart `systemd-networkd` on one node and look for
`DHCPv4 address ... acquired` in its journal within seconds. Without the rule, Hubble shows the replies as
`POLICY_DENIED`, from port 67 of the DHCP server to UDP port 68 of the node.

## See also

- [The policy template](../../argocd-helm-charts/cilium/templates/host-firewall-policy.yaml)
- [Host firewall in the Cilium docs](https://docs.cilium.io/en/stable/security/host-firewall/)
- [Bare metal](../hosting/bare-metal.md) and [cloud providers](../hosting/cloud-providers.md)
