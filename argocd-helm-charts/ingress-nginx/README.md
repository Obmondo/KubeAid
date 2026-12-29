# Ingress-NGINX

[Ingress-NGINX](https://kubernetes.github.io/ingress-nginx/) is an ingress controller based on NGINX.
[Traefik](../traefik/README.md) is KubeAid's default, and the one ClusterAid installs. Use this chart if your team
depends on NGINX, for example on its annotations.

> [!WARNING]
> The Kubernetes project [has retired Ingress-NGINX](https://kubernetes.io/blog/2025/11/11/ingress-nginx-retirement/).
> It gets no releases, bug fixes or security fixes after March 2026. Don't choose it for a new cluster.

## Configuration

Install it as described in [adding an application](../Readme.md). KubeAid changes nothing: all values are the upstream
defaults, and yours go under `ingress-nginx:`.

```yaml
ingress-nginx:
  controller:
    service:
      annotations:
        service.beta.kubernetes.io/aws-load-balancer-scheme: internet-facing
```

The controller's Service has the type `LoadBalancer`. On bare metal, where nothing gives it an address, use Cilium: set
`loadBalancerIPPool` in the [cilium](../cilium) chart.

Ingresses use the class `nginx`. It can run next to Traefik, because each controller only serves its own class.
