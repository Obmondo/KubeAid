# Sealed Secrets

[Sealed Secrets](https://github.com/bitnami-labs/sealed-secrets) encrypts a Kubernetes `Secret` into a `SealedSecret`
that you can commit to Git. Everything in KubeAid is deployed from Git, and this is how passwords get there.

You encrypt with the public key of the cluster. Only the controller in that cluster has the private key, and turns the
`SealedSecret` back into a `Secret`. So a file sealed for one cluster doesn't work in another.

> [!CAUTION]
> If you lose the private keys, nobody can decrypt your SealedSecrets again, also not on a new cluster built from the
> same repository. [Back up the keys](#how-to-backup-and-restore-sealed-secrets).

## What KubeAid adds

A CronJob that copies the private keys to a bucket, off by default.

## Install

ClusterAid installs it. On other clusters, follow the [general steps](../Readme.md), and sync it before any application
that needs a Secret. If the Prometheus operator isn't installed yet, set
`sealed-secrets.metrics.serviceMonitor.enabled: false` until it is, or the sync fails.

`networkpolicies: true` adds Calico policies for the controller. Leave it off on a cluster with Cilium.

### A note on the controller namespace

ClusterAid installs the controller as `sealed-secrets-controller` in the namespace `sealed-secrets`, and the commands
in KubeAid's docs use that. Older clusters with this chart's default values have it in `system`. Check yours:

```sh
kubectl get pods -A -l app.kubernetes.io/name=sealed-secrets
```

If it is in `system`, use `--controller-namespace system` and `-n system` instead.

## Create a sealed secret

1. Write the Secret to a local file. `--dry-run=client` keeps it off the cluster. Any type of Secret works:

   ```sh
   # one value
   kubectl create secret generic mysecret -n <namespace> --dry-run=client -o yaml \
     --from-literal=username=mydevuser > mysecret.yaml

   # a value that doesn't end up in your shell history
   printf %s "$PASSWORD" | kubectl create secret generic mysecret -n <namespace> --dry-run=client -o yaml \
     --from-file=password=/dev/stdin > mysecret.yaml

   # a whole file
   kubectl create secret generic mysecret -n <namespace> --dry-run=client -o yaml \
     --from-file=./alertmanager.yaml > mysecret.yaml

   # a TLS certificate
   kubectl create secret tls mysecret -n <namespace> --dry-run=client -o yaml \
     --cert=tls.crt --key=tls.key > mysecret.yaml

   # a login for a container registry
   kubectl create secret docker-registry mysecret -n <namespace> --dry-run=client -o yaml \
     --docker-server=<registry> --docker-username=<user> --docker-password=<password> > mysecret.yaml
   ```

2. Seal it, and delete the plain file:

   ```sh
   kubeseal --controller-namespace sealed-secrets --controller-name sealed-secrets-controller \
     --format yaml < mysecret.yaml > mysealedsecret.yaml
   rm mysecret.yaml
   ```

   Without access to the cluster, seal with its public certificate: `kubeseal --cert cluster.pem`. Someone with access
   gets it with `kubeseal --fetch-cert` and the same two `--controller` options.

3. Commit the sealed file to `k8s/<cluster>/sealed-secrets/<namespace>/` in kubeaid-config, and sync the `secrets`
   application.

4. Check that the Secret was created:

   ```sh
   kubectl -n <namespace> get sealedsecret,secret mysecret
   ```

The namespace and the name are part of the encryption. You can't move a SealedSecret to another namespace or rename it,
you have to seal the original again. So keep the original in a password manager.

### Git repository for Argo CD

Argo CD finds repository logins by a label, so the Secret needs one more step. A token needs access to the repository,
and with a token any non-empty username works:

```sh
kubectl create secret generic my-repo -n argocd --dry-run=client -o yaml \
  --from-literal=type=git --from-literal=name=my-repo \
  --from-literal=url=https://git.example.com/<your-org>/my-repo.git \
  --from-literal=username=<user> --from-literal=password=<token> |
  kubectl label --local -f - argocd.argoproj.io/secret-type=repository -o yaml |
  kubeseal --controller-namespace sealed-secrets --controller-name sealed-secrets-controller \
    --format yaml > my-repo.yaml
```

### Encrypt only part of a file

For a configuration file with one password in it, put the file in `template` and only the password in `encryptedData`:

```yaml
apiVersion: bitnami.com/v1alpha1
kind: SealedSecret
metadata:
  name: example
  namespace: test
spec:
  encryptedData:
    password: AgC2==
    access-token: AgDE==
  template:
    data:
      config.yaml: |
        repo-url: https://git.example.com/<your-org>/my-repo.git
        username: smart_user
        password: "{{ index . "password" }}"
        repo-token: "{{ index . "access-token" }}"
```

Every name that the template uses must be in `encryptedData`. Start with any text as value, then let `kubeseal` replace
it. `--merge-into` changes only the values you give it. Without `--format yaml` it rewrites the file as JSON:

```sh
kubectl create secret generic example -n test --dry-run=client -o yaml \
  --from-literal=password=<password> --from-literal=access-token=<token> |
  kubeseal --controller-namespace sealed-secrets --controller-name sealed-secrets-controller \
    --format yaml --merge-into sealedsecret.yaml
```

[Upstream example](https://github.com/bitnami-labs/sealed-secrets/tree/main/docs/examples/config-template)

## How to backup and restore sealed secrets

The controller creates a new key every 30 days and keeps the old ones, because older SealedSecrets still need them. A
backup is only complete until the next key, so make it regularly.

> [!CAUTION]
> The backup holds the private keys without encryption. Whoever has it can read every secret in your Git repository.
> Keep it apart from kubeaid-config, and never commit it.

### Back up by hand

```sh
kubectl get secrets -n sealed-secrets -l sealedsecrets.bitnami.com/sealed-secrets-key=active -o yaml > backup_key.yml
```

Check that the file has keys in it: `grep -c 'tls.key:' backup_key.yml` prints how many.

### Back up with the CronJob

1. Create a bucket that only this job can write to, with server-side encryption. For example on S3:

   ```sh
   aws s3api create-bucket --bucket my-sealed-secrets-backups --region eu-west-1 \
     --create-bucket-configuration LocationConstraint=eu-west-1
   ```

   For S3 storage outside AWS, add `--endpoint-url https://s3.example.com`.

2. Seal a Secret `backup-sealed-secrets-s3-credentials` in the controller's namespace, with the keys
   `S3_ACCESS_KEY_ID` and `S3_SECRET_ACCESS_KEY`.

3. Set the values and sync. `backup.namespace` must be the namespace of the controller:

   ```yaml
   sealed-secrets:
     namespace: sealed-secrets

   backup:
     enabled: true
     namespace: sealed-secrets
     provider: aws
     s3Bucket: my-sealed-secrets-backups
     s3Endpoint: https://s3.eu-west-1.amazonaws.com
   ```

   On Azure, set `provider: azure`, `azureStorageAccount` and `destinationContainer`. The Secret is then
   `backup-sealed-secrets-pod-env` with the key `AZURE_ACCESS_KEY`.

4. Run it once and check that the file is in the bucket:

   ```sh
   kubectl -n sealed-secrets create job --from=cronjob/backup-sealed-secrets keys-now
   kubectl -n sealed-secrets logs -f job/keys-now
   ```

It runs every day at 04:05 UTC (`backup.schedule`) and writes `<YYYYMMDD>.gz`. Old files are never deleted, so set a
lifecycle rule on the bucket. The [backup exporter](../../docs/guides/backup-exporter.md) can alert when the backup is
too old.

### Restore the keys

On a new cluster, do this before you sync the `secrets` application. Existing keys on the cluster stay, the old ones are
added.

1. Apply the backup. From a file made by hand:

   ```sh
   kubectl apply -f backup_key.yml
   ```

   From the CronJob, which stores the keys as gzipped JSON:

   ```sh
   aws s3 cp s3://my-sealed-secrets-backups/<YYYYMMDD>.gz - --endpoint-url https://s3.example.com |
     gunzip | kubectl apply -f -
   ```

2. Restart the controller. It reads the keys only when it starts:

   ```sh
   kubectl -n sealed-secrets rollout restart deploy/sealed-secrets-controller
   ```

3. Check that the SealedSecrets decrypt. All should say `True`:

   ```sh
   kubectl get sealedsecrets -A
   ```

### With Velero

A [Velero](../velero/README.md) backup that includes the namespace `sealed-secrets` has the keys too, without extra
encryption, so protect that bucket the same way. Without a scheduled backup, make one with only the keys:

```sh
velero backup create sealed-secrets-keys --include-namespaces sealed-secrets --include-resources secrets \
  --selector sealedsecrets.bitnami.com/sealed-secrets-key=active
```

To get only the keys back:

```sh
velero restore create sealed-secrets-keys --from-backup <backup> \
  --include-namespaces sealed-secrets --include-resources secrets \
  --selector sealedsecrets.bitnami.com/sealed-secrets-key=active
```

Restart the controller afterwards, as in step 2 above.

## Troubleshooting

### The Secret isn't created

```sh
kubectl -n <namespace> describe sealedsecret <name>
kubectl -n sealed-secrets logs deploy/sealed-secrets-controller
```

- `no key could decrypt secret`: it was sealed for another cluster, namespace or name, or the key is missing.
- `already exists and is not managed by SealedSecret`: there is a Secret with that name already. Let the controller take
  it over, which replaces its content, and restart the controller because it has stopped trying:

  ```sh
  kubectl -n <namespace> annotate secret <name> sealedsecrets.bitnami.com/managed=true
  kubectl -n sealed-secrets rollout restart deploy/sealed-secrets-controller
  ```

### A `docker-registry` Secret doesn't work as an environment variable

It has one key, `.dockerconfigjson`, for use in `imagePullSecrets`. If the application needs only the password, create a
separate Secret for it.
