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
[`ipwhitelists`](#limit-access-by-ip-address) and [`middleware.jwt`](#check-a-jwt). All values of the upstream chart go
under `traefik:`.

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

## Without a load balancer

On a single host, such as a local k0s cluster, nothing gives the Service an address: it stays `<pending>` and ports 80
and 443 never open. Let Traefik take them on the host instead:

```yaml
traefik:
  deployment:
    replicas: 1
  ports:
    web:
      hostPort: 80
    websecure:
      hostPort: 443
  service:
    spec:
      type: ClusterIP
  additionalArguments: []
  providers:
    kubernetesIngress:
      reportNodeInternalIPs: true
```

- Only one replica fits on a host, because two can't use the same port. On several hosts, use `kind: DaemonSet` instead
  of `replicas: 1`.
- The empty `additionalArguments` turns the PROXY protocol off. Without a load balancer in front, anyone could use it to
  fake their IP address.
- `reportNodeInternalIPs` writes the host's address to each Ingress, so Argo CD doesn't show them as `Progressing`.

Nothing else on the host may use ports 80 and 443, and its firewall has to allow them. To keep a `LoadBalancer` Service,
use [MetalLB](../metallb/README.md).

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

Traefik's docs have more on
[client authentication](https://doc.traefik.io/traefik/reference/routing-configuration/http/tls/tls-options/#client-authentication-mtls).

## More than one Traefik

Give each instance its own class. By default Traefik serves every Ingress whose class belongs to any Traefik, so without
step 1 the public instance also publishes your internal sites.

> [!WARNING]
> After step 1 the first instance stops serving Ingresses that have another class, or none. This lists them:
>
> ```sh
> kubectl get ingress -A -o json | jq -r '.items[]
>   | (.spec.ingressClassName // .metadata.annotations["kubernetes.io/ingress.class"] // "none") as $class
>   | select($class != "traefik") | "\(.metadata.namespace)/\(.metadata.name): \($class)"'
> ```
>
> Set `ingressClassName: traefik` on the ones that should stay public.

1. Limit the first instance to the class `traefik`:

   ```yaml
   traefik:
     providers:
       kubernetesIngress:
         ingressClass: traefik
   ```

2. Add the second instance as its own Argo CD app. This one is only reachable inside the cluster:

   ```yaml
   traefik:
     fullnameOverride: traefik-internal
     instanceLabelOverride: traefik-internal
     ingressClass:
       name: traefik-internal
       isDefaultClass: false
     service:
       spec:
         type: ClusterIP
     additionalArguments: []
     providers:
       kubernetesIngress:
         ingressClass: traefik-internal
         publishedService:
           enabled: false
         ingressEndpoint:
           hostname: traefik-internal.traefik.svc
       kubernetesCRD:
         ingressClass: traefik-internal
   ```

   The empty `additionalArguments` turns the PROXY protocol off. Leave that key out if this instance has a load balancer
   too, and also `service` and the two settings about the Ingress address, `publishedService` and `ingressEndpoint`.

An `IngressRoute` goes to the second instance only with `spec.ingressClassName: traefik-internal`.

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
