# Install an app from KubeAid

Each folder here is a Helm chart that Argo CD can install in your cluster. Most wrap an upstream chart, vendored in
the folder's `charts/`, and add default values and sometimes extra templates.

You don't change anything in this repository to install one. You add two files to your own `kubeaid-config`
repository, merge them, and sync. This page shows how, then [lists the charts](#charts).

## Where the files go

`k8s/<cluster>/argocd-apps/` in kubeaid-config is itself a small Helm chart. The Argo CD Application `root` renders
it and creates one Application for each file in `templates/`:

```text
k8s/<cluster>/
├── argocd-apps/
│   ├── Chart.yaml
│   ├── templates/
│   │   ├── root.yaml
│   │   └── <app>.yaml          the Application
│   └── values-<app>.yaml       your values for its chart
└── sealed-secrets/
    └── <namespace>/            encrypted secrets, applied by the Application "secrets"
```

ClusterAid writes these files for the apps it installs at bootstrap. The ones you add sit next to them.

## Add an app

The example installs [Reloader](./reloader/README.md). Read the README of your chart first: some need a certain
namespace, an operator, or a secret that has to exist before they start.

### 1. Add the Application

Create `k8s/<cluster>/argocd-apps/templates/reloader.yaml`:

```yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: reloader
  namespace: argocd
  labels:
    kubeaid.io/version: <kubeaid-version>
    kubeaid.io/managed-by: kubeaid
spec:
  project: kubeaid
  destination:
    server: https://kubernetes.default.svc
    namespace: reloader
  sources:
    - repoURL: https://github.com/Obmondo/KubeAid.git
      path: argocd-helm-charts/reloader
      targetRevision: <kubeaid-version>
      helm:
        valueFiles:
          - $values/k8s/<cluster>/argocd-apps/values-reloader.yaml
    - repoURL: git@github.com:<your-org>/kubeaid-config.git
      targetRevision: HEAD
      ref: values
  syncPolicy:
    syncOptions:
      - CreateNamespace=true
      - ApplyOutOfSyncOnly=true
```

Copy both `repoURL`s and the version from an Application that is already there, such as `cert-manager.yaml`. Argo CD
has credentials for exactly those URLs, and all apps should run the same KubeAid release.

The first source is the chart, the second your values. `$values` stands for the root of the second one.

For a chart with very large CRDs, also add `ServerSideApply=true` to `syncOptions`. ClusterAid does that for
`cloudnative-pg`, `rook-ceph`, `snapshot-controller`, `tetragon` and `trivy-operator`.

### 2. Add the values file

Create `k8s/<cluster>/argocd-apps/values-reloader.yaml`. It has to exist, but it can be empty if the defaults suit
you.

Values for the upstream chart go under the name of the dependency in `Chart.yaml`. Values for KubeAid's own
templates go at the top level. The cert-manager chart has both:

```yaml
cert-manager:        # the upstream chart
  prometheus:
    enabled: false

issuer:              # KubeAid's own template
  enabled: true
  production: true   # without it, you get untrusted test certificates
  name: letsencrypt-prod
  secret: letsencrypt-prod-account-key
  issuerEmail: admin@example.com
```

Helm ignores a key it doesn't know, so an upstream value at the wrong level does nothing and gives no error. The
KubeAid defaults are in the chart's `values.yaml`, and all upstream keys in `charts/<dependency>/values.yaml`.

### 3. Add secrets, if the app needs any

Never put a password in a values file. Seal it and save it as
`k8s/<cluster>/sealed-secrets/<namespace>/<name>.yaml`:

```sh
mkdir -p k8s/<cluster>/sealed-secrets/<namespace>
kubectl create secret generic <name> --namespace <namespace> \
  --from-literal=password='<password>' --dry-run=client -o yaml |
  kubeseal --controller-namespace sealed-secrets --controller-name sealed-secrets-controller \
    --format yaml > k8s/<cluster>/sealed-secrets/<namespace>/<name>.yaml
```

See the [Sealed Secrets README](./sealed-secrets/README.md).

### 4. Check it before you commit

With KubeAid cloned next to kubeaid-config, on the release your cluster runs, render both files:

```sh
helm template k8s/<cluster>/argocd-apps --show-only templates/reloader.yaml
helm template reloader ../KubeAid/argocd-helm-charts/reloader \
  -f k8s/<cluster>/argocd-apps/values-reloader.yaml
```

### 5. Merge and sync

Open a pull request in kubeaid-config and merge it. Argo CD shows the change as `OutOfSync` and waits: of the
Applications ClusterAid creates, only `secrets` syncs by itself. Sync `root` to create the new Application, then look
at what it would install and sync it, in the Argo CD UI or with the CLI:

```sh
kubectl config set-context --current --namespace=argocd
argocd login --core

argocd app get root --refresh
argocd app sync root
argocd app diff reloader
argocd app sync reloader
```

A sealed secret can't be created before its namespace. If you added one, run `argocd app sync secrets` once the app
has created the namespace.

### 6. Check it works

```sh
argocd app get reloader
kubectl get pods -n reloader
```

The app should be `Synced` and `Healthy`.

## Change or remove an app

To change an app, edit its values file, merge, and sync the app.

To get newer charts, move the cluster to another KubeAid release: see
[Update KubeAid Argo CD apps](../docs/operations/update-kubeaid-argocd-apps.md).

To remove an app, delete its two files, merge, and then delete the Application:

```sh
argocd app delete reloader
```

> [!CAUTION]
> This deletes everything the app created, volumes included if the chart manages them. Take a backup first.

Syncing `root` with pruning isn't enough. An Application without the `resources-finalizer.argocd.argoproj.io`
finalizer disappears and leaves its resources running.

## If it doesn't work

| What you see | Look at |
| --- | --- |
| The new Application doesn't appear | Is it merged to the default branch, and is `root` synced? |
| `project kubeaid` not found | The `argo-cd` chart creates it. Sync `argocd`, or check `kubeaidAppProject.enabled` |
| Repository not accessible | The `repoURL` has to match the other Applications, including `git@` or `https://` |
| A value has no effect | It is probably at the wrong level. Render the chart as in step 4 |
| `no matches for kind "ServiceMonitor"` | Many charts create one. Sync `kube-prometheus` first, or turn it off in the values |
| Pods wait for a database | The chart needs an operator, often [cloudnative-pg](./cloudnative-pg/readme.md) |

More in [Troubleshooting](../docs/troubleshooting.md).

## Charts

Upstream versions are in each `Chart.yaml`. To add a chart that isn't here, see
[Add or update a chart](../docs/maintainers/manage-helm-charts.md).

### Cluster lifecycle and cloud integration

| Chart | What it is |
| --- | --- |
| [azure-workload-identity-webhook](./azure-workload-identity-webhook/README.md) | Lets Azure pods use a managed identity instead of a stored key |
| [capi-cluster](./capi-cluster/README.md) | The Cluster API objects of a cluster on AWS, Azure, Hetzner or your own hosts (BYOH) |
| [ccm-aws](./ccm-aws/README.md) | Cloud controller manager for AWS |
| [ccm-azure](./ccm-azure/README.md) | Cloud controller manager for Azure |
| [ccm-hetzner](./ccm-hetzner/README.md) | Cloud controller manager for Hetzner Cloud and Robot servers |
| [cluster-api-operator](./cluster-api-operator/README.md) | Installs Cluster API and its cloud providers |
| [cluster-autoscaler](./cluster-autoscaler/README.md) | Adds and removes nodes as pods need them |
| [crossplane](./crossplane/README.md) | Creates cloud resources from Kubernetes objects, with the Crossview UI |
| [crossplane-compositions](./crossplane-compositions/README.md) | The Crossplane providers, functions and composite APIs that KubeAid supports |
| [hcloud-fip-controller](./hcloud-fip-controller/README.md) | Keeps a Hetzner Cloud Floating IP on a healthy node |
| [hetzner-robot](./hetzner-robot/README.md) | Moves a Hetzner Failover IP to a healthy control plane server |
| [kube2iam](./kube2iam/README.md) | Gives AWS pods IAM credentials from an annotation |
| [kubelet-csr-approver](./kubelet-csr-approver/README.md) | Approves the kubelets' serving certificate requests |
| [metal3](./metal3/README.md) | Provisions bare metal servers over their management interface, for Cluster API |

### Networking

| Chart | What it is |
| --- | --- |
| [cilium](./cilium/README.md) | CNI and network policies |
| [coredns](./coredns/README.md) | Cluster DNS |
| [egress-node-labeller](./egress-node-labeller/README.md) | Keeps the Cilium egress gateway label on the node that holds a Hetzner Cloud Floating IP |
| [external-dns](./external-dns/README.md) | Creates DNS records for Services and Ingresses |
| [haproxy](./haproxy/README.md) | HAProxy inside the cluster |
| [ingress-nginx](./ingress-nginx/README.md) | Ingress controller, based on NGINX |
| [metallb](./metallb/README.md) | `LoadBalancer` Services on bare metal |
| [netbird](./netbird/README.md) | Self-hosted NetBird VPN: management, signal, relay, dashboard and TURN |
| [netbird-operator](./netbird-operator/README.md) | Connects a cluster and its Services to a NetBird network |
| [tigera-operator](./tigera-operator/README.md) | Calico CNI |
| [traefik](./traefik/README.md) | Ingress controller |

### Storage and backup

| Chart | What it is |
| --- | --- |
| [aws-ebs-csi-driver](./aws-ebs-csi-driver/README.md) | AWS EBS volumes |
| [aws-efs-csi-driver](./aws-efs-csi-driver/README.md) | AWS EFS volumes |
| [azuredisk-csi-driver](./azuredisk-csi-driver/README.md) | Azure Disk volumes |
| [etcd-backup](./etcd-backup/README.md) | Snapshots etcd on kubeadm control planes to S3 |
| [garage](./garage/README.md) | S3-compatible object store |
| [hcloud-csi-driver](./hcloud-csi-driver/README.md) | Hetzner Cloud volumes |
| [kubeaid-custom-azure](./kubeaid-custom-azure/README.md) | A StorageClass for Azure Files volumes formatted with ext4 |
| [localpv-provisioner](./localpv-provisioner/README.md) | Volumes in a directory on the node, from OpenEBS |
| [rook-ceph](./rook-ceph/README.md) | Ceph storage run by Rook, with its CSI drivers |
| [rustfs](./rustfs/README.md) | S3-compatible object store |
| [seaweedfs](./seaweedfs/Readme.md) | S3-compatible object store and file system |
| [snapshot-controller](./snapshot-controller/README.md) | CSI volume snapshots, with their CRDs |
| [velero](./velero/README.md) | Backs up Kubernetes objects and volumes |
| [zfs-localpv](./zfs-localpv/README.md) | Volumes on a ZFS pool on the node, from OpenEBS |

### Databases and queues

| Chart | What it is |
| --- | --- |
| [cloudnative-pg](./cloudnative-pg/readme.md) | PostgreSQL operator, with the Barman Cloud backup plugin |
| [everest](./everest/README.md) | OpenEverest, a web UI for databases run by the Percona operators |
| [kubeaid-addons](./kubeaid-addons/README.md) | Databases, queues and network policies for the other charts here |
| [mariadb-operator](./mariadb-operator/README.md) | MariaDB operator |
| [mongodb-kubernetes](./mongodb-kubernetes/README.md) | MongoDB operator |
| [postgres-operator](./postgres-operator/README.md) | Zalando's PostgreSQL operator |
| [qdrant](./qdrant/README.md) | Vector database |
| [rabbitmq-operator](./rabbitmq-operator/README.md) | RabbitMQ operator |
| [redis-operator](./redis-operator/README.md) | Redis operator |
| [strimzi-kafka-operator](./strimzi-kafka-operator/README.md) | Kafka operator |

### GitOps and CI

| Chart | What it is |
| --- | --- |
| [argo-cd](./argo-cd/README.md) | Argo CD itself, with the `kubeaid` project |
| [argocd-image-updater](./argocd-image-updater/README.md) | Updates image tags in Argo CD Applications |
| [gitea-actions](./gitea-actions/README.md) | Runner for Gitea Actions |
| [gitlab-runner](./gitlab-runner/readme.md) | Runner for GitLab CI |
| [harbor](./harbor/README.md) | Container registry |
| [sonarqube](./sonarqube/README.md) | Code quality and security analysis |
| [spegel](./spegel/README.md) | Lets nodes pull images from each other |

### Secrets, certificates and access

| Chart | What it is |
| --- | --- |
| [cert-manager](./cert-manager/README.md) | Issues and renews TLS certificates |
| [keycloakx](./keycloakx/README.md) | Keycloak, for single sign-on |
| [openbao](./openbao/README.md) | Secret store, a fork of Vault |
| [reloader](./reloader/README.md) | Restarts pods when their ConfigMap or Secret changes |
| [sealed-secrets](./sealed-secrets/README.md) | Lets you keep encrypted Secrets in Git |
| [step-ca](./step-ca/Readme.md) | Your own certificate authority, with an issuer for cert-manager |
| [teleport-cluster](./teleport-cluster/README.md) | Teleport server. Deprecated: use NetBird and Keycloak |
| [teleport-kube-agent](./teleport-kube-agent/README.md) | Teleport agent. Deprecated: use NetBird and Keycloak |
| [traefik-forward-auth](./traefik-forward-auth/README.md) | Puts an OIDC login in front of a Traefik route |

### Security and compliance

| Chart | What it is |
| --- | --- |
| [ciso-assistant](./ciso-assistant/README.md) | Tracks risks, controls and audits |
| [gatekeeper](./gatekeeper/README.md) | Policy engine for OPA |
| [kubeaid-security-config](./kubeaid-security-config/README.md) | A ResourceQuota per namespace |
| [kubeaid-security-exporter](./kubeaid-security-exporter/README.md) | Collects the cluster's security findings for `kubeaid-agent` |
| [kubearmor](./kubearmor/README.md) | Restricts what processes in pods can do |
| [kubescape-operator](./kubescape-operator/README.md) | Scans the cluster's configuration and workloads |
| [kyverno](./kyverno/README.md) | Policy engine, with KubeAid's own policies |
| [linuxaid-security-exporter](./linuxaid-security-exporter/README.md) | Reports the packages installed on each node to a Vuls server |
| [tetragon](./tetragon/README.md) | Records process and network events with eBPF |
| [trivy-operator](./trivy-operator/README.md) | Scans running images for known vulnerabilities |
| [version-checker](./version-checker/README.md) | Reports which images have a newer version |
| [vuls-dictionary](./vuls-dictionary/README.md) | Vuls server that matches packages to known vulnerabilities |
| [wazuh](./wazuh/README.md) | SIEM: manager, indexer, dashboard and an agent on each node |

### Monitoring, logs and alerts

| Chart | What it is |
| --- | --- |
| [alloy](./alloy/README.md) | Collects logs, metrics and traces |
| [cerebro](./cerebro/README.md) | Admin UI for Elasticsearch |
| [filebeat](./filebeat/README.md) | Collects logs. Deprecated |
| [fluent-bit](./fluent-bit/Readme.md) | Collects and forwards logs |
| [goalerts](./goalerts/README.md) | GoAlert, for on-call schedules and escalation |
| [grafana-operator](./grafana-operator/README.md) | Manages Grafana and its dashboards as Kubernetes objects |
| [graylog](./graylog/README.md) | Log management |
| [k8s-event-logger](./k8s-event-logger/README.md) | Writes Kubernetes events to a log |
| [keda](./keda/README.md) | Autoscaling on events such as queue length |
| [loki](./loki/README.md) | Log storage, queried from Grafana |
| [metrics-server](./metrics-server/README.md) | `kubectl top` and autoscaling on CPU and memory |
| [mimir](./mimir/README.md) | Long-term storage for Prometheus metrics |
| [ntfy](./ntfy/readme.md) | Push notifications over HTTP |
| [opencost](./opencost/README.md) | What each workload costs |
| [openobserve](./openobserve/README.md) | Logs, metrics and traces in one UI |
| [opensearch](./opensearch/README.md) | OpenSearch cluster |
| [opensearch-dashboards](./opensearch-dashboards/README.md) | Web UI for OpenSearch |
| [opensearch-operator](./opensearch-operator/README.md) | OpenSearch operator |
| [opentelemetry-operator](./opentelemetry-operator/README.md) | Runs OpenTelemetry collectors |
| [prometheus-adapter](./prometheus-adapter/README.md) | Autoscaling on Prometheus metrics |
| [prometheus-linuxaid](./prometheus-linuxaid/README.md) | Monitoring for Linux servers that Obmondo manages |
| [smartmon-exporter](./smartmon-exporter/README.md) | Disk health metrics from SMART |

### Obmondo and LinuxAid agents

| Chart | What it is |
| --- | --- |
| [kubeaid-agent](./kubeaid-agent/README.md) | Reports the cluster's state to Obmondo and can sync apps in a service window |
| [kubeaid-backup-exporter](./kubeaid-backup-exporter/README.md) | Backup health metrics. Installed as part of `kubeaid-agent` |
| [linuxaid-agents](./linuxaid-agents/README.md) | Manages the nodes' packages, SSH keys and sudo rules with LinuxAid |
| [obmondo-k8s-agent](./obmondo-k8s-agent/README.md) | The agent before `kubeaid-agent` |
| [openvox](./openvox/README.md) | OpenVox (Puppet) server, with PuppetDB and Puppetboard |

### AI and GPU

| Chart | What it is |
| --- | --- |
| [gpu-operator](./gpu-operator/README.md) | NVIDIA drivers and device plugin |
| [hami](./hami/README.md) | Shares one GPU between pods |
| [kserve](./kserve/README.md) | Serves machine learning models |

### Mail and office

| Chart | What it is |
| --- | --- |
| [bulwark-mail](./bulwark-mail/README.md) | Webmail for JMAP servers such as Stalwart |
| [collabora-online](./collabora-online/README.md) | Office documents in the browser, for Nextcloud |
| [mail](./mail/README.md) | Postfix relay for mail sent by your apps |
| [nextcloud](./nextcloud/README.md) | File sharing |
| [open-xchange](./open-xchange/README.md) | Mail and groupware suite |
| [opendesk-coturn](./opendesk-coturn/README.md) | TURN server for calls in [openDesk](../build/opendesk/README.md) |
| [sftpgo](./sftpgo/README.md) | SFTP, FTP and WebDAV server |
| [stalwart](./stalwart/README.md) | Mail, calendar and contacts server |

### Business and collaboration

| Chart | What it is |
| --- | --- |
| [buzz](./buzz/README.md) | Messaging for people and AI agents, on Nostr |
| [calcom](./calcom/README.md) | Appointment booking. The image is in Obmondo's private registry |
| [dokuwiki](./dokuwiki/README.md) | Wiki. The upstream chart is deprecated |
| [erpnext](./erpnext/Readme.md) | ERP |
| [errbot](./errbot/README.md) | Chatbot that you extend in Python |
| [gitea](./gitea/README.md) | Git hosting |
| [matomo](./matomo/README.md) | Web analytics |
| [mattermost-operator](./mattermost-operator/Readme.md) | Mattermost team chat |
| [odoo](./odoo/Readme.md) | ERP |
| [openolat](./openolat/README.md) | Learning management system |
| [opsbridge](./opsbridge/README.md) | Connects Mattermost and Gitea. The image is in Obmondo's private registry |
| [redmine](./redmine/README.md) | Project management and issue tracking |
| [relate](./relate/README.md) | Courses and exams |
| [twenty](./twenty/README.md) | CRM |

### Social and media

| Chart | What it is |
| --- | --- |
| [castopod](./castopod/README.md) | Podcast hosting |
| [friendica](./friendica/README.md) | Social network, on the fediverse |
| [funkwhale](./funkwhale/README.md) | Music and audio sharing |
| [lemmy](./lemmy/README.md) | Link aggregator and forum, on the fediverse |
| [mastodon](./mastodon/README.md) | Microblogging, on the fediverse |
| [peertube](./peertube/README.md) | Video hosting, on the fediverse |
| [pixelfed](./pixelfed/README.md) | Photo sharing, on the fediverse |

### Other

| Chart | What it is |
| --- | --- |
| [homeassistant-operator](./homeassistant-operator/README.md) | Runs Home Assistant |
| [whoami](./whoami/README.md) | Small web server that echoes the request, for testing an ingress |
