# Step CA

An internal certificate authority for names that Let's Encrypt can't or shouldn't sign, built from the
[Smallstep charts](https://github.com/smallstep/helm-charts):

- `step-certificates` runs the CA itself, [step-ca](https://smallstep.com/docs/step-ca/).
- `step-issuer` lets cert-manager get certificates from it.
- [`trust-manager`](https://cert-manager.io/docs/trust/trust-manager/) copies the CA's root certificate into every
  namespace.
- `autocert` injects certificates into Pods. It is off by default.

## Install

You need [cert-manager](../cert-manager/README.md) in the cluster. Name the Application `step-ca` and install it in the
`step-ca` namespace: several object names and the trust namespace depend on both.

The Job `step-ca` creates the root certificate and keys on the first sync, so the installation takes two syncs.

> [!CAUTION]
> Never delete this Job, not even after it has finished. It doesn't check for an existing CA: the next sync runs it
> again and overwrites the root certificate, the keys and their passwords. Don't sync with **Replace** or **Force**
> either. **Replace** empties the ConfigMaps with the keys, and **Force** can run the Job again.

1. Add the Application and a values file as described in [adding an application](../Readme.md):

   ```yaml
   step-certificates:
     ca:
       name: Example CA
       dns: ca.example.com,step-ca-step-certificates.step-ca.svc.cluster.local,127.0.0.1
       db:
         storageClass: <storage-class>
   ```

   Keep the `svc.cluster.local` name in `dns`, because the issuer connects to it. Sync, and wait until the
   `step-certificates` Pod is ready. The `StepClusterIssuer` can't work before step 3.

2. Read the root certificate and the ID of the provisioner's key:

   ```sh
   # root_ca
   kubectl get -n step-ca -o jsonpath="{.data['root_ca\.crt']}" \
     configmaps/step-ca-step-certificates-certs | base64 | tr -d '\n'

   # kid
   kubectl get -n step-ca -o jsonpath="{.data['ca\.json']}" \
     configmaps/step-ca-step-certificates-config | jq -r '.authority.provisioners[0].key.kid'
   ```

3. Add both to the same values file and sync again. The values in
   [examples/values.yaml](examples/values.yaml) belong to another CA, so replace them.

   ```yaml
   stepClusterIssuer:
     kid: <kid>
     root_ca: <root_ca>
   ```

## Get a certificate

The chart creates a `StepClusterIssuer` named `step-cluster-issuer`. Use it in a Certificate:

```yaml
apiVersion: cert-manager.io/v1
kind: Certificate
metadata:
  name: my-app
  namespace: my-app
spec:
  secretName: my-app-tls
  dnsNames:
    - my-app.example.internal
  issuerRef:
    group: certmanager.step.sm
    kind: StepClusterIssuer
    name: step-cluster-issuer
```

Certificates are valid for 90 days at most (`--x509-max-dur 2160h` in `step-certificates.ca.bootstrap.postInitHook`).

### Through ACME instead

The [cert-manager chart](../cert-manager/README.md#step-ca) can also create an ordinary `ClusterIssuer` that talks ACME
to step-ca. It uses a provisioner named `acme`, which this chart doesn't create. Add it to the hook before the first
sync, and keep the existing line:

```yaml
step-certificates:
  ca:
    bootstrap:
      postInitHook: |
        step ca provisioner update admin --x509-max-dur 2160h --x509-default-dur 2160h
        step ca provisioner add acme --type ACME
```

The hook only runs when the CA is created. For a CA that exists already, add the provisioner to its configuration, which
stays as it is in later syncs:

```sh
kubectl -n step-ca edit configmap step-ca-step-certificates-config
kubectl -n step-ca rollout restart statefulset step-ca-step-certificates
```

In `ca.json`, add `{"type": "ACME", "name": "acme"}` to the list `authority.provisioners`.

## Trust the CA in your Pods

trust-manager writes a Secret named `step-ca-bundle` in every namespace. Its key `ca.crt` holds the public CAs plus this
CA's root. Mount it and point the application at the file. For many runtimes, Go among them, that is `SSL_CERT_FILE`:

```yaml
spec:
  containers:
    - name: app
      env:
        - name: SSL_CERT_FILE
          value: /etc/step-ca/ca.crt
      volumeMounts:
        - name: step-ca-bundle
          mountPath: /etc/step-ca
          readOnly: true
  volumes:
    - name: step-ca-bundle
      secret:
        secretName: step-ca-bundle
```

## Backup

The CA's keys exist only in the cluster. If you lose them you have to create a new CA and replace the root certificate
everywhere it is trusted. In the `step-ca` namespace, back up:

- the ConfigMaps `step-ca-step-certificates-config`, `-certs` and `-secrets` (the encrypted private keys);
- the Secrets `step-ca-step-certificates-ca-password` and `-provisioner-password`, which decrypt them;
- the volume of the `step-ca-step-certificates` StatefulSet, which holds the database.
