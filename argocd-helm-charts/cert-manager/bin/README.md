# Clean up orphaned cert-manager Secrets

`clean-orphans.sh` finds TLS Secrets in one namespace that no longer have a Certificate, lists them, and deletes them
after you confirm. It is based on [richstokes/k8s-scripts](https://github.com/richstokes/k8s-scripts/).

## When you need it

cert-manager doesn't delete the Secret when a Certificate or its Ingress is removed. The `cainjector` keeps finding
these Secrets and logs an error for each:

```text
E1124 08:09:45.831036       1 indexers.go:61] "cert-manager: unable to fetch certificate that owns the secret" err="Certificate.cert-manager.io \"my-app-tls\" not found" kind="customresourcedefinition" type="customresourcedefinition" secret="my-namespace/my-app-tls" certificate="my-namespace/my-app-tls"
```

The errors do no harm, but fill the log when many short-lived Ingresses come and go, as in a CI namespace.

cert-manager can delete the Secrets itself with `cert-manager.enableCertificateOwnerRef: true` in the values. The
key of the same name at the top level of the chart's `values.yaml` does nothing. The
downside is that deleting a Certificate, or the CRDs, then also deletes the Secret a running service uses.

## Usage

From the root of the KubeAid repository, with `kubectl` pointing at the right cluster:

```sh
./argocd-helm-charts/cert-manager/bin/clean-orphans.sh <namespace>
```

Without a namespace it checks `default`.

> [!WARNING]
> Read the list before you answer `y`: it can hold Secrets that are in use. The script takes every Secret with `tls`
> in its name or type, and calls it orphaned unless a Certificate with the same name is ready. So it also lists TLS
> Secrets you created by hand, Secrets of a Certificate that is failing right now, and Secrets whose Certificate has
> another name.
