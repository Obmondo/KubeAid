# Upgrade KubeAid apps in a service window

Use this when you move a cluster's KubeAid applications to a new KubeAid release and the people who use the cluster
need to know when. It covers the announcement, the sync in Argo CD, the checks and the way back. For a Kubernetes
upgrade, see [Cluster Upgrade](../getting-started/basic-operations.md#cluster-upgrade).

You need:

- write access to your kubeaid-config repository, and someone to review the pull request
- permission to sync applications in Argo CD
- `kubectl` access to the cluster
- a recent backup of every database you're about to touch, see [Backup and restore](./backup-restore.md)

## Before the window

1. Pick the KubeAid [release](https://github.com/Obmondo/KubeAid/releases) and read the release notes of every
   release between the one you run and that one. Look for major chart upgrades and changed values keys.
2. Pick a time that suits the people who use the cluster, and make the window long enough to roll back in.
3. Announce it. For example:

   ```text
   Hi,

   We will upgrade the applications on the cluster below.

   Start:       2026-01-15 05:00 (Europe/Copenhagen)
   Duration:    120 minutes
   Cluster:     <cluster-name>
   Description: Upgrade the KubeAid apps to release <tag>

   We will write in <channel> when we start, halfway through and when we are done.
   Please reply if this time doesn't work for you.
   ```

4. Open the pull request with the new release tag, as described in
   [Update the KubeAid release](./update-kubeaid-argocd-apps.md), and get it reviewed. Don't merge it yet if anybody
   may sync applications before the window.

Use the same tag for the whole window, even if a newer release comes out meanwhile.

## During the window

1. Tell people that you're starting. Post the list of applications and versions.
2. Take the database backups now, so that a rollback loses as little as possible.
3. Merge the pull request.
4. In Argo CD, open the `root` application, refresh it and read its diff. It should show only a new
   `targetRevision` and labels on the applications in the pull request. Sync only those. This changes the Application
   objects; it doesn't upgrade anything yet.
5. Filter the application list on the project `kubeaid`, so you see only the applications that come from KubeAid.
6. Go through them one at a time:

   1. Read the diff. Stop if it deletes or replaces a StatefulSet, a PersistentVolumeClaim, a database `Cluster` or
      a CRD and you don't know why.
   2. Sync the application.
   3. Wait until it's `Synced` and `Healthy` before you start the next.

> [!CAUTION]
> Leave **Prune** off unless the diff shows that the object really should go. Pruning a CRD deletes every object of
> that kind, and pruning a PersistentVolumeClaim or a database `Cluster` deletes its data.

### If a sync fails because an annotation is too long

```text
metadata.annotations: Too long: must have at most 262144 bytes
```

A client-side apply stores the whole object in an annotation, and large CRDs don't fit. Sync again with the
**Server-Side Apply** option turned on.

### Syncing only some resources

You can pick single resources in the sync dialog. Argo CD then
[doesn't record the sync in the history and doesn't run hooks](https://argo-cd.readthedocs.io/en/stable/user-guide/selective_sync/),
so charts that migrate their database in a hook need a full sync.

### PostgreSQL clusters

A sync that changes a CloudNativePG `Cluster` can restart its PostgreSQL pods. Afterwards, check that every instance
is back and that there is a primary:

```sh
kubectl get clusters.postgresql.cnpg.io -A
```

`READY` should equal `INSTANCES`, and `STATUS` should be `Cluster in healthy state`.

## Check the result

```sh
kubectl get applications -n argocd
kubectl get pods -A --field-selector status.phase!=Running,status.phase!=Succeeded
```

Every application should be `Synced` and `Healthy`, and the second command should list nothing. Also check that no new
alerts fire, and log in to the applications people use most. Then tell people the window is over,
and write down the problems you had and how you solved them, for the next window.

## Go back

Revert the merge commit in kubeaid-config, sync `root`, then sync the application that has the problem.

That brings back the old manifests, not the old data. An application that migrated its database schema usually can't
start on the new schema with the old version. Restore its database from the backup you took at the start of the window.

## If Obmondo runs your cluster

[Obmondo](https://obmondo.com) subscribers book the window in the
[customer portal](https://obmondo.com/customer/service-window/bookings), and Obmondo does the upgrade and the
communication.
