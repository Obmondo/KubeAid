# Kubescape Operator

![Version: 1.43.0](https://img.shields.io/badge/Version-1.43.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: 1.43.0](https://img.shields.io/badge/AppVersion-1.43.0-informational?style=flat-square)

[Kubescape operator documentation](https://kubescape.io/docs/install-operator/)

## Install

> **Warning:** We only support installing this chart using Helm or ArgoCD.
Using alternative installation methods, such as Kustomize, Helmfile or using custom scripts, may lead to unexpected behavior and issues.
We cannot guarantee compatibility or provide support for deployments that are installed using methods other than Helm or ArgoCD.

When installing with ArgoCD or another GitOps controller that continuously re-renders Helm charts, set `certificates.strategy=initContainer` so the admission and storage certificates are generated and patched at runtime instead of during template rendering.

> **Migrating from `strategy: hook`:** The `hook` strategy was removed in favour of `initContainer`. Update your values from `certificates.strategy: hook` to `certificates.strategy: initContainer`.

Run the install command:

```
helm repo add kubescape https://kubescape.github.io/helm-charts/ ; helm repo update ; helm upgrade --install kubescape kubescape/kubescape-operator -n kubescape --create-namespace --set clusterName=`kubectl config current-context`
```

Verify that the installation was successful:

```shell
$ kubectl get pods -n kubescape
kubescape     kubescape-548d6b4577-qshb5                          1/1     Running   0               60m
kubescape     kubevuln-6779c9d74b-wfgqf                           1/1     Running   0               60m
kubescape     operator-5d745b5b84-ts7zq                           1/1     Running   0               60m
kubescape     storage-59567854fd-hg8n8                            1/1     Running   0               60m
```

## Live namespace filters

Set `namespaceFilters.enabled: true` to edit scanning and monitoring namespaces
through one ConfigMap without restarting components after each filter edit.
Leave `namespaceFilters.existingConfigMap` empty for chart-managed filters, or
reference a separately named ConfigMap in `ksNamespace` for external ownership.
See [configuration, recovery, and ownership migration](../../docs/features/live-namespace-filters.md).

## Offline daily reports

Setting `capabilities.kubescapeOffline: enable` forces
`KS_SKIP_UPDATE_CHECK="true"` on the Operator container, overriding entries with
that name in `operator.env`. This suppresses the Operator's daily report to
`version-check.ks-services.co`. Operator v0.2.181 includes
[kubescape/operator#421](https://github.com/kubescape/operator/pull/421);
the chart defaults to the newer compatible v0.2.188 release. If overriding the
image, use v0.2.181 or a later release containing that fix. Older images do not
honor this setting for daily reports.

Online installations retain their existing reporting behavior. To opt out
explicitly online, set `KS_SKIP_UPDATE_CHECK=true` through `operator.env`.
`kubescape.skipUpdateCheck` remains scoped to the Kubescape scanner.

See the [published-image validation](../../docs/features/operator-daily-reports-validation.md)
for a reproducible check of offline suppression and online reporting.

## SBOM export to Dependency-Track

With `capabilities.sbomExport: enable`, the Operator sends the SBOM of every
running image, as node-agent generated it (`capabilities.nodeSbomGeneration`),
to [Dependency-Track](https://dependencytrack.org): one project per image and
namespace, under collection projects for the cluster and each namespace. It
needs neither kubevuln nor registry access. Create a Secret with the API key in
`ksNamespace` first; the chart only mounts it:

```sh
kubectl -n kubescape create secret generic dependency-track --from-literal=apiKey=<API key>
helm upgrade --install kubescape kubescape/kubescape-operator -n kubescape \
  --set capabilities.sbomExport=enable \
  --set sbomExport.dependencyTrack.url=https://dtrack.example.com \
  --set sbomExport.dependencyTrack.apiKeySecret.name=dependency-track
```

By default each image goes to `<cluster>/<namespace>/<repository>:<tag>`. The layout is
configurable in `sbomExport.dependencyTrack`, and a namespace can send its images under
projects that already exist with annotations, for example:

```yaml
metadata:
  annotations:
    kubescape.io/dtrack-parent: "Payments Team:current"   # name:version or a project UUID
    kubescape.io/dtrack-parent-create: "false"            # it exists; never create or change it
    kubescape.io/dtrack-project-name: "{{ .Repository }}"
```

The export needs an Operator image with the `sbomExport` capability, added in
[kubescape/operator#492](https://github.com/kubescape/operator/pull/492); an older Operator
ignores these settings.

Converting an SBOM takes the Operator about nine times the SBOM's size in memory, one image at a
time. SBOMs above `sbomExport.maxSBOMSize` (10 MiB) are skipped, and node-agent keeps SBOMs only up
to `kubevuln.config.maxSBOMSize` (20 MiB). To export bigger SBOMs, raise `sbomExport.maxSBOMSize`,
above 20 MiB also `kubevuln.config.maxSBOMSize`, and keep `operator.resources.limits.memory` at
nine times `sbomExport.maxSBOMSize` plus 64Mi or more: the default 300Mi covers 20 MiB, 32 MiB
needs 352Mi, for example 512Mi. `GOMEMLIMIT` follows the limit. The chart warns in the
`ks-capabilities` ConfigMap when the limit is lower.

With network policies on, the Operator may reach the port of `sbomExport.dependencyTrack.url`. If
Dependency-Track runs in the cluster behind a Service whose `targetPort` differs from its port, add
the `targetPort` to `sbomExport.dependencyTrack.egressPorts`. The rule allows any destination on
these ports, because a network policy cannot name Dependency-Track's host; to limit it, set
`sbomExport.dependencyTrack.egressTo` to the policy peers of Dependency-Track, for example:

```yaml
sbomExport:
  dependencyTrack:
    url: http://dtrack-apiserver.dtrack.svc
    egressPorts: [8080]
    egressTo:
      - namespaceSelector:
          matchLabels:
            kubernetes.io/metadata.name: dtrack
        podSelector:
          matchLabels:
            app: dtrack-apiserver
```

The layout rules, the resync and the permissions the API key needs are described in
[the Operator doc](https://github.com/kubescape/operator/blob/main/docs/features/sbom-export.md).

## MCP endpoint for AI agents

Set `storage.mcp.enabled: true` to let AI agents in the cluster (for example [Kagent](https://kagent.dev)) read Kubescape's results over [MCP](https://modelcontextprotocol.io). Storage serves read-only tools at

```
POST /apis/spdx.softwarecomposition.kubescape.io/v1beta1/namespaces/<namespace>/mcpservers/default/mcp
```

The call goes through kube-apiserver with the agent's own token, and storage checks every read against the agent's RBAC, so an agent sees only what it may `get` or `list`. The chart creates two ClusterRoles to bind per namespace:

- `kubescape-mcp-reader`: call the endpoint, read vulnerability manifests, configuration scans and their summaries
- `kubescape-mcp-runtime-reader`: read container profiles, the network policies generated from them, and SBOMs (what containers run and connect to, and every package in an image)

The tools depend on the storage version. The chart's default (v0.0.451) serves the vulnerability tools (`list_vulnerability_manifests`, `list_vulnerabilities_in_manifest` and `list_vulnerability_matches_for_cve`), the SBOM tools (`list_sboms` and `list_sbom_packages`), the configuration-scan tools (`list_configuration_security_scan_manifests`, `get_configuration_security_scan_manifest`, `list_configuration_security_scan_summaries` and `failing_resources_by_control`), the container-profile tools (`list_container_profiles` and `get_container_profile`) and the generated network policy tools (`list_generated_network_policies` and `get_generated_network_policy`). Storage v0.0.382 served only the vulnerability and SBOM tools. The two roles cover all of them, so the RoleBindings stay the same across storage versions.

Image-level vulnerability manifests and SBOMs are stored in the Kubescape namespace, workload scans in the workload's namespace. For an agent with the ServiceAccount `kagent/agent`:

```
kubectl -n kagent create rolebinding kubescape-mcp --clusterrole=kubescape-mcp-reader --serviceaccount=kagent:agent
kubectl -n kubescape create rolebinding kubescape-mcp --clusterrole=kubescape-mcp-reader --serviceaccount=kagent:agent
```

From storage v0.0.391, each tool call runs for at most `storage.mcp.callTimeout` (default 20s) and returns at most `storage.mcp.maxResponseBytes` (default 256 KiB); above that the agent gets a `TIMEOUT` or `RESPONSE_TOO_LARGE` tool error telling it to page or filter. From storage v0.0.398, MCP calls also have their own admission limit, so they never take the capacity storage keeps for writes: `storage.mcp.maxRunning` calls at once (default 1), `storage.mcp.maxWaiting` more waiting for a slot (default 10), each for at most `storage.mcp.maxWait` (default 30s); a call beyond that gets HTTP 429 with `Retry-After`. How to call the endpoint, the tools and their arguments, the errors and the audit log: [MCP endpoint](https://github.com/kubescape/storage/blob/main/docs/features/mcp-endpoint.md) in the storage repository.

## Network policies

> **Warning:** NetworkPolicies are now created by default (`global.networkPolicy.enabled: true`). They
only restrict **ingress** to the Kubescape pods, to the traffic between Kubescape's own components plus
kube-apiserver and Prometheus. Egress stays open unless `global.networkPolicy.createEgressRules` is set.
If a tool outside the chart calls a Kubescape pod directly, add your own NetworkPolicy for it or set
`global.networkPolicy.enabled=false`. See [Network policies](https://github.com/kubescape/helm-charts/blob/main/docs/features/network-policies.md)
for the exact rules and the opt-in egress rules.

## Upgrade

`helm upgrade` updates everything in the chart **except** the CRDs under `crds/`. Helm installs those
once, on first install, and [never touches them again](https://helm.sh/docs/chart_best_practices/custom_resource_definitions/).
So when a release changes a CRD schema, the cluster keeps the old one: the API server rejects fields it
does not know about under a strict apply, and silently prunes them otherwise.

If a release notes a CRD change, apply the chart's CRDs yourself before upgrading:

```shell
helm repo update
helm pull kubescape/kubescape-operator --untar --untardir /tmp
kubectl apply --server-side --force-conflicts -f /tmp/kubescape-operator/crds/
```

Then run the usual `helm upgrade`. Applying the CRDs is safe to repeat and does not touch existing
custom resources.

> **`capabilities.riskAcceptance`:** the `SecurityException` and `ClusterSecurityException` schemas
grew per-vulnerability `expiresAt`, `actionStatement`, `response`, `subcomponents`, and the `affected`
status. Clusters that installed the chart before that change need the apply above, otherwise those
fields are pruned or rejected.

The CRDs under `templates/` (the node-agent sensing CRDs, `seccompprofiles`, and
SandboxPolicy CRDs) are managed by Helm and do upgrade with the release.

### Keeping your settings (`--reuse-values` is rejected)

`helm upgrade --reuse-values` keeps the previous chart's defaults, including its image tags, so the chart
refuses to render with it when upgrading to a new app version. Use `--reset-then-reuse-values` (Helm 3.14 or
later), which keeps only the values you set yourself. With an older Helm:

```shell
helm get values kubescape -n kubescape -o yaml > my-values.yaml
helm upgrade kubescape kubescape/kubescape-operator -n kubescape -f my-values.yaml
```

### Changing the fence object (exec restart fence)

The [exec restart fence runbook](../../docs/features/exec-restart-fence.md)
puts install, checks, upgrade, uninstall, break-glass and bringing a node
back in order.

The fence protects Strict pods that node-agent has already bound to their
policy. It does not cover a new pod before that binding. An exec in roughly
the pod's first second is not checked, and every exec after that is denied,
allowed ones included, until the policy is bound (`BindingPending`). See "What
the fence does not cover" in section 3 of the runbook.

This applies only with `nodeAgent.sandboxPolicy.fenceRetirement.enabled`, that
is when the chart turns node-agent's exec restart fence on (every image from
v0.3.395 carries it for amd64 and arm64, dormant otherwise). Each node's fence graph
is created once per boot from the fence object (a BPF ELF) embedded in the
node-agent image, and a node-agent whose embedded object differs cannot adopt a
graph created by another object (IG refuses it, `unadoptable-graph`) or replace
an armed one. There is no side-by-side migration. So when an upgrade changes the
fence object, from the moment the old node-agent stops on a node (the
DaemonSet's rolling update), that node's fence stays armed with no owner: every
exec in a Strict pod there is denied (EPERM), a restarted container of such a
pod cannot exec its entrypoint and crash-loops, and exec policies report Ready False `ExecFenceOrphaned`, until
the node reboots or is replaced. A new image does not always change the object;
an image change with the same object needs nothing.

The chart guards this. `fenceObjectSHA256` (required) is a map from node
architecture (`amd64`, `arm64`; each key optional, at least one) to that
architecture's object digest; each entry is stored in the ConfigMap
`<release>-fence-release` (`fenceObjectSHA256.<arch>`). An upgrade that changes
an architecture's digest (or the first upgrade of a release whose ConfigMap has
none stored for it) fails to render unless
`nodeAgent.sandboxPolicy.fenceRetirement.acknowledgeNodeCycling.<arch>` is set to
the new digest. An acknowledgement of an earlier change therefore never approves
a later one, and acknowledging one architecture never approves another. The
node roll below then covers only that architecture's nodes. Removing a stored
architecture's entry is guarded too: it renders only when
`acknowledgeNodeCycling.<arch>` names the removed digest: node-agent on those
nodes keeps its fence but reports `Degraded` `ExecFenceObjectMismatch`, and the
chart no longer guards a change of that architecture's fence object, so a later
unguarded change would deny Strict exec there until those nodes reboot. Set an entry for each
architecture your nodes run.

Limits of the guard:

- The chart cannot read the digest from the image: `fenceObjectSHA256` is a
  declaration. A wrong value defeats the guard, but node-agent compares its own
  architecture's entry with the object it embeds at start and reports Degraded `ExecFenceObjectMismatch`,
  which also covers Argo CD and `helm rollback`.
- It reads the live ConfigMap with Helm's `lookup`, which returns nothing under
  `helm template`, `helm install`/`upgrade --dry-run` (client side) and tools
  that render with `helm template`, such as Argo CD. There the guard always
  passes. `helm upgrade --dry-run=server` runs it.
- `helm rollback` re-applies a stored manifest without rendering, so it is not
  guarded: a rollback across an object change needs the same node roll.
- It only knows the digest stored by a release that had
  `fenceRetirement.enabled`. Turning it on for a cluster whose nodes still
  hold a graph from an earlier fence build is not checked against that
  build's object.

To find a digest: it is the `sha256sum` of
`gadgets/enforce_exec/restartfence/bpf/fence_<arch>.elf` in the inspektor-gadget
module version that the node-agent image's `go.mod` pins (the
`kubescape/inspektor-gadget` replace), and the `objectSHA256` that node-agent
logs with its provisioning outcome and writes into this boot's record
`/run/kubescape/fence-enrollment-v1/enrollment-<boot_id>.json`. Compare it on
one test node per architecture before a fleet rollout. For node-agent v0.3.395
it is `6609d8ecb3d47049b948e7ee121e4091922662ad7a63656973429d07b7d9db89` on amd64 and
`e3465ef20fe684f42450da1937646c89eb17d0d762d31f1dc844199ac37811ce` on arm64.

**Node-group roll procedure** for an upgrade that changes the fence object:

1. Get the new digest of each architecture (above) and compare it with the
   stored one:
   `kubectl get configmap -n <release-namespace> <release>-fence-release -o jsonpath='{.data.fenceObjectSHA256\.amd64}'`
   (and `\.arm64`). Architectures whose digest is equal need nothing.
2. Plan capacity to replace (or reboot) every node that runs node-agent, and
   tell the owners of Strict workloads: between step 3 reaching a node and that
   node's reboot or replacement, exec in their pods is denied there.
3. Upgrade with the changed architecture's digest and its acknowledgement set
   to the new digest, for example:
   `--set nodeAgent.sandboxPolicy.fenceRetirement.fenceObjectSHA256.amd64=<new> --set nodeAgent.sandboxPolicy.fenceRetirement.acknowledgeNodeCycling.amd64=<new>`.
4. Right away, roll every node group: replace the nodes (for example a managed
   node group update, or a new node group, then cordon, drain and delete the old
   nodes), or drain and reboot each node. A reboot clears the bpffs pins and the
   `/run` record, and the new node-agent provisions a graph from the new object.
5. Check each node: its exec-policy `SandboxPolicyNodeStatus` no longer reports
   `ExecFenceOrphaned`, and node-agent logged the provisioning outcome `created`
   (or `no-op`) with the new `objectSHA256`.

Leaving `acknowledgeNodeCycling` set afterwards is harmless: it matches only that
digest.

### SandboxPolicy CRD lifecycle and existing-install adoption

The four SandboxPolicy definitions live in `templates/sandbox-policy-crds/`:
`sandboxpolicies.kubescape.io`, `clustersandboxpolicies.kubescape.io`,
`sandboxpolicyclasses.kubescape.io`, and `sandboxpolicynodestatuses.kubescape.io`.
They are native Kubernetes API-server CRDs backed by etcd, not APIs served by
the aggregated storage server. They render unconditionally, independently of
`storage.enabled`, node-agent enablement and host sensors. Installing the APIs
does not enable enforcement.
Because these are templates, `--skip-crds` does not skip them. The release needs
cluster-level permission to create/update these CRD definitions; external CRD
management must be coordinated with Helm ownership rather than relying on that flag.

Each rendered definition includes `helm.sh/resource-policy: keep`. Helm is asked
to retain the CRD when a release operation would delete it, including uninstall,
avoiding the deletion of its custom resources through deletion of the definition.
This does not prevent direct deletion or garbage collection of individual
policies, protect against administrator deletion, or keep enforcement running
after its agent stops. Retained resources outlive an uninstalled release; reinstalling under a
different release identity requires deliberate ownership reconciliation.

These CRDs are cluster-scoped definitions, even when their custom resources are
namespaced. Only one Helm release can own these four fixed names in a cluster.
The ownership namespace below is the **release namespace**, not a namespace on
the CRD itself. Do not adopt a definition belonging to another release or
controller simply to make an upgrade pass.

For installations that previously obtained these definitions from `crds/`, the
first upgrade to the templated version may require explicit metadata adoption:

1. Inventory and back up the existing definitions and their custom resources
   with an unstructured tool such as `kubectl`. Inspect each existing definition's
   `app.kubernetes.io/managed-by` label and `meta.helm.sh/release-name` /
   `meta.helm.sh/release-namespace` annotations, and confirm the intended release
   with `helm list --all-namespaces`. Stop if ownership belongs elsewhere.
2. Review the [alpha API migration guide](https://github.com/kubescape/storage/blob/main/docs/features/sandbox-policy-api.md#composition-and-migration).
   The revised schema replaces object-valued `file.default` with
   `file.defaultByAccess`, requires explicit cluster namespace selectors, and
   separates hook primitives. A schema upgrade does not convert stored objects.
   Coordinate schema/data migration or controlled recreation before deploying
   new typed consumers; the old schema can prune new fields. Do not blindly
   delete policies or apply the new representation against the old schema.
3. For definitions confirmed unowned (or already matching the intended owner),
   deliberately set the metadata expected by Helm. Substitute the **actual**
   existing release name and namespace. These commands do not use `--overwrite`;
   stop and investigate any conflicting ownership rather than force takeover:

   ```shell
   (
   set -e
   RELEASE=kubescape
   RELEASE_NAMESPACE=kubescape
   for crd in sandboxpolicies.kubescape.io clustersandboxpolicies.kubescape.io \
     sandboxpolicyclasses.kubescape.io sandboxpolicynodestatuses.kubescape.io; do
     existing=$(kubectl get crd "$crd" --ignore-not-found -o name)
     [ -n "$existing" ] || continue # Helm creates definitions not yet installed.
     kubectl label crd "$crd" app.kubernetes.io/managed-by=Helm
     kubectl annotate crd "$crd" \
       meta.helm.sh/release-name="$RELEASE" \
       meta.helm.sh/release-namespace="$RELEASE_NAMESPACE"
   done
   )
   ```

4. Perform the reviewed Helm upgrade using the same release identity and values.
   The four definitions, including their retention annotations, then enter the
   release manifest. Verify the installed schemas and existing policies before
   enabling or updating enforcement. Render/lint checks alone do not prove a
   successful live adoption or data migration.

Subsequent upgrades manage the schemas through Helm. `keep` prevents deletion,
not incompatible schema updates or data conversion; review rollback compatibility
as well. After uninstall, retained definitions still carry ownership metadata:
do not assume a new release name or another namespace can adopt them automatically.
Retention depends on Helm honoring `keep` in the stored release manifest; verify
upgrade/uninstall behavior with the Helm version used for your deployment. Local
template tests are not a live retention or reinstall proof.

> **Operator `v0.2.240` and later (the default `operator.image.tag` is `v0.2.307`):**
> - The admission controller reads the `includeClusterObjects: "false"` opt-out from the
>   `RuntimeRuleAlertBinding`, not from the admitted object (kubescape/operator#494). A cluster-scoped
>   object that carried the label to skip its rules is evaluated again after the upgrade. To keep
>   cluster-scoped objects out, put the label on the binding instead, or, while
>   `operator.rulesUpdateConfig.enabled` is `true`, set `operator.rulesUpdateConfig.excludeClusterObjects: true`.
> - On start, the operator applies the scheduler `podLabels` and `podAnnotations` to existing recurring
>   scan CronJobs, but it keeps keys the template no longer sets, because it cannot tell them apart from
>   keys it added per schedule. If you remove a key from `podLabels` or `podAnnotations` (for example
>   `sidecar.istio.io/inject`), remove it from the existing schedule CronJobs yourself; new schedules
>   follow the current values.

## NRI start gate: containerd drop-in

With `nodeAgent.sandboxPolicy.startGate.exemptionAnnotation` set, the chart renders ConfigMap `<nodeAgent.name>-containerd-nri-validator` in `ksNamespace`. Its key `kubescape-start-gate.toml` holds the containerd NRI default validator settings for the start gate, taken from the same value as node-agent's `sandboxPolicyStartGateExemptionAnnotation`:

```toml
[plugins.'io.containerd.nri.v1.nri'.default_validator]
  enable = true
  required_plugins = ["10-kubescape-start-gate"]
  tolerate_missing_plugins_annotation = "<exemptionAnnotation>"
```

The chart writes nothing to the nodes. Node provisioning installs the file on every node, makes containerd's main config import it, and restarts containerd:

```shell
kubectl -n kubescape get configmap node-agent-containerd-nri-validator \
  -o jsonpath='{.data.kubescape-start-gate\.toml}' > kubescape-start-gate.toml
# on each node, for example:
#   install it as /etc/containerd/conf.d/kubescape-start-gate.toml
#   add imports = ["/etc/containerd/conf.d/*.toml"] to /etc/containerd/config.toml
#   systemctl restart containerd
```

**Order.** A node with the drop-in but no registered `10-kubescape-start-gate` plugin refuses every container that lacks the annotation. Install and remove it in this order, or pod creation is locked out on every node that has it:

1. Install the drop-in only after the chart release that sets the key (with node-agent's self-exemption) is rolled out on every node, and after the bootstrap pods (CNI, kube-proxy, CoreDNS, CSI node plugins, and static pod manifests) carry the annotation too (see **Other pods** below), and after the pods of every plugin in `startGate.additionalRequiredPlugins` carry it as well. Otherwise they are refused on the node's next reboot: a required plugin whose own pod is refused never registers, and the node stays locked. If the root config already set another `tolerate_missing_plugins_annotation` key, first carry each old exemption over to the chart's key (see **Merging** below).
2. Before turning the gate off, turning off `nodeAgent.sandboxPolicy.enabled`, disabling the node-agent component, unsetting the key, downgrading node-agent to a release without the start gate, or uninstalling the chart, first remove the drop-in from every node and restart containerd.
3. Change the key in two steps: remove the drop-in and restart containerd, change the key and roll out, then install the new drop-in. In between, the old and the new keys do not match.

- **containerd version and source.** The drop-in needs containerd 2.2.0 or later: the built-in default validator, with `enable`, `required_plugins` and `tolerate_missing_plugins_annotation`, is in v2.2.0 and v2.2.10. The table path and option names were verified against v2.2.10 (`docs/NRI.md`, "Default Validator", and the vendored `containerd/nri` default validator), and the behaviour was tested on 2.3.4. Behaviour on other 2.2.x releases was not tested. The validator does nothing without `enable = true`.
- **Merging.** The drop-in merges into the root config, and all three of its settings override the root's. `required_plugins` **replaces** any list the root config sets; it is not added to it (containerd merges the `plugins` tree, a map, with mergo, which replaces a list nested in a map). If the root config, or another drop-in imported before this one, already requires other NRI plugins, installing this drop-in silently drops those requirements: list them in `nodeAgent.sandboxPolicy.startGate.additionalRequiredPlugins`, which the chart renders after `"10-kubescape-start-gate"`. Likewise, a drop-in imported after this one that sets `required_plugins` replaces this list. `tolerate_missing_plugins_annotation` is replaced the same way: if the root config already used another key, pods annotated only with that old key lose their exemption once the drop-in is installed. Before installing it, migrate every pod that carries the old key:
  1. **Copy.** Copy every annotation under the old key to the same form under the chart key, with the same value unchanged: bare `<old>` to `<key>`, `<old>/pod` to `<key>/pod`, and each `<old>/container.<name>` to `<key>/container.<name>`, in the workloads' pod templates and in the static pod manifests.
  2. **Reconcile.** Check the chart-key annotations a pod already has. One with no counterpart under the old key changes the result: a `<key>/container.<name>: "true"` admits that container even when `<old>/pod` is `"false"`, because the container form takes precedence over `/pod` and the bare key. Remove such an annotation, unless the pod is meant to gain that exemption (see **Other pods**).
  3. **Replace running pods.** When a container restarts, containerd reads the annotations the pod was created with, not its template's, and editing a running pod's annotations doesn't reach containerd. Roll out the changed workloads and recreate standalone pods (pods with no owning workload) with the chart-key annotations, so no running pod carries only the old key.

  containerd's precedence and values then stay identical, so no exemption is widened or narrowed. node-agent, kubescape storage and, in autoscaler mode, the operator are the exception: the chart sets `<key>/pod: "true"` on their pods and refuses every chart-key form in `nodeAgent.podAnnotations`, `storage.podAnnotations`, `operator.podAnnotations` and `additionalAnnotations`, so don't copy an old-key annotation to them; keep the old-key annotation and let the chart set the chart key. Keep the old-key annotations, on these pods and on every other pod, until the drop-in is installed on every node, including every node that can still join: until then the old validator applies, and it exempts only the old key. Remove them only after node provisioning installs and imports the drop-in on every new node before containerd first starts. `startGate.exemptionPolicy` still decides who may set them (see **Other pods**). Pick a chart key that none of the old key's forms overlap, and the reverse (neither key is the other's `/pod` or `/container.<name>` form): an old-key annotation that is also a chart-key form changes containerd's result, and on node-agent, storage and the operator it fails the render. Check the result with `containerd config dump`.
- **NRI must stay enabled.** The root config must not disable NRI (`[plugins.'io.containerd.nri.v1.nri'] disable = true`). The drop-in cannot undo that: pods would start ungated, and node-agent would report the gate `Unavailable`.
- **No `version` line.** containerd migrates a versionless drop-in to the root config's version (2 or 3; the table is the same in both). A drop-in that declares a higher version than the root config fails to load on containerd 2.3 ("drop-in config version 3 higher than root config version 2"), and containerd does not start.
- **When it refuses.** The validator checks each container when it is created. While node-agent's plugin (`10-kubescape-start-gate`) is not registered, containerd refuses every container whose pod lacks the annotation: on a fresh or rebooted node, and while node-agent is replaced. The pod shows `CreateContainerError` with "required plugin \"10-kubescape-start-gate\" not present".
- **Kubescape storage.** The chart exempts kubescape storage like node-agent: with the key set, its pod template carries `<key>/pod: "true"`, and storage's service account (`<ksNamespace>/<storage.name>`) is added to `startGate.exemptionPolicy.allowedServiceAccounts` automatically, so the admission policy admits it. node-agent waits for storage's API before it registers the gate, so on a node with the drop-in an unexempted storage pod would never start, and neither would the gate. Storage runs ungated, like CoreDNS and the other bootstrap pods; like every exempt pod, it tolerates all required plugins, `startGate.additionalRequiredPlugins` included. The render fails if `storage.podAnnotations` or `additionalAnnotations` sets `<key>`, `<key>/pod` or `<key>/container.<name>`. Renaming storage (`storage.name`) or node-agent (`nodeAgent.name`) on an upgrade while the key and the admission policy are installed can fail: Helm applies the renamed Deployment or DaemonSet before the updated policy, and the old policy denies the exemption for the new service account. Add `<ksNamespace>/<new name>` to `allowedServiceAccounts` in an earlier upgrade.
- **Autoscaler mode.** With `nodeAgent.autoscaler.enabled`, the operator creates node-agent's DaemonSets, so it must also start on nodes with the drop-in. The chart exempts it like storage: with the key set, its pod template carries `<key>/pod: "true"`, and the render fails if `operator.podAnnotations` or `additionalAnnotations` sets `<key>`, `<key>/pod` or `<key>/container.<name>`. Its service account (`<ksNamespace>/<operator.name>`) is added to `startGate.exemptionPolicy.allowedServiceAccounts` automatically whenever the operator is enabled, also outside autoscaler mode, so turning autoscaler mode on later takes one upgrade. If your values already set `<key>/pod` (or another chart-key form) in `operator.podAnnotations`, as earlier versions of this README advised, remove it in the same upgrade, or the render fails; keep any old-key annotation until the migration under **Merging** is done. An operator entry you added to `allowedServiceAccounts` can stay (duplicates are merged). Upgrading with the key set, in autoscaler mode, from a chart version whose policy does not allow the operator (released charts up to 1.42.0 render no policy, so they are not affected), or renaming `operator.name`, can fail the same way as a rename (see **Kubescape storage** above): add `<ksNamespace>/<operator.name>` to `allowedServiceAccounts` in an earlier upgrade.
- **How the annotation is read.** containerd reads `<key>/container.<name>`, then `<key>/pod`, then `<key>`. Only a true value (`strconv.ParseBool`) tolerates the missing plugin.
- **Other pods.** The chart sets `<key>/pod: "true"` on node-agent's own pod template. Add the same annotation to the other pods that must run before node-agent (CNI, kube-proxy, CoreDNS, CSI node plugins) and to the pods of each plugin in `startGate.additionalRequiredPlugins`. Annotate the owning workloads' pod templates (the DaemonSet or Deployment `spec.template.metadata.annotations`), not only the running pods, so pods created on new or replaced nodes carry it, and add it to the static pod manifests that node provisioning writes, so new nodes get it too. The required plugin applies to all of them. `startGate.exemptionPolicy` admits that annotation only on pods in `allowedNamespaces` or running as one of `allowedServiceAccounts` (and mirror pods): put those pods in an allowed namespace or service account, or extend the allow lists, or the annotation is denied.
- **Tested.** Checked on a kind node running containerd v2.3.4, not on 2.2 itself. The rendered file was imported by a version 2 root config and by a migrated one:
  - refused: a pod without the annotation, and a `false` value;
  - admitted: the `/pod`, bare-key and `/container.<name>` forms.

## NRI start gate: startup taint

Opt-in (`nodeAgent.sandboxPolicy.startGate.startupTaint.enabled`, off by default; needs `sandboxPolicy.enabled` and node-agent v0.3.426 or later, the chart's default image; it is meant for use with `startGate.enabled`). A `NoSchedule` taint keeps new pods off a node until its start gate is up. The chart writes nothing to the nodes: node provisioning puts the taint on each new node, for example:

- kubelet: `--register-with-taints=<key>=:NoSchedule`;
- k3s: `--node-taint <key>=:NoSchedule`;
- EKS managed node groups: a node group taint with effect `NO_SCHEDULE`;
- Karpenter: the taint under the NodePool's `startupTaints` (taints Karpenter expects another component to remove after the node starts).

The chart renders `sandboxPolicyStartGateStartupTaint` (the key) into node-agent's config and appends a matching `NoSchedule` toleration to node-agent's DaemonSets, after `nodeAgent.tolerations` (or `customScheduling.tolerations`), which are kept.

- **containerd 1.7.** Do not enable the gate or the taint on nodes running containerd 1.7; the gate needs containerd 2.0 or later. containerd 1.7 builds that link containerd/nri older than v0.7.0 (upstream 1.7.25 and earlier, and distribution builds such as Debian's `1.7.24~ds1`) keep the gate `Unavailable` (see `startGate.enabled` below), so the taint, if set, is never removed and those nodes take no new pods that lack a matching toleration. Upstream 1.7.26 and later link a newer NRI and can connect, but are untested and unsupported.
- **Removal.** With the start gate on (in a node-agent build with the gate, as the chart's default image is), node-agent removes the taint from its own Node only on the gate's first `Connected`, never on `Connecting`. While the gate is `Unavailable` the taint stays (fail closed), and node-agent reports each entry into `Unavailable` as an error with the taint key, the runtime and the last error. Once removed, it is not put back, also not on a reboot.
- **Kubescape storage runs ungated.** node-agent waits for kubescape's storage API before it starts the sandbox service (up to about 5 minutes, then it exits and restarts), so it neither connects the gate nor removes the taint (with the gate on or off) until the storage Deployment runs. The chart therefore gives storage's pod template the same `NoSchedule` toleration (appended after `storage.tolerations` or `customScheduling.tolerations`), so storage schedules on a tainted node, like the bootstrap pods (see the [containerd drop-in](#nri-start-gate-containerd-drop-in) section, which also exempts storage). Storage itself needs the CNI, the CSI node plugin for its volume, and the volume provisioner or CSI controller that dynamically provisions its PVC (for example local-path-provisioner on k3s, or the EBS CSI controller on EKS; storage's PVC typically uses `WaitForFirstConsumer` binding). Each of these must be schedulable while every node is tainted: it tolerates the taint, or runs on a node without it. With the [containerd drop-in](#nri-start-gate-containerd-drop-in), each also needs the exemption, like the other bootstrap pods (see **Other pods** there). A PVC that is already bound needs no provisioning, but on a CSI driver that attaches volumes, attaching it to another node still needs the CSI controller. kubescape's other Deployments do not tolerate it and schedule once node-agent has removed it, except in autoscaler mode (next bullet). If node-agent never connects because storage or one of these dependencies cannot start, see **Recovery** below.
- **Autoscaler mode** (`nodeAgent.autoscaler.enabled`). There the operator creates node-agent's DaemonSets from the template ConfigMap, so a node group that has no node-agent DaemonSet yet (a fresh install, a new node group) gets no node-agent, and no taint removal, until the operator runs. The chart therefore gives the operator's pod template the same `NoSchedule` toleration (appended after `operator.tolerations` or `customScheduling.tolerations`), so the operator schedules on a tainted node. With the [containerd drop-in](#nri-start-gate-containerd-drop-in), the chart also exempts it (see "Autoscaler mode" there, including the one upgrade case that needs the allow list first). If the operator cannot start, see **Recovery** below.
- **Recovery.** When node-agent cannot connect because a pod it depends on (storage, storage's CNI, CSI node plugin or volume provisioner, or the operator in autoscaler mode) cannot start, first find out why:
  - **Pending on the taint** (a scheduling event names the taint): prefer giving that pod the toleration or an untainted node. Removing the taint by hand (`kubectl taint node <node> <key>:NoSchedule-`) lets every pod schedule there before the gate connects; without the drop-in, nothing then holds their containers.
  - **Refused by the drop-in** (the pod is scheduled, but its containers fail with `CreateContainerError` naming the missing required plugin): removing the taint does not help. Either allow and apply the exemption (`<exemptionAnnotation>/pod: "true"` on the owning workload's pod template, with its namespace or service account in `startGate.exemptionPolicy`, allowed in an earlier upgrade; remove any `<exemptionAnnotation>/container.<name>: "false"`, which overrides `/pod`) and recreate the affected pods (a pod that was already refused does not gain the annotation), or remove the drop-in from those nodes and restart containerd.
- **What it holds.** The taint covers new scheduling only. A rebooted node keeps its bound pods, and the taint does not stop them from starting; the runtime's `required_plugins` (the [containerd drop-in](#nri-start-gate-containerd-drop-in)) refuses their containers until the gate registers.
- **Stale taint.** With the start gate off and the key set, node-agent removes a taint with that key from its own Node once its sandbox policy service has started (after the storage wait and the service's other start steps; it logs a warning and retries until the taint is gone). If the sandbox policy service fails to start, the taint stays and the node takes no new pods: remove it by hand. The chart keeps rendering the key and the toleration while `startupTaint.enabled` is set, whatever `startGate.enabled` is.
- **Key.** Any valid taint key; default `sandbox.kubescape.io/start-gate-not-ready`. The cluster autoscaler treats keys with the prefix `startup-taint.cluster-autoscaler.kubernetes.io/` as startup taints when it simulates scheduling; use such a key if the autoscaler must scale up for pods that wait for the gate. Only the effect `NoSchedule` is allowed; the render fails on `NoExecute` (it would evict running pods) and any other effect.
- **Retire the taint, disable or uninstall.** First stop provisioning the taint (node templates, node groups, NodePools). Then keep `startupTaint.enabled` and the key set until node-agent has removed the taint from every node: with the gate on, on its first `Connected`; with the gate turned off, when node-agent restarts. Or remove it by hand (`kubectl taint node <node> <key>:NoSchedule-`). Only then turn `startupTaint.enabled` or `sandboxPolicy` off, or uninstall. In the other order, nodes keep a taint that nothing removes, and they take no new pods.
- **Changing the key.** node-agent removes only the configured key. Stop provisioning the old key and wait until no node carries it (or remove it by hand), then roll out the chart with the new key, then provision the new key.

## View results

The scanning results will be available gradually as the scans are completed.

View your configuration scan reports:

```
kubectl get workloadconfigurationscans -A
```

View your image vulnerabilities:

```
kubectl get vulnerabilitymanifests -A
```

## Uninstall

> **Sandbox policy exec restart fence.** If
> `nodeAgent.sandboxPolicy.enabled` is set and the exec restart fence is on
> (`fenceRetirement.enabled`, node-agent v0.3.395 or later), uninstalling does **not** turn off the exec restart fence
> on the nodes unless the authorized uninstall lift
> (`nodeAgent.sandboxPolicy.fenceRetirement.enabled`, below) is enabled and its
> pre-delete hook succeeds. With the fence off, node-agent never attaches it. Without a successful hook (`kubectl delete ns`, deleting the node-agent
> DaemonSet, `helm uninstall --no-hooks`, or a failed hook, on the nodes it did
> not retire), every exec in a Strict pod stays denied (EPERM) until an
> administrator removes the fence on each such node. Setting `sandboxPolicy.enabled: false` does not remove it either.
>
> Read the rules below before you uninstall a release that uses
> `nodeAgent.sandboxPolicy.fenceRetirement` (step by step: the
> [exec restart fence runbook](../../docs/features/exec-restart-fence.md)).

You can uninstall this helm chart by running the following command (the
`--timeout` matters with `nodeAgent.sandboxPolicy.fenceRetirement`; see
below):

```shell
helm uninstall kubescape -n kubescape --timeout 360s
```

Then, once the uninstall succeeded, delete the kubescape namespace:

```shell
kubectl delete ns kubescape
```

> **Authorized uninstall lift (`nodeAgent.sandboxPolicy.fenceRetirement.enabled`).**
> `helm uninstall` runs a pre-delete hook: a transient ServiceAccount
> `<release>-fence-retire` creates the cluster-scoped `FenceRetirement`
> `<release-namespace>.<release-name>`. Each node-agent checks it against this
> install (namespace UID, DaemonSet UID, the revision in ConfigMap
> `<release>-fence-release`), retires its node's fence, and reports per node.
> The hook succeeds only when every node-agent node reports `Retired` or
> `NoGraph`; otherwise the uninstall fails and the hook deletes the request
> (best effort: the request can remain). The hook Job is kept after a failure.
> The request stays only if that delete itself fails (the hook's `reason` then
> names the delete error) or the Job is killed after it created the request and
> before it deleted it (eviction, or the 300 s deadline): node-agent keeps
> retrying a request it can see, so a node that comes back later would still
> retire. Delete a leftover request at once with
> `kubectl delete fenceretirement <release-namespace>.<release-name>` if you do
> not want that.
>
> A failed hook does **not** mean the fence is still armed everywhere. Each
> node-agent retires its node's fence on its own, before it reports `Retired`,
> and a retirement is never rolled back. A failed hook (a timeout, a node that
> refused or failed, a status write that failed after the retirement) can
> therefore leave some, all or none of the nodes retired. Before retrying or
> removing the fence by hand, inspect the per-node results. The hook prints
> them as one JSON line in its log (each node's `phase`, with `Missing` for a
> node without a result, and `reason`):
> `kubectl logs -n <release-namespace> job/<release-name>-fence-retire`. If
> the request still exists,
> `kubectl get fenceretirement <release-namespace>.<release-name> -o yaml`
> also lists each node's `kernelRetired`. `Retired` and `NoGraph` are final. A
> node that reports `Failed` or `Observed`, or that has no result, is in an
> unknown state: its fence may already be retired. `kernelRetired: true`
> proves the retirement; `false` does not prove the fence is still armed. The
> exec-policy `SandboxPolicyNodeStatus` of a node whose node-agent read its
> retirement back carries the `ExecFenceRetired` Degraded reason. Requirements
> and operator rules:
>
> - Run `helm uninstall --timeout 360s` or longer: the hook Job has a 300 s
>   deadline, and Helm's default 5 m timeout races it (the uninstall then fails,
>   possibly after some nodes retired, and must be retried).
> - Use Helm v3.22.1 or newer (the version the hook ordering was qualified
>   with). Older Helm versions are unsupported. On v3.22.1, when the hook Job
>   fails while Helm waits for it, Helm deletes the hook's ServiceAccount and
>   RBAC (they completed, and carry `hook-succeeded`) and keeps the failed Job
>   and its log. They stay only when the Job cannot be created at all; the
>   next attempt then replaces them (`before-hook-creation`).
> - Grant no `edit` or `admin` (nor `create pods`, `create`/`update secrets`, or
>   `update configmaps`) in the release namespace to anyone who is not a
>   cluster admin. Write access to the release namespace is admin-equivalent
>   for the lift.
> - Disable the autoupdater, or treat its ServiceAccount as cluster-admin: it
>   can create the request at any time.
> - The `operator` and `synchronizer` ServiceAccounts can create workloads and
>   write ConfigMaps in the release namespace; they, and whoever drives them,
>   are admin-equivalent for the lift.
> - Argo CD and Flux may not run `pre-delete` hooks: deleting the application
>   there can skip the lift, so treat it like `--no-hooks` below.
> - Known limit: all node-agent pods share one ServiceAccount, so one node-agent
>   can write another node's status entry on the request. A false `Retired` can
>   make the uninstall succeed while that node's fence stays armed, so check
>   each node after the uninstall (an exec in a Strict pod still fails with
>   EPERM). It cannot lift a fence.
> - Install and uninstall with the Helm CLI or a Helm-SDK controller (such as
>   Flux), never from rendered manifests. `helm template` piped to `kubectl apply`, and
>   Kustomize `helmCharts` without `skipHooks`, are unsupported: the hook Job
>   would run right after the install, ready nodes would retire their fence
>   while node-agent runs, and the hook ServiceAccount would keep `create`.
> - `nodeAgent.sandboxPolicy.fenceSelector` needs a node-agent built with the
>   `fence_selector_publisher` tag, which the release image is not; the render
>   does not check the image.
> - Never use `--no-hooks` unless a reboot or break-glass follows. Reboot (or
>   break-glass) before a reinstall, and before shrinking the node-agent
>   DaemonSet on nodes with Strict workloads.
> - Use node-agent v0.3.395 or later: the render fails for an earlier version
>   tag, which lacks the per-architecture fence.
>   `fenceRetirement.fenceBuild` is deprecated and ignored.
> - Set `nodeAgent.sandboxPolicy.fenceRetirement.fenceObjectSHA256` to a map
>   from each node architecture you run to the SHA-256 of the fence object
>   embedded in that image for it, for example `{amd64: <digest>}` (see
>   [Changing the fence object](#changing-the-fence-object-exec-restart-fence));
>   the render fails without it. An upgrade that changes it needs a node roll.
> - node-agent provisions its fence node-locally: at every start it
>   runs `fence-provision` from its own image, which creates this boot's fence
>   graph and its record under the host's `/run/kubescape/fence-enrollment-v1/`
>   (or finds them). It uses only the host `/run`, `/sys/fs/bpf` and `/` mounts
>   node-agent already has. The chart mounts no enrollment ConfigMap and no
>   `/etc/kubescape/fence-retirement`, and refuses a non-empty
>   `fenceRetirement.enrollmentConfigMap` (the fleet-wide enrollment is for
>   qualification only). A node that was provisioned from that enrollment
>   keeps `/etc/kubescape/fence-retirement` on the host, and node-local
>   provisioning refuses it (`fleet-managed`, so `ExecFenceUnavailable`) while
>   that directory exists: remove or archive it, then reboot the node (which
>   also clears the old graph), or replace the node. A refused provisioning never blocks node-agent: its
>   outcome is logged and added to the exec-policy status. It normally takes
>   well under a second at each start, at most 85 s, and does not lengthen the
>   startupProbe's worst case (node-agent's
>   [Node-local fence provisioning](https://github.com/kubescape/node-agent/blob/main/docs/features/sandbox-policy.md)).
> - Enable it in one release per cluster only: the `FenceRetirement` CRD is
>   cluster-scoped and owned by the release that renders it.
> - Do not disable it with `helm upgrade` while the fence build of node-agent
>   runs: the upgrade removes the CRD, node-agent's rights and the hook, so a
>   later uninstall leaves the fence armed (then use the removal procedure
>   below).
> - `nodeAgent.multipleDaemonSets` and `nodeAgent.autoscaler` are not
>   supported with it (rendering fails), and `nodeAgent.image.tag` must be
>   digest-pinned (`<tag>@sha256:<digest>`).
>
> A render with `nodeAgent.sandboxPolicy.fenceRetirement.enabled`,
> `nodeAgent.sandboxPolicy.fenceSelector.enabled`, or
> `nodeAgent.sandboxPolicy.startGate.enabled` adds `CAP_DAC_READ_SEARCH` to
> node-agent (a plain `sandboxPolicy.enabled` render with the gate off does
> not): it opens exact cgroup handles to prove a pod's cgroup is gone, for the
> fence GC before it drops that pod's retained fence state, and for the start
> gate's cgroup-gone check, whose self-test refuses to enable the gate without
> the capability.
>
> Removing the fence needs root on the host (where SELinux enforces, in a
> context that may also write the fence's BPF maps and unlink bpffs pins):
> keep node-agent off the node, then reboot (recommended), or retire and
> unpin it when a reboot is impossible. Then delete the node's `SandboxPolicyNodeStatus` objects. The
> full procedure is in node-agent's
> [Emergency removal of exec enforcement on a node](https://github.com/kubescape/node-agent/blob/main/docs/features/sandbox-policy.md)
> and IG's [restart fence README](https://github.com/kubescape/inspektor-gadget/blob/main/gadgets/enforce_exec/restartfence/README.md).
> These links resolve once those changes merge.
>
> **Re-enabling after break-glass, a reboot or an uninstall**, preparing the
> break-glass label at install time, and checking that a node is protected:
> see the [exec restart fence runbook](../../docs/features/exec-restart-fence.md).
> With `nodeAgent.sandboxPolicy.fenceSelector` in autoscaler mode, nodes of the
> default group ignore `nodeAgent.affinity`: use a `NoExecute` taint there to
> keep node-agent off a node.

### Adjusting Resource Usage for Your Cluster

By default, Kubescape is configured for small- to medium-sized clusters.
If you have a larger cluster and you experience slowdowns or see Kubernetes evicting components, please revise the amount of resources allocated for the troubled component.

Taking Kubescape for example, we found that our defaults of 500 MiB of memory and 500m CPU work well for clusters up to 1250 total resources.
If you have more total resources or experience resource pressure already, first check out how many resources are in your cluster by running the following command:

```
kubectl get all -A --no-headers | wc -l
```

The command should print an approximate count of resources in your cluster.
Then, based on the number you see, allocate 100 MiB of memory for every 200 resources in your cluster over the count of 1250, but no less than 128 MiB total.
The formula for memory is as follows:

```
MemoryLimit := max(128, 0.4 * YOUR_AMOUNT_OF_RESOURCES)
```

For example, if your cluster has 500 resources, a sensible memory limit would be:

```
kubescape:
  resources:
    limits:
      memory: 200Mi  # max(128, 0.4 * 500) == 200
```

If your cluster has 50 resources, we still recommend allocating at least 128 MiB of memory.

Regarding CPU, the more you allocate, the faster Kubescape will scan your cluster.
This is especially true for clusters that have a large amount of resources.
However, we recommend that you give Kubescape no less than 500m CPU no matter the size of your cluster so it can scan a relatively large amount of resources fast ;)

## Chart support

### Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| namespaceFilters.enabled | bool | `false` | Reload namespace selection from one shared ConfigMap without restarting components after filter edits. |
| namespaceFilters.existingConfigMap | string | `""` | External ConfigMap in ksNamespace with namespaceFilters.json; empty creates the chart-managed kubescape-namespace-filters. See the live-filter ownership migration guide above. |
| excludeControls | list | `[]` | Control IDs or legacy CIS section numbers omitted from every operator-triggered posture scan. Request exclusions are added to this list. |
| defaultFrameworks | list | `[]` | Install-time posture frameworks when a scan omits `targetNames`. Empty = operator legacy fallbacks. Clear with `--set defaultFrameworks=null`. |
| capabilities.agentRuntimePosture | string | `"disable"` | Grant the Kubescape scanner read-only access to the supported Agent Runtime resources: Sandbox, SandboxTemplate, WorkerPool, and the Kagent RemoteMCPServer, Harness, and SandboxTemplate kinds. |
| capabilities.sbomExport | string | `"disable"` | Send the SBOMs of running images to Dependency-Track from the Operator. Needs `capabilities.nodeSbomGeneration`; see [SBOM export to Dependency-Track](#sbom-export-to-dependency-track) |
| sbomExport.resyncInterval | string | `"1h"` | How often every running image is compared with Dependency-Track |
| sbomExport.dependencyTrack.url | string | `""` | Base URL of the Dependency-Track API server; required with `capabilities.sbomExport` |
| sbomExport.dependencyTrack.apiKeySecret.name | string | `""` | Existing Secret in ksNamespace holding the API key; required with `capabilities.sbomExport` |
| sbomExport.dependencyTrack.apiKeySecret.key | string | `"apiKey"` | Key of the API key in that Secret |
| sbomExport.maxSBOMSize | int | `10485760` | Largest SBOM, in bytes, the operator converts; `operator.resources.limits.memory` needs nine times this plus 64Mi, see [SBOM export to Dependency-Track](#sbom-export-to-dependency-track) |
| sbomExport.dependencyTrack.egressPorts | list | `[]` | More ports the network policy lets the Operator reach, besides the port of the URL, e.g. a Service's `targetPort` |
| sbomExport.dependencyTrack.egressTo | list | `[]` | NetworkPolicy peers the Dependency-Track egress rule allows; empty allows any destination |
| sbomExport.dependencyTrack.rootProject | object | `{name: "{{ .Cluster }}", version: current, create: true}` | Root project, where the operator creates the parents it creates; with `create: false` it must exist and is never changed |
| sbomExport.dependencyTrack.project | object | `{name: "{{ .Cluster }}/{{ .Namespace }}/{{ .Repository }}", version: "{{ .Tag }}", parent: {name: "{{ .Cluster }}/{{ .Namespace }}", version: current, create: true}}` | Where each image goes: Go templates over `.Cluster`, `.Namespace`, `.Repository`, `.Tag` and `.Labels`; namespaces can override them with `kubescape.io/dtrack-*` annotations |
| capabilities.sandboxSeccomp | string | `"disable"` | Experimental. Enforce the syscall rules of SandboxPolicy `privilege` sections with seccomp. Profiles are injected through NRI (containerd >= 2.2 or CRI-O >= 1.34) and apply when a container starts. Requires the SandboxPolicy CRDs and a node-agent release that includes the seccomp layer; older images ignore it. |
| capabilities.sandboxGateway | string | `"disable"` | Experimental. Deploys the sandbox gateway DaemonSet (Envoy, node controller and processor on the host network) with its service account and RBAC, the operator's trust webhook configuration and intermediate signing endpoint (port, RBAC, NetworkPolicy rule, `config.json` block), node-agent's gateway RBAC and NetworkPolicy rule, a read-only synchronizer copy entry and RBAC for `sandboxgatewaynodestatuses` (the backend delivers the `http` section only after it receives them), and, with `nodeAgent.sandboxPolicy.enabled`, the `sandboxPolicyGateway*` node-agent keys. Requires the SandboxPolicy CRDs, `capabilities.operator: enable` with an operator image newer than v0.2.279, Linux 5.19 or later on the gateway nodes where `kernel.unprivileged_bpf_disabled` is set (or a backport; 5.14 otherwise, for `net.ipv4.tcp_migrate_req`), `capabilities.admissionController: enable` with `certificates.strategy: template`, Kubernetes 1.30 or later, the three gateway image tags and an Envoy memory limit; rendering fails otherwise. See [docs/features/sandbox-gateway.md](../../docs/features/sandbox-gateway.md). |
| capabilities.sandboxPolicy | string | `"disable"` | Experimental. Lets the backend deliver SandboxPolicy objects through the synchronizer: adds copy sync entries for `sandboxpolicies` and `sandboxpolicyclasses` and the matching synchronizer RBAC, and a read-only copy entry for `sandboxpolicynodestatuses` so node-agent's per-node reports reach the backend (node-agent writes them on change with a 5-minute heartbeat since kubescape/node-agent#1182). Upgrade node-agent to a release with kubescape/node-agent#1182 before you enable it: an older node-agent rewrites every report every 5 s, and the synchronizer copies each rewrite to the backend. Requires the SandboxPolicy CRDs. |
| sandboxGateway.name | string | `"sandbox-gateway"` | Name of the gateway DaemonSet, service account, cluster role and cluster role binding, and its pods' `app.kubernetes.io/component` label (node-agent's gateway pod selector). The operator signs intermediates only for this DaemonSet and service account. |
| sandboxGateway.listenerPort | int | `18443` | Redirect listener port on the node address; also node-agent's `sandboxPolicyGatewayListenPort` and the trust webhook's `gatewayPort`. |
| sandboxGateway.healthPort | int | `18444` | Health listener port node-agent probes (`sandboxPolicyGatewayHealthPort`); node-agent's NetworkPolicy allows it. |
| sandboxGateway.drainSeconds | int | `30` | Longest call kept across an upgrade: Envoy's drain time. The node controller and processor stay up drain + 3 s; the grace period is drain + 15 s. |
| sandboxGateway.updateStrategy | object | `{maxSurge: 1, maxUnavailable: 0}` | Surge rollout: the new pod listens beside the old one before the old one drains, so an upgrade drops nothing. On a full node the surge pod needs a slot: the default `kubescape-critical` class preempts a lower-priority pod; with a class that cannot preempt it stays `Pending` and the rollout stops at that node. Escape hatch, audit only: `maxSurge: 0, maxUnavailable: 1` replaces each pod in place, with a reported fail-open window per node. Both 0 fails rendering. See [docs/features/sandbox-gateway.md](../../docs/features/sandbox-gateway.md), "Upgrades that drain". |
| sandboxGateway.nameCap | int | `5000` | Most names with a cached leaf certificate on one node; a new name past it fails its handshake. |
| sandboxGateway.leafTTL | string | `"1h"` | Leaf certificate validity; renewed at half. |
| sandboxGateway.staleAfter | string | `"5m"` | A workload's policy this long without a source makes the processor's decisions degraded. |
| sandboxGateway.maxPodRequests | int | `64` | Inference requests in flight per pod; past it new ones get the provider's overload error. `0`: no limit. |
| sandboxGateway.maxNodeRequests | int | `1024` | Inference requests in flight on the node; past it new ones get the provider's overload error. `0`: no limit. |
| sandboxGateway.otlpEndpoint | string | `""` | OTLP/HTTP endpoint for the processor's transaction records; empty sends none. |
| sandboxGateway.captureConfig.reportReceiverUrl | string | `""` | Report receiver base URL (https only) the node controller downloads the capture config from, with the cloud secret's access key. Empty: no download, and the processor records nothing. Needs a sandbox-gateway release with the capture config download. |
| sandboxGateway.captureConfig.interval | string | `"5m"` | How often the capture config is downloaded. |
| sandboxGateway.issuer.port | int | `8446` | Port of the operator's intermediate signing endpoint, on the operator container and Service. |
| sandboxGateway.issuer.networkPolicy.ingressFrom | list | `[]` | Sources the operator NetworkPolicy admits to the issuer port. Empty admits any source: the gateway pods use the host network, so list the node CIDRs to narrow it. |
| sandboxGateway.gate | object | `{probeInterval: 500ms, probeTimeout: 400ms, healthyFor: 10s, certificateMargin: 5m}` | node-agent's health gate timers (`sandboxPolicyGatewayProbeInterval`, `ProbeTimeout`, `HealthyFor`, `CertificateMargin`). |
| sandboxGateway.outboundLimit.allowedDestinations | list | `[]` | `sandboxPolicyGatewayProxyAllowedDestinations`: destinations inside node-agent's denied ranges the gateway pods may still reach (`ip:port`, `[ipv6]:port`, or a CIDR or IP for every port), such as NodeLocal DNSCache `169.254.20.10:53`. |
| sandboxGateway.outboundLimit.deniedCIDRs | list | `[]` | `sandboxPolicyGatewayProxyDeniedCIDRs`: ranges the gateway pods may not reach, on top of loopback, link-local and cloud metadata. |
| sandboxGateway.netnsUpstream.enabled | bool | `false` | Open every upstream connection in the source pod's network namespace (the pod's address and NetworkPolicies apply). Adds `-netns-upstream` to the node controller; `SYS_ADMIN`, `allowPrivilegeEscalation: true` and the netns mounts to Envoy; and the `sandboxPolicyGatewayNetns*` keys and a read-write link directory mount to node-agent (no privilege change; only symlink links work, the bind-mount fallback fails closed). Needs sandbox-gateway and node-agent images with the netns links. With Cilium, a pod with an egress NetworkPolicy needs a CiliumNetworkPolicy allowing `toEntities: [host]` on `listenerPort`; sandboxed pods should drop `NET_RAW` (on CNIs without source-IP anti-spoofing a pod holding it could spoof a neighbour's IP and get its network namespace). Requires `sandboxGateway.envoy.image` to be the custom gateway Envoy image (with `envoy-netns-launch`), not stock `envoyproxy/envoy`; rendering fails otherwise. See [docs/features/sandbox-gateway.md](../../docs/features/sandbox-gateway.md). |
| sandboxGateway.envoy.image | object | `envoyproxy/envoy:v1.40.2` | Envoy image (1.40 or later; uid and gid 101, with `sh`). Also runs the `dirs` init container. |
| sandboxGateway.envoy.resources | object | requests `50m`/`128Mi`, limit `512Mi` | Envoy's resources. The memory limit is required: Envoy's heap limit is set to 80% of it at start. |
| sandboxGateway.nodeController.image | object | `quay.io/kubescape/sandbox-gateway-node-controller:v0.1.0` | Node controller image; the tag is required. |
| sandboxGateway.processor.image | object | `quay.io/kubescape/sandbox-gateway-processor:v0.1.0` | Processor image; the tag is required. The processor runs as 65532 with `BPF` in its bounding set only (for the runtime's seccomp profile) and mounts only node-agent's redirect pin directory; node-agent (`sandboxPolicyGatewayProcessorGID: 65532`) lets that group read `conns` and `bindings`. |
| sandboxGateway.processor.env | list | `[]` | Extra processor env, after the `OTEL_EVENTS_*` entries copied from `nodeAgent.env`; an entry here wins by name. When the result sets `OTEL_EVENTS_EXPORTER_ENDPOINT`, the processor also mounts the cloud secret at `/etc/credentials` (the ARMO processor's uploads). |
| sandboxGateway.drainHelper.image | object | `quay.io/kubescape/sandbox-gateway-drainctl:v0.1.0` | Image of `drainctl`, copied into the Envoy container for readiness and the preStop drain; the tag is required. |
| sandboxGateway.initContainers.resources | object | requests `10m`/`16Mi`, limit `64Mi` | Resources of the `dirs` and `drain-helper` init containers. |
| sandboxGateway.nodeSelector, tolerations, affinity, priorityClassName | | empty | Scheduling. Empty values fall back to node-agent's (`nodeAgent.*`), then to `customScheduling`, so the gateway runs wherever node-agent does; it also tolerates the start gate's startup taint when node-agent does. Of an inherited affinity only `nodeAffinity` is kept (node-agent's inter-pod rules could keep the gateway off its node); `sandboxGateway.affinity` is used as is. The priority class falls back to `kubescape-critical` first when `configurations.priorityClass.enabled`, then to `customScheduling`. |
| sandboxGateway.trustWebhook.bundleConfigMap | string | `"sandbox-gateway-trust"` | Trust bundle ConfigMap the operator keeps in each covered workload namespace. The operator's own `sandbox-gateway-trust` ConfigMap, which node-agent and the node controller read, keeps that fixed name. |
| sandboxGateway.trustWebhook.bundleKey | string | `"ca.crt"` | Key of the PEM bundle in that ConfigMap. |
| sandboxGateway.trustWebhook.initImage | string | `""` | Image of the trust bundle init container; empty uses the operator image. |
| sandboxGateway.trustWebhook.nssInitImage | string | `""` | Image of the Chromium NSS init container; empty: none. |
| global.networkPolicy.enabled | bool | `true` | Create ingress NetworkPolicies for all components. **On by default**, see [Network policies](https://github.com/kubescape/helm-charts/blob/main/docs/features/network-policies.md) |
| global.networkPolicy.createEgressRules | bool | `false` | Also restrict egress (DNS, kube-apiserver, proxy and the destinations each component needs) |
| global.networkPolicy.apiServerIP | string | `""` | Pin the kube-apiserver egress rule to this IP |
| global.networkPolicy.apiServerPort | int | `443` | kube-apiserver port for the egress rules; the `default/kubernetes` endpoint ports are added when they can be looked up |
| global.kubescapePsp.enabled | bool | `false` | Enable all privileges in Pod Security Policies for Kubescape namespace |
| global.httpsProxy | string | `""` | Set https egress proxy for all components. Must supply also port.  |
| global.proxySecretFile | string | `""` | Set proxy certificate / RootCA PEM file content (not the file path), e.g. `--set-file global.proxySecretFile=/path/to/ca.crt`, for all components to be used for proxy configured in global.httpsProxy. A base64-encoded PEM is also accepted |
| global.overrideDefaultCaCertificates.enabled | bool | `false` | Use to enable custom CA Certificates |
| global.overrideDefaultCaCertificates.caCertificates | string | `""` | Set the custom CA Certificates file in all container |
| global.extraCaCertificates.enabled | bool | `false` | Use to enable mapping extra CA Certificate files |
| global.extraCaCertificates.secretName | bool | `""` | Name of the secret that contents will be mapped to `/etc/ssl/certs` in each workload |
| certificates.strategy | string | `"template"` | Certificate management mode for the admission webhook and storage mTLS endpoints. Use `template` for standard Helm installs and `initContainer` for ArgoCD/GitOps-safe runtime certificate generation. |
| operator.admissionService | object | `{}` | **DEPRECATED** — use `operator.admissionWebhooks.service.*` instead. If set, takes precedence over the new path for backward compatibility. Will be removed in a future release. |
| operator.admissionWebhooks.networkPolicy.ingressFrom | list | `[]` | NetworkPolicyPeer list that narrows the admission webhook ingress; empty keeps it unrestricted (from anywhere). See docs/features/network-policies.md |
| operator.admissionWebhooks.clientAuth.enabled | bool | `false` | Opt-in mutual TLS for the admission webhook. Requires an operator image that reads `ADMISSION_CLIENT_CA_FILE` (not yet in any release; see kubescape/operator#522) and `operatorSupportsClientCA: true`. See docs/features/admission-webhook-mtls.md |
| operator.admissionWebhooks.clientAuth.secretName | string | `""` | Secret holding the trusted client-CA bundle; required when `clientAuth.enabled` |
| operator.admissionWebhooks.clientAuth.caKey | string | `"ca.crt"` | Key within `clientAuth.secretName` that holds the CA bundle |
| operator.admissionWebhooks.clientAuth.operatorSupportsClientCA | bool | `false` | Explicit attestation (asserted by you, not verified by Helm) that `operator.image.tag` enforces client-cert verification. Enabling mTLS requires BOTH this `true` AND an `operator.image.tag` that is not a released version known to lack the feature: every release up to and including `v0.2.307` is rejected even when this is `true`, including digest-pinned tags such as `v0.2.224@sha256:<digest>` (use a custom/dev build from kubescape/operator#522, or a newer release; a malformed digest is rejected) |
| customScheduling.affinity | yaml |  | Use the `affinity` sub-section to define affinity rules that will apply to all of the workloads managed by the kubescape-operator |
| customScheduling.nodeSelector | yaml | | Configure `nodeSelector` rules under the nodeSelector sub-section that will apply to all of the workloads managed by the kubescape-operator |
| customScheduling.tolerations | yaml | | Define `tolerations` in the tolerations sub-section that will apply to all of the workloads managed by the kubescape-operator |
| global.overrideRuntimePath | string | `""` | Override the runtime path for node-agent |
| global.apiAuth.enabled | bool | `true` | Require a service-account token (TokenReview) and an RBAC grant (SubjectAccessReview) on the in-cluster HTTP APIs of kubescape, kubevuln, synchronizer and the operator. The chart installs the RBAC, projected tokens for the callers and the env the servers read; the pinned images enforce the check. Set to `false` to turn the check off. On GKE Autopilot clusters that set `nodeAgent.gke.allowlist.enabled=true` with an allowlist that lacks the node-agent's projected token mount (`nodeAgent.gke.allowlist.supportsApiToken=false`, the case for the pinned `armo-kubescape-node-agent-1.40-v2`), the chart turns the check off by itself: the node-agent is rendered without the token mount, so GKE Warden keeps admitting it, and the servers get `KS_API_AUTH_DISABLED=true` |
| nodeAgent.gke.allowlist.supportsApiToken | bool | `false` | Whether `nodeAgent.gke.allowlist.name` includes the node-agent's projected API token volume (allowlists from 1.43 on). Set to `true` together with a 1.43 `name` to keep `global.apiAuth` effective on GKE Autopilot |
| global.apiAuth.audience | string | `"kubescape.io"` | Audience of the projected service-account tokens the callers send and the servers accept |
| credentials.cloudSecret | string | `""` | Leave it blank for the default secret. If you have an existing secret, override with the existing secret name to avoid Helm creating a default one |
| kubescape.affinity | object | `{}` | Assign custom [affinity](https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/) rules to the deployment |
| kubescape.podLabels| object | `{}` | Optional labels to add to the pods |
| kubescape.podAnnotations| object | `{}` | optional map of annotations to be applied to the Pods |
| kubescape.downloadArtifacts | bool | `true` | download policies every scan, we recommend it should remain true, you should change to 'false' when running in an air-gapped environment or when scanning with high frequency (when running with Prometheus). When 'false', the policy library baked into the image is used, so the controls are those of the image tag and do not change until the image does |
| kubescape.image.repository | string | `"quay.io/kubescape/kubescape"` | [source code](https://github.com/kubescape/kubescape/tree/master/httphandler) (public repo) |
| kubescape.nodeSelector | object | `{}` | [Node selector](https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/) |
| kubescape.serviceMonitor.enabled | bool | `false` | enable/disable service monitor for prometheus (operator) integration |
| kubescape.networkPolicy.prometheusIngressFrom | list | `[]` | NetworkPolicyPeer list that narrows the Prometheus scrape ingress on the kubescape metrics port; empty keeps it unrestricted (from anywhere). See docs/features/network-policies.md |
| kubescape.skipUpdateCheck | bool | `false` | skip check for a newer version |
| kubescape.volumes | object | `[]` | Additional volumes for Kubescape |
| kubescape.volumeMounts | object | `[]` | Additional volumeMounts for Kubescape |
| kubescapeScheduler.podLabels| object | `{}` | Optional labels to add to the pods |
| kubescapeScheduler.podAnnotations| object | `{}` | optional map of annotations to be applied to the Pods |
| kubescapeScheduler.scanSchedule | string | `"0 8 * * *"` | scan schedule frequency. The scheduled scan CronJob is created when `capabilities.configurationScan` is `enable`. Leave the default to get a daily time chosen per cluster from `clusterName`, the namespace and the release name. With the default, an upgrade that can look up the existing CronJob keeps its schedule. Rendering without cluster access, such as `helm template` or Argo CD, cannot look it up and renders the chosen daily time. Any other cron string is used as given and replaces the existing schedule, so set one to pin the time or to keep a custom schedule under Argo CD. |
| kubescapeScheduler.volumes | object | `[]` | Additional volumes for scan scheduler |
| kubescapeScheduler.volumeMounts | object | `[]` | Additional volumeMounts for scan scheduler |
| kubevuln.affinity | object | `{}` | Assign custom [affinity](https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/) rules to the deployment |
| kubevuln.podLabels| object | `{}` | Optional labels to add to the pods |
| kubevuln.podAnnotations| object | `{}` | optional map of annotations to be applied to the Pods |
| kubevuln.image.repository | string | `"quay.io/kubescape/kubevuln"` | [source code](https://github.com/kubescape/kubevuln) |
| kubevuln.nodeSelector | object | `{}` | [Node selector](https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/) |
| kubevuln.volumes | object | `[]` | Additional volumes for the image vulnerability scanning |
| kubevuln.volumeMounts | object | `[]` | Additional volumeMounts for the image vulnerability scanning |
| kubevuln.livenessProbe | object | `{"initialDelaySeconds":3,"periodSeconds":3}` | Timing of the kubevuln liveness probe on `/v1/liveness`: any of `initialDelaySeconds`, `periodSeconds`, `timeoutSeconds`, `failureThreshold`, `successThreshold`, `terminationGracePeriodSeconds`. The kubelet restarts kubevuln after `failureThreshold` failed probes in a row, each allowed `timeoutSeconds` (Kubernetes defaults: 1s and 3). Raise `timeoutSeconds`, `periodSeconds` or `failureThreshold` if kubevuln is restarted while busy with large images. The probe's handler is fixed: `httpGet`, `exec`, `tcpSocket` and `grpc` are ignored |
| kubevuln.readinessProbe | object | `{}` | Timing of the kubevuln readiness probe on `/v1/readiness`, same fields as `kubevuln.livenessProbe` except `terminationGracePeriodSeconds`, which Kubernetes rejects on readiness probes and the chart drops. Empty uses the Kubernetes defaults |
| kubevuln.tmpDirPersistence.ephemeral | bool | `false` | With `tmpDirPersistence.enabled`, create the `/tmp` claim per pod as a [generic ephemeral volume](https://kubernetes.io/docs/concepts/storage/ephemeral-volumes/#generic-ephemeral-volumes) instead of a standalone PVC: deleted with the pod, not counted against the ephemeral-storage limits |
| kubevuln.grypeDbEphemeral.enabled | bool | `false` | Put the Grype DB on a generic ephemeral volume (`storageClassName`, `accessModes`, `size` (default `10Gi`), `annotations`) instead of an emptyDir; takes precedence over `config.grypeDbPersistence` |
| kubevuln.config.grypeDbListingURL | string | `""` | Parameter to override the default Grype vulnerability database URL (listings.json format) |
| kubevuln.config.proxyRegistryMap | object | `{}` | Map of source registry address to mirror registry address. When set, kubevuln rewrites image pull references accordingly (useful for air-gapped or offline registry mirrors) |
| kubevuln.config.cveMatchingMode | string | `""` | CVE matching mode: "off" (Grype defaults), "on" (CPE matching everywhere), or "adaptive" (CPE matching everywhere except trusted-vendor images, which rely on the vendor's authoritative feed). Empty derives the mode from useDefaultMatchers for backward compatibility (true -> "off", false -> "adaptive"). |
| kubevuln.config.trustedVendors | list | `[]` | Distro identifiers treated as trusted vendors in adaptive mode. Empty uses kubevuln's built-in default set (echo, chainguard, wolfi, minimos). |
| kubevuln.config.matchUpstreamKernelHeaders | bool | `false` | Report the vulnerability matches that kernel-header packages (`linux-libc-dev`, `linux-headers-*`, `linux-kbuild-*`, `kernel-headers`) get through the upstream kernel source package. kubevuln ignores these matches by default, as the Grype CLI does. Needs a kubevuln version with this option; older versions ignore it. |
| kubevulnScheduler.podLabels| object | `{}` | Optional labels to add to the pods |
| kubevulnScheduler.podAnnotations| object | `{}` | optional map of annotations to be applied to the Pods |
| kubevulnScheduler.scanSchedule | string | `"0 0 * * *"` | scan schedule frequency. The scheduled scan CronJob is created when `capabilities.vulnerabilityScan` is `enable`. Leave the default to get a daily time chosen per cluster from `clusterName`, the namespace and the release name. With the default, an upgrade that can look up the existing CronJob keeps its schedule. Rendering without cluster access, such as `helm template` or Argo CD, cannot look it up and renders the chosen daily time. Any other cron string is used as given and replaces the existing schedule, so set one to pin the time or to keep a custom schedule under Argo CD. |
| kubevulnScheduler.volumes | object | `[]` | Additional volumes for scan scheduler |
| kubevulnScheduler.volumeMounts | object | `[]` | Additional volumeMounts for scan scheduler |
| operator.affinity | object | `{}` | Assign custom [affinity](https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/) rules to the deployment |
| operator.podLabels| object | `{}` | Optional labels to add to the pods |
| operator.podAnnotations| object | `{}` | optional map of annotations to be applied to the Pods |
| operator.image.repository | string | `"quay.io/kubescape/operator"` | [source code](https://github.com/kubescape/operator) |
| operator.nodeSelector | object | `{}` | [Node selector](https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/) |
| operator.volumes | object | `[]` | Additional volumes for the web socket |
| operator.volumeMounts | object | `[]` | Additional volumeMounts for the web socket |
| operator.rulesUpdateConfig.excludeClusterObjects | bool | `false` | While `operator.rulesUpdateConfig.enabled` is `true`, the admission controller ignores rule bindings and runs every rule. Set this to `true` to skip cluster-scoped objects (Nodes, ClusterRoles, ...) in that mode. It needs an operator release with kubescape/operator#494: the default `operator.image.tag` has it, v0.2.220 and earlier don't |
| storage.hostNetwork | bool | `false` | Bind the storage APIServer to the host network. Required when using a custom CNI where the control plane cannot reach pod IPs |
| storage.containerProfileSqliteBackend | bool | `false` | Serve ContainerProfiles from storage's SQLite-native backend (payload and metadata in one transaction). Requires `storage.singleWriterEnabled`. Every storage start migrates existing profiles before serving; run `storage.containerProfileMigrationDryRun` once first. See [the storage doc](https://github.com/kubescape/storage/blob/main/docs/features/containerprofile-sqlite-backend.md) |
| storage.containerProfileMigrationDryRun | bool | `false` | At storage start, log what the ContainerProfile migration to the SQLite backend would do, without writing anything. Cannot be combined with `storage.containerProfileSqliteBackend` |
| storage.containerProfileMigrationStartupProbe.periodSeconds | int | `10` | With `storage.containerProfileSqliteBackend` or `storage.containerProfileMigrationDryRun` on, storage runs the migration before it serves `/livez`. A startup probe gives it up to `periodSeconds` x `failureThreshold` seconds (10 minutes by default) before the liveness probe can restart it |
| storage.containerProfileMigrationStartupProbe.failureThreshold | int | `60` | See `storage.containerProfileMigrationStartupProbe.periodSeconds` |
| storage.mcp.callTimeout | string | `""` | Longest one MCP tool call may run, as a duration such as `30s`; empty keeps storage's default (20s); needs storage v0.0.391 or later |
| storage.mcp.enabled | bool | `false` | Serve the read-only [MCP endpoint for AI agents](#mcp-endpoint-for-ai-agents) |
| storage.mcp.maxResponseBytes | int | `0` | Largest MCP tool result in bytes; 0 keeps storage's default (262144, 256 KiB); needs storage v0.0.391 or later |
| storage.mcp.maxRunning | int | `0` | MCP calls storage runs at once, apart from its other requests; 0 keeps storage's default (1); needs storage v0.0.398 or later |
| storage.mcp.maxWaiting | string | `""` | MCP calls that wait for a free slot (0: none wait); empty keeps storage's default (10); needs storage v0.0.398 or later |
| storage.mcp.maxWait | string | `""` | Longest an MCP call waits for a slot before it gets HTTP 429, as a duration such as `30s`; empty keeps storage's default (30s); needs storage v0.0.398 or later |
| storage.mcp.readerClusterRoles | bool | `true` | With `storage.mcp.enabled`, create the `kubescape-mcp-reader` and `kubescape-mcp-runtime-reader` ClusterRoles |
| nodeAgent.autoscaler.bottlerocketAutoDetect | bool | `true` | When the autoscaler is enabled, auto-detect AWS Bottlerocket nodes and set `seLinuxType: super_t` on the node-agent DaemonSet rendered for that node group, so you don't need to `--set nodeAgent.seLinuxType=super_t` manually |
| nodeAgent.config.httpExporterConfig.tokenFile | string | `"/var/run/secrets/kubescape.io/api-token/token"` | Projected service-account token that node-agent and the operator send to the synchronizer HTTP endpoint (see `global.apiAuth`) |
| nodeAgent.updateStrategy.maxUnavailable | int or string | `1` | The node-agent DaemonSets (the single one, the `multipleDaemonSets` ones and the autoscaler template; not the `capabilities.testing.nodeAgentMultiplication` Deployment) always update with `type: RollingUpdate` and `maxSurge: 0`. This sets `maxUnavailable`: an integer from 1 to 2147483647 (int32) or a percentage from `1%` to `100%`. node-agent requires one node-agent per node at a time (node-agent [docs/features/sandbox-policy.md](https://github.com/kubescape/node-agent/blob/main/docs/features/sandbox-policy.md), "One node-agent per node at a time": do not set `maxSurge` above 0); with overlapping agents the old one could still mark newer pods. The chart exposes no `maxSurge`: the render fails if `nodeAgent.updateStrategy.maxSurge` is set to anything but 0, or `nodeAgent.updateStrategy.type` to anything but `RollingUpdate`. While a node's agent is replaced, that node has no agent; with the NRI start gate and the runtime's `required_plugins`, pod creates there are refused until the new agent registers. |
| nodeAgent.gVisorStart.enabled | bool | `false` | Experimental start collection on prepared self-managed Linux nodes. Requires an image containing node-agent #1069. See [setup and validation](../../docs/features/gvisor-start-source.md). |
| nodeAgent.gVisorStart.socketDirectory | string | `/run/kubescape/gvisor` | Pre-created root-owned 0700 host directory. Mounted as `Directory`; the receiver uses `events.sock` inside it. |
| nodeAgent.gVisorStart.runtimeEndpoint | string | `""` | Absolute local CRI socket path, or empty to reuse node-agent's detected runtime endpoint and existing mounts. |
| nodeAgent.gVisorStart.runtimeHandler | string | `runsc` | Expected CRI runtime handler. |
| nodeAgent.gVisorStart.stopObservations | bool | `false` | Also export container stops matched to verified starts. Requires `nodeAgent.gVisorStart.enabled`, an image containing node-agent #1094 and the extra trace points described in [setup and validation](../../docs/features/gvisor-start-source.md#stop-observations). |
| nodeAgent.sandboxPolicy.enabled | bool | `false` | Enable node-agent sandbox policy (exec enforcement, and the privilege, network and file sections; needs the SandboxPolicy CRDs, node-agent #1054 for exec and node-agent #1067 for the sections, which older releases ignore). Writes the `sandboxPolicy*` config keys below, grants the SandboxPolicy RBAC (read SandboxPolicy, ClusterSandboxPolicy and SandboxPolicyClasses; create SandboxPolicyNodeStatus and update its status) and sets `mountPropagation: HostToContainer` on the node-agent `/host` and `/run` volumeMounts, which node-agent sandbox policy requires (it fails closed without it). The `sandboxPolicy*` keys cannot also be set through `nodeAgent.config.extra`. With it (or `capabilities.sandboxGateway`) on, node-agent's default CPU limit is raised, never its request: `nodeAgent.resources.limits.cpu` `500m` to `1000m`, and in autoscaler mode `resourcePercentages.limitCPU` `5` to `25` (about 1 CPU on a 4-CPU node); other values are kept, but an explicit `500m` or `5` equals the default and is raised too. Throttled at the old limit, node-agent missed its gateway health probe (400 ms) and `/livez`. |
| nodeAgent.sandboxPolicy.image | string | `""` | The per-binding enforce_exec owner image (`sandboxPolicyImage`). Not needed from node-agent v0.3.389 on, which runs the shared engine from its compiled-in product images (node-agent #1101); required with an earlier release. |
| nodeAgent.sandboxPolicy.privilegeImage | string | `ghcr.io/inspektor-gadget/gadget/enforce_privilege:latest` | `sandboxPolicyPrivilegeImage`: the privilege section gadget. node-agent loads it from the `tracers.tar` in its own image, not from a registry. An empty name turns the section off (node-agent refuses its policies with `PrivilegeNotConfigured`). |
| nodeAgent.sandboxPolicy.networkImage | string | `ghcr.io/inspektor-gadget/gadget/enforce_network:latest` | `sandboxPolicyNetworkImage`: the network section gadget, from the node-agent `tracers.tar`. An empty name turns the section off (`NetworkNotConfigured`). |
| nodeAgent.sandboxPolicy.fileImage | string | `ghcr.io/inspektor-gadget/gadget/enforce_file:latest` | `sandboxPolicyFileImage`: the file section gadget, from the node-agent `tracers.tar`. An empty name turns the section off (`FileNotConfigured`). |
| nodeAgent.sandboxPolicy.runtimeHelperExemption | bool | `false` | `sandboxPolicyRuntimeHelperExemption`: the node operator's consent to exempt OCI runtime hooks in a pod's cgroup from the privilege section. When `false`, a Strict privilege section judges the hooks too. |
| nodeAgent.sandboxPolicy.startGate.enabled | bool | `false` | `sandboxPolicyStartGateEnabled`: run node-agent's NRI start gate, which binds exec enforcement before a Strict pod's container starts. The gate needs containerd 2.0 or later on the nodes. containerd 1.7 is not supported: builds that link containerd/nri older than v0.7.0 (upstream 1.7.25 and earlier, and distribution builds such as Debian's `1.7.24~ds1`) send NRI no plugin request timeout, so node-agent refuses the connection ("request timeout 0s leaves no work budget") and the gate stays `Unavailable` (fail closed). Upstream 1.7.26 and later send one and can connect, but are untested and unsupported. The containerd drop-in needs 2.2 or later. The chart adds `CAP_DAC_READ_SEARCH` to node-agent's container with the gate on: the gate's cgroup-gone check opens cgroup v2 handles (`open_by_handle_at`), and its self-test refuses to enable the gate without the capability. Needs node-agent v0.3.422 or later (kubescape/node-agent#1239 and #1240), the chart's default image; an older node-agent ignores the `startGate.*` keys and reports no start gate status. Requires `sandboxPolicy.enabled` (the render fails otherwise). On a node-agent with the gate, a runtime without NRI enabled leaves the gate reported `Unavailable`. Once the gate ran on a node, a node record keeps its cleanup rules after it is turned off, until an authorized fence retirement or a reboot (see "NRI start gate" in node-agent's [docs/features/sandbox-policy.md](https://github.com/kubescape/node-agent/blob/main/docs/features/sandbox-policy.md)). To turn the gate off, clear `startGate.exemptionAnnotation` as well. The start gate keys (`sandboxPolicyStartGateEnabled`, `sandboxPolicyStartGateExemptionAnnotation`, `sandboxPolicyStartGateStartupTaint`) are refused in `nodeAgent.config.extra`, with `sandboxPolicy.enabled` on or off. With `sandboxPolicy.enabled`, node-agent is granted `patch` on `nodes` whether or not the gate is on: it merge-patches only the `sandbox.kubescape.io/start-gate` label on its own Node and, with `startGate.startupTaint.enabled`, JSON-patches its own Node's `spec.taints` to remove only the `<key>:NoSchedule` startup taint (with a `test` of the taints it read). It must still be able to remove that label after the gate is turned off. A ClusterRole cannot limit that grant to the agent's own Node. With `sandboxPolicy.enabled` turned off, the grant is gone and no sandbox service runs, so a stale label stays: remove it with `kubectl label node <node> sandbox.kubescape.io/start-gate-`. |
| nodeAgent.sandboxPolicy.startGate.exemptionAnnotation | string | `""` | `sandboxPolicyStartGateExemptionAnnotation`: pods carrying this annotation key are not held by the gate. Empty (the default): no pod is exempt. Requires `startGate.enabled`. A lowercase DNS subdomain of at most 63 characters (node-agent needs `<key>` and `<key>/pod` to be qualified annotation names; the render fails otherwise). It must equal the runtime's NRI default validator `tolerate_missing_plugins_annotation` (containerd: `[plugins.'io.containerd.nri.v1.nri'.default_validator]` in the node's containerd config). Setting the key also renders `startGate.exemptionPolicy` (below; node-agent's "Exempt pods" condition (1), an admission restriction on who may set the annotation), the annotation `<key>/pod: "true"` on node-agent's own pod template (node-agent is the plugin the runtime requires, so its own pod must tolerate the plugin's absence), and the containerd drop-in ConfigMap `<nodeAgent.name>-containerd-nri-validator` (condition (2): the runtime's setting rendered from the same value; see [NRI start gate: containerd drop-in](#nri-start-gate-containerd-drop-in)). The chart writes nothing to the nodes. **Set the key only if** node provisioning will install that drop-in on every node from this same value. Set the key and roll the chart out first; install the drop-in after that (step 1 of the order there). Until then, a node without the drop-in, or with another key, keeps the runtime and node-agent out of step. Install and remove it in the order given there, or pod creation is locked out on the nodes that have it. |
| nodeAgent.sandboxPolicy.startGate.additionalRequiredPlugins | list | `[]` | Other NRI plugins the containerd drop-in requires, rendered after `"10-kubescape-start-gate"` in its `required_plugins`. The drop-in's list replaces any `required_plugins` list in the root containerd config, so list here every other NRI plugin the nodes already require, or that requirement is dropped (see [NRI start gate: containerd drop-in](#nri-start-gate-containerd-drop-in), "Merging"). Each entry is `<idx>-<name>` (two-digit index) or `<name>`, matching `^([0-9]{2}-)?[a-z0-9][a-z0-9._-]*$`, and a leading number must be exactly two digits (`5-name` and `123-name` are refused as mistyped indexes); no duplicates, and not `kubescape-start-gate` in any form (always required). Needs `startGate.exemptionAnnotation`; the render fails otherwise. Each plugin listed here brings the same lockout and ordering hazard as the gate: while it is not registered on a node, containerd refuses every container whose pod lacks the exemption annotation. The exemption annotation tolerates all required plugins, not only the gate: containerd accepts the container before it checks the list. |
| nodeAgent.sandboxPolicy.startGate.startupTaint.enabled | bool | `false` | `sandboxPolicyStartGateStartupTaint`: opt in to the startup taint that node provisioning puts on new nodes; node-agent removes it on the start gate's first `Connected`. Renders the key into node-agent's config and appends a matching `NoSchedule` toleration to node-agent's DaemonSets. With the gate off, node-agent removes a stale taint with the key at start. Needs `sandboxPolicy.enabled` and node-agent v0.3.426 or later; the render fails otherwise (the chart can check only a semver tag: with a tag such as `latest`, make sure the image is v0.3.426 or later, or the taint is never removed). Keep a node pool without the taint for kubescape's storage. See [NRI start gate: startup taint](#nri-start-gate-startup-taint). |
| nodeAgent.sandboxPolicy.startGate.startupTaint.key | string | `sandbox.kubescape.io/start-gate-not-ready` | The taint key: a qualified name (an optional DNS subdomain prefix and `/`, then a name of at most 63 characters). The render fails otherwise. |
| nodeAgent.sandboxPolicy.startGate.startupTaint.effect | string | `NoSchedule` | Only `NoSchedule`; the render fails on `NoExecute` and any other effect. |
| nodeAgent.sandboxPolicy.startGate.exemptionPolicy.allowedNamespaces | list | `[kube-system]` | Rendered only when `startGate.exemptionAnnotation` is set: a ValidatingAdmissionPolicy and its binding (`admissionregistration.k8s.io/v1`). The render fails below Kubernetes 1.30, including a `helm template` without `--kube-version` when the Helm build's default Kubernetes version is below 1.30. It denies a request that adds or changes `<key>`, `<key>/pod` or `<key>/container.<name>` (any value): a Pod CREATE or UPDATE, a `pods/status` UPDATE, a Binding CREATE through `pods/binding` or the legacy `bindings` resource (the API server copies a Binding's annotations onto the pod), or a Deployment, DaemonSet, StatefulSet, ReplicaSet, Job or CronJob pod template CREATE or UPDATE. It admits it when the object is in one of these namespaces (the only way a Binding is allowed), its pod runs as one of `allowedServiceAccounts`, or it is a mirror pod. Removing an exemption is allowed, and so is an update that leaves the exemption forms and the pod's service account unchanged; outside the allowed namespaces, an object that carries an exemption may not move to a service account that is not allowed (a mirror pod is admitted regardless; in an allowed namespace the namespace check admits the move). Every pod in a listed namespace may carry the exemption: the default covers the bootstrap inventory in kube-system (CNI, kube-proxy, CoreDNS, CSI node plugins; node-agent's "Exempt pods" in [docs/features/sandbox-policy.md](https://github.com/kubescape/node-agent/blob/main/docs/features/sandbox-policy.md)), but trusts every workload there and anyone who can create pods there. To narrow it, set `[]` and list those components' service accounts in `allowedServiceAccounts` (their names depend on the distribution). Mirror pods (annotation `kubernetes.io/config.mirror`, created by a node: `system:node:*` in group `system:nodes`) are admitted: the kubelet runs a static pod from the node's manifest, not from the API object, so admission cannot restrict static pods; whoever can write the node's manifest directory decides. `failurePolicy: Fail`: a matched request the policy cannot evaluate is denied, which can block Pod, binding and workload writes cluster-wide until the policy is fixed or removed. Every kubelet pod status write is evaluated too (a small in-process cost). The policy matches only the resources listed above: a future Kubernetes subresource, or an aggregated API, that writes pod annotations is not covered until the policy matches it too. |
| nodeAgent.sandboxPolicy.startGate.exemptionPolicy.allowedServiceAccounts | list | `[]` | `<namespace>/<serviceaccount>` entries whose pods may carry the exemption. node-agent's own service account (`<ksNamespace>/<nodeAgent.name>`) is always allowed: the gate's own pod must start where the runtime requires the plugin. So is kubescape storage's (`<ksNamespace>/<storage.name>`, when storage is enabled), which the chart exempts because node-agent waits for it before it registers the gate, and the operator's (`<ksNamespace>/<operator.name>`, when the operator is enabled), which the chart exempts in autoscaler mode because it creates node-agent's DaemonSets. It is the service account in the pod spec (or pod template), not the requester, because controllers create pods on a workload's behalf. An entry, node-agent's included, is only as strong as pod-create RBAC in its namespace: anyone who can create pods there can set that `serviceAccountName`. Run allowed components in dedicated namespaces. |
| nodeAgent.sandboxPolicy.containerdSocket | string | `/run/containerd/containerd.sock` | `sandboxPolicyContainerdSocket`: an absolute path other than `/` (the chart refuses anything else; node-agent also requires it canonical). |
| nodeAgent.sandboxPolicy.controlRoot | string | `""` | `sandboxPolicyControlRoot`: the legacy cgroup control root. node-agent v0.3.389 and later read none (empty by default); an earlier release requires one, for example `/sys/fs/cgroup/kubescape-sandbox-policy`. A set path must be absolute and not `/` (node-agent also requires it canonical). |
| nodeAgent.sandboxPolicy.maxOwners | int | `0` | `sandboxPolicyMaxOwners`, a non-negative integer; `0` keeps node-agent's default (IG's legacy owner hard cap), and node-agent refuses a value above that cap. |
| nodeAgent.sandboxPolicy.fileWriteActivity.maxPathsPerContainerHour | int | `200` | `sandboxPolicyFileWriteActivity`: most file-write activity rows of one container in one hour; more paths go to one overflow row. Counting is on only for workloads a policy with the annotation `kubescape.io/file-write-activity: "true"` selects. A positive integer; node-agent refuses more than 2000. If any of the three caps is out of range, node-agent warns and uses the defaults for all three. Memory worst case is about 90 MB at the defaults and about 1.8 GB at the maximums. |
| nodeAgent.sandboxPolicy.fileWriteActivity.maxFilesPerDirectory | int | `20` | Distinct files of one directory kept by name; one more folds the directory to `dir/**`. A positive integer; node-agent refuses more than 1000. |
| nodeAgent.sandboxPolicy.fileWriteActivity.maxContainersPerHour | int | `250` | Most containers counted in one hour on a node. A positive integer; node-agent refuses more than 500. |
| nodeAgent.config.dnsRuleForwarding.enabled | bool | `false` | Forward DNS queries and error responses (NXDOMAIN, SERVFAIL, REFUSED) to rule evaluation, so rules can catch DNS exfiltration and tunneling that never gets an answer. Only rule expressions with `eventType: "dnsQuery"` see these events; existing `dns` rules keep seeing answered responses, and none of the default rules use `dnsQuery` yet, so add your own. Requires `capabilities.runtimeDetection=enable`, the DNS tracer and node-agent with kubescape/node-agent#1028 (the default image has it). See the [node-agent docs](https://github.com/kubescape/node-agent/blob/main/docs/features/dns-query-rule-forwarding.md) |
| nodeAgent.config.dnsRuleForwarding.excludedSuffixes | list | `[]` | Extra name suffixes that are never forwarded (e.g. `ec2.internal`), on top of the built-in `cluster.local`, `in-addr.arpa` and `ip6.arpa` zones |
| nodeAgent.config.hostSensor.enabled | bool | `true` | Defines `KS_ENABLE_HOST_SCANNER` in kubescape to enable [host scanner feature](https://kubescape.io/docs/components/host-sensor/)
| nodeAgent.config.hostSensor.excludedSensors | list | `[]` | Host sensors that node-agent skips, by kind, while the other sensors keep running. For example, set `[KubeProxyInfo]` on clusters without kube-proxy (such as Cilium's kube-proxy replacement), where that sensor fails on every interval. Valid kinds: `OsReleaseFile`, `KernelVersion`, `LinuxSecurityHardeningStatus`, `OpenPortsList`, `LinuxKernelVariables`, `KubeletInfo`, `KubeProxyInfo`, `ControlPlaneInfo`, `CloudProviderInfo`, `CNIInfo`. Existing host-data objects of an excluded kind are not cleared; they are removed only when their Node is deleted. Needs node-agent with kubescape/node-agent#984 (the default image has it) |
| nodeAgent.config.tracers.capSys | string | `enable` | Allow capSys tracing when required by enabled node-agent features. Set to disable to force-disable the capSys tracer |
| nodeAgent.config.tracers.dns | string | `enable` | Allow dns tracing when required by enabled node-agent features. Set to disable to force-disable the dns tracer |
| nodeAgent.config.tracers.exec | string | `enable` | Allow exec tracing when required by enabled node-agent features. Set to disable to force-disable the exec tracer |
| nodeAgent.config.tracers.exit | string | `enable` | Allow exit tracing when required by enabled node-agent features. Set to disable to force-disable the exit tracer |
| nodeAgent.config.tracers.fork | string | `enable` | Allow fork tracing when required by enabled node-agent features. Set to disable to force-disable the fork tracer |
| nodeAgent.config.tracers.hardlink | string | `enable` | Allow hardlink tracing when required by enabled node-agent features. Set to disable to force-disable the hardlink tracer |
| nodeAgent.config.tracers.http | string | `enable` | Allow HTTP tracing when required by enabled node-agent features. Set to disable to force-disable the HTTP tracer |
| nodeAgent.config.tracers.iouring | string | `enable` | Allow io_uring tracing when required by enabled node-agent features. Set to disable to force-disable the io_uring tracer |
| nodeAgent.config.tracers.network | string | `enable` | Allow network tracing when required by enabled node-agent features. Set to disable to force-disable the network tracer |
| nodeAgent.config.tracers.open | string | `enable` | Allow file-open tracing when required by enabled node-agent features. Set to disable to force-disable the file-open tracer |
| nodeAgent.config.tracers.ptrace | string | `enable` | Allow ptrace tracing when required by enabled node-agent features. Set to disable to force-disable the ptrace tracer |
| nodeAgent.config.tracers.randomx | string | `enable` | Allow RandomX tracing when required by enabled node-agent features. Set to disable to force-disable the RandomX tracer |
| nodeAgent.config.tracers.seccomp | string | `enable` | Allow seccomp tracing when required by enabled node-agent features. Set to disable to force-disable the seccomp tracer |
| nodeAgent.config.tracers.ssh | string | `enable` | Allow SSH tracing when required by enabled node-agent features. Set to disable to force-disable the SSH tracer |
| nodeAgent.config.tracers.symlink | string | `enable` | Allow symlink tracing when required by enabled node-agent features. Set to disable to force-disable the symlink tracer |
| nodeAgent.config.tracers.kmod | string | `enable` | Allow kernel module tracing when required by enabled node-agent features. Set to disable to force-disable the kernel module tracer |
| nodeAgent.config.tracers.unshare | string | `enable` | Allow unshare tracing when required by enabled node-agent features. Set to disable to force-disable the unshare tracer |
| nodeAgent.config.tracers.bpf | string | `enable` | Allow BPF tracing when required by enabled node-agent features. Set to disable to force-disable the BPF tracer |
| nodeAgent.config.tracers.top | string | `enable` | Allow top tracing when required by enabled node-agent features. Set to disable to force-disable the top tracer |
| prometheusExporter.networkPolicy.prometheusIngressFrom | list | `[]` | NetworkPolicyPeer list that narrows the Prometheus scrape ingress on the prometheus-exporter metrics port; empty keeps it unrestricted (from anywhere). See docs/features/network-policies.md |
| prometheusExporter.serviceMonitor.enabled | bool | `false` | enable/disable service monitor for prometheus-exporter integration |
| awsIamRoleArn | string | `nil` | AWS IAM arn role |
| cloudProviderMetadata.secretRef.name | string | `nil` | secret name to define values for the provider's metadata |
| cloudProviderMetadata.cloudRegion | string or through `cloudProviderMetadata.secretRef.cloudRegionKey` if `cloudProviderMetadata.secretRef.name` is set | `nil` | cloud region |
| cloudProviderMetadata.gkeProject | string or through `cloudProviderMetadata.secretRef.gkeProjectKey` if `cloudProviderMetadata.secretRef.name` is set | `nil` | GKE project |
| cloudProviderMetadata.gkeServiceAccount | string | `nil` | GKE service account |
| cloudProviderMetadata.aksSubscriptionID | string or through `cloudProviderMetadata.secretRef.subscriptionIdKey` if `cloudProviderMetadata.secretRef.name` is set | `nil` | AKS subscription ID |
| cloudProviderMetadata.aksResourceGroup | string or through `cloudProviderMetadata.secretRef.resourceGroupKey` if `cloudProviderMetadata.secretRef.name` is set | `nil` | AKS resource group |
| cloudProviderMetadata.aksClientID | string or through `cloudProviderMetadata.secretRef.clientIdKey` if `cloudProviderMetadata.secretRef.name` is set | `nil` | AKS client ID |
| cloudProviderMetadata.aksClientSecret | string or through `cloudProviderMetadata.secretRef.clientSecretKey` if `cloudProviderMetadata.secretRef.name` is set | `nil` | AKS client secret |
| cloudProviderMetadata.aksTenantID | string or through `cloudProviderMetadata.secretRef.tenantIdKey` if `cloudProviderMetadata.secretRef.name` is set | `nil` | AKS tenant ID |
| cloudProviderMetadata.aksWorkloadIdentityClientID | string | `nil` | Azure Workload Identity client ID federated with the kubevuln ServiceAccount, used to pull images from private Azure Container Registries without static credentials. Annotates the kubevuln ServiceAccount with `azure.workload.identity/client-id` and labels the kubevuln pod with `azure.workload.identity/use: "true"`. Requires the Azure Workload Identity webhook and `kubevuln.image.tag` v0.3.545 or later (the first kubevuln release with kubevuln#1163). Ignored when `cloudProviderMetadata.awsIamRoleArn` or `cloudProviderMetadata.gkeServiceAccount` is set, since those take precedence on the kubevuln ServiceAccount. Configured inline; not affected by `cloudProviderMetadata.secretRef` |
| cloudProviderMetadata.aksWorkloadIdentityTenantID | string | `nil` | Azure Workload Identity tenant ID (optional). Annotates the kubevuln ServiceAccount with `azure.workload.identity/tenant-id`. Configured inline; not affected by `cloudProviderMetadata.secretRef` |
| volumes | object | `[]` | Additional volumes for all containers |
| volumeMounts | object | `[]` | Additional volumeMounts for all containers |
| imageScanning.privateRegistries.credentials | object | `[]` | Credentials for scanning images pulled from private container registries. This configuration is not needed when using `imagePullSecrets`|
| imageScanning.privateRegistries.credentials.registry | string | `nil` | URL of the private container registry.|
| imageScanning.privateRegistries.credentials.username | string | `nil` | Username/Client ID for authentication.|
| imageScanning.privateRegistries.credentials.password | string | `nil` | Password/Token/Client Secret for authentication.|
| imageScanning.privateRegistries.credentials.skipTlsVerify | bool | `false` | Skip TLS certificate verification |
| imageScanning.privateRegistries.credentials.insecure | bool | `false` | Use HTTP instead of HTTPS |
| configurations.priorityClass.enabled | bool | `true` | Add priority class to the installed components |
| configurations.priorityClass.daemonset | int | 100000100 | PriorityClass of the DaemonSet, this should be higher than the other components so the DaemonSet will schedule on all nodes |

# In-cluster components overview

An overview of each in-cluster component which is part of the Kubescape platform helm chart.
Follow the repository link for in-depth information on a specific component.

---

## High-level Architecture Diagram

```mermaid
graph TB

  client([client]) .-> dashboard
  masterSync .- sync
  sync --- store

  subgraph Cluster
    agent@{shape: procs, label: "Node Agent"}
    sync(Synchronizer)
    operator(Operator)
    k8sApi(Kubernetes API);
    kubevuln(Kubevuln)
    ks(Kubescape)
    store(Storage)
    store --- agent
    store --- operator
    operator -->|scan cluster| ks
    operator -->|scan images| kubevuln
    operator --- k8sApi
    ks --> k8sApi
  end;

subgraph Backend
    er(CloudEndpoint)
    dashboard(Dashboard) --> bus(Event Bus) --> masterSync("Master Synchronizer")
    ks --> er
    kubevuln --> er
  end;

  classDef k8s fill:#326ce5,stroke:#fff,stroke-width:1px,color:#fff;
  classDef plain fill:#ddd,stroke:#fff,stroke-width:1px,color:#000;
  class k8sApi k8s
  class agent,ks,operator,sync,masterSync,kollector,kubevuln,er,dashboard,store,bus plain
```

---

## [Synchronizer](https://github.com/kubescape/synchronizer)

* **Resource Kind:** `Deployment`
* **Communication:** gRPC, REST API, Websocket
* **Responsibility:** This component is an optional part of the Kubescape Operator. It enables users to replicate the Kubernetes objects in the cluster (somewhat like `rsync`) to a remote service. It is used for collecting the Kubescape Operator objects by central services monitoring multiple clusters.

In our architecture, the Synchronizer acts both as a server and a client, depending on its running configuration:

* Master Synchronizer: Refers to the instance running in the backend.
* In-cluster Synchronizer: Refers to the instance running in the cluster.
  Registered to the Master Synchronizer using a websocket; Synchronizes Kubernetes objects and virtual objects,
  this enables executing actions in runtime.

A Master Synchronizer communicates with multiple in-cluster Synchronizers.

```mermaid
graph TB
  subgraph Backend
    dashboard(Dashboard)
    event(Event Bus)
    masterSync("Synchronizer (Master)")
  end
   subgraph Cluster N
    sync3("Synchronizer (In-cluster)")
    store3(Storage)
  end;
  subgraph Cluster 2
    sync2("Synchronizer (In-cluster)")
    store2(Storage)
  end;
  subgraph Cluster 1
    sync1("Synchronizer (In-cluster)")
    store1(Storage)
  end;

  dashboard --> event --> masterSync
  masterSync .- sync1
  masterSync .- sync2
  masterSync .- sync3
  sync1 --- store1
  sync2 --- store2
  sync3 --- store3


  classDef k8s fill:#326ce5,stroke:#fff,stroke-width:1px,color:#fff;
  classDef plain fill:#ddd,stroke:#fff,stroke-width:1px,color:#000;
  class k8sApi k8s
  class event,ks,store1,dashboard,store2,store3 plain
```

---

## [Storage](https://github.com/kubescape/storage)

* **Resource Kind:** `Deployment` (singleton)
* **Communication:** gRPC, REST API
* **Responsibility:** This component is a Kubernetes [aggregated API extension](https://kubernetes.io/docs/concepts/extend-kubernetes/api-extension/apiserver-aggregation/) service. It stores the different objects produced by the other components and stores them on a volume as files and SQLite. It is a singleton component in the current implementation and cannot be scaled horizontaly, but it is running in 10k node clusters.

```mermaid
graph TD


subgraph Cluster
  agent@{shape: procs, label: "Node Agent"}
  k8sApi(Kubernetes API)
  etcd(ETCD)
  file(Files)
  sqlite(SQLite)
  store(Storage)
  sync(Synchronizer)
end;

  agent .->|Store results| k8sApi --- store <--> file
  store <--> sqlite
  k8sApi <--> etcd
  sync .->|Synchronize| k8sApi
  kubectl .- k8sApi
  k9s .- k8sApi
  Lens .- k8sApi
  Headlamp .- k8sApi

classDef k8s fill:#326ce5,stroke:#fff,stroke-width:1px,color:#fff;
classDef plain fill:#ddd,stroke:#fff,stroke-width:1px,color:#000;
class k8sApi k8s
class agent,kubectl,Lens,Headlamp,sync,etcd,file,k9s,sqlite plain
```

---

## [Operator](https://github.com/kubescape/operator)

* **Resource Kind:** `Deployment`
* **Communication:** gRPC, REST API
* **Responsibility:** This component is in charge of command and control of the scans in the cluster. There are multiple configuration options when and what to scan in the cluster. This component is in charge of orchestrating these activities by triggering the *Kubescape* and the *KubeVuln* components.

```mermaid
graph TB
  subgraph Cluster
    store(Storage)
    sync(Synchronizer)
    operator(Operator)
    k8sApi(Kubernetes API);
    kubevuln(Kubevuln)
    ks(Kubescape)
    urlCm{{ConfigMap<br>URLs }}
    recurringTempCm{{ConfigMap<br>Recur. Scan Template }}
    recurringScanCj{{CronJob<br>Recurring Scan }}
  end;
    masterSync(Master Synchronizer) .- sync --- store
    store ---> operator
    recurringScanCj ---> operator
    operator -->|scan cluster| ks
    operator -->|scan images| kubevuln
    operator --> k8sApi
    operator --- urlCm
    operator --- recurringTempCm

  classDef k8s fill:#326ce5,stroke:#fff,stroke-width:1px,color:#fff;
  classDef plain fill:#ddd,stroke:#fff,stroke-width:1px,color:#000;
  class k8sApi k8s
  class ks,store,masterSync,kollector,urlCm,recurringScanCj,recurringTempCm,kubevuln,er,dashboard,sync plain
```

---

## [Kubevuln](https://github.com/kubescape/kubevuln/)

* **Resource Kind:** `Deployment`
* **Communication:** gRPC, REST API
* **Responsibility:** This component is in charge of the image vulnerability scanning. It can either produce SBOM object in the *Storage* and match the SBOM entries with vulnerabilities, or relies on the *Node agent* to generate SBOM objects on the nodes and then produce vulnerability manfiests and VEX. All the results are stored in the *Storage* component via the Kubernetes API and optionally sent to external API endpoints.

```mermaid
graph TB

subgraph Cluster
    kubevuln(Kubevuln)
    k8sApi(Kubernetes API)
    operator(Operator)
    store(Storage)
    sync(Synchronizer)
    urlCm{{ConfigMap<br>URLs }}
    recurringScanCj{{CronJob<br>Recurring Scan }}
    recurringScanCm{{ConfigMap<br>Recurring Scan }}
    recurringTempCm{{ConfigMap<br>Recurring Scan Template }}

end

masterSync .- sync
sync .- store .-|Scan Notification| operator
operator -->|Collect NS, Images|k8sApi
operator -->|Start Scan| kubevuln
operator --- urlCm
urlCm --- kubevuln
recurringTempCm --- operator
recurringScanCj -->|Scan Notification| operator
recurringScanCm --- recurringScanCj

subgraph Backend
    er(CloudEndpoint)
    masterSync("Master Synchronizer")
    kubevuln -->|Scan Results| er
end;

classDef k8s fill:#326ce5,stroke:#fff,stroke-width:1px,color:#fff;
classDef plain fill:#ddd,stroke:#fff,stroke-width:1px,color:#000

class k8sApi k8s
class urlCm,recurringScanCm,operator,er,sync,masterSync,recurringScanCj,recurringTempCm,store plain


```

---

## [Kubescape](https://github.com/kubescape/kubescape/tree/master/httphandler)

* **Resource Kind:** `Deployment`
* **Communication:** gRPC, REST API
* **Responsibility:** This component is in charge of configuration and host scanning. It is, like the CLI, uses [OPA engine](https://github.com/open-policy-agent/opa) to run the project's own Rego library of rules. It also scans the Kubernetes host to validate their configurations. The output of the scans are stored in the *Storage* component via the Kubernetes API and optionally sent to external API endpoints.

```mermaid
graph TB

subgraph Cluster
    ks(Kubescape)
    k8sApi(Kubernetes API)
    operator(Operator)
    store(Storage)
    sync(Synchronizer)
    ksCm{{ConfigMap<br>Kubescape }}
    recurringScanCj{{CronJob<br>Recurring Scan }}
    recurringScanCm{{ConfigMap<br>Recurring Scan }}
    recurringTempCm{{ConfigMap<br>Recurring Scan Template }}
end

masterSync .- sync
sync .- store .-|Scan Notification| operator
operator -->|Start Scan| ks
ks-->|Collect Cluster Info|k8sApi
ksCm --- ks
recurringTempCm --- operator
recurringScanCj -->|Scan Notification| operator
recurringScanCm --- recurringScanCj
subgraph Backend
    er(CloudEndpoint)
    masterSync("Master Synchronizer")
    ks -->|Scan Results| er
end;

classDef k8s fill:#326ce5,stroke:#fff,stroke-width:1px,color:#fff;
classDef plain fill:#ddd,stroke:#fff,stroke-width:1px,color:#000

class k8sApi k8s
class ksCm,recurringScanCm,operator,er,store,masterSync,recurringScanCj,recurringTempCm,sync plain


```

---

## [Node Agent](https://github.com/kubescape/node-agent)

* **Resource Kind:** `Daemonset`
* **Communication:** gRPC, REST API
* **Responsibility:** This component has multiple purposes all bound to information available on Kubernetes nodes:
  * Produces SBOMs from the images avialable on the node (used by *KubeVuln*)
  * Produces information from the configurations of the Linux host of the Kubernetes node (used by *Kubescape*)
  * Creates *ApplicationProfile* using [Inspektor Gadget](https://inspektor-gadget.io) and eBPF. These profiles log the behavior of each container on the node (file access, processes launched, capabilities used, system calls done) into *ApplicationProfile* objects stored in the *Storage* component via the Kubernetes API and optionally sent to external API endpoints.
  * Creates *NetworkNeighborhood* objects using [Inspektor Gadget](https://inspektor-gadget.io) and eBPF. These profiles log the network activity of each container and they stored as objects in the *Storage* component via the Kubernetes API and optionally sent to external API endpoints.
  * Monitors container activity via eBPF and evaluates them using its own rule engine that combines static detection rules and anomaly detection to produce alerts that can be exported to AlertManager, Syslog, HTTP endpoints, STDOUT stream and other.

```mermaid
graph TD
subgraph Cluster
  k8sApi(Kubernetes API)
  subgraph Node1
    container11 .- linux1
    container12 .- linux1
    linux1(Linux Kernel) ---|eBPF| node1(Node Agent)
  end
  subgraph Node2
    container21 .- linux2
    container22 .- linux2
    linux2(Linux Kernel) ---|eBPF| node2(Node Agent)
  end
  subgraph Node3
    container31 .- linux3
    container32 .- linux3
    linux3(Linux Kernel) ---|eBPF| node3(Node Agent)
    store(Storage)
  end
end;

node1 --> k8sApi
node2 --> k8sApi
node3 --> k8sApi
k8sApi --> store

classDef k8s fill:#326ce5,stroke:#fff,stroke-width:1px,color:#fff;
classDef plain fill:#ddd,stroke:#fff,stroke-width:1px,color:#000;
class k8sApi k8s
class container11,container12,container21,container22,container31,container32,linux1,linux2,linux3,store plain
```

---

## Kubernetes API

Some in-cluster components communicate with the Kubernetes API server for different purposes:

* Operator

  Creates/updates/deletes resources for recurring scan purposes (CronJobs, ConfigMaps). Collects required information (NS, image names/tags) for Kubevuln's image scanning.

* Kubescape

  Collects namespaces, workloads, RBAC etc. required for cluster scans.

---

## Backend components

The backend components are running in [Kubescape's SaaS offering](https://cloud.armosec.io/).

### Dashboard

* REST API service

### CloudEndpoint

* **Responsibility:** Receive and process Kubescape & Kubevuln scan results.
* **Communication:** REST API

---

## Logging and troubleshooting

Each component writes logs to the standard output.

Every action has a generated `jobId` which is written to the log.

An action which creates sub-action(s), will be created with a different `jobId` but with a `parentId` which will correlate to the parent action's `jobId`.

### Distroless images

Each component is built as a distroless image. This means that the image does not contain any shell or package manager. This is done for security reasons.

In order to troubleshoot a component, you can use the `kubectl debug` command to add an [ephemeral container](https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/#ephemeral-container) to the pod and run a shell in it:

```bash
kubectl -n kubescape debug -it <pod-name> --image=docker.io/busybox --target=<container-name>
```

**Note:** The `--target` parameter must be supported by the Container Runtime.
When not supported, the Ephemeral Container may not be started, or it may be started with an isolated process namespace so that `ps` does not reveal processes in other containers.

Use `kubectl delete` to remove the Pod when you're finished (there is no other way to remove the ephemeral container):

```bash
kubectl -n kubescape delete pod <pod-name>
```

---

## Recurring scans

3 types of recurring scans are supported:

  1. Cluster configuration scanning (Kubescape)
  2. Vulnerability scanning for container images (Kubevuln)
  3. Container registry scanning (Kubevuln)

When creating a recurring scan, the Operator component will create a `ConfigMap` and a `CronJob` from a recurring template ConfigMap. Each scan type comes with a template.

The CronJob itself does not run the scan directly. When a CronJob is ready to run, it will send a REST API request to the Operator component, which will then trigger the relevant scan.

The scan results are then sent by each relevant component to the CloudEndpoint.

---

## Common Issues

* Error starting the container watcher - `(fanotify)`.

  This error is usually caused by the `node-agent` not being able to find `runc` in any of the default paths.
  This can be fixed by adding the path of `runc` to the global configuration [here](#values).
  If you aren't sure where `runc` is located, you can run the following command on the node to find it:

  ```bash
  find / -name runc 2>/dev/null
  ```

  In case you are in an environment where you can't access the node, one solution is to run a privileged pod on the node, and run the command from there. To create a privileged pod, run the following command:

  ```bash
   kubectl run --rm -i --tty busybox --image=busybox --restart=Never --overrides='{"spec": {"template": {"spec": {"containers": [{"securityContext": {"privileged": true} }]}}}}' -- /bin/sh
  ```

  For K3s, the `runc` binary is different from the system one, and is located in `/var/lib/rancher/k3s/data/current/bin/runc`. Given this path, the option to set during the Helm installation is (note the `/host` prefix):

  ```bash
  --set global.overrideRuntimePath="/host/var/lib/rancher/k3s/data/current/bin/runc"
  ```

### Excluding controls from automatic scans

```yaml
excludeControls:
  - C-0069
  - C-0070
```

This installation setting applies to explicit, scheduled, and continuous
operator-triggered scans. Individual `scanV1` requests can add exclusions; an
empty request list does not clear the installation list. Controls are omitted
before evaluation and compliance scoring, using the CLI's `--exclude-controls`
behavior. Exclusions narrow the assessment scope; they do not make checks pass.
The default empty list changes nothing. Non-list, non-string, and blank values
are rejected. The chart defaults select operator `v0.2.307` and Kubescape scanner
`v4.0.23`, which include support for this setting. Keep a compatible pair if
overriding the image versions.

### Azure Workload Identity for ambient ACR authentication

To configure Kubevuln to scan private Azure Container Registries (ACR) using Azure Workload Identity without static credentials (`imagePullSecrets`):

1. **Enable Azure Workload Identity on AKS**: Ensure the Azure Workload Identity mutating webhook and OIDC issuer are enabled on your AKS cluster.
2. **Federate the ServiceAccount**: Establish federated identity credentials linking your Azure Managed Identity (or App Registration) with the `kubevuln` ServiceAccount in the release namespace (e.g. `system:serviceaccount:kubescape:kubevuln`). Ensure the identity has the `AcrPull` role on the target ACR.
3. **Compatible Kubevuln image prerequisite**: Ambient ACR authentication requires the ACR provider introduced in [kubescape/kubevuln#1163](https://github.com/kubescape/kubevuln/pull/1163). The chart defaults to `kubevuln.image.tag: v0.3.615`, which includes ambient ACR authentication.

#### Example `values.yaml`

```yaml
clusterName: my-aks-cluster

cloudProviderMetadata:
  aksWorkloadIdentityClientID: "11111111-2222-3333-4444-555555555555"
  aksWorkloadIdentityTenantID: "66666666-7777-8888-9999-000000000000" # optional

kubevuln:
  image:
    tag: v0.3.566 # any release from v0.3.545 on has the ACR provider
```

Or via Helm CLI:

```bash
helm upgrade --install kubescape kubescape/kubescape-operator \
  -n kubescape --create-namespace \
  --set clusterName=my-aks-cluster \
  --set cloudProviderMetadata.aksWorkloadIdentityClientID="11111111-2222-3333-4444-555555555555" \
  --set cloudProviderMetadata.aksWorkloadIdentityTenantID="66666666-7777-8888-9999-000000000000" \
  --set kubevuln.image.tag=v0.3.566
```

> **Note:**
> - `aksWorkloadIdentityClientID` and `aksWorkloadIdentityTenantID` are configured inline and are not read from `cloudProviderMetadata.secretRef`.
> - If updating an existing installation to enable Workload Identity, restart the Kubevuln pod (`kubectl rollout restart deployment/kubevuln -n kubescape`) to allow the Azure Workload Identity webhook to inject the federated token and environment variables.
