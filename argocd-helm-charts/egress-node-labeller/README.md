# Egress node labeller

Puts the label `kubeaid.io/egress-gateway` on the one node that holds a given Hetzner Cloud Floating IP, and removes it
from the others. Use it when outgoing traffic must leave the cluster from that address.

A `CiliumEgressGatewayPolicy` finds its gateway node by label, and Cilium doesn't follow a Floating IP that moves.
[`hcloud-fip-controller`](../hcloud-fip-controller/README.md) moves the address to another node when one fails, and this
chart moves the label after it.

It runs Obmondo's [egress-node-labeller](https://github.com/Obmondo/dockerfiles/tree/main/egress-node-labeller).

## Install

Add the Application as described in [Applications](../Readme.md). ClusterAid doesn't install it. Use the namespace
`kube-system`, because ClusterAid keeps the Secret `cloud-credentials` with the Hetzner Cloud API token there.

The nodes need the provider ID that [`ccm-hetzner`](../ccm-hetzner/README.md) sets, and the Floating IP must be in the
same Hetzner Cloud project.

## Configuration

```yaml
floatingIPName: <name-of-the-floating-ip>
```

| Key | Default | Meaning |
|---|---|---|
| `floatingIPName` | none | Name of the Floating IP to follow. Required. |
| `cloudCredentialsSecretName` | `cloud-credentials` | Secret with the API token. |
| `cloudCredentialsSecretKey` | `hcloud` | Key of the token in that Secret. |
| `cronInterval` | `30s` | How often it checks. After a failover, the label can be late by this much. |

The label has an empty value, so select it like this:

```yaml
egressGateway:
  nodeSelector:
    matchLabels:
      kubeaid.io/egress-gateway: ""
```

See the [Cilium documentation](https://docs.cilium.io/en/stable/network/egress-gateway/egress-gateway/) for the rest of
the policy.

## Check it works

```sh
kubectl get nodes -l kubeaid.io/egress-gateway
```
