# cert-manager

[cert-manager](https://cert-manager.io) issues and renews TLS certificates in the cluster. Most Ingresses on a
KubeAid cluster get their certificate from it, and several other charts need it for their own certificates.

## What KubeAid adds

- One optional `ClusterIssuer`, set with the `issuer` values: Let's Encrypt, [Step CA](../step-ca/Readme.md) or
  self-signed.
- The [Scaleway DNS webhook](https://github.com/scaleway/cert-manager-webhook-scaleway) as an optional subchart.
- Optional network policies for Cilium or Calico, off by default.
- Defaults: CRDs installed with the chart, a `ServiceMonitor`, and small resource requests. Set
  `cert-manager.prometheus.enabled: false` until kube-prometheus is installed, or the sync fails on the missing CRD.

## Install

ClusterAid installs cert-manager on the clusters it builds, with the `ServiceMonitor` off. If `general.yaml` has
`cluster.acmeEmail`, it also writes the issuer `letsencrypt-prod`. To add it yourself, create an Argo CD Application and
a values file as described in [adding an application](../Readme.md), with `cert-manager` as the namespace. On AKS, start
from [examples/argocd-application-aks.yaml](examples/argocd-application-aks.yaml), which also covers the
[drift described below](#webhooks-always-out-of-sync-on-aks).

## Configuration

The `issuer` keys are at the top level of the values file. Upstream keys go under `cert-manager:`.

### Let's Encrypt with HTTP-01

```yaml
issuer:
  enabled: true
  name: letsencrypt-prod
  production: true
  issuerEmail: admin@example.com
  secret: letsencrypt-prod-account-key
  solvers:
    - type: http
      http01:
        ingress:
          ingressClassName: traefik
```

HTTP-01 needs the hostname to resolve publicly and port 80 to reach the ingress controller. Then ask for a
certificate from an Ingress:

```yaml
metadata:
  annotations:
    cert-manager.io/cluster-issuer: letsencrypt-prod
spec:
  tls:
    - hosts:
        - app.example.com
      secretName: app-tls
```

| Key | Meaning |
|---|---|
| `issuer.enabled` | Create the ClusterIssuer. Default `false`. |
| `issuer.name` | Name of the ClusterIssuer. Default `letsencrypt`. |
| `issuer.production` | `true` uses the Let's Encrypt production server. `false`, the default, uses staging, whose certificates browsers don't trust. |
| `issuer.issuerEmail` | Contact address of the ACME account. |
| `issuer.secret` | Secret that cert-manager creates in the `cert-manager` namespace for the ACME account key. |
| `issuer.preferredChain` | Optional certificate chain, such as `ISRG Root X1`. |
| `issuer.solvers` | How to prove you own a domain: `type: http` or `type: dns`. cert-manager picks the most specific match. |

Production has [rate limits](https://letsencrypt.org/docs/rate-limits/), so try a new setup with staging first.

### Let's Encrypt with DNS-01

Use DNS-01 for wildcard certificates and for names that aren't reachable from the internet. `dnsZones` and `dnsNames`
limit a solver to those names. You can list DNS and HTTP solvers together.

Cloudflare:

```yaml
issuer:
  enabled: true
  name: letsencrypt-prod
  production: true
  issuerEmail: admin@example.com
  secret: letsencrypt-prod-account-key
  solvers:
    - type: dns
      cloudProvider: cloudflare
      issuerEmail: admin@example.com
      cloudProviderSecretRef:
        name: cloudflare-api-token
        key: api-token
      dnsZones:
        - example.com
    - type: http
      http01:
        ingress:
          ingressClassName: traefik
```

Scaleway, which also needs the webhook:

```yaml
scaleway-certmanager-webhook:
  enabled: true

issuer:
  enabled: true
  name: letsencrypt-prod
  production: true
  issuerEmail: admin@example.com
  secret: letsencrypt-prod-account-key
  solvers:
    - type: dns
      cloudProvider: scaleway
      cloudProviderSecretRef:
        name: scaleway-api-key
      dnsZones:
        - example.com
```

Route 53. The template has no field for access keys, so cert-manager must get its AWS credentials from the
environment, for example an IAM role on its service account. Leave out `dnsZones` and `dnsNames` here: the template
puts them in the wrong place for Route 53 and the ClusterIssuer isn't valid.

```yaml
issuer:
  enabled: true
  name: letsencrypt-prod
  production: true
  issuerEmail: admin@example.com
  secret: letsencrypt-prod-account-key
  solvers:
    - type: dns
      cloudProvider: route53
      region: eu-west-1
      hostedZoneID: <hosted-zone-id>
```

The DNS provider's Secret goes in the `cert-manager` namespace. Seal it before you commit it:

```sh
# Cloudflare: a token with Zone:Read and DNS:Edit on the zone
kubectl create secret generic cloudflare-api-token \
  --namespace cert-manager --dry-run=client -o yaml \
  --from-literal=api-token=<token> \
  | kubeseal --controller-name sealed-secrets-controller \
    --controller-namespace sealed-secrets -o yaml > cloudflare-api-token.yaml

# Scaleway
kubectl create secret generic scaleway-api-key \
  --namespace cert-manager --dry-run=client -o yaml \
  --from-literal=SCW_ACCESS_KEY=<access-key> \
  --from-literal=SCW_SECRET_KEY=<secret-key> \
  | kubeseal --controller-name sealed-secrets-controller \
    --controller-namespace sealed-secrets -o yaml > scaleway-api-key.yaml
```

### Step CA

For an internal CA instead of Let's Encrypt. Install [step-ca](../step-ca/Readme.md) first. Its README explains how to
get the root certificate and how to add the ACME provisioner this issuer needs.

```yaml
issuer:
  enabled: true
  name: step-ca
  issuerEmail: admin@example.com
  secret: step-ca-account-key
  stepCA:
    caBundle: <base64-of-the-root-ca>
  solvers:
    - type: http
      http01:
        ingress:
          ingressClassName: traefik
```

Leave `production` off. Any value under `issuer.stepCA` switches the issuer to the Step CA server, unless
`production` is `true`.

### Self-signed

```yaml
issuer:
  enabled: true
  name: selfsigned
  selfSigned: true
```

### Network policies

> [!WARNING]
> Don't turn these on together with the Scaleway webhook. They also block the webhook's own pod, so DNS-01 fails. Adding
> `api.scaleway.com` to `dns01FQDNs` doesn't help, because that list is only for cert-manager's controller.

For Cilium, set both switches:

```yaml
global:
  netpol:
    enabled: true
  certmanager:
    netpol: true
    acmeFQDNs:
      - acme-v02.api.letsencrypt.org
      - acme-staging-v02.api.letsencrypt.org
    dns01FQDNs:
      - api.cloudflare.com
```

The controller can then only reach the API server, the cluster DNS, the webhook and the listed hosts on port 443. Add
your DNS provider's API host if it isn't Cloudflare. cert-manager also checks a challenge itself before it asks the
ACME server to, over HTTP to the domain or DNS to its name servers. The policies don't allow that, so issue a test
certificate after you turn them on.

`networkpolicies: true` creates Calico policies instead (`crd.projectcalico.org/v1`).

### Files in `examples/`

The snippets above work with the current template. The `values-*.yaml` files in `examples/` were written for older
versions of it: they create no ClusterIssuer, use the wrong solver or fail to render.

## Check it works

```sh
kubectl get clusterissuer
kubectl get certificate -A
```

Both should show `READY` as `True`.

## Troubleshooting

A certificate that isn't issued leaves a trail of objects. Follow it down to the one with the error:

```sh
kubectl -n <namespace> describe certificate <name>
kubectl -n <namespace> get certificaterequest,order,challenge
kubectl -n <namespace> describe challenge <name>
kubectl -n cert-manager logs deploy/cert-manager
```

- The ClusterIssuer isn't ready: `kubectl describe clusterissuer <name>` shows whether the ACME account could be
  registered.
- An HTTP-01 challenge stays pending: check that the hostname resolves to the ingress controller and that port 80 is
  open from the internet.
- A DNS-01 challenge stays pending: check the provider's token, then look for the TXT record with
  `dig TXT _acme-challenge.<domain>`.
- The `cainjector` logs `unable to fetch certificate that owns the secret`: see
  [cleaning up orphaned Secrets](bin/README.md).

### Webhooks always out of sync on AKS

AKS adds a `kubernetes.azure.com/managedby: aks` expression to the `namespaceSelector` of every webhook configuration.
The chart doesn't have it, so Argo CD shows `ValidatingWebhookConfiguration` and `MutatingWebhookConfiguration` as
`OutOfSync` all the time. Ignore the field in the Application:

```yaml
spec:
  ignoreDifferences:
    - group: admissionregistration.k8s.io
      kind: ValidatingWebhookConfiguration
      jsonPointers:
        - /webhooks/0/namespaceSelector
    - group: admissionregistration.k8s.io
      kind: MutatingWebhookConfiguration
      jsonPointers:
        - /webhooks/0/namespaceSelector
```

The full Application is in [examples/argocd-application-aks.yaml](examples/argocd-application-aks.yaml).

## Backup

The ClusterIssuer and sealed Secrets are in git. What exists only in the cluster is the ACME account key, in the Secret
named by `issuer.secret`. Without it cert-manager registers a new account and carries on. To keep a copy:

```sh
kubectl -n cert-manager get secret letsencrypt-prod-account-key -o yaml > acme-account-key.yaml
```

The file holds the private key in plain text. Don't commit it.
