# Bare-metal node names

`BareMetalNodeLabelsMissingOrMismatch` warns when a Hetzner bare-metal node doesn't have a fixed host name of the form
`bm-<name>-<7 digits>`, for example `bm-worker-1234567`.

Cluster API can treat a node with a random name, such as `node-a3f9d2`, as disposable and replace it. The node then comes
back under another name, and the PersistentVolumeClaims tied to the old name can't attach. The alert shows this while you
are still setting up the cluster.

## Turn it on

It is off by default. In the cluster's vars file:

```jsonnet
addMixins+: {
  'constant-node-name': true,
},
```

Use it on Hetzner clusters only. Everything that isn't a Hetzner Cloud server counts as bare metal, so on other providers
it fires for every node.

## How it works

```promql
absent(kube_node_labels)
  or
(
  kube_node_labels{label_beta_kubernetes_io_instance_type!~"^(cax|cx|cpx|ccx).*"}
    unless
  kube_node_labels{label_kubernetes_io_hostname=~"^bm-.*-[0-9]{7}$"}
)
```

After 10 minutes it fires, with severity `warning`, when either of these is true:

- There are no `kube_node_labels` metrics at all, so the names can't be checked.
- A node's instance type isn't a Hetzner Cloud one (`cax`, `cx`, `cpx`, `ccx`) and its host name doesn't match the
  pattern.

The metric comes from kube-state-metrics, which only exports the node labels it is told to. The build passes it this flag:

```text
--metric-labels-allowlist=nodes=[beta.kubernetes.io/instance-type,kubernetes.io/hostname]
```

The rule is in [`mixin.libsonnet`](mixin.libsonnet) and its test in
[`bare_metal_node_labels_missing_or_mismatch_test.yaml`](bare_metal_node_labels_missing_or_mismatch_test.yaml).
