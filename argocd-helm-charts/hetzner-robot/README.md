# Hetzner failover IP

Moves a Hetzner [failover IP](https://docs.hetzner.com/robot/dedicated-server/ip/failover/) to a healthy control-plane
server when the current one fails. Use it on Hetzner bare metal when the failover IP is the address of the Kubernetes API
server.

It runs Obmondo's [failover script](https://github.com/Obmondo/dockerfiles/tree/main/hetzner-failover-script) on a
control-plane node.

## Install

ClusterAid installs it in `kube-system` when the control plane is on bare metal and its endpoint is a failover IP. It
writes `failoverIP`.

If you install it yourself, order the failover IP in Robot first and route it to one of the control-plane servers. The
chart needs the Secret `cloud-credentials` in its namespace, with these keys:

- `robot-user` and `robot-password`: the Robot web service user
- `hcloud`: a Hetzner Cloud API token

[Hetzner credentials](../cluster-api-operator/docs/hetzner.md#api-credentials) shows where to get them and how to seal
them. Use the namespace of this chart instead of `capi-cluster`.

## Configuration

```yaml
failoverIP: 192.0.2.10
```

| Key | Default | Meaning |
|---|---|---|
| `failoverIP` | none | The failover IP. Required. |
| `cloudCredentialsSecretName` | `cloud-credentials` | Secret with the credentials. |
| `cronTimeInterval` | `5m` | How often it checks. The API server can be unreachable for this long after a failure. |

## Check it works

```sh
kubectl -n kube-system logs deploy/hetzner-robot-failover
```

In Robot, the failover IP should point to the control-plane server you expect.
