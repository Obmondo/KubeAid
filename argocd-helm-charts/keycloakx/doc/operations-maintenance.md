# Keycloak backup, restore and troubleshooting

To upgrade, see [Upgrade Keycloak](keycloak.md).

## Disaster recovery

Everything that Keycloak knows is in its PostgreSQL database: realms, users, passwords, clients and keys. The backup of
that database is the only full backup. Set it up as in the [README](../README.md#configuration), and restore it with the
steps for CloudNativePG:

- [from a physical backup](../../cloudnative-pg/readme.md#restore-a-physical-backup), up to a point in time
- [from a dump](../../cloudnative-pg/readme.md#restore-a-logical-backup)

> [!CAUTION]
> Don't delete the Argo CD application to "reset" Keycloak. Argo CD then also deletes the PostgreSQL Cluster, and
> CloudNativePG deletes its volumes with it.

### Copy the settings of a realm

A partial export is useful to compare settings or to copy them to another realm. It has no users, and secrets are
masked, so it's no backup.

1. Choose the realm, and go to **Realm settings > Action > Partial export**.
2. Turn on **Include groups and roles** and **Include clients**, and click **Export**.
3. To import, go to **Realm settings > Action > Partial import** in the other realm.
4. Set the client secrets again.

## Migrating Keycloak from Zalando to CNPG

Older clusters have Keycloak's database in the Zalando operator. The steps to move it are in
[Migrating PostgreSQL from the Zalando operator to CloudNativePG](../../cloudnative-pg/zalando-to-cnpg-migration.md).
For Keycloak, use these names:

| | Name |
| --- | --- |
| Namespace | `keycloakx` |
| Application to stop | StatefulSet `keycloakx` |
| Database and owner | `keycloak` |
| New cluster | `keycloak-pgsql` |
| New address | `keycloak-pgsql-rw` |

Nobody can log in during the move, so plan a service window. Create the new cluster and copy the data before you sync
the `keycloakx` StatefulSet. If Keycloak starts on the empty database, it creates new tables there and the import fails.

## Troubleshooting

### Nobody can log in as administrator

Another administrator in the `master` realm can set a new password. If there is none, Keycloak can create a temporary
one with `kc.sh bootstrap-admin user`. All Keycloak pods must be stopped for that. Follow
[Keycloak's guide](https://www.keycloak.org/server/bootstrap-admin-recovery). Changing the Secret `keycloak-admin`
doesn't help, because it's only read on the first start.

### `kubectl` keeps using an old token

After a change to groups or roles, delete the cached token and log in again:

```sh
kubectl oidc-login clean
```

Older versions of the plugin don't have this command. Delete the directory instead:

```sh
rm -rf ~/.kube/cache/oidc-login
```

If access is still denied, compare the name in the binding with the one the API server sees:

```sh
kubectl auth whoami
kubectl get clusterrolebindings -o wide | grep <name>
```
