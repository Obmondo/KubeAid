# AWS credentials for Cluster API

ClusterAid creates this Secret from the credentials you run it with. Use this page when you install the charts yourself,
or when you replace the access key.

1. Install `clusterawsadm` from the
   [releases of the AWS provider](https://github.com/kubernetes-sigs/cluster-api-provider-aws/releases). Use the version
   in `global.capa.version` of [`capi-cluster`](../../capi-cluster/README.md#versions).

2. Create an access key for an IAM user with the permissions
   [the AWS provider needs](https://cluster-api-aws.sigs.k8s.io/topics/using-clusterawsadm-to-fulfill-prerequisites).

3. Encode it:

   ```sh
   export AWS_REGION=eu-west-1
   export AWS_ACCESS_KEY_ID=<access-key-id>
   export AWS_SECRET_ACCESS_KEY=<secret-access-key>
   export AWS_B64ENCODED_CREDENTIALS=$(clusterawsadm bootstrap credentials encode-as-profile)
   ```

4. Seal it as `cloud-credentials` in the Cluster API namespace, and commit the file to
   `k8s/<cluster>/sealed-secrets/capi-cluster/`:

   ```sh
   kubectl create secret generic cloud-credentials --namespace capi-cluster --dry-run=client \
     --from-literal=AWS_B64ENCODED_CREDENTIALS="$AWS_B64ENCODED_CREDENTIALS" -o yaml \
   | kubeseal --controller-name sealed-secrets-controller --controller-namespace sealed-secrets -o yaml \
   > cloud-credentials.yaml
   ```

5. Sync the sealed-secrets Application.

## Find an AMI

Self-managed clusters need a machine image for your Kubernetes version and region. The provider project publishes
[AMIs for testing](https://cluster-api-aws.sigs.k8s.io/topics/images/built-amis.html), and they don't exist for every
version. List them:

```sh
clusterawsadm ami list --kubernetes-version <version> --region eu-west-1
```
