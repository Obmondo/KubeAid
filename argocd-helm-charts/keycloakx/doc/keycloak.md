# Upgrade Keycloak

A new KubeAid version brings a new Keycloak. When it starts, Keycloak changes its database to the new version. An older
Keycloak may still start on that database, but isn't made for it. Going back means restoring the database, so back it up
first.

Nobody can log in to anything during the restart. Plan a service window, and have a way into the cluster that doesn't
need Keycloak. NetBird logins need it too.

## Before

1. Read the [upgrading guide](https://www.keycloak.org/docs/latest/upgrading/) for every version between yours and the
   new one. Check that your own [theme and plugins](customization-plugins.md) support it.

2. Dump the database, and check that the job succeeds:

   ```sh
   kubectl -n keycloakx create job --from=cronjob/keycloak-pgsql-logical-backup before-upgrade
   kubectl -n keycloakx logs -f job/before-upgrade
   ```

   The CronJob exists if `global.postgresql.logicalbackup` is on.

3. Export each realm, so that you can compare the settings later. Log in as administrator, choose the realm, and go to
   **Realm settings > Action > Partial export**:

   ![The Action menu in the realm settings with Partial export](../static/export.png)

   Turn on groups, roles and clients, and export:

   ![The partial export dialog](../static/export1.png)

   The file has no users, and secrets are masked. It doesn't replace the database dump.

If the public address doesn't work, use a port-forward and open `http://localhost:8080/auth/`:

```sh
kubectl -n keycloakx port-forward pod/keycloakx-0 8080:8080
```

## Upgrade

Sync the application, as in [Upgrade KubeAid apps in a service window](../../../docs/operations/argocd-apps-service-window.md).
Then watch the start. The database change can take a few minutes:

```sh
kubectl -n keycloakx logs -f keycloakx-0
```

## Check it works

- The pod is `Ready`, and it runs the expected image:

  ```sh
  kubectl -n keycloakx get pod keycloakx-0 -o jsonpath='{.spec.containers[0].image}'
  ```

- You can log in to the admin console, and to one application such as Argo CD.
- `netbird up` works from a machine that has to log in.

If the image is the old one, look for `keycloakx.image.tag` in the cluster's values file. It overrides the chart.

## Go back

1. Set the old KubeAid version again, but don't sync yet.
2. Stop Keycloak:

   ```sh
   kubectl -n keycloakx scale statefulset keycloakx --replicas=0
   kubectl -n keycloakx wait --for=delete pod/keycloakx-0 --timeout=2m
   ```

3. [Restore the dump](../../cloudnative-pg/readme.md#restore-a-logical-backup) into a new, empty database. In the
   upgraded one the restore fails, because its tables exist already. The steps there rename the upgraded database and
   create the empty one. Use these names:

   | In the steps | For Keycloak |
   | --- | --- |
   | `<namespace>` | `keycloakx` |
   | `my-app-pgsql` | `keycloak-pgsql` |
   | `my-app` | `keycloak` |

   Logins and changes since the dump are lost.

4. Sync the application, and [check that it works](#check-it-works).
