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

The policy doesn't cover NodePort Services. Cilium sends their traffic to the pods
[before the host firewall sees it](https://github.com/cilium/cilium/issues/12781), so a NodePort stays open to everyone
who can reach the node. For anything that shouldn't be public, use a ClusterIP Service behind Traefik.

## On a ClusterAid cluster

`clusteraid cluster bootstrap` offers this as its last step on Hetzner bare metal and hybrid clusters. `cluster.lockdown`
in `general.yaml` decides: `true` applies it, `false` skips it, and without a value it asks.

> [!CAUTION]
> On a hybrid cluster, set `cluster.lockdown: false` and [turn it on by hand](#turn-it-on-by-hand). The policy needs the
> [private network](#hybrid-clusters) first. Without it, the load balancer can't reach the API server, and the nodes
> lose the API.

On bare metal it does two things:

1. It applies the policy to the cluster directly, with the public address of every server in `apiserverSourceCIDRs`.
   If the servers use the vSwitch, also set [`privateCIDRs`](#nodes-on-a-private-l2-vswitch) in the pull request.
2. It opens a branch `enable-host-firewall-<cluster>` in kubeaid-config that sets `hostNetworkPolicy.enabled: true`.

Merge that pull request, so that Argo CD manages the policy from then on.

A later `clusteraid cluster bootstrap` writes `values-cilium.yaml` again from `general.yaml`, with the policy off, and
offers the lockdown again at its end. Accept it, add your values under `hostNetworkPolicy` to its pull request, merge
that, and sync `cilium`. Until then the policy runs without your values, such as `privateCIDRs`. While Git says
`enabled: false`, a sync with **Prune** on deletes the policy.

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
> - `privateCIDRs` is set if the nodes share [a private network](#nodes-on-a-private-l2-vswitch), and always on a
>   [hybrid cluster](#hybrid-clusters).
> - You can log in on the [server's console](#if-ssh-is-closed-too) of a control-plane node.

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

   On a hybrid cluster, add the values from [Hybrid clusters](#hybrid-clusters). An IPv4 address without a mask counts
   as `/32`. Write IPv6 addresses with their mask, for example `2001:db8::1/128`.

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

### If SSH is closed too

Prepare this before you turn the policy on, because the console needs a password and the servers only have SSH keys:

1. Set a long root password on a control-plane node with `passwd`. SSH must not accept it: if
   `sshd -T | grep passwordauthentication` says `yes`, set `PasswordAuthentication no` in the SSH server's configuration
   first.
2. Try the login on the console. On Hetzner Cloud it's in the Cloud Console. For a dedicated server, order a
   [KVM Console](https://docs.hetzner.com/robot/dedicated-server/maintenance/kvm-console/) in Robot.

If you're locked out, log in there and delete the policy. The command talks to the API server on the node itself, which
the policy doesn't block:

```sh
kubectl --kubeconfig /etc/kubernetes/admin.conf --server https://127.0.0.1:6443 --tls-server-name kubernetes \
  delete ciliumclusterwidenetworkpolicy kubeaid-host-firewall
```

If the API server doesn't answer there either, etcd can't reach the other control-plane nodes. Run this on the console
of every control-plane node, so that Cilium only reports what it would drop. Then delete the policy:

```sh
agent=$(crictl ps --name cilium-agent -q)
id=$(crictl exec "$agent" cilium-dbg endpoint list -o jsonpath='{[?(@.status.identity.id==1)].id}')
crictl exec "$agent" cilium-dbg endpoint config "$id" PolicyAuditMode=Enabled
```

It takes a few seconds, and lasts until the Cilium pod restarts.

## Hybrid clusters

The control plane runs on Hetzner Cloud, behind a load balancer that reaches the API servers from its private address.
Cilium counts that address as outside the cluster. The cloud servers also get their addresses by DHCP. So set both lists
before you turn the policy on:

```yaml
hostNetworkPolicy:
  enabled: true
  privateCIDRs:
    - 10.0.0.0/16    # the whole Hetzner network, with the load balancer and the vSwitch subnet
  dhcpServerCIDRs:
    - 10.0.0.1       # the private network's gateway
    - 172.31.1.1     # the public interface's gateway
```

The network's range is `cloud.hetzner.hcloud.hetznerNetwork.cidr` in `general.yaml`. To see the DHCP servers a cloud
server really uses, run `journalctl -u systemd-networkd | grep 'acquired from'` on it.

After the sync, `hcloud load-balancer list` must still say `healthy` for every load balancer of the cluster.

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

If the server has a public address too, add the DHCP server of that interface, as for
[hybrid clusters](#hybrid-clusters).

ClusterAid doesn't set this value, so add it yourself. To test it, restart `systemd-networkd` on one node and look for
`DHCPv4 address ... acquired` in its journal within seconds. Without the rule, Hubble shows the replies as
`POLICY_DENIED`, from port 67 of the DHCP server to UDP port 68 of the node.

## See also

- [The policy template](../../argocd-helm-charts/cilium/templates/host-firewall-policy.yaml)
- [Host firewall in the Cilium docs](https://docs.cilium.io/en/stable/security/host-firewall/)
- [Bare metal](../hosting/bare-metal.md) and [cloud providers](../hosting/cloud-providers.md)
