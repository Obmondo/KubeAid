# Teleport kube agent

> [!WARNING]
> Teleport is deprecated in KubeAid. New clusters use [NetBird](../netbird/README.md) with Keycloak for access. This
> chart is only here for existing installations.

Connects a cluster to a central [Teleport](../teleport-cluster/README.md), so that people can reach its Kubernetes API
through Teleport.

## Install

1. Create a join token in Teleport, and seal it into the namespace you install into. The agent doesn't start without
   this Secret:

   ```sh
   kubectl create secret generic teleport-kube-agent-join-token --namespace <namespace> \
     --dry-run=client --from-literal=auth-token=<token> -o yaml \
     | kubeseal --controller-name sealed-secrets-controller --controller-namespace sealed-secrets -o yaml \
     > teleport-kube-agent-join-token.yaml
   ```

   On older clusters the Sealed Secrets controller can be in the `system` namespace, see the
   [sealed-secrets README](../sealed-secrets/README.md#a-note-on-the-controller-namespace).

2. Add the Application as described in [adding an application](../Readme.md), with these values:

   ```yaml
   teleport-kube-agent:
     kubeClusterName: my-cluster
     proxyAddr: teleport.example.com:443
   ```

To use another Secret name, set `teleport-kube-agent.joinTokenSecret.name`.
