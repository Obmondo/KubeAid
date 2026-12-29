# Traefik

[Traefik](https://doc.traefik.io/traefik/) is KubeAid's default ingress controller: it receives the HTTP and HTTPS
traffic from outside and sends it to the right Service. ClusterAid installs it on VPN clusters with Keycloak. On
other clusters, [add the Argo CD app](../Readme.md) in the namespace `traefik`. Certificates come from
[cert-manager](../cert-manager/README.md).

## What KubeAid sets

- HTTP redirects to HTTPS, and TLS is on.
- Two replicas, with a PodDisruptionBudget.
- The PROXY protocol on both entrypoints, for [real client IPs](#client-ip-addresses).
- `publishedService`, which writes the load balancer's address to each Ingress. Without it, Argo CD shows applications
  with an Ingress as `Progressing` forever.
- An access log, a `ServiceMonitor`, and no anonymous usage reports.

The chart also has keys of its own, at the top level of the values: [`wildcardCertificates`](#wildcard-certificates),
[`ipwhitelists`](#limit-access-by-ip-address) and [`middleware.jwt`](#check-a-jwt). All values of the upstream chart go under
`traefik:`.

## Use it

The IngressClass is `traefik`, and it is the cluster's default class:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: my-app
  namespace: my-app
  annotations:
    cert-manager.io/cluster-issuer: letsencrypt-prod
spec:
  ingressClassName: traefik
  rules:
    - host: my-app.example.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: my-app
                port:
                  number: 80
  tls:
    - hosts:
        - my-app.example.com
      secretName: my-app-tls
```

## Load balancer

Set the annotations of your cloud provider on the Service. For AWS, `internal` instead of `internet-facing` gives a
private load balancer:

```yaml
traefik:
  service:
    annotations:
      service.beta.kubernetes.io/aws-load-balancer-scheme: internet-facing
```

For Azure, `"false"` gives a public one:

```yaml
traefik:
  service:
    annotations:
      service.beta.kubernetes.io/azure-load-balancer-internal: "true"
      service.beta.kubernetes.io/azure-load-balancer-resource-group: <resource-group>
```

### Client IP addresses

Behind a load balancer, Traefik only knows the client's address if the load balancer sends it with the PROXY protocol.
Turn that on there too. On Hetzner Cloud, where ClusterAid does it for you:

```yaml
traefik:
  service:
    annotations:
      load-balancer.hetzner.cloud/uses-proxyprotocol: "true"
```

Traefik accepts the PROXY protocol from any address. If clients can reach it without going through the load balancer,
list the load balancer's addresses in `--entrypoints.websecure.proxyprotocol.trustedips` under `additionalArguments`,
in place of the `insecure` arguments.

## Wildcard certificates

```yaml
wildcardCertificates:
  issuer: letsencrypt-prod
  domains:
    - "*.example.com"
```

This creates a certificate for `*.example.com` and `example.com`, in the Secret `example-com`. The ClusterIssuer needs a
[DNS-01 solver](../cert-manager/README.md#lets-encrypt-with-dns-01) for the domain.

## Limit access by IP address

```yaml
ipwhitelists:
  office:
    - 192.0.2.0/24
    - 198.51.100.7
```

This creates a middleware named `office`. Use it on an Ingress, with the namespace in front of the name:

```yaml
metadata:
  annotations:
    traefik.ingress.kubernetes.io/router.middlewares: traefik-office@kubernetescrd
```

It only works if Traefik sees the real client addresses.

## Check a JWT

```yaml
middleware:
  jwt:
    enabled: true
    public_key: |
      -----BEGIN PUBLIC KEY-----
      <key>
      -----END PUBLIC KEY-----
```

This creates the middleware `traefik-jwt@kubernetescrd`, which refuses requests without a valid token. Traefik needs a
JWT plugin with the name `jwt` for it, under `traefik.experimental.plugins`.

## Client certificates (mTLS)

1. Store the CA certificate as a Sealed Secret. The key must be `ca.crt` or `tls.ca`:

   ```sh
   kubectl create secret generic internalca-cert --namespace traefik --dry-run=client \
     --from-file=ca.crt=/path/to/ca.crt -o yaml \
     | kubeseal --controller-namespace sealed-secrets --controller-name sealed-secrets-controller -o yaml \
     > internalca-cert.yaml
   ```

2. Add a TLS option:

   ```yaml
   traefik:
     tlsOptions:
       tls-client-auth:
         clientAuth:
           clientAuthType: RequireAndVerifyClientCert
           secretNames:
             - internalca-cert
   ```

   `VerifyClientCertIfGiven` also lets in clients that send no certificate, so the application has to check that
   itself.

3. Refer to it on the Ingress:

   ```yaml
   metadata:
     annotations:
       traefik.ingress.kubernetes.io/router.tls.options: traefik-tls-client-auth@kubernetescrd
   ```

See [client authentication](https://doc.traefik.io/traefik/https/tls/#client-authentication-mtls) in Traefik's docs.

## More than one Traefik

Give each instance its own class, or they overwrite each other's Ingress status. For a second one:

```yaml
traefik:
  fullnameOverride: traefik-internal
  instanceLabelOverride: traefik-internal
  ingressClass:
    name: traefik-internal
    isDefaultClass: false
  additionalArguments:
    - --providers.kubernetesingress.ingressclass=traefik-internal
```

`additionalArguments` replaces KubeAid's list. Add the PROXY protocol arguments from
[values.yaml](./values.yaml) again if this instance needs them.

ClusterAid can set up `traefik-internal`, for services that are only reachable over the NetBird mesh.

## Dashboard

It isn't exposed. Open it through a port forward, at `http://localhost:8080/dashboard/`:

```sh
kubectl -n traefik port-forward deploy/traefik 8080:8080
```

## Troubleshooting

### Argo CD always shows Traefik as out of sync

Some fields change at runtime, such as the Service's `clusterIP`. Add the `ignoreDifferences` from
[examples/argocd-application-ignore-drift.yaml](examples/argocd-application-ignore-drift.yaml) to the Application.

### Large uploads fail

Check whether a `buffering` middleware with a `maxRequestBodyBytes` limit applies to the Ingress, and raise it.
