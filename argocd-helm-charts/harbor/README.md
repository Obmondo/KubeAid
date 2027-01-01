# Harbor

[Harbor](https://goharbor.io) is a container registry with vulnerability scanning, roles per project and OIDC login. For
pushing and pulling images, see [Run your own container registry](../../docs/guides/harbor-registry.md).

## What KubeAid adds

- a PostgreSQL cluster (`harbor-pgsql`) run by [CloudNativePG](../cloudnative-pg/readme.md)
- a Redis instance (`harbor-redis`) run by the [Redis operator](../redis-operator/README.md). Its volume size,
  resources and `redis.conf` lines are under `redis`, at the top level of the values
- a `PriorityClass` and PodDisruptionBudgets, both off by default

## Install

Follow the [general steps](../Readme.md) with namespace `harbor`. Both operators must be in the cluster.

> [!WARNING]
> Upstream's defaults are public: the administrator password is `Harbor12345`, the registry password is
> `harbor_registry_password` and the encryption key is `not-a-secure-key`. Create the Secrets below before the first
> sync.

They also keep the Secrets out of the chart, which otherwise makes new random values on every render. Argo CD then never
gets `Synced`.

1. Create the administrator password:

   ```sh
   kubectl create secret generic harbor-admin -n harbor \
     --from-literal=HARBOR_ADMIN_PASSWORD="$(openssl rand -hex 16)" --dry-run=client -o yaml
   ```

   Harbor reads it only on the first start and then keeps it in its database. Change it in the UI later.

2. Create the password that Harbor's parts use for the registry:

   ```sh
   REGISTRY_PASSWD=$(openssl rand -hex 16)
   htpasswd -nbB harbor_registry_user "$REGISTRY_PASSWD" > htpasswd
   ```

3. Create a certificate for the tokens that Harbor signs. This isn't the certificate of the website:

   ```sh
   openssl req -x509 -newkey rsa:4096 -nodes -days 3650 -subj /CN=harbor-token-ca \
     -keyout tls.key -out tls.crt
   ```

4. Create the Secret with all internal keys. `secretKey` must have exactly 16 characters, `CSRF_KEY` exactly 32:

   ```sh
   kubectl create secret generic harbor-core-custom -n harbor --dry-run=client -o yaml \
     --from-literal=secretKey="$(openssl rand -hex 8)" \
     --from-literal=secret="$(openssl rand -hex 8)" \
     --from-literal=CSRF_KEY="$(openssl rand -hex 16)" \
     --from-literal=JOBSERVICE_SECRET="$(openssl rand -hex 8)" \
     --from-literal=REGISTRY_HTTP_SECRET="$(openssl rand -hex 8)" \
     --from-literal=REGISTRY_PASSWD="$REGISTRY_PASSWD" \
     --from-literal=REGISTRY_HTPASSWD="$(cat htpasswd)" \
     --from-file=tls.crt --from-file=tls.key \
     --from-file=oidc-config=oidc.json
   ```

   Leave out `oidc-config` if you don't use OIDC. Otherwise `oidc.json` is:

   ```json
   {
     "auth_mode": "oidc_auth",
     "oidc_name": "Keycloak",
     "oidc_endpoint": "https://keycloak.example.com/auth/realms/<realm>",
     "oidc_client_id": "harbor",
     "oidc_client_secret": "<client secret>",
     "oidc_scope": "openid,profile,email,offline_access",
     "oidc_verify_cert": "true",
     "oidc_auto_onboard": "true",
     "oidc_user_claim": "email",
     "oidc_groups_claim": "groups",
     "oidc_admin_group": "harborAdmins"
   }
   ```

   Create the group `harborAdmins` in Keycloak. Its members are administrators in Harbor, if the ID token has their
   groups: give the Keycloak client a mapper **Group Membership** with **Token Claim Name** `groups`,
   **Full group path** off and **Add to ID token** on. Without `oidc_groups_claim`, Harbor ignores the group.

5. [Seal both Secrets](../sealed-secrets/README.md), commit them, and delete the files `htpasswd`, `tls.key` and
   `oidc.json`.

> [!CAUTION]
> On a Harbor that already runs, keep the `secretKey` it has, also if that is `not-a-secure-key`. Harbor encrypts stored
> passwords with it, such as those of replication targets, and can't read them with another key. Read the current values
> with `kubectl get secret -n harbor harbor-core -o yaml` first.

## Configuration

```yaml
harbor:
  externalURL: https://harbor.example.com
  expose:
    tls:
      certSource: secret
      secret:
        secretName: harbor-ingress-tls
    ingress:
      className: traefik
      hosts:
        core: harbor.example.com
      annotations:
        cert-manager.io/cluster-issuer: letsencrypt-prod
  existingSecretAdminPassword: harbor-admin
  existingSecretSecretKey: harbor-core-custom
  core:
    existingSecret: harbor-core-custom
    existingXsrfSecret: harbor-core-custom
    secretName: harbor-core-custom
    extraEnvVars:                        # only with OIDC
      - name: CONFIG_OVERWRITE_JSON
        valueFrom:
          secretKeyRef:
            name: harbor-core-custom
            key: oidc-config
  jobservice:
    existingSecret: harbor-core-custom
  registry:
    existingSecret: harbor-core-custom
    credentials:
      existingSecret: harbor-core-custom
  persistence:
    persistentVolumeClaim:
      registry:
        size: 100Gi

global:
  postgresql:
    size: 3Gi
    database: registry                   # Harbor's defaults, the database must match them
    owner: harbor
```

Settings in `CONFIG_OVERWRITE_JSON` can't be changed in the UI.

After you change `harbor-core-custom`, restart Harbor so that it reads the new values:

```sh
kubectl -n harbor rollout restart deploy
```

### More than one replica

Two pods on different nodes can only share the image volume if the storage class supports `ReadWriteMany`, such as
CephFS. Set this before the first install, because the access mode of an existing volume can't be changed:

```yaml
harbor:
  registry:
    replicas: 2
  jobservice:
    replicas: 2
  persistence:
    persistentVolumeClaim:
      registry:
        storageClass: <class with ReadWriteMany>
        accessMode: ReadWriteMany
      jobservice:
        jobLog:
          storageClass: <class with ReadWriteMany>
          accessMode: ReadWriteMany
```

`persistentVolumeClaim.accessMode`, one level higher in the chart's `values.yaml`, has no effect.

## Check it works

```sh
kubectl -n harbor get pods
kubectl -n harbor get clusters.postgresql.cnpg.io
docker login harbor.example.com
```

[harbor-cli](https://github.com/goharbor/harbor-cli) manages Harbor from the command line, which helps when the UI
doesn't work.

## Free up space

Deleting an image in Harbor doesn't free its storage. That takes a garbage collection, which needs a system
administrator:

1. Go to **Administration > Clean Up > Garbage Collection**. In older versions the menu entry is **Garbage Collection**.
2. Choose **Delete Untagged Artifacts** if images without a tag should go too. This can't be undone.
3. Click **GC Now**, or set a schedule. The times are in UTC.

The **History** tab shows the last runs and their logs. More in
[Harbor's docs](https://goharbor.io/docs/main/administration/garbage-collection/).

## Backup

Nothing is backed up by default. A working restore needs three things from about the same time:

- the database: turn on `global.postgresql.logicalbackup` or `global.postgresql.backups`, see
  [CloudNativePG](../cloudnative-pg/readme.md). For `logicalbackup`, set `pgversion` to the PostgreSQL major of the
  cluster, otherwise the dump fails. For `backups`, set `schedule` too. It has six fields, the first is
  seconds, so `0 0 2 * * *` is 02:00. The chart's own value runs every hour
- the images: they're on the registry volume, which only a volume backup such as [Velero](../velero/README.md) covers,
  or in the object storage you configured
- the Secrets, above all `secretKey`: they're in Git as SealedSecrets, so back up the
  [Sealed Secrets keys](../sealed-secrets/README.md#how-to-backup-and-restore-sealed-secrets)

## Troubleshooting

### Argo CD shows Harbor as OutOfSync forever

The chart puts checksums of its Secrets and ConfigMaps in the Deployments, and makes some values up on each render. With
the Secrets above, most of that is gone. For what is left, add `ignoreDifferences` to the Application, as in
[this example](examples/argocd-application-ignore-drift.yaml).

The example hides every difference in Harbor's ConfigMaps and Secrets, also the ones you made on purpose. After changing
a Harbor setting, check that it arrived in the ConfigMap.

### `user <name> or email <email> already exists` on login

After a change of the OIDC provider, the same person comes back with a new ID, and the old user record is in the way.
Log in as `admin` and delete the old user under **Administration > Users**. The person's next login creates a new
record. Give them their project roles again.

If nobody knows the `admin` password, reset it to the one in the Secret:

> [!CAUTION]
> This changes Harbor's database by hand. Take a [backup](#backup) first.

```sh
kubectl -n harbor get pods -l cnpg.io/cluster=harbor-pgsql,cnpg.io/instanceRole=primary
kubectl -n harbor exec -it <primary-pod> -c postgres -- psql -U postgres -d registry
```

```sql
SELECT user_id, username, email FROM harbor_user;
UPDATE harbor_user SET salt = '', password = '' WHERE user_id = 1;
```

Restart the core, which then sets the password from the Secret again, and read it:

```sh
kubectl -n harbor rollout restart deploy/harbor-core
kubectl -n harbor get secret harbor-admin -o jsonpath='{.data.HARBOR_ADMIN_PASSWORD}' | base64 -d
```

If the installation has no `harbor-admin` Secret, the password is in the Secret `harbor-core`.

### The UI shows a state that isn't true

This was caused by stale caches. Delete Harbor's Deployments and StatefulSets and sync the application again. Leave the
PersistentVolumeClaims, the database Cluster and the Redis resource alone: they hold the data.

### Trivy reports critical CVEs in the `goharbor` images

They usually come from operating system packages in Harbor's base image, `goharbor/photon`, not from Harbor. Upstream
rebuilds the base image when a fix is out, but the release images only get it with the next Harbor release. It doesn't
accept patches that update single packages, and we don't rebuild the images.

Look at the package names. If the newest Harbor release has the same ones, wait for the next release:

```sh
trivy image --severity CRITICAL --ignore-unfixed goharbor/harbor-core:<tag>
kubectl -n harbor get vulnerabilityreports -o wide
```

When it's out, raise the `harbor` dependency in [Chart.yaml](Chart.yaml).
[goharbor/harbor#24545](https://github.com/goharbor/harbor/issues/24545) is an example.
