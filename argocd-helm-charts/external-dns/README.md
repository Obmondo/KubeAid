# ExternalDNS

[ExternalDNS](https://github.com/kubernetes-sigs/external-dns) creates and updates DNS records for the Ingresses and
Services in the cluster, at a provider such as Cloudflare, Route 53 or Scaleway. Without it, you add a record by hand
for every new hostname.

## What KubeAid adds

- `policy: sync`: ExternalDNS also deletes the records it owns when the Ingress or Service is gone. Set
  `upsert-only` to keep them.
- `txtPrefix: _owner.`: the TXT records that mark ownership get this prefix.
- A `ServiceMonitor`.
- `dnsEndpoints`, for [records that don't come from the cluster](#dns-records).

## Configuration

Set the provider and its credentials. The upstream default is `aws`. Add the Application and the values file as described in
[adding an application](../Readme.md).

```yaml
external-dns:
  provider:
    name: cloudflare
  txtOwnerId: my-cluster
  domainFilters:
    - example.com
  env:
    - name: CF_API_TOKEN
      valueFrom:
        secretKeyRef:
          name: cloudflare-api-token
          key: api-token
```

> [!WARNING]
> Give every cluster its own `txtOwnerId`. Without it they all have the same owner, and with `policy: sync` two
> clusters that share a DNS zone delete each other's records.

`domainFilters` limits ExternalDNS to these zones.

### Configuring external-dns with Cloudflare

1. In the Cloudflare dashboard, open your profile, then **API Tokens**.
2. Create a token with `Zone:Read` and `DNS:Edit`, limited to the zones the cluster needs.
3. Store it, sealed, as the Secret used above, in the namespace of the Application:

   ```sh
   kubectl create secret generic cloudflare-api-token \
     --namespace external-dns --dry-run=client -o yaml \
     --from-literal=api-token=<token> \
     | kubeseal --controller-name sealed-secrets-controller \
       --controller-namespace sealed-secrets -o yaml > cloudflare-api-token.yaml
   ```

Create one token per cluster. You can then revoke them one at a time, and Cloudflare's audit log shows which cluster
made a change. If you can, also give each cluster its own subdomain, such as `az1.example.com` with
`argocd.az1.example.com` below it, so clusters can't create each other's names.

### Other providers

- Scaleway: [docs/scaleway.md](./docs/scaleway.md), including how to move a domain there.
- All others: the [upstream provider list](https://github.com/kubernetes-sigs/external-dns/blob/master/charts/external-dns/README.md#providers).

### DNS records

Some records do not come from a Service or an Ingress, for example an alias or a DMARC record. List them in
`dnsEndpoints`, and the chart puts them in one `DNSEndpoint` in the release namespace. ExternalDNS reads it only with
the `crd` source, and manages only the record types in `managedRecordTypes` (upstream default: `A`, `AAAA` and
`CNAME`):

```yaml
dnsEndpoints:
  - dnsName: www.example.com
    recordType: CNAME
    targets:
      - example.com
  - dnsName: _dmarc.example.com
    recordType: TXT
    recordTTL: 3600
    targets:
      - v=DMARC1; p=none
external-dns:
  sources:
    - service
    - ingress
    - crd
  managedRecordTypes:
    - A
    - AAAA
    - CNAME
    - TXT
```

Put all the values for one name and one record type in the `targets` of one entry.

### Network policies

`networkpolicies: true` creates Calico policies. Besides the API server they only allow HTTPS to `52.0.0.0/8` and
`54.0.0.0/8`, for Route 53, so leave them off with any other provider.

## Check it works

```sh
kubectl -n external-dns logs deploy/external-dns
```

It logs every record it creates, changes or deletes.

## Upgrade

This chart was pinned to upstream `0.14.0` for a while, because `0.14.2` had a CRD sync problem
([external-dns#4488](https://github.com/kubernetes-sigs/external-dns/pull/4488)). That is fixed. When you jump several
versions, check the `DNSEndpoint` CRD after the sync.
