# openDesk

[openDesk](https://opendesk.eu/) is the open source workplace suite of the German public sector: mail, files, chat,
video, projects and a wiki. It is deployed with Helmfile, which Argo CD can't run, so `build.sh` renders it to plain
manifests in your kubeaid-config repository and Argo CD applies those.

> [!CAUTION]
> The generated manifests contain passwords in plain text, for every app. Upstream has no way around this. Keep the
> kubeaid-config repository private, and give access to administrators of the cluster only.

## Before you start

- Read the [upstream requirements](versions/v1.11.4/docs/requirements.md).
- Install [Helm](https://helm.sh/) 3.17.3 or newer, but not 3.18.0 and not version 4, with the
  [helm-diff](https://github.com/databus23/helm-diff) plugin, and [Helmfile](https://helmfile.readthedocs.io/) 1.0 or
  newer. The script also uses `kubectl` if it reads the master password from the cluster.
- OpenProject needs a volume that supports the sticky bit. `build.sh` adds a StorageClass for it,
  `openebs-tmp-hostpath`, which needs the [`localpv-provisioner`](../../argocd-helm-charts/localpv-provisioner/README.md)
  chart in the cluster. To use another class, set `openproject.tmpVolumesStorageClassName`.
- All other volumes use the default StorageClass, unless you set `persistence.storageClassNames.RWO` and `RWX`.
- Calls need a TURN server, and openDesk only works with an external one. Install
  [`opendesk-coturn`](../../argocd-helm-charts/opendesk-coturn/README.md) with the [values below](#turn-server).
- openDesk signs outgoing mail with DKIM. Create a 4096-bit RSA key pair with the selector `default`. Publish the public
  key as a TXT record on `default._domainkey.<mail domain>`, and put the private key under the key `dkim.key` in a
  Secret named `opendesk-dkimpy-milter` in the namespace `opendesk`. Webmail can't send without this Secret. If you
  don't want DKIM, set `apps.dkimpy.enabled: false`. Create the pair on your own machine, not on a website: whoever has
  the private key can sign mail as you.

openDesk only works with Ingress-NGINX. ClusterAid installs Traefik, so add the
[`ingress-nginx`](../../argocd-helm-charts/ingress-nginx/README.md) chart next to it, with the values below. Point the
DNS names `<domain>` and `*.<domain>` at its load balancer.

> [!WARNING]
> With these values, whoever can create an Ingress can read every Secret that Ingress-NGINX can. Give that right to
> administrators only. Ingress-NGINX has had no security fixes since March 2026.

```yaml
ingress-nginx:
  controller:
    allowSnippetAnnotations: true
    config:
      annotations-risk-level: Critical
      strict-validate-path-type: "false"
```

The certificate needs a ClusterIssuer whose check goes through Ingress-NGINX. ClusterAid's `letsencrypt-prod` uses
Traefik, so save this one in `k8s/<cluster>/k8s-configs/` and sync the `k8s-configs` app:

```yaml
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: letsencrypt-nginx
spec:
  acme:
    email: admin@example.com
    server: https://acme-v02.api.letsencrypt.org/directory
    privateKeySecretRef:
      name: letsencrypt-nginx-account-key
    solvers:
      - http01:
          ingress:
            ingressClassName: nginx
```

Users can't register themselves. An administrator creates them.

### TURN server

These are the values for the `opendesk-coturn` chart:

```yaml
coturn:
  image:
    registry: docker.io
  certificate:
    request:
      enabled: false
  coturn:
    externalIP: 192.0.2.10        # the IP of its load balancer, known after the first sync
    realm: turn.example.com       # a DNS name that points to this IP
    authentication:
      secret: <long random text>
    tls:
      enabled: false
    minPort: 49152
    maxPort: 49252                # the default range is too large for Argo CD
```

The load balancer gets one UDP port for each relay port. Hetzner Cloud load balancers only forward TCP, so there you
need a TURN server outside the cluster. On other clouds, check that the load balancer allows about 100 ports.

## Install

1. Copy [`examples/values.yaml`](examples/values.yaml) to `k8s/<cluster>/argocd-apps/values-opendesk.yaml` in your
   kubeaid-config repository. The name has to be exactly that. Set your domains in it, and add:

   ```yaml
   debug:
     enabled: false              # true publishes the admin consoles of Keycloak and MinIO
   postfix:
     hostname: smtp.example.com  # name of your mail server, not the mail domain itself
   certificate:
     issuerRef:
       name: letsencrypt-nginx
   turn:
     credentials: <coturn.coturn.authentication.secret of opendesk-coturn>
     server:
       host: turn.example.com
   jitsi:
     jvb:
       stunServers: turn.example.com:3478
   ```

   The build stops without `postfix.hostname`.

2. Run the script from this directory, with the absolute path of the folder that holds the values file:

   ```sh
   cd build/opendesk
   ./build.sh /home/you/kubeaid-config/k8s/<cluster>/argocd-apps
   ```

   It asks for the master password. Every other password is derived from it, so use the same one each time. Type it, or
   pick option 2 to read it from the key `MASTER_PASSWORD` of a Secret in the namespace `opendesk`. A full run takes 15
   to 20 minutes.

3. Commit the result:

   ```text
   k8s/<cluster>/
   ├── opendesk-essentials/opendesk-essentials.yaml    databases, storage, login, portal
   └── opendesk/
       ├── chat/chat.yaml
       ├── jitsi/jitsi.yaml
       ├── mail/mail.yaml
       ├── nextcloud/nextcloud.yaml
       ├── openproject/openproject.yaml
       └── xwiki/xwiki.yaml
   ```

4. Add one Argo CD Application for `opendesk-essentials` and one for `opendesk`. Copy
   `argocd-apps/templates/k8s-configs.yaml` for each. In the copy, change `metadata.name`, set `spec.source.path` to the
   folder from step 3, and set `spec.destination.namespace` to `opendesk`. Keep `directory.recurse: true`, because the
   manifests are in subfolders. Don't turn on automatic sync, which openDesk doesn't support.

5. Merge, and sync `root`. Then sync `opendesk-essentials` and wait until it is healthy before you sync `opendesk`.

6. Log in at `https://portal.<domain>` as `Administrator`. The password is in the cluster:

   ```sh
   kubectl get secret ums-nubus-credentials -n opendesk \
     -o jsonpath='{.data.administrator_password}' | base64 -d
   ```

7. Create users with the template `openDesk User`. Chat and webmail don't work for other users.

[openDesk pods and services](docs/opendesk-services-description.md) says what each pod is for.

### Build one part only

After a change to the values of one app, you can build just that part:

```sh
./build.sh <absolute-path> --only-jitsi
```

The options are `--only-essentials`, `--only-mail`, `--only-chat`, `--only-jitsi`, `--only-nextcloud`,
`--only-openproject` and `--only-xwiki`. Without one, everything is built.

- Do a full build first. The last step of the script edits all seven files, and it stops if one is missing.
- Each run adds the `openebs-tmp-hostpath` StorageClass to `opendesk-essentials.yaml` again. If you didn't rebuild the
  essentials, undo the change to that file with `git restore`.
- Don't use this to move one app to a newer version. openDesk tests its apps together, per release.

## Upgrade

1. Read the [upgrade path](versions/v1.11.4/docs/migrations.md#overview-and-mandatory-upgrade-path) of the release you
   are going to. Some releases can't be skipped, and most have manual steps before or after. The build has no migration
   jobs, so also do the steps under
   [automated migrations](versions/v1.11.4/docs/migrations.md#automated-migrations---details) by hand, for each release
   you pass. After v1.6.0 there is none up to v1.11.4.
2. Do the [checks before the upgrade](#before-the-upgrade).
3. Set the version in the `cd "versions/..."` line of `build.sh`. If its directory doesn't exist,
   [add the release](#add-an-opendesk-release) first.
4. Run the script as for the installation, and review the diff. If you changed the generated files by hand, commit
   those changes separately before the build, so you can put them back.
5. Merge, and delete the finished jobs of the old version. Kubernetes doesn't let Argo CD change them, so the sync
   would fail. Delete failed ones by name.

   ```sh
   kubectl delete jobs -n opendesk --field-selector status.successful=1
   kubectl get jobs -n opendesk
   ```

6. Sync `opendesk-essentials`, then `opendesk`.
7. Do the [checks after the upgrade](#after-the-upgrade).

### Before the upgrade

Check that there is a recent backup of the databases and of the files, and that a restore has worked before. Write down
the time of the backup, the current version, and the number of users, projects, tasks, calendar events, files and mails.

Then test each app and write down the result. Do it before the upgrade too: otherwise you can't tell what the upgrade
broke.

| App | Test |
| --- | --- |
| Video | A meeting with up to 6 people: sound, picture, screen sharing, chat, joining and leaving |
| Mail | Send and receive, inside and outside, with attachments |
| Calendar | Create an appointment, invite someone, accept and decline, check the mail about it |
| Files | Upload, download, share, and open an old file |
| Chat | Direct messages, a group, and the old history |
| Wiki | Create and edit a page, and open it as another user |
| Projects | Create a task, assign it, change its status, check the mail about it |
| Contacts | Add a contact and a distribution list, share the list, mail it and invite it |

### After the upgrade

Check that the new version runs. Compare the numbers with the ones you wrote down, repeat the tests, and check that the
next backup succeeds.

## Change a setting

Put your settings in `values-opendesk.yaml`. They win over
[`default-values/values.yaml`](default-values/values.yaml) here, which wins over the upstream defaults in
`versions/v1.11.4/helmfile/environments/default/`.

To find a setting, look in the upstream defaults first. If it isn't there, look at what the app's Helmfile passes on, in
`versions/v1.11.4/helmfile/apps/<app>/`.

### A setting that openDesk doesn't pass on

Some chart values can't be reached from the openDesk values. Add them with a template of your own:

1. Create `value-files/values-<app>.yaml.gotmpl`, with the values in the structure the chart expects:

   ```yaml
   openproject:
     tmpVolumesStorageClassName: {{ .Values.openproject.tmpVolumesStorageClassName }}
   ```

2. Add a default for it to `default-values/values.yaml`, and register the file there:

   ```yaml
   customization:
     release:
       openproject:
         - "../../../../../value-files/values-openproject.yaml.gotmpl"

   openproject:
     tmpVolumesStorageClassName: "openebs-tmp-hostpath"
   ```

### Example: the STUN server and recording in Jitsi

`JVB_STUN_SERVERS` isn't in the openDesk values. To find out where it can be set:

1. `versions/v1.11.4/helmfile/apps/jitsi/values-jitsi.yaml.gotmpl` doesn't pass it on.
2. `helmfile-child.yaml.gotmpl` next to it names the chart,
   [opendesk-jitsi](https://gitlab.opencode.de/bmi/opendesk/components/platform-development/charts/opendesk-jitsi).
3. That chart's `values.yaml` doesn't have it either, but its `Chart.yaml` has a dependency on
   [jitsi-helm](https://github.com/jitsi-contrib/jitsi-helm/blob/main/values.yaml), and there it is `jvb.stunServers`.

A dependency's values go under its name, so the key is `jitsi.jvb.stunServers`.
[`value-files/values-jitsi.yaml.gotmpl`](value-files/values-jitsi.yaml.gotmpl) passes it on, together with
`jitsi.jibri.enabled` for recording. You can now set both in `values-opendesk.yaml`:

```yaml
jitsi:
  jibri:
    enabled: false
  jvb:
    stunServers: turn.example.com:3478
```

Build with `--only-jitsi`. If a value has no effect, go through the same files in the same order and check at which
level the key is.

## Add an openDesk release

1. Download the release from the [openDesk repository](https://gitlab.opencode.de/bmi/opendesk/deployment/opendesk/).
2. Unpack it to `versions/<release>`, with the exact name of the release, such as `versions/v1.11.4`.
3. Set that version in `build.sh`.
4. Check that the values in `default-values/` and `value-files/` still exist in the new release.

## Backup with Velero

Velero copies the files of a volume to the bucket if its pod has the annotation `backup.velero.io/backup-volumes`. Its
node agent does this, and KubeAid leaves that off by default.

> [!CAUTION]
> Switch the node agent on before you add the annotations. Without it, a volume with the annotation is in no backup:
> Velero doesn't copy its files, and doesn't take a snapshot of it either.

In `k8s/<cluster>/argocd-apps/values-velero.yaml`, add this under the `velero:` that is there, and sync `velero`. If
ClusterAid wrote the file, another `clusteraid cluster bootstrap` writes it again, so put the line back after it.

```yaml
velero:
  deployNodeAgent: true
  nodeAgent:                      # only on Azure: lets the node agent log in to the storage
    podLabels:
      azure.workload.identity/use: "true"
```

Check that a pod runs on every node with `kubectl get daemonset node-agent -n velero`. Then set the annotation in
`values-opendesk.yaml` for the volumes that openDesk says
[have to be backed up](https://docs.opendesk.eu/operations/data-storage), and build again:

```yaml
annotations:
  servicesExternalMinio:
    pod:
      backup.velero.io/backup-volumes: "data"
  servicesExternalPostgresql:
    pod:
      backup.velero.io/backup-volumes: "data"
  servicesExternalMariadb:
    pod:
      backup.velero.io/backup-volumes: "data"
  openxchangeDovecot:
    pod:
      backup.velero.io/backup-volumes: "srv-mail,var-lib-dovecot"
  xwiki:
    common:
      backup.velero.io/backup-volumes: "xwiki-data"
  elementSynapse:
    pod:
      backup.velero.io/backup-volumes: "media"
  nubusLdapNotifier:
    pod:
      backup.velero.io/backup-volumes: "shared-data,shared-run"
  nubusLdapServer:
    pod:
      backup.velero.io/backup-volumes: "shared-data,shared-run"
  nubusUdmListener:
    pod:
      backup.velero.io/backup-volumes: "data"
  nubusProvisioning:
    pod:
      backup.velero.io/backup-volumes: "nats-data"
  servicesExternalPostfix:
    pod:
      backup.velero.io/backup-volumes: "spool-postfix"
  openxchangePostfix:
    pod:
      backup.velero.io/backup-volumes: "spool-postfix"
  elementMatrixNeodatefixBot:
    pod:
      backup.velero.io/backup-volumes: "data"
  nubusOxConnector:
    pod:
      backup.velero.io/backup-volumes: "ox-connector-appcenter,ox-connector-ox-contexts"
```

openDesk ignores the annotation for some of them. Add it by hand to the generated manifest, under
`.spec.template.metadata.annotations`, after each build:

| File | StatefulSet | Annotation | openDesk versions |
| --- | --- | --- | --- |
| `opendesk-essentials.yaml` | `ums-provisioning-nats` | `backup.velero.io/backup-volumes: "nats-data"` | v1.6.0, v1.11.4 |
| `xwiki.yaml` | `xwiki` | `backup.velero.io/backup-volumes: "xwiki-data"` | v1.6.0, v1.11.4 |
| `mail.yaml` | `postfix` | `backup.velero.io/backup-volumes: "spool-postfix"` | v1.6.0 |

After the next backup, `velero backup describe <backup> --details` lists the copied volumes under `Pod Volume Backups`.
The commands to back up and restore are in the [Velero README](../../argocd-helm-charts/velero/README.md).
