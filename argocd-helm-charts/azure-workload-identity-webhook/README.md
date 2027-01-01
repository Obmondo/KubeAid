# Azure workload identity webhook

[Azure workload identity](https://azure.github.io/azure-workload-identity/docs/) lets pods log in to Azure without a
stored password. This webhook adds the token and the environment variables for it to pods with the label
`azure.workload.identity/use: "true"`.

ClusterAid installs it on self-managed Azure clusters, in the namespace `azure-workload-identity-system`, and writes the
tenant ID. Crossplane creates the managed identities and the OIDC issuer, see
[Azure composite APIs](../crossplane-compositions/README.md#azure-composite-apis). AKS has workload identity built in, so
don't install it there.

If you install it yourself, set the tenant ID. The chart doesn't render without it:

```yaml
workload-identity-webhook:
  azureTenantID: <tenant-id>
```
