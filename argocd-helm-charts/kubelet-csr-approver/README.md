# Kubelet CSR Approver

[kubelet-csr-approver](https://github.com/postfinance/kubelet-csr-approver) approves the certificate requests that
kubelets make for their serving certificates, if the addresses in the request belong to your nodes.

Cluster API's Hetzner provider (CAPH) has an approver of its own, but it denies requests that contain an address it
doesn't know. That includes the private vSwitch address of a bare-metal server
([CAPH #2095](https://github.com/syself/cluster-api-provider-hetzner/issues/2095)). So KubeAid adds this chart on
clusters with bare-metal servers.

CAPH's approver keeps running next to it. Whichever sees a request first decides, and the other one leaves it alone. If
CAPH was first and denied it, the kubelet asks again.

## Install

ClusterAid installs it in `kube-system` on Hetzner bare-metal and hybrid clusters. Cluster API already runs it during
the bootstrap, because nodes need it before Argo CD exists.

## Configuration

Every address in a request must be in `providerIpPrefixes`. A kubelet lists all addresses of its node, so you need both
the private network and the public address of each server. ClusterAid writes this list:

```yaml
kubelet-csr-approver:
  providerIpPrefixes: "10.0.0.0/16,198.51.100.10/32,198.51.100.11/32"
```

> [!WARNING]
> Write the list on one line, with commas and no spaces. The controller crashes at the start if there is a space.

List each public address as a `/32`. A whole provider range would also approve requests from other people's servers.

Add the address of a new server before it joins.

## Troubleshooting

If `kubectl logs`, `exec` or `port-forward` fails with `Unauthorized` or a TLS error for pods on one node, that node has
no serving certificate. Look for denied or pending requests:

```sh
kubectl get csr
kubectl get csr <name> -o jsonpath='{.status.conditions[*].message}'
kubectl -n kube-system logs -l app.kubernetes.io/name=kubelet-csr-approver
```

- `One of the SAN IP addresses, X, is not part of the allowed IP Prefixes/Subnets, denying the CSR`: the address X is
  missing from `providerIpPrefixes`.
- `Validation by cluster-api-provider-hetzner failed`: CAPH's approver was first. Look for a newer request from the same
  node, which this chart may have approved.
