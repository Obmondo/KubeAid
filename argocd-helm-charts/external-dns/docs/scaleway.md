# ExternalDNS with Scaleway

## Configuration

```yaml
external-dns:
  provider:
    name: scaleway
  txtOwnerId: my-cluster
  domainFilters:
    - example.com
  env:
    - name: SCW_ACCESS_KEY
      valueFrom:
        secretKeyRef:
          name: scaleway-api-key
          key: SCW_ACCESS_KEY
    - name: SCW_SECRET_KEY
      valueFrom:
        secretKeyRef:
          name: scaleway-api-key
          key: SCW_SECRET_KEY
```

The Secret must be in the namespace of the Application.

## Moving an external domain to Scaleway

An external domain is registered at a different registrar and uses the Scaleway name servers.
If the domain has DNSSEC, it must be unsigned while the name servers change. Do these steps in sequence:

1. Remove the DS record at the registrar. If the old DNS provider is also the registrar, turning off
   DNSSEC there can remove it. Wait until `dig +short DS example.com` shows no record, then wait for
   the TTL of the DS record.
2. Add the domain to `external-dns.domainFilters` and its records to `dnsEndpoints`.
3. At the registrar, change the name servers to `ns0.dom.scw.cloud` and `ns1.dom.scw.cloud`.
   Wait for the longer TTL of the old NS records: at the parent zone and at the old provider.
4. Turn on DNSSEC with the Scaleway [Registrar API](https://www.scaleway.com/en/developers/api/domains-and-dns/registrar-api/).
   Set `SCW_SECRET_KEY` to the secret key of a Scaleway API key. The request has no DS record,
   because [Scaleway makes it](https://pkg.go.dev/github.com/scaleway/scaleway-sdk-go/api/domain/v2beta1#RegistrarAPIEnableDomainDNSSECRequest):

   > For Scaleway nameservers, auto-generated and must be omitted.

   ```sh
   curl -X POST https://api.scaleway.com/domain/v2beta1/domains/example.com/enable-dnssec \
     -H "X-Auth-Token: $SCW_SECRET_KEY" -H 'Content-Type: application/json' -d '{}'
   ```

5. Read the DS record. Do this again until `status` is `enabled`:

   ```sh
   curl https://api.scaleway.com/domain/v2beta1/domains/example.com \
     -H "X-Auth-Token: $SCW_SECRET_KEY" | jq .dnssec
   ```

6. Add the DS record from `ds_records` at the registrar. From the [Scaleway SDK documentation](https://pkg.go.dev/github.com/scaleway/scaleway-sdk-go/api/domain/v2beta1#RegistrarAPI.EnableDomainDNSSEC):

   > If your domain uses another registrar and has the default Scaleway NS, you have to update the DS record at your registrar.

Do not add the DS record before Scaleway signs the zone. If the DS record does not match the signed zone,
validating resolvers cannot resolve the domain.
