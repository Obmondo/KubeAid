# Changelog

All releases and the changes included in them (pulled from git commits added since last release) will be detailed in this file.

## KubeAid Release Version 42.2.0

### Major Version Upgrades

- ae337a793 Updated docker-mailserver from version 7.2.0 to 8.0.1

### Minor Version Upgrades

- ae337a793 Updated loki from version 22.6.0 to 22.8.0
- ae337a793 Updated openobserve from version 1.1.15 to 1.3.0
- ae337a793 Updated openobserve-collector from version 0.10.2 to 0.12.1
- ae337a793 Updated traefik from version 43.3.1 to 43.4.0

### Patch Version Upgrades

- ae337a793 Updated argo-cd from version 10.20.9 to 10.20.14
- ae337a793 Updated bulwark-mail from version 1.3.4 to 1.3.5
- ae337a793 Updated erpnext from version 8.0.97 to 8.0.98
- ae337a793 Updated haproxy from version 1.32.1 to 1.32.3
- ae337a793 Updated homeassistant-operator from version 1.8.0 to 1.8.1
- ae337a793 Updated keycloakx from version 7.4.0 to 7.4.1
- ae337a793 Updated nextcloud from version 9.4.6 to 9.4.7
- ae337a793 Updated appsuite from version 8.55.1643 to 8.55.1704
- ae337a793 Updated sonarqube from version 2026.6.1000 to 2026.6.1001
- ae337a793 Updated stalwart from version 1.1.5 to 1.1.6

### Features

- 30f8386bb feat(kubeaid-addons): add enableSuperuserAccess for pg_dumpall dumps
- 26dfab608 feat(tetragon): alert on runtime detections, ship more curated policies

### Bug Fixes

- 9e2264071 fix(kubeaid-addons): update the logical backup image to 26.12.54
- b677c8802 fix(opensearch): take snapshots with an image that can be pulled
- 54d79b975 fix(kubeaid-addons): accept a retention like 30d for Postgres dumps
- 86260b21a fix(kubeaid-addons): dump the app's own database by default

### Configuration Changes

- faa717247 chore(docker-mailserver): remove the chart and set the version to 42.2.0

### Other Changes

- f735aa20c docs(changelog): add the upgrade notes for 42.1.0
- d67a4521a Keep infra metrics out of OpenObserve; move collector config to the wrapper

## KubeAid Release Version 42.1.0

### Before you upgrade

- **NetBird** (0.76.1 to 0.86.0): back up the management database first, because it migrates on startup. MySQL users must move to PostgreSQL before upgrading.
- **OpenVox:** the server data directory is no longer persisted, and both servers now run as uid 999. Remove any `persistence.data.enabled: true` override, or the server won't start.
- **Network policies:** if you use KubeAid's policies for Argo CD, Keycloak, Harbor or Postgres, check that your Git hosts, mail server and identity provider are still reachable. Extra hosts can be added in the values.

### Features

- 63354676a feat(tetragon): add default redaction filters for command lines
- c513208ba feat(argo-cd): let the kubeaid AppProject take project roles
- e5e739d1d feat(prometheus-linuxaid): look back 7 days in service stopped alert
- 69b0860f3 feat(kubeaid-addons): recover CNPG to a point in time
- 47bc1eea0 feat(prometheus-linuxaid): alert when a running service stops and does not come back
- 1a6841fae feat(kube-prometheus): scrape the keycloakx namespace when the Keycloak mixin is on
- 2873b6220 feat(kubeaid-agent): forward the kernelrelease fact

### Bug Fixes

- 6aeb6dfa9 fix(velero): update velero to v1.18.5
- 44388af79 fix(kube-prometheus): update grafana, node-exporter and kube-rbac-proxy
- b3288f906 fix(kube-prometheus): match Mimir pods for any release name with mimir
- 1144e1bbd fix(kubeaid-addons): require ports on Keycloak egress endpoints
- 1bee39142 fix(netbird): update the coturn init container yq to 4.55.1
- 0e1942bbe fix(netbird): update the servers to 0.86.0 and the dashboard to v2.104.0
- acb76d145 fix(netbird): update coturn to 4.19.2 on alpine
- c9ea6afe8 fix(kubeaid-addons): let Argo CD reach its git hosts and configured peers through its network policy
- 5c3c7f555 fix(kube-prometheus): update blackbox-exporter to 0.30.0
- a864e1a3c fix(kubeaid-addons): update the logical backup image to 26.12.53
- 4b263ebe7 fix(sealed-secrets): update the key backup image to 26.12.0
- 5fb40e92b fix(kubeaid-agent): update curl to 8.24.0
- b6bfafbdd fix(trivy-operator): format the backlog alert descriptions as markdown
- 2b84ba49b fix(kubeaid-addons): let Prometheus scrape Keycloak by default and keep the Traefik namespace default
- 8bdd66efa fix(kubeaid-addons): allow DNS, clustering and configured peers in the Keycloak policy
- 19f4c387c fix(kubeaid-addons): drop the port from the backup policy's S3 host
- 12b55fb2b fix(manage-helm-chart): respect version and skip flags, and stop on errors
- 092139f7e fix(homeassistant-operator): correct the chart repository URL
- fc18fc86d fix(openvox): only chown the prometheus dropzone as root
- 2d9afe37e fix(openvox): chown init files to the uid the server runs as
- cfeaf57b5 fix(openvox): run openvoxserver and openvoxdb as uid 999 with gid 0
- 729b55512 fix(openvox): stop persisting the puppetserver data directory
- c03091f35 fix(cloudnative-pg): use walArchiveMaxAgeSeconds in the stale WAL archiving alert
- 88c30051a fix(kubeaid-addons): let Prometheus scrape CNPG through its network policy
- 3f5147e32 fix(kubeaid-addons): keep the app database owner when recovering CNPG
- ec7b83488 fix(kubeaid-addons): scrape a recovered CNPG cluster
- dbc5e395a fix(kubeaid-addons): allow DNS in the CNPG Postgres policy
- 08580ba06 fix(kubeaid-addons): let the Postgres logical backup reach an in-cluster object store
- 9c66079de fix(kubeaid-addons): allow DNS in the Postgres logical backup policy
- d795b9320 fix(goalerts): declare the kubeaid-addons dependency so helm lint passes
- 195af7faa fix(kube-prometheus): keep Mimir alerts to Mimir's own pods
- 3205069c7 fix(kubeaid-addons): allow DNS, clustering and configured peers in the Keycloak policy
- 3f28c1064 fix(kubeaid-addons): let Harbor reach Trivy's database, the registry CDNs and configured hosts
- f8795709a fix(charts): accept any kubeaid-addons version in the charts that use it

### Other Changes

- 88f6613f9 docs(kubeaid-addons): describe Argo CD egress endpoints as in-cluster services
- bb7244803 docs: rename kubeaid-cli to ClusterAid in docs and chart READMEs
- 69b794083 update to 1.8.0 of chart
- 2b9715026 update homeassistant-operator to 1.8.0
- 2f26045f9 test(kubeaid-addons): set the values the CNPG tests rely on
- 5a15d6fea refactor(prometheus-linuxaid): simplify service stopped recording rule
- f78428829 revert(kubeaid-addons): take the Keycloak policy changes out of this branch
- 19c004559 docs(kubeaid-addons): say that the egress and clients lists are per-cluster additions
- a4a0fb90d docs: use the sealed-secrets namespace and controller name ClusterAid installs
- ba91ea43f docs(stalwart): add the Keycloak post-logout redirect URIs

## KubeAid Release Version 42.0.0

### Major Version Upgrades

- 28cc3e621 Updated netbird from version 1.9.0 to 2.0.1

### Minor Version Upgrades

- 28cc3e621 Updated alloy from version 1.16.0 to 1.17.0
- 28cc3e621 Updated cert-manager from version v1.21.3 to v1.22.0
- 28cc3e621 Updated gitlab-runner from version 0.95.2 to 0.96.0
- 28cc3e621 Updated kubescape-operator from version 1.42.0 to 1.43.0
- 28cc3e621 Updated loki from version 22.0.1 to 22.6.0
- 28cc3e621 Updated netbird-operator from version 0.9.0 to 0.10.0
- 28cc3e621 Updated opentelemetry-operator from version 0.131.0 to 0.132.0
- 28cc3e621 Updated opentelemetry-collector from version 0.184.3 to 0.185.0
- 28cc3e621 Updated prometheus-adapter from version 5.4.3 to 5.5.0
- 28cc3e621 Updated qdrant from version 1.20.3 to 1.21.0
- 28cc3e621 Updated rustfs from version 1.0.7 to 1.1.0
- 28cc3e621 Updated seaweedfs from version 4.57.0 to 4.59.0
- 28cc3e621 Updated step-issuer from version 1.11.0 to 1.12.1
- 28cc3e621 Updated step-certificates from version 1.30.1 to 1.31.0
- 28cc3e621 Updated strimzi-kafka-operator from version 1.3.1 to 1.4.0
- 28cc3e621 Updated teleport-cluster from version 19.0.3 to 19.1.0
- 28cc3e621 Updated teleport-kube-agent from version 19.0.3 to 19.1.0
- 28cc3e621 Updated traefik from version 43.2.0 to 43.3.1

### Patch Version Upgrades

- 28cc3e621 Updated argocd-image-updater from version 1.5.2 to 1.5.4
- 28cc3e621 Updated aws-efs-csi-driver from version 5.0.0 to 5.0.1
- 28cc3e621 Updated cloud-provider-azure from version 1.37.5 to 1.37.6
- 28cc3e621 Updated cilium from version 1.20.5 to 1.20.6
- 28cc3e621 Updated collabora-online from version 1.3.9 to 1.3.10
- 28cc3e621 Updated erpnext from version 8.0.96 to 8.0.97
- 28cc3e621 Updated fluent-bit from version 0.59.0 to 0.59.1
- 28cc3e621 Updated haproxy from version 1.32.0 to 1.32.1
- 28cc3e621 Updated keda from version 2.21.1 to 2.21.2
- 28cc3e621 Updated kubearmor-operator from version v1.7.7 to v1.7.8
- 28cc3e621 Updated openbao from version 0.30.8 to 0.30.9
- 28cc3e621 Updated opencost from version 2.5.36 to 2.5.37
- 28cc3e621 Updated redis-operator from version 0.28.0 to 0.28.1
- 28cc3e621 Updated rook-ceph from version v1.21.4 to v1.21.5
- 28cc3e621 Updated rook-ceph-cluster from version v1.21.4 to v1.21.5
- 28cc3e621 Updated ceph-csi-drivers from version 1.1.0 to 1.1.2
- 28cc3e621 Updated velero from version 12.2.5 to 12.2.6

### Features

- a64907b41 feat(netbird): set the management config through chart values

### Bug Fixes

- cf65e84d5 fix(netbird): ask Keycloak for the api scope by default
- c4cb53c85 fix(sbom): let generate-sbom.sh run without -v

### Configuration Changes

- 7778485ce chore(sbom): regenerate sbom.md from current charts
- e73a14ffb chore(netbird)!: bump the netbird chart to 2.0.1
- a8789668b chore(kubeaid-addons): remove the Grafana OnCall network policies
- a37b263f1 chore(netbird-operator): version upgrade

### Other Changes

- 9a9ecbfad test(kubeaid-addons): drop the removed OnCall Redis policy from the redis test
- 00f876db7 docs: show how to switch a CloudNativePG primary before draining a node
- 9fb0be37c docs: add a node kernel upgrade section and link it from the bare-metal upgrade

## KubeAid Release Version 41.2.0

### Features

- c547c5306 feat(stalwart): add oidc.unscopedTokens
- 768fcfb02 feat(wazuh): Cilium policy for agents on the host network
- 7901520bf feat(stalwart): allow the WebUI on a host other than hostname
- e9471ef26 feat(cert-manager): add the Scaleway DNS01 webhook as a subchart
- c930564b0 feat(wazuh): Wazuh 5.0 with chart 3.0.0 of the Obmondo fork
- ea559656e feat(stalwart): add domain aliases
- 5ac916747 feat(external-dns): render DNS records into a DNSEndpoint
- c52b5c0b2 feat(wazuh): keep the Wazuh API RBAC rules in git
- 0cf157338 feat(stalwart): add a JMAP-only Ingress for a webmail on the same host
- 7311f325d feat(stalwart): render DNS records into a DNSEndpoint

### Bug Fixes

- 25e2ea5d5 fix(stalwart): give the pods only the recovery admin
- 278a0d2d5 fix(stalwart): load the plan into the running server after each apply
- 23444ea7d fix(prometheus-linuxaid): alert on pending puppet changes after 1h
- f8daa2d59 fix(prometheus-linuxaid): discover targets via EndpointSlice, alert on puppet failures after 2h
- 03062f5d8 fix(wazuh): roll the indexer on config changes, readiness on security health
- da2049c0b fix(wazuh): multi-node indexers join the cluster
- fea78c351 fix(wazuh): keep password logins working with OIDC
- a55c6240d fix(wazuh): take over an RBAC rule that already has the definition
- 5b01711d8 fix(release): write the release tag to VERSION

### Configuration Changes

- 568346cdb chore(linuxaid-agents): bump linuxaid-cli images to v1.13.0

### Other Changes

- 2f0441a25 Upgrade keycloak to 26.8.3 due to CVE-2026-127227
- d4642f4cd docs(external-dns): add a Scaleway provider doc
- 988dc8fe2 docs(stalwart): explain domain aliases with an example
- 3ae4d26d7 docs(bulwark-mail): add a Keycloak integration page, with screenshots
- aad09ae1c docs(stalwart): move the Keycloak setup to its own page, with screenshots
- 059764859 docs: fix markdown lint in the keycloak brokering guide
- dc494f7ea docs: keycloak brokering guide as admin console steps
- e82e70dd6 docs: keycloak brokering guide, take the Mattermost id from the provisioner
- 139bbe4a7 docs: keycloak brokering guide, openid via a client scope not the connector
- 9f42d41fb docs: guide for brokering one hub realm to per-tenant realms

## KubeAid Release Version 41.1.0

### New Charts Added

- 51428e0da chore(new): Added new helm chart everest 1.13.0

### Features

- 12db143c9 feat(stalwart): run Stalwart on the HelmForge stalwart chart
- 83886989b feat(velero): fail the render when a provider has no plugin image
- bde7747cd feat(bulwark-mail): add chart for the Bulwark webmail
- 75a1d4755 feat(velero): load only the plugins the storage locations name
- 7b329aea2 feat(stalwart): add extraEnv for the Stalwart container
- 78417931b feat(kubeaid-addons): add network policies for Redis and the Sentinels
- 38aa08df5 feat(kubeaid-addons): protect Redis and the Sentinels with a password
- 79a39fff3 feat(stalwart): upgrade to Stalwart v1.3.0
- 71614b752 feat(stalwart): use Redis with Sentinel from kubeaid-addons
- 97b91acba feat(kubeaid-addons): add Redis with Sentinel
- 416ff5425 feat(kubeaid-addons): add optional synchronous replication for postgresql
- 4702086da feat(vuls-dictionary): give the Vuls server the database image to update from
- 789deb1ac feat(vuls-dictionary): let the Vuls server keep its database current
- b5d850422 feat(kube-prometheus): write Grafana dashboards as compact JSON
- dd3f40a05 feat(wazuh): add the wazuh chart
- 6eb2a6b0b feat(kubeaid-agent): forward the obmondo_osquery fact

### Bug Fixes

- cf05bb26a fix(wazuh): give the managers room for the vulnerability database
- 2b4f156d6 fix(wazuh): drop the bundled cert-manager subchart
- d6c5bd7f6 fix(velero): update the AWS example to the current chart
- 0791dbe68 fix(kubeaid-addons): escape the brackets in a mariadb test regex
- 88cc8d116 fix: move the kubeaid-addons pin to 1.2.1 in the 27 charts that use it
- dcb1e58e4 fix(kubeaid-addons): default dump job to <instance>-pgsql-rw and -pgsql-app
- 4f22a705f fix(kube-prometheus): register the constant-node-name mixin

### Configuration Changes

- 7ed505e8b chore(vuls-dictionary): bump chart version to 0.4.3
- 65d439180 chore(everest): add safer default values and a README
- 8f1a3a194 chore(everest): skip helm-template verification, requires everest-system namespace

### Other Changes

- 821d9c271 docs(kubeaid-addons): redraw the network diagram as an SVG pair
- 054056700 docs(kubeaid-addons): split the README per subchart
- 3340cbe55 docs(stalwart): add an HA example and its rollout
- 976ec4774 docs: replace/remove internal Gitea links
- cd653268e docs(vuls-dictionary): describe how the database is kept current
- d7eb68767 docs(harbor): remove personal details from OIDC error example
- a246f9c68 docs: replace internal Gitea and Keycloak hosts with placeholders in examples
- 702c24072 test(vuls-dictionary): remove the unused ci/test-chart.sh
- 96a921f8e ci(helm-unittest): run the vuls-dictionary chart tests
- 7f4abc81f test(vuls-dictionary): add helm-unittest suite for the vuls-exporter sidecar
- ad1a5cb07 test(vuls-dictionary): add helm-unittest suite for the ingress
- 5540d60a4 test(vuls-dictionary): add helm-unittest suite for the vuls server

## KubeAid Release Version 41.0.0

### Major Version Upgrades

- 0d262f1ad Updated loki from version 21.6.6 to 22.0.1

### Minor Version Upgrades

- 0d262f1ad Updated aws-ebs-csi-driver from version 2.69.0 to 2.70.0
- 0d262f1ad Updated cloudnative-pg from version 0.29.2 to 0.30.0
- 0d262f1ad Updated gatekeeper from version 3.23.1 to 3.24.0
- 0d262f1ad Updated harbor from version 1.19.4 to 1.20.0
- 0d262f1ad Updated openobserve-collector from version 0.9.2 to 0.10.2
- 0d262f1ad Updated opentelemetry-operator from version 0.130.0 to 0.131.0
- 0d262f1ad Updated redis-operator from version 0.27.0 to 0.28.0
- 0d262f1ad Updated seaweedfs from version 4.56.0 to 4.57.0
- 0d262f1ad Updated sftpgo from version 0.48.0 to 0.49.0
- 0d262f1ad Updated sonarqube from version 2026.5.1008 to 2026.6.1000
- 0d262f1ad Updated traefik from version 43.1.0 to 43.2.0
- 0d262f1ad Updated trivy-operator from version 0.38.1 to 0.39.0

### Patch Version Upgrades

- 0d262f1ad Updated argo-cd from version 10.20.4 to 10.20.9
- 0d262f1ad Updated argocd-image-updater from version 1.5.0 to 1.5.2
- 0d262f1ad Updated erpnext from version 8.0.95 to 8.0.96
- 0d262f1ad Updated funkwhale from version 3.0.10 to 3.0.11
- 0d262f1ad Updated lemmy from version 0.6.16 to 0.6.17
- 0d262f1ad Updated linuxaid-agents LinuxAid from version v1.8.16 to v1.8.17
- 0d262f1ad Updated ntfy from version 0.5.28 to 0.5.29
- 0d262f1ad Updated opencost from version 2.5.35 to 2.5.36
- 0d262f1ad Updated openobserve from version 1.1.14 to 1.1.15
- 0d262f1ad Updated prometheus-adapter from version 5.4.2 to 5.4.3
- 0d262f1ad Updated rook-ceph from version v1.21.3 to v1.21.4
- 0d262f1ad Updated rook-ceph-cluster from version v1.21.3 to v1.21.4
- 0d262f1ad Updated spegel from version 0.8.2 to 0.8.3
- 0d262f1ad Updated teleport-cluster from version 19.0.2 to 19.0.3
- 0d262f1ad Updated teleport-kube-agent from version 19.0.2 to 19.0.3

### Features

- 475af31d9 feat(observability): adding Grafana Alloy
- 6cba6f4ac feat(observability): adding Grafana Loki
- dd96a9bf7 feat(observability): adding Grafana Mimir
- 50d9c9370 feat(openolat): set the fallback language, default en
- c89100577 feat(openolat): add OpenOlat LMS chart
- a81650a2c feat(kubeaid-addons): add MariaDB instances with databases, users and backups
- a3f065034 feat(kyverno): ClusterPolicy to apply Velero exclude label to Sealed Secrets managed Kubernetes Secrets

### Bug Fixes

- 31b5ae631 fix(kube-prometheus): add a summary annotation to mixin alerts that lack one
- c555efddf fix(crossplane-compositions): fix Keycloak client for Grafana
- d5ac50504 fix(kyverno): make velero-exclude-label-applier a CEL MutatingPolicy
- 096ad8eae fix(openvox): run OpenVoxDB on 8.18.0
- 93517e9a0 fix(openvox): run the OpenVox server on 8.19.0
- b29b905e3 fix(strimzi-kafka-operator): render v1 KRaft resources for Strimzi 1.x

### Configuration Changes

- 838c12022 chore(homeassistant-operator): add an empty values file
- 05da17557 chore(update): Updated helm chart homeassistant-operator
- adc6198d5 chore: fix markdown lints

### Other Changes

- 917abafd2 docs(argocd-helm-charts): fix the markdownlint errors in the README
- d91cd5716 added new chart and adjusted manage-helm-chart a bit
- 30b61307b docs(alloy): describe the chart without default values
- 70be075f6 docs(loki): describe the KubeAid default values
- 7caec493c docs(mimir): describe the KubeAid default values
- 0dad219d9 docs(openolat): explain the language fallback order
- 83e2a9052 docs(keycloakx): document the kc-admin-api scope for Admin API clients
- 38e386f69 docs: fix broken Kubernetes node selection docs link
- 87803e9b3 docs(argo-cd): fix OutOfSync when a Kyverno policy rewrites an image

## KubeAid Release Version 40.0.0

### Major Version Upgrades

- 998684ce0 Updated aws-efs-csi-driver from version 4.6.0 to 5.0.0

### Minor Version Upgrades

- 998684ce0 Updated aws-ebs-csi-driver from version 2.68.1 to 2.69.0
- 998684ce0 Updated cluster-autoscaler from version 9.60.1 to 9.61.0
- 998684ce0 Updated docker-mailserver from version 7.1.0 to 7.2.0
- 998684ce0 Updated fluent-bit from version 0.58.3 to 0.59.0
- 998684ce0 Updated garage from version 1.0.0 to 1.1.0
- 998684ce0 Updated haproxy from version 1.31.2 to 1.32.0
- 998684ce0 Updated hcloud-csi from version 2.24.3 to 2.25.0
- 998684ce0 Updated mongodb-kubernetes from version 1.16.0 to 1.17.0
- 998684ce0 Updated appsuite from version 8.54.1496 to 8.55.1643
- 998684ce0 Updated opentelemetry-operator from version 0.129.3 to 0.130.0
- 998684ce0 Updated opentelemetry-collector from version 0.183.2 to 0.184.3
- 998684ce0 Updated seaweedfs from version 4.55.0 to 4.56.0
- 998684ce0 Updated prometheus-smartctl-exporter from version 0.19.3 to 0.20.1
- 998684ce0 Updated traefik from version 43.0.0 to 43.1.0

### Patch Version Upgrades

- 998684ce0 Updated argo-cd from version 10.20.0 to 10.20.4
- 998684ce0 Updated erpnext from version 8.0.94 to 8.0.95
- 998684ce0 Updated gitlab-runner from version 0.95.1 to 0.95.2
- 998684ce0 Updated graylog from version 3.1.2 to 3.1.3
- 998684ce0 Updated hami from version 2.11.0 to 2.11.1
- 998684ce0 Updated loki from version 21.6.4 to 21.6.6
- 998684ce0 Updated openobserve from version 1.1.10 to 1.1.14
- 998684ce0 Updated qdrant from version 1.20.2 to 1.20.3
- 998684ce0 Updated teleport-cluster from version 19.0.1 to 19.0.2
- 998684ce0 Updated teleport-kube-agent from version 19.0.1 to 19.0.2

### Features

- b75f984c9 feat(etcd): alert when Prometheus scrapes no etcd targets
- 33eea819e feat(kubeaid-agent): run agent v1.2.1
- a73929330 feat(capi-cluster): add the byoh chart, for clusters on hosts you already have
- e7684abff feat(capi-cluster): install Platform9's BYOH controller through the Cluster API operator
- 73581d1b9 feat(kube-prometheus): scope AlertmanagerClusterFailedToSendAlerts to the obmondo receiver
- 3e929d2a7 feat(kubeaid-addons): allow setting postgresql.conf parameters on CNPG clusters
- 5ae5cc799 feat(harbor): make redis resources and redis.conf configurable
- 72a84a0db feat(etcd-backup): add chart for etcd snapshots to S3

### Bug Fixes

- b9078c214 fix keycloak cve-2026-114938
- 86d207b65 fix(matomo): let the MariaDB pod run unconfined by AppArmor
- a0a53f6a5 fix(capi-cluster): give rebooting bare-metal control-plane nodes 15 minutes
- a1a9fd0db fix(capi-cluster): render the KubeadmConfig AWS MachinePools bootstrap from
- 0f9643c5a fix(trivy-operator)!: count unscored Critical findings in the backlog
- 284c575de fix(trivy-operator): alert on CVSS score bands, critical from 9 and warning from 7.5

### Other Changes

- 91bfbc1b6 docs(capi-cluster): mark BYOH as experimental
- 3e79973bd docs(harbor): explain goharbor image CVEs and why they clear only with upstream releases
- 0c8e3ef3d format update in alert for Puppet last-run alert details
- 90544ae53 aggregate puppet last_run alert across servers

## KubeAid Release Version 39.0.1

### Features

- c6049c07a feat(cluster-api): bump CAPI to v1.13.8 and providers for Kubernetes 1.36/1.37
- a1ff99a85 feat(prometheus-linuxaid): alert when an offsite backup stops succeeding

### Bug Fixes

- 423924c7d fix(capi-cluster): reshape self-managed AWS/Azure kubeadm templates for CAPI v1beta2
- 0b878cf73 fix(openobserve): run dex v2.46.1 instead of the chart default v2.37.0
- 14b7377ea fix(kubeaid-addons): pin the mongodb-backup image and make it configurable
- 8f3cd23ca fix(argo-cd): remove stale requirements.lock, it overrides Chart.lock and breaks helm dependency build
- 862e50e0e fix(argo-cd): exclude kubescape's aggregated storage API from the controller cache

### Other Changes

- 2f7a4c697 docs(capi-cluster): explain the self-hosted Kubernetes range in the version matrix
- 9f3b8d5e9 docs(capi-cluster): add a Cluster API and provider version matrix
- bd517b799 docs(hetzner): explain sealing the hcloud-fip-controller token
- 94f95db0a docs(hetzner): cover hcloud-fip-controller, ccm-hcloud naming and the sealed-secrets namespace
- b7c3638bc docs(hetzner): scale Robot callers back in one command and comment the steps
- 480bc37d0 docs(hetzner): stop Robot callers before changing the password
- 75bb19cb5 docs(hetzner): shorten the credential rotation guide
- 776faa17e docs(hetzner): add a guide for rotating the HCloud token and Robot password
- bb4be257c docs: wrap the long Slack line in the README, it fails markdownlint on every PR
- 359a26f57 docs(netbird-operator): add the cross-cluster 404 fix, a missing DNS zone group silently stopped log shipping

## KubeAid Release Version 39.0.0

### Major Version Upgrades

- d663dcd33 Updated teleport-cluster from version 18.11.13 to 19.0.1
- d663dcd33 Updated teleport-kube-agent from version 18.11.13 to 19.0.1
- d663dcd33 Updated traefik from version 42.4.1 to 43.0.0

### Minor Version Upgrades

- d663dcd33 Updated argo-cd from version 10.18.2 to 10.20.0
- d663dcd33 Updated crossplane from version 2.4.3 to 2.5.0
- d663dcd33 Updated docker-mailserver from version 7.0.0 to 7.1.0
- d663dcd33 Updated loki from version 21.4.3 to 21.6.4
- d663dcd33 Updated mongodb-kubernetes from version 1.15.0 to 1.16.0
- d663dcd33 Updated opensearch from version 3.10.0 to 3.11.0
- d663dcd33 Updated opentelemetry-collector from version 0.182.0 to 0.183.2
- d663dcd33 Updated seaweedfs from version 4.54.0 to 4.55.0

### Patch Version Upgrades

- d663dcd33 Updated workload-identity-webhook from version 1.6.1 to 1.6.3
- d663dcd33 Updated cloud-provider-azure from version 1.37.4 to 1.37.5
- d663dcd33 Updated cluster-autoscaler from version 9.60.0 to 9.60.1
- d663dcd33 Updated erpnext from version 8.0.93 to 8.0.94
- d663dcd33 Updated gitlab-runner from version 0.95.0 to 0.95.1
- d663dcd33 Updated haproxy from version 1.31.0 to 1.31.2
- d663dcd33 Updated hcloud-csi from version 2.24.2 to 2.24.3
- d663dcd33 Updated kubearmor-operator from version v1.7.6 to v1.7.7
- d663dcd33 Updated nextcloud from version 9.4.5 to 9.4.6
- d663dcd33 Updated ntfy from version 0.5.26 to 0.5.28
- d663dcd33 Updated appsuite from version 8.54.1469 to 8.54.1496
- d663dcd33 Updated opencost from version 2.5.34 to 2.5.35
- d663dcd33 Updated openobserve from version 1.1.7 to 1.1.10
- d663dcd33 Updated openobserve-collector from version 0.9.0 to 0.9.2
- d663dcd33 Updated opentelemetry-operator from version 0.129.1 to 0.129.3
- d663dcd33 Updated reloader from version 2.2.20 to 2.2.21
- d663dcd33 Updated rook-ceph from version v1.21.2 to 1.21.3
- d663dcd33 Updated rook-ceph-cluster from version v1.21.2 to 1.21.3
- d663dcd33 Updated rustfs from version 1.0.6 to 1.0.7
- d663dcd33 Updated prometheus-smartctl-exporter from version 0.19.2 to 0.19.3
- d663dcd33 Updated snapshot-controller from version 5.4.0 to 5.4.1
- d663dcd33 Updated sonarqube from version 2026.5.1007 to 2026.5.1008
- d663dcd33 Updated spegel from version 0.8.1 to 0.8.2

### Features

- b4ef29d30 feat(kubeaid-addons): allow setting the CNPG pod securityContext
- e7b808be2 feat(kserve): add an optional Ingress per LLMInferenceService
- 6c8350013 feat(kserve): render LLMInferenceServices from values
- d30b7fb8a feat(buzz): add an optional ingress for the device-pairing relay
- a84307ba0 feat(qdrant): add chart for the Qdrant vector database

### Bug Fixes

- f1b650bcd fix(version-checker): remove the CPU limit
- ed7d58a45 fix(version-checker): cache registry tag lookups for 24h instead of 30m
- 136bffdb4 fix(version-checker): set the options under versionChecker, where the chart reads them
- 25300a557 fix(netbird): configure the PKCE authorization endpoint and redirect URL
- a996457b2 fix(kube-prometheus): disable Grafana gzip by default
- bb8b3228e fix(kube-prometheus): raise the default Grafana memory limit to 350Mi
- 2d558d7ac fix(rook-ceph): give the mons enough memory to stop OOM kills
- 16185430f fix(trivy-operator): stop ClusterVulnerabilityBacklog from renaming its ticket on every scan
- eff59306b fix(linuxaid-agents): record the control-repo ref itself in the hiera data

### Configuration Changes

- 665c6b9fb chore(linuxaid-agents): bump to linuxaid-cli v1.12.0 and LinuxAid v1.8.16

### Other Changes

- 5dd7cc466 docs: explain how to join the #kubeaid CNCF Slack channel
- ebbfbdc04 docs(kube-prometheus): explain the Grafana gzip default and how to turn it on
- 463f0e02a docs(buzz): desktop app not a relay member
- 410129535 docs(cloudnative-pg): explain that operator upgrades don't bump postgres
- f32ac5cb4 docs(buzz): add installation steps and client setup with screenshots
- 852cc3233 docs(buzz): document the owner key and move the relay to 0.3.0

## KubeAid Release Version 38.1.1

### Features

- 1123346e3 feat(stalwart): disable the SURBL DNS blocklist through the plan
- 4b4ae7757 feat(stalwart): store blobs in PostgreSQL unless s3.enabled is set
- bb688e806 feat(stalwart): add chart for the Stalwart mail server

### Bug Fixes

- 6ac40b303 fix(capi-cluster): allow a Hetzner bare-metal control plane with fewer than 3 nodes
- c464b4414 fix(charts): declare the remaining v1 wrapper charts as apiVersion v2
- 17b5cd822 fix(stalwart): default plan.existingSecret to stalwart-admin
- 8fec57729 fix(stalwart): link kubeaid-addons into charts/ like the other charts
- 64b8d41b1 fix(stalwart): keep the Redis pod out of the Stalwart Service selectors

### Configuration Changes

- d3e1e58f7 chore(linuxaid-agents): bump linuxaid-cli images to v1.11.6
- 733b46b6d chore(linuxaid-agents): bump the control repo to LinuxAid v1.8.15

### Other Changes

- e1a7bcfd6 prometheus-linuxaid: group DNS resolution alert per certname
- 74083a3ac dependabot: bump actions/setup-go
- 72bf19004 docs(linuxaid-agents): leave the pinned versions to values.yaml
- 37d076c72 docs(stalwart): record the kcm pilot results in the README

## KubeAid Release Version 38.1.0

### Features

- e58484e1a feat(mattermost-operator): make the files volume's access mode configurable
- 2ee56c0c6 feat(kubeaid-addons): allow pinning the CNPG postgres image

### Bug Fixes

- 16554899c fix(open-xchange): default appsuite plugins-ui to disabled
- 401c605fb fix(seaweedfs): declare the wrapper chart as apiVersion v2
- 0c675aea4 fix(rustfs): bump to 1.0.6, the pinned image was still running 1.0.3
- 9f7780ffa fix(velero): alert when repo maintenance keeps failing, not on every failed maintenance job
- f61e5cb68 fix(node-count): shorten the alert name to pass mixtool lint
- 9b5bd019e fix(hpa-maxed-out): skip HPAs with max replicas of 1 in the mixin source
- 29e3f477c fix(constant-node-name): show the node hostname in the alert description

### Configuration Changes

- 8b3fedce2 chore(mixins): regenerate node-pressure and smartmon prometheus.yaml
- 465fbf68c chore(linuxaid-agents): bump the control repo to LinuxAid v1.8.14
- 8a1543523 chore(openobserve): drop the unused etcd values

### Other Changes

- 0ee9c5f74 ci: fail on a mixin test file with an unexpected name
- 122f32903 test(mixins): name test files tests.yaml or <alert>_test.yaml
- 7717f6b6c ci: say how old the mixtool pin is
- a7b2c00d0 ci: run the Prometheus rule tests on GitHub
- f1483a9f9 test(constant-node-name): keep the series alive until the evaluation
- cea5cf7ec test(blackbox-exporter): expect the summaries the rules produce

## KubeAid Release Version 38.0.3

### Features

- 1088ba4ee feat(kserve): bump KServe to v0.21.0
- 96bb9594a feat(kserve): add KServe v0.20.0 chart
- fb9d7580f feat(kubeaid-agent): run agent v1.2.0
- 6ad4f90c7 feat(kube-prometheus): skip the scheduler/controller-manager scrape by default
- 1aa1c6d81 feat(kube-prometheus): optional scheduler/controller-manager scrape

### Bug Fixes

- e01d1452d fix(manage-helm-chart): handle --update-helm-chart runs with no bump type
- de24af243 fix(crossplane-compositions): default provider-scaleway to v0.8.0 for arm64 nodes

### Other Changes

- 65e5a25c4 ci(shellcheck): install the runner's shellcheck instead of pinning 0.9.0-1

## KubeAid Release Version 38.0.2

### Features

- 5fbcc6c64 feat(prometheus-linuxaid): alert when more than 5 servers have pending puppet changes

### Bug Fixes

- 1b9aa7c95 fix(prometheus-linuxaid): render the grafana chain and header middlewares when only public_keys is set

## KubeAid Release Version 38.0.1

### Features

- 6a2e746d4 feat(prometheus-linuxaid): alert on puppet run failures per node
- 53fcbb447 feat(capi-cluster/hetzner): proper values for CCM Hetzner installation
- 6f6544736 feat(capi-cluster/hetzner): getting rid of NAT gateway for an HCloud or hybrid based Kubernetes cluster
- 13bc1177a feat(egress-node-labeller): adding Helm chart

### Bug Fixes

- 8600ea59c fix(kube-prometheus): lowercase grafana dashboard names
- 0b44f3a7d fix(capi-cluster/hetzner): match the control-plane bootstrap running on QA
- aaaee1d95 fix(rook-ceph): default Ceph back to Tentacle v20.2.5

### Other Changes

- e85cbbe6f revert(capi-cluster/hetzner): restore the original postKubeadm add-on installs
- 673acc113 docs(hetzner): add a bare-metal Kubernetes upgrade runbook

## KubeAid Release Version 38.0.0

### Major Version Upgrades

- 7f32d50f3 Updated docker-mailserver from version 6.0.0 to 7.0.0

### Minor Version Upgrades

- 7f32d50f3 Updated argo-cd from version 10.11.6 to 10.18.0
- 7f32d50f3 Updated argocd-image-updater from version 1.4.0 to 1.5.0
- 7f32d50f3 Updated aws-ebs-csi-driver from version 2.67.2 to 2.68.0
- 7f32d50f3 Updated aws-efs-csi-driver from version 4.5.4 to 4.6.0
- 7f32d50f3 Updated plugin-barman-cloud from version 0.8.1 to 0.9.0
- 7f32d50f3 Updated cluster-autoscaler from version 9.59.0 to 9.60.0
- 7f32d50f3 Updated kubescape-operator from version 1.41.0 to 1.42.0
- 7f32d50f3 Updated kyverno from version 3.9.2 to 3.10.0
- 7f32d50f3 Updated loki from version 21.0.0 to 21.2.3
- 7f32d50f3 Updated mongodb-kubernetes from version 1.14.0 to 1.15.0
- 7f32d50f3 Updated opentelemetry-operator from version 0.128.0 to 0.129.0
- 7f32d50f3 Updated prometheus-adapter from version 5.3.0 to 5.4.1
- 7f32d50f3 Updated sealed-secrets from version 2.18.6 to 2.22.0
- 7f32d50f3 Updated seaweedfs from version 4.52.0 to 4.53.0
- 7f32d50f3 Updated traefik from version 42.3.1 to 42.4.0

### Patch Version Upgrades

- 7f32d50f3 Updated collabora-online from version 1.3.7 to 1.3.8
- 7f32d50f3 Updated erpnext from version 8.0.91 to 8.0.92
- 7f32d50f3 Updated funkwhale from version 3.0.8 to 3.0.9
- 7f32d50f3 Updated graylog from version 3.0.39 to 3.0.40
- 7f32d50f3 Updated haproxy from version 1.30.2 to 1.30.4
- 7f32d50f3 Updated hcloud-csi from version 2.24.1 to 2.24.2
- 7f32d50f3 Updated nextcloud from version 9.4.1 to 9.4.4
- 7f32d50f3 Updated ntfy from version 0.5.25 to 0.5.26
- 7f32d50f3 Updated appsuite from version 8.54.1446 to 8.54.1454
- 7f32d50f3 Updated openbao from version 0.30.6 to 0.30.7
- 7f32d50f3 Updated opencost from version 2.5.33 to 2.5.34
- 7f32d50f3 Updated openobserve from version 1.1.4 to 1.1.6
- 7f32d50f3 Updated opentelemetry-collector from version 0.178.1 to 0.178.3
- 7f32d50f3 Updated reloader from version 2.2.19 to 2.2.20
- 7f32d50f3 Updated rook-ceph from version 1.21.1 to v1.21.2
- 7f32d50f3 Updated rook-ceph-cluster from version 1.21.1 to v1.21.2
- 7f32d50f3 Updated rustfs from version 1.0.4 to 1.0.5
- 7f32d50f3 Updated prometheus-smartctl-exporter from version 0.19.0 to 0.19.2
- 7f32d50f3 Updated sonarqube from version 2026.5.1003 to 2026.5.1004
- 7f32d50f3 Updated strimzi-kafka-operator from version 1.3.0 to 1.3.1
- 7f32d50f3 Updated teleport-cluster from version 18.11.9 to 18.11.10
- 7f32d50f3 Updated teleport-kube-agent from version 18.11.9 to 18.11.10
- 7f32d50f3 Updated velero from version 12.2.2 to 12.2.5

### Features

- b2d8b4b5b feat(crossplane): adding OpenTofu provider

### Bug Fixes

- 6d8b2bae3 fix(cert-manager): declare network-policies chart dependency helm lint fails when charts/network-policies is present but missing from Chart.yaml metadata.
- 2538ad4a5 fix(cert-manager): omit preferredChain when unset
- f4a3c8fc7 fix(backup-exporter): fire Velero RPO and missing alerts once per cluster, listing namespace/volume
- c8240b2e7 fix(crossplane/compositions): update NetBird Keycloak integration after Keycloak breaking change
- 128cdbc08 fix(prometheus-linuxaid): let the grafana jwt middleware verify with several keys
- 7d023b2e1 fix(zfs-localpv): create the StorageClasses with WaitForFirstConsumer
- 5ddde8e48 fix(mail): stop offering STARTTLS to in-cluster clients
- a75bb2ae1 fix(harbor): drop the CPU limit on redis

### Configuration Changes

- 842ad9f6d chore(crossplane): move compositions to the dedicated crossplane-compositions chart
- b7e7d91dc chore(crossplane): removing the crossplane-providers Helm chart
- 03826edcf chore(crossplane): adding crossview as a subchart
- 7d10bf8da chore(crossplane): grooming the compositions, and moving them in a subchart inside the crossplane KubeAid chart
- 9fa2903a6 chore: save progress

### Other Changes

- dcc98fc11 Document Argo CD ServerSideDiff fix for Kyverno mutating image policies.
- 01d147b77 test(crossplane): fix unittests for the crossplane chart
- 61b476d6f prometheus-linuxaid: use a fixed summary for puppet last_run alert
- d8d74de42 docs: fix fork clone instructions

## KubeAid Release Version 37.0.0

### Major Version Upgrades

- 600026b65 Updated loki from version 20.2.1 to 21.0.0

### Minor Version Upgrades

- 600026b65 Updated hami from version 2.10.0 to 2.11.0
- 600026b65 Updated mail from version 5.1.0 to 5.2.1
- 600026b65 Updated appsuite from version 8.48.481 to 8.54.1446
- 600026b65 Updated seaweedfs from version 4.51.0 to 4.52.0
- 600026b65 Updated traefik from version 42.2.0 to 42.3.1

### Patch Version Upgrades

- 600026b65 Updated hcloud-cloud-controller-manager from version 1.39.2 to 1.39.3
- 600026b65 Updated erpnext from version 8.0.90 to 8.0.91
- 600026b65 Updated funkwhale from version 3.0.7 to 3.0.8
- 600026b65 Updated actions from version 0.1.2 to 0.1.3
- 600026b65 Updated gitlab-runner from version 0.94.2 to 0.94.3
- 600026b65 Updated linuxaid-agents LinuxAid from version v1.8.12 to v1.8.13
- 600026b65 Updated ntfy from version 0.5.24 to 0.5.25
- 600026b65 Updated openobserve from version 1.1.3 to 1.1.4
- 600026b65 Updated openobserve-collector from version 0.8.2 to 0.8.3
- 600026b65 Updated teleport-cluster from version 18.11.8 to 18.11.9
- 600026b65 Updated teleport-kube-agent from version 18.11.8 to 18.11.9

### Features

- 5d1ca3500 feat(kube-prometheus): adding Cilium mixin

### Bug Fixes

- 684566cab fix(opensearch): pin OpenSearch and Dashboards to 3.7.0
- b471d912d fix(graylog): grant dbAdmin for Graylog 7.2 and update the upgrade guide
- 1655c6198 fix(cilium): limit the private-CIDR host-firewall rule to node ports
- a502ba500 fix(cilium): trust private-network CIDRs in the host firewall
- c5a1d331e fix(matomo): turn off the marketplace and give archive runs 2 hours

## KubeAid Release Version 36.0.1

### Bug Fixes

- bc96ab8df fix(hetzner): install the bootstrap add-ons from the init node only
- 07d5e4fc2 fix(matomo): run archive next to the web pod and stop stuck runs
- 133c3a7e9 fix(kubeaid-backup-exporter): run v1.3.2, which reads dumps from cnpg/
- ce847df2b fix(kubeaid-addons): run postgres-logical-backup 26.10.0 so dumps land under cnpg/

## KubeAid Release Version 36.0.0

### Major Version Upgrades

- 8cc334e7d Updated docker-mailserver from version 5.1.1 to 6.0.0
- 8cc334e7d Updated loki from version 19.3.0 to 20.2.1

### Minor Version Upgrades

- 8cc334e7d Updated argocd-image-updater from version 1.3.2 to 1.4.0
- 8cc334e7d Updated crossview from version 4.6.0 to 4.7.0
- 8cc334e7d Updated kubescape-operator from version 1.40.5 to 1.41.0
- 8cc334e7d Updated openobserve from version 1.0.3 to 1.1.3
- 8cc334e7d Updated openobserve-collector from version 0.7.0 to 0.8.2
- 8cc334e7d Updated opentelemetry-operator from version 0.126.2 to 0.128.0
- 8cc334e7d Updated opentelemetry-collector from version 0.177.0 to 0.178.1
- 8cc334e7d Updated seaweedfs from version 4.50.0 to 4.51.0
- 8cc334e7d Updated prometheus-smartctl-exporter from version 0.17.1 to 0.19.0
- 8cc334e7d Updated trust-manager from version v0.25.0 to v0.26.0
- 8cc334e7d Updated tetragon from version 1.7.1 to 1.8.0
- 8cc334e7d Updated traefik from version 42.1.3 to 42.2.0
- 8cc334e7d Updated trivy-operator from version 0.37.0 to 0.38.1

### Patch Version Upgrades

- 8cc334e7d Updated argo-cd from version 10.11.1 to 10.11.6
- 8cc334e7d Updated aws-efs-csi-driver from version 4.5.2 to 4.5.4
- 8cc334e7d Updated hcloud-cloud-controller-manager from version 1.39.1 to 1.39.2
- 8cc334e7d Updated erpnext from version 8.0.89 to 8.0.90
- 8cc334e7d Updated gitlab-runner from version 0.94.1 to 0.94.2
- 8cc334e7d Updated graylog from version 3.0.38 to 3.0.39
- 8cc334e7d Updated hcloud-csi from version 2.24.0 to 2.24.1
- 8cc334e7d Updated lemmy from version 0.6.15 to 0.6.16
- 8cc334e7d Updated openbao from version 0.30.4 to 0.30.6
- 8cc334e7d Updated peertube from version 1.8.3 to 1.8.4
- 8cc334e7d Updated reloader from version 2.2.18 to 2.2.19
- 8cc334e7d Updated rook-ceph from version v1.21.0 to 1.21.1
- 8cc334e7d Updated rook-ceph-cluster from version 1.21.0 to 1.21.1
- 8cc334e7d Updated rustfs from version 1.0.3 to 1.0.4
- 8cc334e7d Updated spegel from version 0.8.0 to 0.8.1
- 8cc334e7d Updated teleport-cluster from version 18.11.7 to 18.11.8
- 8cc334e7d Updated teleport-kube-agent from version 18.11.7 to 18.11.8
- 8cc334e7d Updated velero from version 12.2.1 to 12.2.2

### Features

- a087c5b0e feat(kubescape): enable Kubescape's host monitoring feature
- 2da4a9a67 feat(sealed-secrets): enable the ServiceMonitor by default

### Bug Fixes

- e80d4eec5 fix(hetzner): keep the bootstrap Robot CCM off the cloud network
- 142765e7c fix(kyverno,keda): apply the oversized CRDs server-side
- 6a0e4450e fix(kyverno): rewrite Harbor cache images on workload update
- 5d44f966b fix(helm): stop blank or stale cache lines skipping a chart update
- 8d45c7dfa fix(kube2iam): move to the upstream OCI chart
- bcc715b15 fix(open-xchange): pin kubeaid-addons to its real version
- 697d42306 fix(sealed-secrets): use the moved helm repository
- 85654fe6e fix(helm): match helm repo names exactly when adding them
- 4f185d497 fix(helm): skip chart dependencies that have no repository
- 2f510939a fix(loki): drop the minio value, the 20.x chart schema rejects it
- a9e1c02da fix(kubescape): disable service scan by default
- aebf1d7b2 fix(kyverno): set labels and annotations on the kyverno-api crds so argocd stops showing a diff
- c7b01d9a4 fix(hetzner): point the bootstrap Cilium at the cluster's API server again
- 313c9d1cb fix(prometheus-linuxaid): match release environments in puppet total_resources alert
- 0e129480a fix(rook-ceph): enable volume snapshots on the RBD CSI driver
- 1a22b9e52 fix(argo-cd-mixin): skip secrets in ArgoCdAppUnhealthy
- 32e4a4257 fix(argo-cd-mixin): skip root in ArgoCdAppOutOfSync
- ce640bb22 fix(rook-ceph): drop the mon cpu limit
- 4285eb711 fix(openvox): render puppetdb clusterIP only when set
- 643427deb fix(hetzner): set up the worker vSwitch VLAN where the control plane does

### Other Changes

- ebfa2d4c6 docs(capi-cluster/hetzner): better explanation of why we regenerate the initramfs after OS installation in rescue mode
- 5727f2b99 docs(kubeaid-addons): add architecture and Cilium netpol diagrams to README (#483)
- f235c7819 docs(readme): add Slack channel link to Contributing section

## KubeAid Release Version 35.0.1

### Minor Version Upgrades

- 9f660fe41 chore(minor update): Updated netbird-operator from version 0.8.0 to 0.9.0

### Features

- 647892236 feat(netbird-operator): render NetworkEgress resources
- 99ede3627 feat(helm): move linuxaid-agents to the latest LinuxAid release

### Bug Fixes

- 62c8c2ecc fix(trivy-operator): adding control-plane taint toleration to the node collector component
- 7f63adc94 fix(hetzner): wait for the default route before picking the vSwitch NIC
- cc84faa06 fix(mattermost-operator): render size, resources and service fields only when set

### Configuration Changes

- bd3ffd649 chore(kubescape): disabling node profile service by default
- fac1d4823 chore(capi): bump CAPH to v1.1.10
- d54b18b14 chore(linuxaid-agents): bump the control repo to LinuxAid v1.8.12

### Other Changes

- 73ab0a433 ci: drop the Gitea helm chart update workflow

## KubeAid Release Version 35.0.0

### Major Version Upgrades

- a2667bca6 Updated garage from version 0.8.0 to 1.0.0
- a2667bca6 Updated loki from version 18.17.1 to 19.3.0

### Minor Version Upgrades

- a2667bca6 Updated argo-cd from version 10.10.5 to 10.11.1
- a2667bca6 Updated cluster-api-operator from version 0.29.0 to 0.30.0
- a2667bca6 Updated openobserve-collector from version 0.5.1 to 0.7.0
- a2667bca6 Updated opentelemetry-collector from version 0.176.0 to 0.177.0
- a2667bca6 Updated seaweedfs from version 4.48.0 to 4.50.0
- a2667bca6 Updated traefik from version 42.0.0 to 42.1.3

### Patch Version Upgrades

- a2667bca6 Updated aws-ebs-csi-driver from version 2.67.0 to 2.67.2
- a2667bca6 Updated hcloud-cloud-controller-manager from version 1.39.0 to 1.39.1
- a2667bca6 Updated cert-manager from version v1.21.2 to v1.21.3
- a2667bca6 Updated cilium from version 1.20.3 to 1.20.4
- a2667bca6 Updated collabora-online from version 1.3.6 to 1.3.7
- a2667bca6 Updated crossplane from version 2.4.2 to 2.4.3
- a2667bca6 Updated erpnext from version 8.0.86 to 8.0.89
- a2667bca6 Updated gitlab-runner from version 0.94.0 to 0.94.1
- a2667bca6 Updated graylog from version 3.0.37 to 3.0.38
- a2667bca6 Updated kyverno from version 3.9.1 to 3.9.2
- a2667bca6 Updated mariadb-operator from version 26.10.1 to 26.10.2
- a2667bca6 Updated ntfy from version 0.5.23 to 0.5.24
- a2667bca6 Updated openobserve from version 1.0.2 to 1.0.3
- a2667bca6 Updated opentelemetry-operator from version 0.126.0 to 0.126.2
- a2667bca6 Updated sonarqube from version 2026.5.1002 to 2026.5.1003
- a2667bca6 Updated teleport-cluster from version 18.11.4 to 18.11.7
- a2667bca6 Updated teleport-kube-agent from version 18.11.4 to 18.11.7

### Features

- 354604a28 feat(crossplane-provider): adding crossview
- af4f4b987 feat(cnpg-drill): add an optional backup restore check chart

### Bug Fixes

- 43c736c31 fix(mail): depend on upstream mail 5.1.0 and stop the per-render restart
- 86dcead1e fix(trivy-operator): alert once per cluster on images behind on Critical CVEs
- 6cba8ace6 fix(trivy-operator): count Critical CVEs once per image in the backlog alert
- e131525a8 fix(zfs-localpv): stop bundling the VolumeSnapshot CRDs and controller
- 766dd769c fix(mattermost-operator): pass podTemplate through and skip empty podExtensions
- f9968d47b fix(kube-prometheus): select monitors only where Prometheus has RBAC
- bf24fbe16 fix: enable host firewall for cilium

### Configuration Changes

- 975b4ae70 chore(release): update CHANGELOG and Release Notes for Kubeaid 35.0.0
- 7ec02bd7a chore: update kubeaid logo in readme to respect theme setup
- 6558f0c52 chore(rustfs): bump pinned image tag to 1.0.3
- d83c0f858 chore(kube-prometheus): probe prometheus, grafana and alertmanager every 30m

### Other Changes

- cf5928e23 docs(cloudnative-pg): replace bundled restore chart with a link
- 29527964a docs(cnpg-drill): explain the first restore in a test cluster

## KubeAid Release Version 35.0.0

### Major Version Upgrades

- a2667bca6 Updated garage from version 0.8.0 to 1.0.0
- a2667bca6 Updated loki from version 18.17.1 to 19.3.0

### Minor Version Upgrades

- a2667bca6 Updated argo-cd from version 10.10.5 to 10.11.1
- a2667bca6 Updated cluster-api-operator from version 0.29.0 to 0.30.0
- a2667bca6 Updated openobserve-collector from version 0.5.1 to 0.7.0
- a2667bca6 Updated opentelemetry-collector from version 0.176.0 to 0.177.0
- a2667bca6 Updated seaweedfs from version 4.48.0 to 4.50.0
- a2667bca6 Updated traefik from version 42.0.0 to 42.1.3

### Patch Version Upgrades

- a2667bca6 Updated aws-ebs-csi-driver from version 2.67.0 to 2.67.2
- a2667bca6 Updated hcloud-cloud-controller-manager from version 1.39.0 to 1.39.1
- a2667bca6 Updated cert-manager from version v1.21.2 to v1.21.3
- a2667bca6 Updated cilium from version 1.20.3 to 1.20.4
- a2667bca6 Updated collabora-online from version 1.3.6 to 1.3.7
- a2667bca6 Updated crossplane from version 2.4.2 to 2.4.3
- a2667bca6 Updated erpnext from version 8.0.86 to 8.0.89
- a2667bca6 Updated gitlab-runner from version 0.94.0 to 0.94.1
- a2667bca6 Updated graylog from version 3.0.37 to 3.0.38
- a2667bca6 Updated kyverno from version 3.9.1 to 3.9.2
- a2667bca6 Updated mariadb-operator from version 26.10.1 to 26.10.2
- a2667bca6 Updated ntfy from version 0.5.23 to 0.5.24
- a2667bca6 Updated openobserve from version 1.0.2 to 1.0.3
- a2667bca6 Updated opentelemetry-operator from version 0.126.0 to 0.126.2
- a2667bca6 Updated sonarqube from version 2026.5.1002 to 2026.5.1003
- a2667bca6 Updated teleport-cluster from version 18.11.4 to 18.11.7
- a2667bca6 Updated teleport-kube-agent from version 18.11.4 to 18.11.7

### Features

- 354604a28 feat(crossplane-provider): adding crossview
- af4f4b987 feat(cnpg-drill): add an optional backup restore check chart

### Bug Fixes

- 43c736c31 fix(mail): depend on upstream mail 5.1.0 and stop the per-render restart
- 86dcead1e fix(trivy-operator): alert once per cluster on images behind on Critical CVEs
- 6cba8ace6 fix(trivy-operator): count Critical CVEs once per image in the backlog alert
- e131525a8 fix(zfs-localpv): stop bundling the VolumeSnapshot CRDs and controller
- 766dd769c fix(mattermost-operator): pass podTemplate through and skip empty podExtensions
- f9968d47b fix(kube-prometheus): select monitors only where Prometheus has RBAC
- bf24fbe16 fix: enable host firewall for cilium

### Configuration Changes

- 7ec02bd7a chore: update kubeaid logo in readme to respect theme setup
- 6558f0c52 chore(rustfs): bump pinned image tag to 1.0.3
- d83c0f858 chore(kube-prometheus): probe prometheus, grafana and alertmanager every 30m

### Other Changes

- cf5928e23 docs(cloudnative-pg): replace bundled restore chart with a link
- 29527964a docs(cnpg-drill): explain the first restore in a test cluster

## KubeAid Release Version 34.0.2

### Features

- 20cecaea3 feat(mattermost-operator): operator-only installs and a volume file store
- ac771b66f feat(kube-prometheus): add keycloak mixin with failed login alert

### Bug Fixes

- 864d80b8d fix(capi-cluster/hetzner): skipping Helm installations on node restarts, in postKubeadm section

## KubeAid Release Version 34.0.1

### Features

- 377b51fa1 feat(kube-prometheus): drop named alerts per cluster
- c12c5c5f8 feat(kube-prometheus): skip namespaces in the Kubernetes alerts per cluster
- c566a727c feat(kube-prometheus): build from the kubeaid.io/version label
- 89d1bbc9c feat(velero): label offsite schedule metrics with location=offsite at scrape time

### Bug Fixes

- 53ba7671b fix(hetzner): pass the control-plane node IP as a kubelet flag
- 8360ca81d fix(velero): turn the weekly backup schedule on by default
- fa15c8ed3 fix(rook-ceph): pin CEPH to latest patch version of v19, due to bugs encountered in v20
- 5d9018691 fix(velero): read the offsite location from the scraped label instead of label_replace
- 1ca4f10cf fix(velero): judge VeleroUnsuccessfulBackup on the newest success across daily and weekly

### Configuration Changes

- 420f3f923 chore(release): update CHANGELOG and Release Notes for Kubeaid 34.0.1

### Other Changes

- 44d235822 refactor(kube-prometheus): drop the hand-written component list
- af3553da8 refactor(kube-prometheus): drop the KubeAid app list
- af285deaa Fix: remove default CPU limit for postgres pods
- fc488c83a dependabot: bump goreleaser/goreleaser-action
- 289b0e4fd test(velero): a fresh 6hrly backup must not hide a failed daily

## KubeAid Release Version 34.0.1

### Features

- 377b51fa1 feat(kube-prometheus): drop named alerts per cluster
- c12c5c5f8 feat(kube-prometheus): skip namespaces in the Kubernetes alerts per cluster
- c566a727c feat(kube-prometheus): build from the kubeaid.io/version label
- 89d1bbc9c feat(velero): label offsite schedule metrics with location=offsite at scrape time

### Bug Fixes

- 53ba7671b fix(hetzner): pass the control-plane node IP as a kubelet flag
- 8360ca81d fix(velero): turn the weekly backup schedule on by default
- fa15c8ed3 fix(rook-ceph): pin CEPH to latest patch version of v19, due to bugs encountered in v20
- 5d9018691 fix(velero): read the offsite location from the scraped label instead of label_replace
- 1ca4f10cf fix(velero): judge VeleroUnsuccessfulBackup on the newest success across daily and weekly

### Other Changes

- 44d235822 refactor(kube-prometheus): drop the hand-written component list
- af3553da8 refactor(kube-prometheus): drop the KubeAid app list
- af285deaa Fix: remove default CPU limit for postgres pods
- fc488c83a dependabot: bump goreleaser/goreleaser-action
- 289b0e4fd test(velero): a fresh 6hrly backup must not hide a failed daily

## KubeAid Release Version 34.0.0

### Major Version Upgrades

- 9a174c219 Updated openobserve from version 0.92.2 to 1.0.2
- 9a174c219 Updated traefik from version 41.6.0 to 42.0.0
- 639b5cfe1 Updated openobserve from version 0.92.2 to 1.0.2

### Minor Version Upgrades

- 9a174c219 Updated argo-cd from version 10.9.2 to 10.10.5
- 9a174c219 Updated aws-ebs-csi-driver from version 2.66.0 to 2.67.0
- 9a174c219 Updated azuredisk-csi-driver from version 1.35.0 to 1.36.0
- 9a174c219 Updated hcloud-cloud-controller-manager from version 1.37.0 to 1.39.0
- 9a174c219 Updated external-dns from version 1.22.0 to 1.23.0
- 9a174c219 Updated gitlab-runner from version 0.93.0 to 0.94.0
- 9a174c219 Updated grafana-operator from version v5.20.0 to 5.25.0
- 9a174c219 Updated hcloud-csi from version 2.23.0 to 2.24.0
- 9a174c219 Updated keda from version 2.20.2 to 2.21.0
- 9a174c219 Updated keycloakx from version 7.3.0 to 7.4.0
- 9a174c219 Updated loki from version 18.8.1 to 18.17.1
- 9a174c219 Updated metal3 from version 0.15.2 to 0.16.0
- 9a174c219 Updated mongodb-kubernetes from version 1.12.0 to 1.14.0
- 9a174c219 Updated nextcloud from version 9.3.0 to 9.4.1
- 9a174c219 Updated openbao from version 0.29.6 to 0.30.4
- 9a174c219 Updated openobserve-collector from version 0.4.6 to 0.5.1
- 9a174c219 Updated opensearch from version 3.8.0 to 3.9.0
- 9a174c219 Updated opensearch-dashboards from version 3.8.0 to 3.9.0
- 9a174c219 Updated opentelemetry-operator from version 0.123.0 to 0.126.0
- 9a174c219 Updated opentelemetry-collector from version 0.173.1 to 0.176.0
- 9a174c219 Updated redis-operator from version 0.26.1 to 0.27.0
- 9a174c219 Updated rook-ceph from version v1.20.7 to 1.21.0
- 9a174c219 Updated rook-ceph-cluster from version v1.20.7 to 1.21.0
- 9a174c219 Updated ceph-csi-drivers from version 1.0.5 to 1.1.0
- 9a174c219 Updated seaweedfs from version 4.47.0 to 4.48.0
- 9a174c219 Updated sftpgo from version 0.40.0 to 0.48.0
- 9a174c219 Updated snapshot-controller from version 5.3.0 to 5.4.0
- 9a174c219 Updated sonarqube from version 2026.4.1 to 2026.5.1002
- 9a174c219 Updated spegel from version 0.7.4 to 0.8.0
- 9a174c219 Updated strimzi-kafka-operator from version 1.2.0 to 1.3.0
- 9a174c219 Updated tigera-operator from version v3.32.2 to v3.33.0
- 9a174c219 Updated trivy-operator from version 0.36.0 to 0.37.0
- 9a174c219 Updated whoami from version 6.0.0 to 6.1.0
- 639b5cfe1 Updated argo-cd from version 10.9.2 to 10.10.3
- 639b5cfe1 Updated aws-ebs-csi-driver from version 2.66.0 to 2.67.0
- 639b5cfe1 Updated azuredisk-csi-driver from version 1.35.0 to 1.36.0
- 639b5cfe1 Updated hcloud-cloud-controller-manager from version 1.37.0 to 1.39.0
- 639b5cfe1 Updated external-dns from version 1.22.0 to 1.23.0
- 639b5cfe1 Updated grafana-operator from version v5.20.0 to 5.25.0
- 639b5cfe1 Updated hcloud-csi from version 2.23.0 to 2.24.0
- 639b5cfe1 Updated keda from version 2.20.2 to 2.21.0
- 639b5cfe1 Updated loki from version 18.8.1 to 18.15.1
- 639b5cfe1 Updated metal3 from version 0.15.2 to 0.16.0
- 639b5cfe1 Updated mongodb-kubernetes from version 1.12.0 to 1.13.0
- 639b5cfe1 Updated nextcloud from version 9.3.0 to 9.4.0
- 639b5cfe1 Updated openbao from version 0.29.6 to 0.30.3
- 639b5cfe1 Updated openobserve-collector from version 0.4.6 to 0.5.0
- 639b5cfe1 Updated opensearch from version 3.8.0 to 3.9.0
- 639b5cfe1 Updated opensearch-dashboards from version 3.8.0 to 3.9.0
- 639b5cfe1 Updated opentelemetry-operator from version 0.123.0 to 0.125.0
- 639b5cfe1 Updated opentelemetry-collector from version 0.173.1 to 0.176.0
- 639b5cfe1 Updated redis-operator from version 0.26.1 to 0.27.0
- 639b5cfe1 Updated rook-ceph from version v1.20.7 to v1.21.0
- 639b5cfe1 Updated rook-ceph-cluster from version v1.20.7 to 1.21.0
- 639b5cfe1 Updated ceph-csi-drivers from version 1.0.5 to 1.1.0
- 639b5cfe1 Updated seaweedfs from version 4.47.0 to 4.48.0
- 639b5cfe1 Updated sftpgo from version 0.40.0 to 0.48.0
- 639b5cfe1 Updated sonarqube from version 2026.4.1 to 2026.5.1002
- 639b5cfe1 Updated strimzi-kafka-operator from version 1.2.0 to 1.3.0
- 639b5cfe1 Updated tigera-operator from version v3.32.2 to v3.33.0
- 639b5cfe1 Updated traefik from version 41.6.0 to 41.7.1
- 639b5cfe1 Updated trivy-operator from version 0.36.0 to 0.37.0
- 639b5cfe1 Updated whoami from version 6.0.0 to 6.1.0

### Patch Version Upgrades

- 9a174c219 Updated argocd-image-updater from version 1.3.1 to 1.3.2
- 9a174c219 Updated aws-efs-csi-driver from version 4.5.0 to 4.5.2
- 9a174c219 Updated buzz from version 0.1.7 to 0.1.11
- 9a174c219 Updated aws-cloud-controller-manager from version 0.0.11 to 0.0.12
- 9a174c219 Updated cilium from version 1.20.2 to 1.20.3
- 9a174c219 Updated cloudnative-pg from version 0.29.0 to 0.29.1
- 9a174c219 Updated plugin-barman-cloud from version 0.8.0 to 0.8.1
- 9a174c219 Updated collabora-online from version 1.3.5 to 1.3.6
- 9a174c219 Updated crossplane from version 2.4.1 to 2.4.2
- 9a174c219 Updated erpnext from version 8.0.80 to 8.0.86
- 9a174c219 Updated fluent-bit from version 0.58.2 to 0.58.3
- 9a174c219 Updated funkwhale from version 3.0.4 to 3.0.7
- 9a174c219 Updated gpu-operator from version v26.7.0 to v26.7.2
- 9a174c219 Updated graylog from version 3.0.33 to 3.0.37
- 9a174c219 Updated harbor from version 1.19.2 to 1.19.4
- 9a174c219 Updated kubearmor-operator from version v1.7.4 to v1.7.6
- 9a174c219 Updated kubescape-operator from version 1.40.4 to 1.40.5
- 9a174c219 Updated mariadb-operator from version 26.10.0 to 26.10.1
- 9a174c219 Updated ntfy from version 0.5.19 to 0.5.23
- 9a174c219 Updated opencost from version 2.5.31 to 2.5.33
- 9a174c219 Updated opensearch-operator from version 3.0.2 to 3.0.14
- 9a174c219 Updated peertube from version 1.8.1 to 1.8.3
- 9a174c219 Updated postgres-operator from version 2.0.2 to 2.0.3
- 9a174c219 Updated reloader from version 2.2.17 to 2.2.18
- 9a174c219 Updated rustfs from version 1.0.0 to 1.0.3
- 9a174c219 Updated teleport-cluster from version 18.11.1 to 18.11.4
- 9a174c219 Updated teleport-kube-agent from version 18.11.1 to 18.11.4
- 9a174c219 Updated velero from version 12.2.0 to 12.2.1
- 9a174c219 Updated zfs-localpv from version 2.11.1 to 2.11.2
- 639b5cfe1 Updated argocd-image-updater from version 1.3.1 to 1.3.2
- 639b5cfe1 Updated aws-efs-csi-driver from version 4.5.0 to 4.5.1
- 639b5cfe1 Updated buzz from version 0.1.7 to 0.1.11
- 639b5cfe1 Updated aws-cloud-controller-manager from version 0.0.11 to 0.0.12
- 639b5cfe1 Updated cloudnative-pg from version 0.29.0 to 0.29.1
- 639b5cfe1 Updated plugin-barman-cloud from version 0.8.0 to 0.8.1
- 639b5cfe1 Updated collabora-online from version 1.3.5 to 1.3.6
- 639b5cfe1 Updated crossplane from version 2.4.1 to 2.4.2
- 639b5cfe1 Updated erpnext from version 8.0.80 to 8.0.84
- 639b5cfe1 Updated fluent-bit from version 0.58.2 to 0.58.3
- 639b5cfe1 Updated funkwhale from version 3.0.4 to 3.0.6
- 639b5cfe1 Updated gpu-operator from version v26.7.0 to v26.7.2
- 639b5cfe1 Updated graylog from version 3.0.33 to 3.0.37
- 639b5cfe1 Updated keycloakx from version 7.3.0 to 7.3.2
- 639b5cfe1 Updated kubearmor-operator from version v1.7.4 to v1.7.5
- 639b5cfe1 Updated kubescape-operator from version 1.40.4 to 1.40.5
- 639b5cfe1 Updated mariadb-operator from version 26.10.0 to 26.10.1
- 639b5cfe1 Updated ntfy from version 0.5.19 to 0.5.23
- 639b5cfe1 Updated opencost from version 2.5.31 to 2.5.32
- 639b5cfe1 Updated opensearch-operator from version 3.0.2 to 3.0.14
- 639b5cfe1 Updated peertube from version 1.8.1 to 1.8.3
- 639b5cfe1 Updated postgres-operator from version 2.0.2 to 2.0.3
- 639b5cfe1 Updated reloader from version 2.2.17 to 2.2.18
- 639b5cfe1 Updated rustfs from version 1.0.0 to 1.0.1
- 639b5cfe1 Updated teleport-cluster from version 18.11.1 to 18.11.3
- 639b5cfe1 Updated teleport-kube-agent from version 18.11.1 to 18.11.3
- 639b5cfe1 Updated velero from version 12.2.0 to 12.2.1
- 639b5cfe1 Updated zfs-localpv from version 2.11.1 to 2.11.2
- 0838b034c chore(patch update): Updated aws-cloud-controller-manager from version 0.0.11 to 0.0.12

### Features

- 8b88d1e72 feat(gitea-actions): add chart for the official Gitea Actions runner
- 4338e8513 feat(kubeaid-agent): wait for Prometheus before starting, send the node count every 12h
- 8f4e9eda3 feat(kubeaid-agent): run agent v1.1.4
- 3ccdb8c2e feat(matomo): add geoip
- ec9e8936d feat(matomo): add a values schema
- 07fc1a321 feat(matomo): run the official image with our own templates
- d68c8c72a feat(kube-prometheus): default to v0.19.0 and make the default reachable

### Bug Fixes

- bc85888d9 fix(cilium): allow DHCP replies through the host firewall
- 2f76aa997 fix(kyverno): disable quota/limitrange generator by default
- 7a026feb2 fix(kubeaid-agent): enable plainText for argocd connection
- e29776f70 fix(gitea-runner): declare the vendored act-runner dependency
- 12bdb0d65 fix(gitea-runner): allow args override, recreate on rollout
- 7c5087365 fix(kyverno): fail open, stay out of cilium and capi-cluster, run 3 admission replicas
- b87169632 fix(opentelemetry-operator): keep the operator from creating a NetworkPolicy for itself
- ffd991b68 fix(smartmon-exporter): use the multi-arch v0.15.0 image so it runs on arm64 nodes
- 7b8f361cb fix(kyverno): drop the default requests from the namespace ResourceQuota
- c49ef7c0a fix(kube-prometheus): drop the apiserver SLO alerts on eks as well
- 76c12cef4 fix(kube-prometheus): drop the apiserver SLO alerts on aks
- 678504ece fix(matomo): recreate the security files on every start and turn off browser archiving
- aad509c2b fix(matomo): give mariadb's first start enough time on network storage
- 6a4491522 fix(kube-prometheus): stop rendering a duplicate Role and RoleBinding

### Configuration Changes

- af1d73d25 chore(linuxaid-agents): bump linuxaid-cli images to v1.11.5
- a61ce91ac chore(gitea-runner): remove the chart, superseded by gitea-actions
- 96cdc4d27 chore: bump linuxaid-agents dependencies
- 3d8487222 chore(matomo): remove the bitnami chart

### Other Changes

- f2b66d5ec ci(helm-update): open an issue with the error when the weekly update fails
- a77a1f202 docs(operations): make a KubeAid VPN cluster highly available with zero downtime (1 -> 3 control-plane nodes)
- a047d3ad5 docs(matomo): explain how to run the web installer
- c7092eecf docs(matomo): add the README

## KubeAid Release Version 33.0.3

### Features

- 9537c7af2 feat(capi-cluster/hetzner): include IPv6 in the control-plane public network
- 91b505c84 feat(kube-prometheus): add optional *_probe_target for in-cluster blackbox probes
- d8129fd0d feat(crossplane-provider): one chart for every Crossplane provider, enabled from values
- 6e1a56b3e feat(prometheus-linuxaid): add monitor::system::disk::mount alert
- 84ab72928 feat(nextcloud): hostAliases on the pod (local patch to the vendored chart)
- 86c5b836c feat(keycloakx): realmImports, realm files for the import at startup
- 215c5db0d feat(nextcloud): add the Nextcloud chart, WOPI host for Collabora
- 1d96468a7 feat(collabora-online): add the Collabora Online chart

### Bug Fixes

- c50a3d9d4 fix(kube-prometheus): set replica counts where the PDB guard can see them
- 232cb212c fix(buzz): regenerate Chart.lock for kubeaid-addons 1.1.0
- b85de8945 fix(capi-cluster/hetzner): register a control-plane-only cluster untainted
- 0840fa744 fix(capi-cluster/hetzner): bind the Floating IP on a dummy device
- 85677884b fix(capi-cluster/hetzner): pin the control-plane node IP to the private NIC
- d00a34a7f fix(capi-cluster/hetzner): skip the NAT gateway on public control-plane nodes
- 334d4d98b fix(capi-cluster/hetzner): guard the public-interface detection
- 2c9e6512a fix(ci): make Gitea workflow files valid again
- d5baabbd4 fix(vuls-dictionary): increased initContainer decompress-vuls2-db memory limit to 1.5Gi
- a8c98a5f8 fix(twenty): regenerate Chart.lock for kubeaid-addons 1.1.0
- e69851b68 fix(nextcloud): give the first start a startup probe window
- 066bc46f6 fix(nextcloud): set redisExporter.image on the Redis CR

### Configuration Changes

- b7681c685 chore(crossplane): remove the two charts superseded by crossplane-provider
- 1aa8a1929 chore(capi-cluster): bump node containerd/runc to latest patch releases
- c23f098b3 chore(capi): bump CAPZ to v1.26.1
- 52e0beae9 chore(capi): bump CAPA to v2.11.3
- 0285bd03d chore(capi): bump CAPI core/bootstrap/control-plane to v1.11.11
- bf09367bc chore(capi): bump CAPH to v1.1.9

### Other Changes

- bb3e27548 add support to enable ipv4 in private networks
- 383540f1f docs(crossplane-provider): externalName for Scaleway buckets is <region>/<bucket name>

## KubeAid Release Version 33.0.2

### New Charts Added

- 77e6910d7 chore(new): Added new helm chart spegel 0.7.4

### Features

- d490df84f feat(openbao): add openbao chart with a readme on raft ha, static unseal, initialization, kubernetes auth and backups
- ae5bdaa4e feat(kube-prometheus): let blackbox modules present a client certificate
- 59ddd0284 feat(kube-prometheus): add loki grafana datasources behind a loki var
- 1119f012a feat(vuls-dictionary): run vuls-exporter 1.3.4
- 5e6dbb745 feat(linuxaid-security-exporter): run v2.5.1
- bc3f2d89c feat(kyverno): bring back replace-container-image-registries as a CEL MutatingPolicy

### Bug Fixes

- 2a02487fa fix(opentelemetry-operator/collector): adding condition for the opentelemetry-collector Helm chart
- cef3a1544 fix(ciso-assistant): rename vendored subchart folder to match its name
- 26f13123c fix(helm): resolve latest OCI chart versions with helm show chart
- 50599d4a3 fix(vuls-dictionary): run the official Vuls v0.41.0 image
- 533e3a744 fix(kyverno): apply harbor excludeNamespaces as a namespaceSelector
- 961f4c1d6 fix(kubeaid-backup-exporter): follow the rename in the guide and CI
- 6621bb83f fix(kubeaid-agent): name every exporter after its chart, on agent v1.1.3

### Configuration Changes

- a4de0635f chore(argo-cd): raise repo-server and server resources

### Other Changes

- f94eef1c2 docs(spegel): add README and empty values.yaml
- c39e6894e test(kyverno): use an example hostname for the private registry fixture
- b39e9b55d docs(kyverno): document pullThroughCache and the matchConstraints rule

## KubeAid Release Version 33.0.1

### Features

- 6f1db342f feat(velero): add opt-in offsite schedules on a separate BSL
- b90070b55 feat(velero): let clusters add skip policies instead of replacing them
- d8162a885 feat: add kube-prom stack v0.19.0
- df9b6795a feat(kyverno): rewrite ResourceQuota/LimitRange generator as CEL GeneratingPolicies
- 242faa900 feat(kyverno): rewrite sync-secrets as CEL GeneratingPolicies
- 4a23bbf94 feat(kyverno): rewrite harbor-proxy-cache policy as a CEL MutatingPolicy
- a111b449e feat(netbird): serve STUN/TURN on the host network
- 1d8098dd7 feat(velero): make schedule csiSnapshotTimeout configurable

### Bug Fixes

- 9c9e6c4a4 fix(linuxaid-security-exporter): pull the image as linuxaid-security-exporter
- d9740eccd fix(opsbridge): drop CPU limit
- 1f22a2004 fix(fluent-bit): buffer on filesystem so a down output cannot OOM the pod
- d8f1b4974 fix(rook-ceph): give the CephFS MDS enough memory to stay alive
- 321431d16 fix: update the compatibility matrix with k8s 1.36, 1.37 and kube-prom v0.19.0 stack relationship
- 15815c0b0 fix(cluster-api): make the ClusterAPI components prefer running on the worker nodes
- f2bc2f0e4 fix(openvox): point PuppetDB at the cluster the chart creates
- 7ca17af70 fix(charts): correct the stale kubeaid-addons version pins
- 8778b26a3 fix(charts): declare the hand-vendored subcharts in three charts
- 380e2a953 fix(netbird): correct the stale kubeaid-addons version pin
- 02bae0db4 fix(helm): make the pixelfed and gitea charts pass helm lint

### Configuration Changes

- a552080a4 chore: update gfetch to the latest v1.4.1 tag
- 80b10b726 chore(netbird): bump coturn to 10.3.0
- d3b9d8259 chore(helm): prune bundled minio from openobserve
- d12e3af9f chore(helm): remove the oncall, yetibot, minio and circleci-runner charts
- 7a0944b27 chore(helm): prune bundled postgresql from six charts
- 3a61a0c88 chore(ci): run the helm chart update at 03:00 UTC on Sundays
- 27bee86ee chore(netbird): turn both coturn database subcharts off explicitly
- 3b845adb2 chore(netbird): prune coturn's bundled database subcharts

### Other Changes

- f0d8bfde9 refactor(velero): move the schedule helper into _helpers.tpl
- 5a6b0cf14 (chore): update readme by removing template detials
- 26f0ab6df docs(kyverno): describe how each policy template is built
- b20b471d0 refactor(kyverno): drop the quota/limitrange helper file
- b20597309 refactor(kyverno): simplify the ResourceQuota/LimitRange generator
- 9680e3c71 refactor(kyverno): restructure the CEL policies for readability
- 767ab434f refactor(kyverno): reference .Values directly instead of template variables
- d136dfa64 docs(kyverno): rewrite chart README for the CEL policies
- c8fe0e589 test(kyverno): update harbor-proxy-cache CLI suite for the CEL policy

## KubeAid Release Version 33.0.0

### Major Version Upgrades

- d8547c089 Updated rustfs from version 0.12.0 to 1.0.0

### Minor Version Upgrades

- d8547c089 Updated azuredisk-csi-driver from version 1.34.5 to 1.35.0
- d8547c089 Updated gitlab-runner from version 0.92.1 to 0.93.0
- d8547c089 Updated mariadb-operator from version 26.6.0 to 26.10.0
- d8547c089 Updated opentelemetry-operator from version 0.122.0 to 0.123.0
- d8547c089 Updated snapshot-controller from version 5.2.0 to 5.3.0
- d8547c089 Updated traefik from version 41.5.0 to 41.6.0
- d8547c089 Updated velero from version 12.1.0 to 12.2.0

### Patch Version Upgrades

- d8547c089 Updated argo-cd from version 10.9.1 to 10.9.2
- d8547c089 Updated cilium from version 1.20.1 to 1.20.2
- d8547c089 Updated crossplane from version 2.4.0 to 2.4.1
- d8547c089 Updated erpnext from version 8.0.79 to 8.0.80
- d8547c089 Updated graylog from version 3.0.32 to 3.0.33
- d8547c089 Updated haproxy from version 1.30.1 to 1.30.2
- d8547c089 Updated teleport-cluster from version 18.11.0 to 18.11.1
- d8547c089 Updated teleport-kube-agent from version 18.11.0 to 18.11.1
- d8547c089 Updated yetibot from version 1.0.230 to 1.0.235

### Bug Fixes

- a5cde7126 fix(kubeaid-backup-exporter): page only after two failed passes

## KubeAid Release Version 32.9.1

### Features

- 896f185ac feat(kubeaid-agent): carry the node CVE exporter, and rename the cluster one
- 1ef2ffedd feat(linuxaid-security-exporter): scan every node's packages for CVEs
- 13f7cbbf4 feat(linuxaid-agents): keep LinuxAid host monitoring off by default
- 36ecd5198 feat(linuxaid-agents): name the environment after the control repo tag
- d78551ce6 feat(linuxaid-agents): pin the control repo to LinuxAid v1.8.8
- 2394db0df feat(linuxaid-agents): pin the linuxaid-cli v1.11.3 images
- 220ad3c7e feat(linuxaid-agents): pin the control repo to LinuxAid v1.8.7
- 73a785024 feat(linuxaid-agents): give nodes role::kubeaid by default
- dee6d71e8 feat(linuxaid-agents): pull the images from GHCR, pinned to v1.11.2
- aaadac115 feat(rustfs): let backup cleanup keep only the latest object version
- 60c879017 feat(linuxaid-agents): operator Deployment with masterless hiera
- 886870871 feat(linuxaid-agents): fan-out launcher instead of a static node Job
- c112e623f feat(linuxaid-agents): add ArgoCD Helm chart to run OpenVox agent as a per-node Job

### Bug Fixes

- 6580702f0 fix(kubeaid-agent): drop a compatibility Helm does not provide
- 02fbdbb8d fix(kubeaid-backup-exporter): fail loudly if the name pin is disturbed
- c9fdc55e4 fix(linuxaid-agents): drop the settings the masterless agent ignores
- 76c792e15 fix(rustfs): upgrade to 1.0.0

### Other Changes

- 2870c44f0 refactor(kubeaid-agent): make all three exporters standalone charts
- 400743719 docs(linuxaid-agents): rewrite the README for first-time readers
- 1732729d7 docs(linuxaid-agents): suggest the obmondo namespace
- daa5c2745 docs(linuxaid-agents): say why a hiera change restarts the operator
- 4dac32f8d Add gpu-operator to Kubeaid

## KubeAid Release Version 32.9.0

### Minor Version Upgrades

- 0a4c38720 Updated argo-cd from version 10.8.2 to 10.9.1
- 0a4c38720 Updated aws-ebs-csi-driver from version 2.65.1 to 2.66.0
- 0a4c38720 Updated aws-efs-csi-driver from version 4.4.2 to 4.5.0
- 0a4c38720 Updated hcloud-cloud-controller-manager from version 1.36.0 to 1.37.0
- 0a4c38720 Updated external-dns from version 1.21.1 to 1.22.0
- 0a4c38720 Updated garage from version 0.7.1 to 0.8.0
- 0a4c38720 Updated mongodb-kubernetes from version 1.11.0 to 1.12.0
- 0a4c38720 Updated opentelemetry-collector from version 0.172.1 to 0.173.1
- 0a4c38720 Updated seaweedfs from version 4.45.0 to 4.47.0
- 0a4c38720 Updated trust-manager from version v0.24.0 to v0.25.0

### Patch Version Upgrades

- 0a4c38720 Updated cert-manager from version v1.21.1 to v1.21.2
- 0a4c38720 Updated erpnext from version 8.0.78 to 8.0.79
- 0a4c38720 Updated fluent-bit from version 0.58.1 to 0.58.2
- 0a4c38720 Updated graylog from version 3.0.30 to 3.0.32
- 0a4c38720 Updated kyverno from version 3.9.0 to 3.9.1
- 0a4c38720 Updated opencost from version 2.5.30 to 2.5.31
- 0a4c38720 Updated reloader from version 2.2.16 to 2.2.17
- 0a4c38720 Updated ceph-csi-drivers from version 1.0.4 to 1.0.5

### Features

- 8e86ba058 feat(kubeaid-addons/mongodb): TLS, multiple instances, appdb ServiceAccount

### Bug Fixes

- 56c76084e fix(rustfs): upgrade to rc.6 for the pool-metadata write block fix
- 5e5ef43d5 fix(e2e): kube-prometheus e2e tests fail on every branch
- facb3cc02 fix(mattermost): give matternelle its own Service so webchat has a backend
- c50bfacc8 fix: update ssh_known_hosts and shorten time for ownership changes
- 28dcf0aed fix(argo-cd-mixin): remove WhiteListedApplicationOutOfSync and CronSyncFailed alerts
- e19c7d0c2 fix(orphan-pvc): scope KubeDetectOrphanPvc to KubeAid apps, fix broken PVC-list query
- 747ec3e73 fix(security-exporter): take the v0.2.1 image that stops dropping clean images
- 7b0bd3359 fix(kubescape): pin vulnerabilityScan and relevancy explicitly
- 64287827d fix(rook-ceph): drop the daemon.keyType default, it forces the mon emergency-cipher flag
- 5df0f5f8d fix(kyverno/resourcequota-limitrange-generator): allow to modify Job quota | allow removing quotas

### Configuration Changes

- b5f8d4e24 chore: update gfetch to the latest v1.4.0 tag

### Other Changes

- cebf8c205 docs: clarify AGPL requirement from vendored GPL charts
- 6fe086b80 Fix cnpg database name for sonarqube

## KubeAid Release Version 32.8.0

### Minor Version Upgrades

- e16abceda Updated argo-cd from version 10.4.2 to 10.8.2
- e16abceda Updated argocd-image-updater from version 1.2.4 to 1.3.1
- e16abceda Updated plugin-barman-cloud from version 0.7.1 to 0.8.0
- e16abceda Updated hcloud-csi from version 2.22.1 to 2.23.0
- e16abceda Updated seaweedfs from version 4.44.0 to 4.45.0
- e16abceda Updated traefik from version 41.4.0 to 41.5.0

### Patch Version Upgrades

- e16abceda Updated aws-ebs-csi-driver from version 2.65.0 to 2.65.1
- e16abceda Updated workload-identity-webhook from version 1.6.0 to 1.6.1
- e16abceda Updated erpnext from version 8.0.76 to 8.0.78
- e16abceda Updated graylog from version 3.0.29 to 3.0.30
- e16abceda Updated kubelet-csr-approver from version 1.2.14 to 1.2.15
- e16abceda Updated kubescape-operator from version 1.40.3 to 1.40.4
- e16abceda Updated opentelemetry-collector from version 0.172.0 to 0.172.1
- e16abceda Updated rook-ceph from version v1.20.6 to v1.20.7
- e16abceda Updated rook-ceph-cluster from version v1.20.6 to v1.20.7
- e16abceda Updated zfs-localpv from version 2.11.0 to 2.11.1

### Features

- 2e33d39f7 feat(security-exporter): take the v0.2.0 image that reports clean images with empty findings
- 296ff690e feat(backup-exporter): report a cluster with no Velero schedules as a warning
- dc00bee65 feat(rook-ceph): default allowedCiphers to aes256k

### Bug Fixes

- 3d6039144 fix(backup-exporter): stop paging when Velero has no Schedules
- 8097812a4 fix(backup-exporter): stop paging when Velero is not installed
- 3ec709923 fix(backup-exporter): stop alerting on Velero awaiting_first_backup
- 6a0e4db9f fix(mattermost): add empty defaults so helm lint can render the chart
- 1ed9a8bb8 fix(mattermost): stop hardcoding a cluster-issuer that does not exist
- 5d01c4c1d fix(rook-ceph): correct prepareosod typo, without the OOM-killing limits
- d8ad567fd fix(rook-ceph): pin ceph-csi to v3.17.1
- 24456cbd4 fix(rook-ceph): keepPriorKeyCountMax only exists under cephx.csi
- f5d5ffd1d fix(rook-ceph): pin cephx keyType to aes256k
- 2d10f5776 fix(rook-ceph): retain a prior CephX key and keep rotation opt-in
- 0cb97bc00 fix(security-exporter): take the v0.1.2 image that counts each advisory once per image
- 2111d1267 fix(capi-cluster/hetzner/bare-metal): add installImage.firmware so legacy BIOS servers get no ESP
- cf6ba1c4f fix(backup): default velero snapshot classes and move rustfs cleanup off 03:00
- c5e690215 fix(rustfs): upgrade to 1.0.0-rc.5 to fix multipart upload failures
- cfabef9bc fix: render gfetch configmap using toYaml for clean k9s formatting

### Configuration Changes

- f2f9a6a34 chore(kubeaid-agent): point the chart at kubeaid-agent v1.1.2 and follow appVersion
- d4a5698b9 chore(backup-exporter): check every 10% of max_rpo instead of every 25%
- 8ba66b146 chore(backup-exporter): point the chart at backup-exporter v1.3.1
- 557465dc8 chore: update gfetch to the latest v1.3.1 tag
- d4eda8662 chore(security-exporter): follow appVersion for the image tag
- 33f52a41c chore(backup-exporter): point the chart at backup-exporter v1.3.0
- 15e011fa7 chore: update gfetch to the latest v1.3.0 tag

### Other Changes

- 9524bf86b docs(rook-ceph): how to clear AUTH_EMERGENCY_CIPHERS_SET
- 95c98771b docs(hetzner): name the management kubeconfig path for the check-disk annotations
- 3bdbac6de docs(hetzner): add a guide on disk-check failures and triaging a server that installs but never boots

## KubeAid Release Version 32.7.2

### Features

- fcdd6d364 feat(helm): publish allowlisted charts as OCI artifacts on release
- 03326e5c6 feat(kube-prometheus): set spec.ingressClassName on the grafana, alertmanager and prometheus ingresses

### Bug Fixes

- 785355d69 fix(backup-exporter): alert VeleroBackupMissing once per namespace, listing every volume without a backup
- f20e30380 fix(kubeaid-agent): add summary annotation to MissingNodeCountDetected
- f2cb7ea40 fix(kube-prometheus): exclude aks loopback client from KubeClientErrors
- 58552791b fix(backup-exporter): bump image to v1.2.6

### Configuration Changes

- 575918e99 chore: replace internal cluster, customer and host names with example values in docs, examples and tests

### Other Changes

- c96c69855 refactor(helm): parse publishing metadata with yq, parameterise the Harbor host

## KubeAid Release Version 32.7.1

### Features

- 2f9ff3412 feat(kubeaid-addons): add  generic PriorityClass and PodDisruptionBudget primitives

### Bug Fixes

- 0a15630e6 fix(backup-exporter): alert VeleroBackupExceededRPO once per namespace, listing every volume past RPO with its age
- 5db2630d5 fix(backup-exporter): print backup age as a duration in the ExceededRPO alerts instead of raw seconds
- 928dd3adb fix(velero): run the weekly backup at the daily hour so the Sunday to Monday gap is 24h, not 27h
- 7b9114744 fix(rustfs): set memory limit and resource requests
- 3ac34c1af fix(orphan-pvc): single-line markdown KubeDetectOrphanPvc description with real PVC count and list
- 8401628b8 fix(fluent-bit): raise the kubernetes filter buffer, 32K silently dropped pod labels

### Configuration Changes

- d1ed4b5fb chore(kubeaid-addons/postgresql): defaulting to required pod anti-affinity for CNPG cluster pods
- 194da2c05 chore(backup-exporter): enable sealedSecrets exporter, bump to v1.2.5
- f7110bf75 chore: update container image kubeaid-agent to v1.1.1
- cf1b4a30f chore(loki): drop the unused minio subchart and keep it out on future updates
- 4947933a7 chore(loki): fix leftover loki-stack references after the chart rename
- 0e98958d2 chore(loki-stack): switch to community-maintained grafana loki chart

### Other Changes

- a2e10b0c6 docs(loki): recommend Distributed over the deprecated SimpleScalable mode
- 970aa62fe (chore): fix the loki chart name maintained by us
- 41ef2e330 docs(loki-stack): rewrite readme for the loki chart and list loki as a supported log option

## KubeAid Release Version 32.7.0

### Minor Version Upgrades

- a115befaf Updated aws-ebs-csi-driver from version 2.64.0 to 2.65.0
- a115befaf Updated hcloud-cloud-controller-manager from version 1.35.0 to 1.36.0
- a115befaf Updated cluster-api-operator from version 0.28.0 to 0.29.0
- a115befaf Updated keycloakx from version 7.2.3 to 7.3.0
- a115befaf Updated mongodb-kubernetes from version 1.10.0 to 1.11.0
- a115befaf Updated opentelemetry-collector from version 0.170.0 to 0.172.0
- a115befaf Updated teleport-cluster from version 18.10.7 to 18.11.0
- a115befaf Updated teleport-kube-agent from version 18.10.7 to 18.11.0
- a115befaf Updated traefik from version 41.3.0 to 41.4.0
- a115befaf Updated trivy-operator from version 0.35.0 to 0.36.0

### Patch Version Upgrades

- a115befaf Updated argo-cd from version 10.4.0 to 10.4.2
- a115befaf Updated erpnext from version 8.0.75 to 8.0.76
- a115befaf Updated gatekeeper from version 3.23.0 to 3.23.1
- a115befaf Updated gitlab-runner from version 0.92.0 to 0.92.1
- a115befaf Updated metal3 from version 0.15.1 to 0.15.2
- a115befaf Updated opencost from version 2.5.29 to 2.5.30
- a115befaf Updated tetragon from version 1.7.0 to 1.7.1
- a115befaf Updated tigera-operator from version v3.32.1 to v3.32.2
- a115befaf Updated yetibot from version 1.0.226 to 1.0.230

### Features

- 70ed8c7e3 feat(backup-exporter): alert on MariaDB dump backups
- b32902c12 feat(backup-exporter): configure the MariaDB dump exporter
- e55842845 feat(backup-exporter): grant read on the MariaDB CRDs

### Bug Fixes

- 985e04fb0 fix(security-exporter): take the v0.1.1 image with snake_case wire keys
- c19be7284 fix(rustfs): pull s3-backup-cleanup v1.0.3
- b10c50788 fix(backup-exporter): stop alerting on Velero backup_not_enabled
- 8a987e62d fix(netbird): pin management, signal and relay to a single replica
- c630cfe5f fix(rustfs): pull the batching s3-backup-cleanup image
- 86930bc9a fix(kubeaid-addons): correct POSTGRES_OPERATOR typo and bump logical-backup default tag
- 8c2b815a5 fix(trivy-operator): disable SBOM report generation
- 6f728ba2a fix(prometheus): drop probe_success guard from cert expiry alert

### Configuration Changes

- 2ece19cbd chore(backup-exporter): bump the chart to 0.4.0

### Other Changes

- 558d59a0d docs(backup-exporter): document MariaDB monitoring

## KubeAid Release Version 32.6.2

### Other Changes

- 4ef91758f removed terraform and terragrunt obsolete files

## KubeAid Release Version 32.6.1

### Other Changes

- 127679d67 removed v0.13.0 and v0.16.0 kube-prom
- c9368b15f docs: every output lands in the cluster's home, bootstrap needs no flag
- ceb30f588 docs: apply readme feedback - inline install, app integration, decisions under docs

## KubeAid Release Version 32.6.0

### Minor Version Upgrades

- 6d226d6fa Updated aws-ebs-csi-driver from version 2.63.1 to 2.64.0
- 6d226d6fa Updated crossplane from version 2.3.4 to 2.4.0
- 6d226d6fa Updated gitlab-runner from version 0.91.2 to 0.92.0
- 6d226d6fa Updated hami from version 2.9.0 to 2.10.0
- 6d226d6fa Updated kyverno from version 3.8.2 to 3.9.0
- 6d226d6fa Updated localpv-provisioner from version 4.5.1 to 4.6.0
- 6d226d6fa Updated metrics-server from version 3.13.1 to 3.14.0
- 6d226d6fa Updated opentelemetry-operator from version 0.121.0 to 0.122.0
- 6d226d6fa Updated redis-operator from version 0.25.0 to 0.26.1
- 6d226d6fa Updated seaweedfs from version 4.42.0 to 4.44.0
- 6d226d6fa Updated strimzi-kafka-operator from version 1.1.0 to 1.2.0
- 6d226d6fa Updated traefik from version 41.2.0 to 41.3.0
- 6d226d6fa Updated zfs-localpv from version 2.10.1 to 2.11.0

### Patch Version Upgrades

- 6d226d6fa Updated aws-efs-csi-driver from version 4.4.1 to 4.4.2
- 6d226d6fa Updated graylog from version 3.0.28 to 3.0.29
- 6d226d6fa Updated postgres-operator from version 2.0.1 to 2.0.2
- 6d226d6fa Updated rook-ceph from version v1.20.4 to v1.20.6
- 6d226d6fa Updated rook-ceph-cluster from version v1.20.4 to v1.20.6
- 6d226d6fa Updated teleport-cluster from version 18.10.4 to 18.10.7
- 6d226d6fa Updated teleport-kube-agent from version 18.10.4 to 18.10.7
- 6d226d6fa Updated yetibot from version 1.0.220 to 1.0.226

### Features

- 349c54cb0 feat: revive cnpg logical backup via kubeaid addons
- cde4bf81c feat: add missing node count alert in kubeaid-agent chart
- ac76181d5 feat(security-exporter): default enabled to false

### Bug Fixes

- 0ca2a91c7 fix(kubeaid-agent): grant list on deployments+services for backup-exporter discovery
- ee06c732b fix(kube-prometheus): build from the kubeaid tag pinned in targetRevision
- 91dd6d278 fix(prometheus-linuxaid): declare kubeaid-addons chart dependency
- c7b6f4f36 fix(prometheus-linuxaid): sync btrfs and cert_expiry rule tests
- 5cb55dd51 fix(keycloakx): merge duplicate global.blackbox keys

### Configuration Changes

- 8b3e768e8 chore: update the api version to v2 since chart type is invalid in v1
- 0a0209525 chore(kubeaid-agent): point liveness and readiness probes at /ping

### Other Changes

- 35d01b4c6 docs: add wiki for taking mariadb backups and restoring from it
- 8d837fe8d docs: backup exporter docs update

## KubeAid Release Version 32.5.0

### Minor Version Upgrades

- f170970b7 Updated argo-cd from version 10.3.3 to 10.4.0
- f170970b7 Updated haproxy from version 1.29.0 to 1.30.1
- f170970b7 Updated seaweedfs from version 4.41.0 to 4.42.0

### Patch Version Upgrades

- f170970b7 Updated cilium from version 1.20.0 to 1.20.1
- f170970b7 Updated erpnext from version 8.0.73 to 8.0.75
- f170970b7 Updated fluent-bit from version 0.58.0 to 0.58.1
- f170970b7 Updated graylog from version 3.0.27 to 3.0.28
- f170970b7 Updated keycloakx from version 7.2.2 to 7.2.3
- f170970b7 Updated openobserve from version 0.92.0 to 0.92.2
- f170970b7 Updated yetibot from version 1.0.217 to 1.0.220

### Features

- bebc7b254 feat(security-exporter): grant pods and replicasets for owner resolution
- 7ccbe796e feat(kubeaid-security-exporter): grant read on kubescape's aggregated api
- bd916ea02 feat(kubeaid-security-exporter): add chart, move posture collection off the agent

### Bug Fixes

- cd40c3738 fix(traefik-forward-auth): override image tag to v3.3.0
- 6923f9a84 fix(tetragon): install CRDs via helm so the shipped TracingPolicies sync
- 5c6ea52a8 fix(traefik): enable access logs
- 9e4ca8f46 fix(kubeaid-agent): default backupExporter.enabled to false

### Configuration Changes

- e73b3e54d chore: update container image kubeaid-agent to v1.1.0
- b0a81e9c2 chore: bump whoami image to v1.12.0
- 53514af98 chore: update container image kubeaid-agent to v1.0.0

### Other Changes

- 83cb49d9d docs(security-exporter): warn that the image tag must stay quoted
- 43dce53c1 docs: add netbird VPN debugging procedure
- 85ce15920 refactor(kubeaid-agent): make the exporters local subcharts
- 0a7dc4fc5 docs(kubeaid-agent): drop stale kubeaid-security-exporter references
- 81215c226 docs: use absolute image URLs in README so they render on the kubeaid.io docs site
- ad8164129 refactor(kubeaid-agent): fold backup-exporter in too, rename to security-exporter
- 114a493b7 refactor(kubeaid-agent): fold the security exporter into this chart
- c5c0a9c63 matomo: add declarative Keycloak/OIDC SSO support
- ab93f02e1 docs(kubeaid-security-exporter): add chart README, refresh the agent one
- cea91fde6 docs: applications use the Obmondo repo directly or a fork - drop pushupdate user
- 7db3ef4cd docs: correct update-rollout and air-gap answers

## KubeAid Release Version 32.4.0

### Minor Version Upgrades

- 4d4a62d37 Updated hcloud-cloud-controller-manager from version 1.34.0 to 1.35.0
- 4d4a62d37 Updated cerebro from version 2.3.0 to 2.4.0
- 4d4a62d37 Updated fluent-bit from version 0.57.9 to 0.58.0
- 4d4a62d37 Updated mongodb-kubernetes from version 1.9.1 to 1.10.0
- 4d4a62d37 Updated opentelemetry-operator from version 0.120.2 to 0.121.0
- 4d4a62d37 Updated opentelemetry-collector from version 0.169.0 to 0.170.0

### Patch Version Upgrades

- 4d4a62d37 Updated argo-cd from version 10.3.2 to 10.3.3
- 4d4a62d37 Updated azuredisk-csi-driver from version 1.34.4 to 1.34.5
- 4d4a62d37 Updated plugin-barman-cloud from version 0.7.0 to 0.7.1
- 4d4a62d37 Updated erpnext from version 8.0.71 to 8.0.73
- 4d4a62d37 Updated gitlab-runner from version 0.91.0 to 0.91.2
- 4d4a62d37 Updated rook-ceph from version v1.20.3 to v1.20.4
- 4d4a62d37 Updated rook-ceph-cluster from version v1.20.3 to v1.20.4
- 4d4a62d37 Updated teleport-cluster from version 18.10.3 to 18.10.4
- 4d4a62d37 Updated teleport-kube-agent from version 18.10.3 to 18.10.4
- 4d4a62d37 Updated yetibot from version 1.0.216 to 1.0.217

### Configuration Changes

- 0fced7dfb chore(backup-exporter): track v1.2.2

### Other Changes

- fa054325e docs: drop stale AKS autoscaling TODO — agent pools use AKS's built-in autoscaler
- 3126ad002 docs(roadmap): the feature goals shipped — list only what is genuinely open
- 8b81ac63b docs: centered README header, Prometheus-style architecture diagram, diagram style guide
- 211d557d9 docs: supply-chain section claims only what exists
- 100bcce42 docs: drop the Robusta TODO — trivial-alert automation will be built in-house
- d8e9acd72 docs(umbrella-pattern): replace invented override examples with the real kubeaid-config layout
- a6f1172b4 docs: access management default is NetBird + Keycloak; Teleport is deprecated
- 45e5f5c15 docs: fix markdownlint violations left on master by the docs overhaul
- 03b5ae50f docs(charts): give every tier-1–5 chart a README that says what it is and why
- bc055b215 docs: the tutorial's destination is deploying your own apps; kubeaid-config template framing in README
- 983f152cb docs: only kubeaid-config is required setup — the KubeAid mirror is optional
- 342e86531 docs(getting-started): KubeOne is platform-specific, not part of every cluster
- d91ca56b4 ci: add loud skip-list for charts that cannot template with default values
- 42f3c01a3 docs(getting-started): retitle tutorial to the reader's goal
- cb98984ba docs(readme): add release, chart-update status and docs badges
- 15f0332b7 docs: restructure by reader intent — tutorial, how-to, reference, concepts
- 672ac0166 ci: unbreak weekly helm update, add changed-chart checks, path-filter jsonnet lint
- b8eccba6e docs: fix commands, paths and examples to match kubeaid-cli reality
- eb29cf6a4 docs(readme): plain KubeAid heading, fix quick-start to the real interactive config generate
- 3fbbb576a docs: rewrite README developer-first and adopt CNCF project standard
- 538ebecd0 open-xchange: pin keycloak-sync image by digest, bitnami/kubectl:latest is mutable and frozen upstream
- f2111cf2f funkwhale,lemmy: remove config-generator jobs, wire CNPG password via secretKeyRef

## KubeAid Release Version 32.3.0

### Minor Version Upgrades

- f6be3647a chore(minor update): Updated netbird-operator from version 0.7.0 to 0.8.0

### Features

- 1313b0179 feat(backup-exporter): allow reading velero volume policies
- 44dece32a feat(backup-exporter): scope Velero/Postgres alerts to enabled backups, support VELERO_S3_PREFIX
- 72161d383 feat(kubeaid-agent): alert on vulnerable images that have an upgrade available
- bfa2007e0 feat(kubeaid-agent): least-privilege RBAC and a security-posture switch
- a5e365b67 feat(tetragon): ship a curated TracingPolicy set

### Bug Fixes

- 7a9450f3b fix(kubeaid-agent): raise the upgradable threshold off zero
- ec003252e fix(kubeaid-agent): do not alert on collection failure
- 1494a15d2 fix(trivy-operator): stop asserting fixability the alert cannot verify
- 2a19a8b26 fix(prometheus-linuxaid): corrected logics in btrfs alert rules to handle edge cases and fix false positives
- 8d8f00bf4 fix(capi-cluster): add apiGroup to v1beta2 refs; stop declaring AzureManagedControlPlane.sshPublicKey
- bbb91f791 fix(trivy-operator): repair CVE alerts that could never fire

### Configuration Changes

- 8810ea71a chore: update container image kubeaid-agent to v0.7.0

### Other Changes

- 035094dc4 docs(backup-exporter): add chart README, bump appVersion to v1.2.1
- 5c4d8509f style(kubeaid-agent): cut the alert comments back
- 90493f5cc style(trivy-operator): cut the comments back
- 6c0d08cc5 docs(trivy-operator): correct and restructure the README
- 9ddfa556d docs(trivy-operator): correct what the backlog alert actually decides
- 2979ae366 docs(trivy-operator): drop vendor references from the alert comments
- 24273e8fb refactor(trivy-operator): move image correlation out of PromQL

## KubeAid Release Version 32.2.0

### Features

- b870d0d06 feat(capi-cluster): bump CAPZ to v1.26.0
- be5962c84 feat(capi-cluster): add AKS (managed control plane) support to the azure chart
- 2ac01a58d feat(rustfs): add optional backup-cleanup CronJob
- 33330bcc3 feat(open-xchange): mail filter properties, Keycloak sync, and cleanup
- c6ec90bd8 feat(capi-cluster): bump CAPA to v2.11.1
- 61b158655 feat(vuls-dictionary): periodic result cleanup via exporter sidecar
- 83f1c1ae4 feat(capi-cluster): add EKS (managed control plane) support to the aws chart

### Bug Fixes

- f2e15b2af fix(prometheus-linuxaid): corrected bugs in btrfs rules alert expression to make it actually alert disk issues

### Configuration Changes

- 55732eaa9 chore(vuls-dictionary): reduce result retention to 7 days
- 3d765a8a4 chore(vuls-dictionary): bump vuls-exporter to 1.4.1
- 62cfe7cfa chore: update netbird signal, relay, managament to 0.76.1 and dashboard to v2.90.9

### Other Changes

- 02048404e ci: run the helm-unittest container as the runner user
- b78f146b2 ci: run the capi-cluster helm-unittest suites on PRs, repair the hetzner suite
- dc3209fd9 docs: document the EKS / AKS managed control planes, fix the Azure key guidance

## KubeAid Release Version 32.1.0

### Major Version Upgrades

- 96ac2bd37 Updated postgres-operator from version 1.15.1 to 2.0.1

### Minor Version Upgrades

- 96ac2bd37 Updated argo-cd from version 10.2.1 to 10.3.2
- 96ac2bd37 Updated cilium from version 1.19.6 to 1.20.0
- 96ac2bd37 Updated openobserve from version 0.91.2 to 0.92.0
- 96ac2bd37 Updated opensearch from version 3.7.0 to 3.8.0
- 96ac2bd37 Updated opensearch-dashboards from version 3.7.0 to 3.8.0
- 96ac2bd37 Updated opentelemetry-collector from version 0.165.0 to 0.169.0
- 96ac2bd37 Updated rustfs from version 0.11.0 to 0.12.0
- 96ac2bd37 Updated seaweedfs from version 4.40.0 to 4.41.0
- 96ac2bd37 Updated traefik from version 41.0.2 to 41.2.0
- 96ac2bd37 Updated trivy-operator from version 0.34.0 to 0.35.0

### Patch Version Upgrades

- 96ac2bd37 Updated aws-ebs-csi-driver from version 2.63.0 to 2.63.1
- 96ac2bd37 Updated cert-manager from version v1.21.0 to v1.21.1
- 96ac2bd37 Updated erpnext from version 8.0.68 to 8.0.71
- 96ac2bd37 Updated graylog from version 3.0.25 to 3.0.27
- 96ac2bd37 Updated harbor from version 1.19.1 to 1.19.2
- 96ac2bd37 Updated hcloud-csi from version 2.22.0 to 2.22.1
- 96ac2bd37 Updated keda from version 2.20.1 to 2.20.2
- 96ac2bd37 Updated opencost from version 2.5.28 to 2.5.29
- 96ac2bd37 Updated opentelemetry-operator from version 0.120.0 to 0.120.2
- 96ac2bd37 Updated peertube from version 1.8.0 to 1.8.1
- 96ac2bd37 Updated reloader from version 2.2.14 to 2.2.16
- 96ac2bd37 Updated rook-ceph from version v1.20.2 to v1.20.3
- 96ac2bd37 Updated rook-ceph-cluster from version v1.20.2 to v1.20.3
- 96ac2bd37 Updated sonarqube from version 2026.4.0 to 2026.4.1
- 96ac2bd37 Updated teleport-cluster from version 18.10.1 to 18.10.3
- 96ac2bd37 Updated teleport-kube-agent from version 18.10.1 to 18.10.3
- 96ac2bd37 Updated yetibot from version 1.0.202 to 1.0.216

No changes in this release.
## KubeAid Release Version 32.0.0

### Major Version Upgrades

- bf96a7ceb Updated postgres-operator from version 1.15.1 to 2.0.1

### Minor Version Upgrades

- bf96a7ceb Updated cilium from version 1.19.6 to 1.20.0
- bf96a7ceb Updated rustfs from version 0.11.0 to 0.12.0
- bf96a7ceb Updated traefik from version 41.0.2 to 41.1.1

### Patch Version Upgrades

- bf96a7ceb Updated aws-ebs-csi-driver from version 2.63.0 to 2.63.1
- bf96a7ceb Updated cert-manager from version v1.21.0 to v1.21.1
- bf96a7ceb Updated erpnext from version 8.0.68 to 8.0.69
- bf96a7ceb Updated graylog from version 3.0.25 to 3.0.26
- bf96a7ceb Updated harbor from version 1.19.1 to 1.19.2
- bf96a7ceb Updated hcloud-csi from version 2.22.0 to 2.22.1
- bf96a7ceb Updated keda from version 2.20.1 to 2.20.2
- bf96a7ceb Updated rook-ceph from version v1.20.2 to v1.20.3
- bf96a7ceb Updated rook-ceph-cluster from version v1.20.2 to v1.20.3
- bf96a7ceb Updated teleport-cluster from version 18.10.1 to 18.10.3
- bf96a7ceb Updated teleport-kube-agent from version 18.10.1 to 18.10.3
- bf96a7ceb Updated yetibot from version 1.0.202 to 1.0.213

### Features

- 8a098aa46 feat(kubeaid-agent): report the puppet  fact

### Bug Fixes

- d216e73b7 fix: eos/eol alerts text
- 8bff53181 fix(buzz): wait for postgres and repair pre-0.2.0 schema on startup

### Configuration Changes

- edf903c3a chore(kubeaid-addons/postgresql): remove logical backup CRONJob, since we rely on Barman cloud plugin
- 820bc13a7 chore(keycloakx): improve default values
- d9b37d639 chore(capi): bump CAPH to v1.1.8
- 83977fb63 chore(release): update CHANGELOG and Release Notes for Kubeaid 32.0.0
- 08119550d chore(vuls-dictionary): bump vuls-exporter image to 1.3.3

### Other Changes

- 712f04505 docs: move ci-cd-setup and helm_charts into guides so the Development sidebar category goes away from docs

## KubeAid Release Version 32.0.0

### Major Version Upgrades

- bf96a7ceb Updated postgres-operator from version 1.15.1 to 2.0.1

### Minor Version Upgrades

- bf96a7ceb Updated cilium from version 1.19.6 to 1.20.0
- bf96a7ceb Updated rustfs from version 0.11.0 to 0.12.0
- bf96a7ceb Updated traefik from version 41.0.2 to 41.1.1

### Patch Version Upgrades

- bf96a7ceb Updated aws-ebs-csi-driver from version 2.63.0 to 2.63.1
- bf96a7ceb Updated cert-manager from version v1.21.0 to v1.21.1
- bf96a7ceb Updated erpnext from version 8.0.68 to 8.0.69
- bf96a7ceb Updated graylog from version 3.0.25 to 3.0.26
- bf96a7ceb Updated harbor from version 1.19.1 to 1.19.2
- bf96a7ceb Updated hcloud-csi from version 2.22.0 to 2.22.1
- bf96a7ceb Updated keda from version 2.20.1 to 2.20.2
- bf96a7ceb Updated rook-ceph from version v1.20.2 to v1.20.3
- bf96a7ceb Updated rook-ceph-cluster from version v1.20.2 to v1.20.3
- bf96a7ceb Updated teleport-cluster from version 18.10.1 to 18.10.3
- bf96a7ceb Updated teleport-kube-agent from version 18.10.1 to 18.10.3
- bf96a7ceb Updated yetibot from version 1.0.202 to 1.0.213

### Bug Fixes

- 8bff53181 fix(buzz): wait for postgres and repair pre-0.2.0 schema on startup

### Configuration Changes

- 08119550d chore(vuls-dictionary): bump vuls-exporter image to 1.3.3

### Other Changes

- 712f04505 docs: move ci-cd-setup and helm_charts into guides so the Development sidebar category goes away from docs

## KubeAid Release Version 31.5.0

### New Charts Added

- a39dbb925 chore(new): Added new helm chart buzz 0.1.7

### Features

- c7dce6947 feat(buzz): wire the chart to cloudnative-pg, redis operator and external S3
- 518baa862 feat(kubeaid-addons): allow pinning the postgres owner credentials
- 2637d2ce2 feat(backup-exporter): allow reading deployments for sealed-secrets scope
- 39ce3a9a5 feat(backup-exporter): add sealed-secrets key backup monitoring
- c4fec5c6e feat(backup-exporter): add MongoDB dump monitoring

### Bug Fixes

- 7855c8b61 fix(buzz): pin an image tag that exists
- 7a881c394 fix(buzz): pin the relay image instead of following appVersion
- ed0806951 fix(buzz): default git storage to emptyDir so rollouts converge
- 9ead8eb1e fix(buzz): stop shipping ingress defaults that cannot be removed

### Configuration Changes

- b4d2d0d03 chore(vuls-dictionary): bump vuls-exporter image to 1.3.3
- 5023adb45 chore(buzz): drop the bundled postgres and redis subcharts
- b8c608e04 chore(vuls-dictionary): remove default CPU limits in vuls-dictionary helm chart
- 88e101545 chore(backup-exporter): track v1.2.0
- ad43245ff chore(ntfy): lock topics down with deny-all and a user database

### Other Changes

- db84f112c bump-vuls-exporter-v1.3.1
- 61a63bc82 docs(buzz): correct the relay private key guidance
- 2b6667306 split keycloak documentation
- df807a208 docs(keycloakx): add keycloak-to-keycloak identity brokering guide
- fada0da6c Guide for enabling yubikey on keycloak

## KubeAid Release Version 31.4.0

### Minor Version Upgrades

- 39498b99c Updated argo-cd from version 10.1.4 to 10.2.1
- 39498b99c Updated aws-ebs-csi-driver from version 2.62.0 to 2.63.0
- 39498b99c Updated cluster-autoscaler from version 9.58.0 to 9.59.0
- 39498b99c Updated peertube from version 1.7.6 to 1.8.0
- 39498b99c Updated rustfs from version 0.10.0 to 0.11.0
- 39498b99c Updated snapshot-controller from version 5.1.1 to 5.2.0
- 39498b99c Updated sonarqube from version 2026.3.1 to 2026.4.0

### Patch Version Upgrades

- 39498b99c Updated aws-efs-csi-driver from version 4.4.0 to 4.4.1
- 39498b99c Updated crossplane from version 2.3.3 to 2.3.4
- 39498b99c Updated erpnext from version 8.0.67 to 8.0.68
- 39498b99c Updated funkwhale from version 3.0.3 to 3.0.4
- 39498b99c Updated kubescape-operator from version 1.40.2 to 1.40.3
- 39498b99c Updated lemmy from version 0.6.14 to 0.6.15
- 39498b99c Updated opencost from version 2.5.27 to 2.5.28
- 39498b99c Updated openobserve from version 0.91.1 to 0.91.2
- 39498b99c Updated openobserve-collector from version 0.4.4 to 0.4.6
- 39498b99c Updated yetibot from version 1.0.196 to 1.0.202

No changes in this release.
## KubeAid Release Version 31.3.1

### Features

- fa9a7d583 feat(mongodb): label the backup CronJob for backup-exporter
- 45ac87b26 feat: update vuls chart
- 7f68d444f feat(new): add docker-mailserver helm chart v5.1.1

### Bug Fixes

- e7ba94a32 fix: set gfetch fsGroupChangePolicy to Always to ensure volume permissions are updated on pod startup
- 9523c17c3 fix(cilium): add vswitch+ (used for Hetzner Bare Metal servers in hybrid scenario) to the list of network interface selectors
- 6d083db2f fix(kube-prometheus): make command compatible with older version of bash installed in MacOS
- 4acc980ee fix(kube-prometheus): have a variable for taking the Traefik pod name as input

### Configuration Changes

- c0620e96f chore(sbom): regenerate sbom.md and fix markdownlint output
- e8bd4ba21 chore(sbom): regenerate sbom.md for current chart images
- ce7836357 chore(kubeaid-agent): bump image tag to v0.4.4

### Other Changes

- 270eca569 dependabot: bump the github-actions group across 1 directory with 3 updates
- 557543d7e (fix): pgsql logical backups name as a variable string
- d7bb8844a Fix MD012 multiple consecutive blank lines in docs/monitoring.md
- 18c25a373 Update README index with node disk repair, comparison doc, and decision records for v31.3.0
- a2c34678c (chore): add a init container to make goalerts wait for pgsql and fix secrets
- bc6d0f03e (chore): add a detailed readme for ntfy helm chart
- 1434c7167 (chore): create a proper readme and chart.yaml
- df19f44fa (chore): updated values file for ntfy chart with official chart as upstream dependency
- a5df2d158 Added the AWS_S3_ENDPOINT
- ba7a191dc Added the support for mongodb backup
- 79e69ad5b kubeaid-addons: add extraEnv passthrough to postgres logical-backup
- dbd96f499 (chore): added a new chart for ntfy (offical chart)
- 45b405f95 (chore): add pgsql via kubeaid-addons and update values.yaml
- 1ee51e573 (chore): added helm chart for goalerts
- 782015d6d Hook up new guides and fix pre-existing broken git token links in README
- 194820a6c Document new monitoring features including orphan PVC detection and ZFS replication alerts
- 3012f4db6 Add a quick guide for using the new backup exporter
- a98674361 Add setup instructions for the CISO Assistant GRC platform
- 0ad389120 Add a guide on how to configure and enable the Cilium host firewall
- ac4e72127 Update Hetzner hosting docs for the new dual-CCM architecture and v1.1.7 upgrades

## KubeAid Release Version 31.3.0

### Minor Version Upgrades

- 8530082ab Updated aws-efs-csi-driver from version 4.3.0 to 4.4.0
- 8530082ab Updated hcloud-cloud-controller-manager from version 1.33.0 to 1.34.0
- 8530082ab Updated cluster-api-operator from version 0.27.0 to 0.28.0
- 8530082ab Updated gitea from version 12.6.0 to 12.7.0
- 8530082ab Updated gitlab-runner from version 0.90.1 to 0.91.0
- 8530082ab Updated opentelemetry-operator from version 0.119.0 to 0.120.0
- 8530082ab Updated rustfs from version 0.8.0 to 0.10.0
- 8530082ab Updated seaweedfs from version 4.39.0 to 4.40.0

### Patch Version Upgrades

- 8530082ab Updated argo-cd from version 10.1.3 to 10.1.4
- 8530082ab Updated cilium from version 1.19.5 to 1.19.6
- 8530082ab Updated erpnext from version 8.0.65 to 8.0.67
- 8530082ab Updated opencost from version 2.5.26 to 2.5.27
- 8530082ab Updated openobserve-collector from version 0.4.4 to 0.4.5
- 8530082ab Updated teleport-cluster from version 18.10.0 to 18.10.1
- 8530082ab Updated teleport-kube-agent from version 18.10.0 to 18.10.1

### Bug Fixes

- 3956be0a4 fix(prometheus): prevent flapping cert_expiry alert due to long scrape interval
- 5414d4281 fix(netbird-operator): add trailing slash to the Kubernetes API server URL
- 83121f41d fix(capi-cluster/hetzner/bare-metal): fix boot issue for UEFI based servers, when using Ubuntu 26.04

### Configuration Changes

- 6635c5b82 chore: Added guide for fixing disks in a kubernetes nodes

## KubeAid Release Version 31.2.2

### Configuration Changes

- de63e78d0 chore(backup-exporter): point chart at obmondo/backup-exporter:v1.0.5
- 824660ff5 chore(backup-exporter): adopt the chart from the app repo

### Other Changes

- 97df0965d Bumped the vuls exporter version
- 2ccd86b49 ci: check and test backup-exporter alert rules
- 40f0e9601 Updated the vuls image built on latest master
- 86bd0e74b Enable log rotation and log retention period in rustfs to resolve PVC fill up issue
- a20274fd0 Bump vuls server version to 0.39.3

## KubeAid Release Version 31.2.1

### Features

- f486632e0 feat(netbird): derive the cluster + access groups from clusterName
- 50a29754a feat: Add Cilium network policies for OpenObserve

### Bug Fixes

- 15bcad8ff fix: update netbird database and owner values
- 69b2f1f91 fix: show out of sync argocd apps in newlines
- 81f407568 fix: wrap licenseSecret in quotes and make it conditional in Mattermost installation template
- a5a6c4266 fix shellcheck lint on verify helm chart script
- 0ac2570c5 fix args to allow v0 rego policies in opa gatekeeper
- 13a167c4f fix lint errors in decisions.md again
- c99232abd fix lint errors in decisions.md
- 15fa25b70 fix markdownlint github action

### Configuration Changes

- ba76e06e0 chore: pin coturn to version 4.14.0
- e6cf7f77c chore: update netbird signal, relay, managament to 0.74.6 and dashboard to v2.90.4

### Other Changes

- ea3d8478c Update mattermost recovery step and fix value file default values
- c8ea3681d (doc): Update Keycloak readme for 2FA support with TOTP/Yubikey
- a5f0d0b64 kubeaid-agent: collect packagesign snapshot fact
- 627567ae9 dependabot: bump the github-actions group with 4 updates
- 44398dce6 ci(helm): add helm chart update workflow with auto-updating PR
- e79f3ff1d revert test code for shellcheck
- 3f21ba426 test a shell script
- 5b0089427 ci(shellcheck): fix broken exclusions, extract runner into shared script
- 4f895daac revert changes to rego policy
- 8706bc243 ci(opa): migrate to setup-opa action, pin runner and OPA version
- ac56822d9 Update yamllint deps
- 798cadd7e Add yamllint CI
- 261d920e6 Improve markdownlint ci and add docs on sparse checkout
- a0ed671e1 test markdownlint changes
- b35bd501f test markdownlint changes
- c37585124 remove test changes
- df0c4ca16 test markdownlint changes
- d2e12f366 lint: add EOF to files
- a5963db07 Add dependabot for updating Docker images in Github Actions
- 1c979b679 describe how security and reliability is also a big part
- 8a2eba8c6 cilium: optional CiliumLoadBalancerIPPool via loadBalancerIPPool list value
- 05beef1a4 release fix(chore): send the release tags to internal gitea

## KubeAid Release Version 31.2.0

### Minor Version Upgrades

- a90090461 Updated cert-manager from version v1.20.3 to v1.21.0
- a90090461 Updated gatekeeper from version 3.22.2 to 3.23.0
- a90090461 Updated hcloud-csi from version 2.21.2 to 2.22.0
- a90090461 Updated openobserve from version 0.80.3 to 0.91.1
- a90090461 Updated opentelemetry-operator from version 0.118.0 to 0.119.0
- a90090461 Updated opentelemetry-collector from version 0.162.0 to 0.165.0
- a90090461 Updated seaweedfs from version 4.37.0 to 4.39.0
- a90090461 Updated teleport-cluster from version 18.9.2 to 18.10.0
- a90090461 Updated teleport-kube-agent from version 18.9.2 to 18.10.0
- a90090461 Updated trivy-operator from version 0.33.2 to 0.34.0

### Patch Version Upgrades

- a90090461 Updated argo-cd from version 10.1.2 to 10.1.3
- a90090461 Updated fluent-bit from version 0.57.8 to 0.57.9
- a90090461 Updated garage from version 0.7.0 to 0.7.1
- a90090461 Updated graylog from version 3.0.24 to 3.0.25
- a90090461 Updated keycloakx from version 7.2.0 to 7.2.2
- a90090461 Updated kyverno from version 3.8.1 to 3.8.2
- a90090461 Updated metal3 from version 0.15.0 to 0.15.1
- a90090461 Updated openobserve-collector from version 0.4.4 to 0.4.5
- a90090461 Updated rook-ceph from version v1.20.1 to v1.20.2
- a90090461 Updated rook-ceph-cluster from version v1.20.1 to v1.20.2
- a90090461 Updated ceph-csi-drivers from version 1.0.3 to 1.0.4
- a90090461 Updated traefik from version 41.0.1 to 41.0.2

### Features

- 724e370f3 feat(hami): add HAMi chart for GPU sharing
- 811dbb088 feat(velero): skip CloudNativePG PVC volumes in backups

### Bug Fixes

- def000c43 fix(openvox): default customerid to linuxaid in puppet-agent RoleBinding

### Other Changes

- 3df91b503 Add kubearmor chart (eBPF + LSM runtime enforcement)
- 965dcef21 Document Tetragon -> OpenObserve export flow
- d402fb484 Add tetragon chart for eBPF security observability
- 6301a50c9 Default openobserve-collector exporter to in-cluster router
- b12366cef Deprecate filebeat and loki-stack charts
- adb006f76 Fix velero resource policy and add exclude resources from fs backup
- fb8c2e2f6 added opensearch, rabbitmq, redis and mongodb
- 2683c50f0 change to upcoming and mark it with cursive
- a3b6f9c4b mark clearly whats not done
- fed9531c4 docs(decisions): add gitops decision doc with real incident and ArgoCD examples
- c10697801 move decisions out and add details about choices
- 2a13758a0 add remote access - ssh
- 28711b843 add remote access
- 6977a93a3 gitops talk
- 53373be0f added a bit more sections
- ea53ad230 initial doc of decisions

## KubeAid Release Version 31.1.1

### Features

- ad6c9879f feat(netbird-operator): put ClusterProxy in the shared cluster group
- 44dfdbb22 feat(netbird-operator): default NetworkResources into a shared cluster group
- d0701c579 feat: restructured doc
- d516c413c feat: Add KubeAid comparison document

### Bug Fixes

- 2b2e73361 fix fluentbit netpol
- 7a5d1e1cf fix(openvox): increase wait-puppetserver init container cpu limit from 20m to 50m
- ea453ce64 fix(capi-cluster/hetzner): retry when creating cilium namespace
- 1cdd54661 fix: proper references to linuxaid doc
- 6093eafba fix: lint

### Configuration Changes

- b828f0ba4 chore: netbird-operator chart upgrade to v0.7.0

### Other Changes

- 46c0ded61 docs(netbird-operator): make chart comments instructional
- a631d8506 kube-prometheus: allow disabling blackbox probes per component
- 7743a625d network-policies: allow grafana egress to harbor FQDN

## KubeAid Release Version 31.1.0

### Minor Version Upgrades

- 7374d298d Updated argo-cd from version 10.0.0 to 10.1.2
- 7374d298d Updated cloudnative-pg from version 0.28.3 to 0.29.0
- 7374d298d Updated mongodb-kubernetes from version 1.8.1 to 1.9.1
- 7374d298d Updated opentelemetry-operator from version 0.117.0 to 0.118.0
- 7374d298d Updated opentelemetry-collector from version 0.159.1 to 0.162.0
- 7374d298d Updated seaweedfs from version 4.36.0 to 4.37.0
- 7374d298d Updated trust-manager from version v0.23.0 to v0.24.0

### Patch Version Upgrades

- 7374d298d Updated erpnext from version 8.0.62 to 8.0.65
- 7374d298d Updated fluent-bit from version 0.57.7 to 0.57.8
- 7374d298d Updated funkwhale from version 3.0.2 to 3.0.3
- 7374d298d Updated graylog from version 3.0.22 to 3.0.24
- 7374d298d Updated opencost from version 2.5.25 to 2.5.26
- 7374d298d Updated peertube from version 1.7.5 to 1.7.6
- 7374d298d Updated reloader from version 2.2.12 to 2.2.14
- 7374d298d Updated ceph-csi-drivers from version 1.0.1 to 1.0.3
- 7374d298d Updated traefik from version 41.0.0 to 41.0.1

### Features

- 05fd63a36 feat: use postgresql.database with fallback to instanceName

### Bug Fixes

- 94f3a4032 fix: use postgresql.owner with fallback to instanceName

### Other Changes

- a2eaf95e9 monitoring: add alerts and unit tests for snapshot differences on replica and source plus stale snapshots

## KubeAid Release Version 31.0.4

### Features

- a6d4c643a feat(kube-prometheus): add v0.18.0 support

## KubeAid Release Version 31.0.3

### Features

- 97e60b831 feat(kubeaid-agent): add kubeaidUpdate.enabled helm default
- 87a3c49e8 feat(hetzner): two CCMs for hybrid (ccm-hcloud networking + ccm-hetzner robot)

### Bug Fixes

- 1e0a7981b fix: logs.level structure change in newer traefik
- 29683fa73 fix(tests): update security test eval time to match 24h alert duration
- 6e29177d2 fix(security): change scan failing alert duration from 1h to 24h

### Other Changes

- ca9eedb6d breaking(fix): removed unwanted extra ingressclass, since ingressclass gets created by traefik by default, so lets just use this
- be0dc40da Allow etcd ports within the nodes and add sleep in preKubeadmCommands

## KubeAid Release Version 31.0.2

### Features

- c2de2d207 feat(hetzner): single robot CCM + pin Cilium tunnel routing

### Configuration Changes

- 3a2806151 chore(cilium): trim tunnel-mode comment to just describe VXLAN

### Other Changes

- 88ec504a9 (doc): how to setup ciso assistant
- 1883f2728 (fix): fix cpu unit for ciso assisstant
- c575fff8c (chore): update schema rules to allow global values
- ae3a56e26 (chore): remove redundant netpols from ciso assistant templates
- dca74e8db (remove): unwanted details from ciso assisstant

## KubeAid Release Version 31.0.1

### Features

- 392eafffa feat(capi-cluster/hetzner): CAPH v1.1.7, Ubuntu 26.04, hrobot provider IDs

### Other Changes

- 283c150cf removed obsolet chart of ccm-hcloud, since ccm-hetzner is the one we are keeping and both are same

## KubeAid Release Version 31.0.0

### Major Version Upgrades

- 01866c658 Updated argo-cd from version 9.6.0 to 10.0.0

### Minor Version Upgrades

- 01866c658 Updated garage from version 0.6.0 to 0.7.0
- 01866c658 Updated opentelemetry-operator from version 0.115.0 to 0.117.0
- 01866c658 Updated opentelemetry-collector from version 0.158.2 to 0.159.1
- 01866c658 Updated redis-operator from version 0.24.0 to 0.25.0
- 01866c658 Updated seaweedfs from version 4.35.0 to 4.36.0
- 01866c658 Updated step-issuer from version 1.10.2 to 1.11.0
- 01866c658 Updated strimzi-kafka-operator from version 1.0.1 to 1.1.0
- 01866c658 Updated velero from version 12.0.3 to 12.1.0
- 01866c658 Updated version-checker from version v0.10.0 to v0.11.0

### Patch Version Upgrades

- 01866c658 Updated argocd-image-updater from version 1.2.2 to 1.2.4
- 01866c658 Updated cert-manager from version v1.20.2 to v1.20.3
- 01866c658 Updated crossplane from version 2.3.2 to 2.3.3
- 01866c658 Updated erpnext from version 8.0.60 to 8.0.62
- 01866c658 Updated gitlab-runner from version 0.90.0 to 0.90.1
- 01866c658 Updated opencost from version 2.5.23 to 2.5.25
- 01866c658 Updated teleport-cluster from version 18.9.1 to 18.9.2
- 01866c658 Updated teleport-kube-agent from version 18.9.1 to 18.9.2
- 01866c658 Updated tigera-operator from version v3.32.0 to v3.32.1

No changes in this release.
## KubeAid Release Version 30.1.1

### Features

- 3e06fdf02 feat(capi-cluster): bind HCloud Floating IPs on control-plane nodes via netplan
- a56da6adc feat: add rustfs Helm chart wrapper v0.8.0

### Bug Fixes

- 1abc7b048 fix(capi-cluster): expand $NETWORK_INTERFACE in the vSwitch netplan heredoc
- 58dbd9770 fix(capi-cluster): guard efibootmgr against an empty boot order on bare-metal
- 66dbdeec4 fix(capi-cluster): persist the NAT-gateway default route + DNS via netplan

### Other Changes

- 233206c63 Add slurm version skew alert
- 4f156676c Add backup exporter chart to KubeAid

## KubeAid Release Version 30.1.0

### Features

- e7beeb3b4 feat(hcloud-fip-controller): add wrapper chart for HCloud Floating IP failover
- 39a671150 feat(cilium): add host-firewall CiliumClusterwideNetworkPolicy
- 52bda637d feat(twenty): add postgres & redis standalone config to KubeAid chart
- 969b8d34f feat: add twenty crm in kubeaid.
- 08797d900 feat(cert-manager): add Cilium network policies for ISO 27K compliance

### Bug Fixes

- a08f5c784 fix(cilium): split host-firewall ICMP into its own ingress rule

### Configuration Changes

- 32e21b34c chore(twenty): upgrade appVersion to v2.8.3
- 92c6f7931 chore(twenty): add podSecurityContext to redis standalone for correct permissions

### Other Changes

- 126f53ae0 docs: document kube-prometheus + OpenObserve monitoring model with OTel log ingestion and alerting
- 99363c140 Add mongodb-kubernetes chart
- b72932dec docs(graylog): add migration validation checklist and outcomes
- f2a3e054b update prom query for velero unsuccessful backup

## KubeAid Release Version 30.0.0

### Major Version Upgrades

- 12e0e55fd Updated traefik from version 40.3.0 to 41.0.0

### Minor Version Upgrades

- 12e0e55fd Updated argo-cd from version 9.5.21 to 9.6.0
- 12e0e55fd Updated aws-ebs-csi-driver from version 2.61.1 to 2.62.0
- 12e0e55fd Updated hcloud-cloud-controller-manager from version 1.32.0 to 1.33.0
- 12e0e55fd Updated hcloud-cloud-controller-manager from version 1.32.0 to 1.33.0
- 12e0e55fd Updated cluster-autoscaler from version 9.57.0 to 9.58.0
- 12e0e55fd Updated gitlab-runner from version 0.89.1 to 0.90.0
- 12e0e55fd Updated seaweedfs from version 4.34.0 to 4.35.0
- 12e0e55fd Updated prometheus-smartctl-exporter from version 0.16.1 to 0.17.1
- 12e0e55fd Updated trust-manager from version v0.22.1 to v0.23.0
- 12e0e55fd Updated teleport-cluster from version 18.8.3 to 18.9.1
- 12e0e55fd Updated teleport-kube-agent from version 18.8.3 to 18.9.1

### Patch Version Upgrades

- 12e0e55fd Updated cilium from version 1.19.4 to 1.19.5
- 12e0e55fd Updated erpnext from version 8.0.58 to 8.0.60
- 12e0e55fd Updated graylog from version 3.0.21 to 3.0.22
- 12e0e55fd Updated opentelemetry-collector from version 0.158.1 to 0.158.2
- 12e0e55fd Updated rook-ceph from version v1.20.0 to v1.20.1
- 12e0e55fd Updated strimzi-kafka-operator from version 1.0.0 to 1.0.1
- 12e0e55fd Updated trivy-operator from version 0.33.1 to 0.33.2

### Bug Fixes

- 51ad3d284 fix: changed architecture to standalone

### Configuration Changes

- 2132c3dbb chore: update gfetch to the latest v1.2.0 tag

## KubeAid Release Version 29.9.2

### Features

- c9f976ab2 feat(netbird-operator): configurable ClusterProxy RBAC bindings
- d722e9592 feat(netbird): bump dashboard image to v2.39.0

### Bug Fixes

- f5a9cac28 fix(hetzner-robot): wire NODE_NAME + nodes RBAC for failover-script v1.2.0
- 699f57bf4 fix(hetzner-robot): bump failover image to v1.2.0

### Configuration Changes

- 97e7abc16 chore: Make quota generator behavior configurable in Kyverno chart

### Other Changes

- f574b8bf0 Added ceph-csi-drivers helm chart in rook-ceph to manage CSI drivers as per official documentation

## KubeAid Release Version 29.9.1

### Features

- 5bc822554 feat(netbird): bump app images to 0.72.4
- 783b895aa feat(netbird): vendor coturn 9.7.1 for hostNetwork STUN/TURN exposure
- 1683066cd feat(netbird-operator): add ClusterProxy (apiserver proxy) support
- ef86a8415 feat(kube-prometheus): make prometheus-adapter replicas configurable

### Bug Fixes

- da768a386 fix(netbird-operator): pin image to v0.7.0 and drop ClusterProxy groups
- b66bf6eb7 fix: HOME variable missing in capi-cluster
- 2e0ba3a72 fix: indentify the private IP of the node

### Configuration Changes

- c954a9b4a chore: replace bitnami images with soldevelo equivalents

## KubeAid Release Version 29.9.0

### Minor Version Upgrades

- 1df9746b6 Updated aws-ebs-csi-driver from version 2.60.1 to 2.61.1
- 1df9746b6 Updated aws-efs-csi-driver from version 4.2.0 to 4.3.0
- 1df9746b6 Updated workload-identity-webhook from version 1.5.1 to 1.6.0
- 1df9746b6 Updated hcloud-cloud-controller-manager from version 1.31.1 to 1.32.0
- 1df9746b6 Updated plugin-barman-cloud from version 0.6.0 to 0.7.0
- 1df9746b6 Updated keda from version 2.19.0 to 2.20.1
- 1df9746b6 Updated mariadb-operator from version 26.3.0 to 26.6.0
- 1df9746b6 Updated netbird-operator from version 0.4.1 to 0.6.0
- 1df9746b6 Updated opensearch from version 3.6.0 to 3.7.0
- 1df9746b6 Updated opensearch-dashboards from version 3.6.0 to 3.7.0
- 1df9746b6 Updated opentelemetry-operator from version 0.114.1 to 0.115.0
- 1df9746b6 Updated rook-ceph from version v1.19.6 to v1.20.0
- 1df9746b6 Updated rook-ceph-cluster from version v1.19.6 to v1.20.0
- 1df9746b6 Updated seaweedfs from version 4.31.0 to 4.34.0
- 1df9746b6 Updated snapshot-controller from version 5.0.4 to 5.1.1
- 1df9746b6 Updated traefik from version 40.2.0 to 40.3.0
- 1df9746b6 Updated trivy-operator from version 0.32.1 to 0.33.1

### Patch Version Upgrades

- 1df9746b6 Updated argo-cd from version 9.5.15 to 9.5.21
- 1df9746b6 Updated azuredisk-csi-driver from version 1.34.3 to 1.34.4
- 1df9746b6 Updated cloudnative-pg from version 0.28.2 to 0.28.3
- 1df9746b6 Updated crossplane from version 2.3.1 to 2.3.2
- 1df9746b6 Updated erpnext from version 8.0.55 to 8.0.58
- 1df9746b6 Updated fluent-bit from version 0.57.6 to 0.57.7
- 1df9746b6 Updated funkwhale from version 3.0.1 to 3.0.2
- 1df9746b6 Updated gitlab-runner from version 0.89.0 to 0.89.1
- 1df9746b6 Updated harbor from version 1.19.0 to 1.19.1
- 1df9746b6 Updated lemmy from version 0.6.13 to 0.6.14
- 1df9746b6 Updated localpv-provisioner from version 4.5.0 to 4.5.1
- 1df9746b6 Updated metrics-server from version 3.13.0 to 3.13.1
- 1df9746b6 Updated opencost from version 2.5.22 to 2.5.23
- 1df9746b6 Updated opentelemetry-collector from version 0.158.0 to 0.158.1
- 1df9746b6 Updated peertube from version 1.7.4 to 1.7.5
- 1df9746b6 Updated sonarqube from version 2026.3.0 to 2026.3.1
- 1df9746b6 Updated teleport-cluster from version 18.8.2 to 18.8.3
- 1df9746b6 Updated teleport-kube-agent from version 18.8.2 to 18.8.3
- 1df9746b6 Updated velero from version 12.0.2 to 12.0.3
- 1df9746b6 Updated yetibot from version 1.0.184 to 1.0.196
- 1df9746b6 Updated zfs-localpv from version 2.10.0 to 2.10.1

### Bug Fixes

- 8209857e1 fix(kube-prometheus): allow kubeaid-agent in monitoring ns to reach prometheus

### Other Changes

- 7104cac13 Added and updated the slurm alerts

## KubeAid Release Version 29.8.2

### Features

- ac08c0027 feat(capi-cluster/hetzner): render certSANs whenever any SAN exists
- 82d49ce46 feat(netbird-operator): NetworkRouter + NetworkResource wiring, retire NBRoutingPeer

### Bug Fixes

- 8454cb1a2 fix(hetzner-robot): tolerate control-plane taint so failover pod schedules
- 71180c8d9 fix(rook-ceph): drop the Squid v19.2.3 pin, use Tentacle default
- c8713f0ae fix(rook-ceph): pin Ceph to Squid v19.2.3
- 471848550 fix(rook-ceph): raise mgr-sidecar memory to 100Mi
- 6dd3bb17c fix(hetzner): POSIX-sh CP runcmd, and skip NAT/EFI steps where impossible
- 558c95f8f fix(cilium): scope socket LB to the host namespace
- c269c8ea6 fix(netbird-operator): stop the pod-mutation webhook vetoing the cluster
- 2db3fc105 fix(hetzner): give bare-metal CP machines an hour to start

### Configuration Changes

- bb2f81cdd chore(netbird-operator): drop the deprecated NBRoutingPeer entirely
- e0d19d6ce chore(netbird-operator): use a generic example zone in docs strings

## KubeAid Release Version 29.8.1

### Bug Fixes

- aff3e03e2 fix(hetzner): scale-in KCP rollout for bare-metal control planes
- ca42ebba5 fix(hetzner): restate kubeadm-required kubelet fields in worker configs

## KubeAid Release Version 29.8.0

### Features

- 02d60db33 feat(hetzner): wire controlPlane.apiServer extraArgs + extraVolumes
- 6d6a92551 feat(hetzner): install hetzner-robot in postKubeadm when failover IP is in use
- a36a84458 feat(hetzner): install kubelet-csr-approver in postKubeadm on bare-metal/hybrid

### Bug Fixes

- 0fdb6a6f4 fix(hetzner): wire kubelet x509 clientCAFile on worker KubeletConfigurations

### Other Changes

- e150617d4 docs(kubelet-csr-approver): explain why default is intentionally narrow

## KubeAid Release Version 29.7.0

### Features

- c36e48bb1 feat(ccm-hetzner): migrate to upstream hcloud-cloud-controller-manager
- 2cb5a80fd feat(kubelet-csr-approver): adding wrapper chart

### Bug Fixes

- 6f3387b62 fix(hetzner): pin CP kubelet nodeIP to vSwitch privateIP
- 5fd0acc6b fix(hetzner): apply vSwitch netplan on pure bare-metal clusters too
- bb58d98f1 fix(openvox): recreate puppetserver master rollouts
- d70aee0e7 fix(kube-prometheus): enable soft podAntiAffinity for Prometheus replicas

### Other Changes

- db72d4b3b Exclude CNPG backups from ArgoCD tracking
- 4f63753c9 enabled applications names in argoCD mixins
- 4ae90d9d7 Add upgrade guide for graylog

## KubeAid Release Version 29.6.0

### Features

- 5dd54ff38 feat(kubeaid-agent): updated kubeaid-agent to read additional extra secrets

### Bug Fixes

- dfd93d56e fix(hetzner): subshell the storagectl strict-mode block

## KubeAid Release Version 29.5.0

### Bug Fixes

- 6a992e23a fix(hetzner): fail loudly when kubeaid-storagectl download or planner fails
- ae48efe1c fix(capi-cluster/hetzner): use templated $namespace in CAPH manifestPatches
- 559c7e18a fix(capi-cluster/hetzner): convert KubeadmConfig kubeletExtraArgs to array form
- 260c60887 fix(capi-cluster/hetzner): drop undefined $host from CP MachineTemplate selector

### Configuration Changes

- c73b500bd chore(update): netbird operator to 0.6.0

### Other Changes

- 75306f23c remove cpu limits enforced by  kyverno policy
- b49fa3a84 refactor(capi-cluster): drop per-customer namespace suffix
- 6bfc136cc Fixed the cpu high alert since it was considering iowait too
- 9ad1c11f9 update rolling update traefik according to docs

## KubeAid Release Version 29.4.0

### Minor Version Upgrades

- 7a3d2ac96 Updated aws-ebs-csi-driver from version 2.60.1 to 2.61.1
- 7a3d2ac96 Updated keda from version 2.19.0 to 2.20.0
- 7a3d2ac96 Updated mariadb-operator from version 26.3.0 to 26.6.0
- 7a3d2ac96 Updated rook-ceph-cluster from version v1.19.6 to v1.20.0
- 7a3d2ac96 Updated trivy-operator from version 0.32.1 to 0.33.1

### Patch Version Upgrades

- 7a3d2ac96 Updated argo-cd from version 9.5.15 to 9.5.19
- 7a3d2ac96 Updated azuredisk-csi-driver from version 1.34.3 to 1.34.4
- 7a3d2ac96 Updated harbor from version 1.19.0 to 1.19.1
- 7a3d2ac96 Updated sonarqube from version 2026.3.0 to 2026.3.1
- 7a3d2ac96 Updated teleport-cluster from version 18.8.2 to 18.8.3
- 7a3d2ac96 Updated teleport-kube-agent from version 18.8.2 to 18.8.3
- 7a3d2ac96 Updated yetibot from version 1.0.184 to 1.0.191

### Features

- fc072dee1 feat(kubescape): default values

### Configuration Changes

- ab78828a3 chore: update k8s act runner image version to dind-1.0.6

### Other Changes

- 2187cd7af docs(traefik): add Known ArgoCD Drift section and example Application
- 0aa9f964a docs(postgres-operator): add Known ArgoCD Drift section and example Application
- ed65753e5 docs(opensearch): add Known ArgoCD Drift section and example Application
- d445ec07c docs(harbor): add Known ArgoCD Drift section and example Application
- f957b0693 docs(cert-manager): add Known ArgoCD Drift section and AKS example
- 7cba9f0f1 Added option to add env in postgres template in kubeaid addons and improved cnpg pgsql netpol template
- 3903f433a Updated the uid of the datasource
- 437fd955f  add SMTP egress to relate CiliumNetworkPolicy

## KubeAid Release Version 29.3.0

### Minor Version Upgrades

- 46cada0a4 Updated keycloakx from version 7.1.11 to 7.2.0
- 46cada0a4 Updated metal3 from version 0.13.1 to 0.15.0
- 46cada0a4 Updated opentelemetry-operator from version 0.113.1 to 0.114.1
- 46cada0a4 Updated opentelemetry-collector from version 0.156.2 to 0.158.0
- 46cada0a4 Updated seaweedfs from version 4.28.0 to 4.31.0

### Patch Version Upgrades

- 46cada0a4 Updated erpnext from version 8.0.53 to 8.0.55
- 46cada0a4 Updated hcloud-csi from version 2.21.1 to 2.21.2
- 46cada0a4 Updated opencost from version 2.5.20 to 2.5.22
- 46cada0a4 Updated reloader from version 2.2.11 to 2.2.12
- 46cada0a4 Updated rook-ceph from version v1.19.5 to v1.19.6
- 46cada0a4 Updated rook-ceph-cluster from version v1.19.5 to v1.19.6
- 46cada0a4 Updated velero from version 12.0.1 to 12.0.2
- 46cada0a4 Updated yetibot from version 1.0.173 to 1.0.184

### Features

- 6dfc13a54 feat(open-xchange): add appsuite helm chart with Traefik IngressRoute and OIDC redirect

### Bug Fixes

- 59331e85f fix: psql templating

### Other Changes

- 6d7ff5305 add secret mount support in blackbox deployment and support for custom prometheus probe type
- 280331639 add firewall to relate application
- 4f2858c6b lint fix
- 258e9d2ff Update openobserve doc to add roles via keycloak
- 3f5fd1732 (chore): Fix connection issue in network policy for prometheus

## KubeAid Release Version 29.2.0

### Minor Version Upgrades

- 417d7965d Updated crossplane from version 2.2.1 to 2.3.1
- 417d7965d Updated gitlab-runner from version 0.88.3 to 0.89.0
- 417d7965d Updated haproxy from version 1.28.1 to 1.29.0
- 417d7965d Updated localpv-provisioner from version 4.4.0 to 4.5.0
- 417d7965d Updated openobserve from version 0.1.0 to 0.80.3
- 417d7965d Updated opentelemetry-operator from version 0.112.1 to 0.113.1
- 417d7965d Updated opentelemetry-collector from version 0.153.0 to 0.156.2
- 417d7965d Updated seaweedfs from version 4.26.0 to 4.28.0
- 417d7965d Updated sonarqube from version 2026.2.1 to 2026.3.0
- 417d7965d Updated teleport-cluster from version 18.7.6 to 18.8.2
- 417d7965d Updated teleport-kube-agent from version 18.7.6 to 18.8.2
- 417d7965d Updated traefik from version 40.0.1 to 40.2.0
- 417d7965d Updated zfs-localpv from version 2.9.1 to 2.10.0
- 40bbce688 chore(minor update): Updated openobserve from version 0.1.0 to 0.80.3

### Patch Version Upgrades

- 417d7965d Updated argo-cd from version 9.5.14 to 9.5.15
- 417d7965d Updated argocd-image-updater from version 1.2.1 to 1.2.2
- 417d7965d Updated aws-ebs-csi-driver from version 2.60.0 to 2.60.1
- 417d7965d Updated hcloud-cloud-controller-manager from version 1.31.0 to 1.31.1
- 417d7965d Updated erpnext from version 8.0.51 to 8.0.53
- 417d7965d Updated fluent-bit from version 0.57.3 to 0.57.6
- 417d7965d Updated graylog from version 3.0.20 to 3.0.21
- 417d7965d Updated hcloud-csi from version 2.21.0 to 2.21.1
- 417d7965d Updated kubescape-operator from version 1.40.1 to 1.40.2
- 417d7965d Updated opencost from version 2.5.14 to 2.5.20
- 417d7965d Updated peertube from version 1.7.2 to 1.7.4
- 417d7965d Updated sealed-secrets from version 2.18.5 to 2.18.6

### Features

- ee7cefdfd feat(kyverno): adding ClusterPolicy for generating LimitRange and ResourceQuota per namespace
- c8f12d921 feat(kubeaid-addons): add cert-manager selfSigned TLS chain template
- 810077dcc feat: add etcd metrics endpoint
- 46fb7c81a feat(capi-cluster/hetzner): specifying private IP for a HBMS based worker node using the node-ip kubelet flag
- 28703046f feat(capi-cluster/hetzner): private-ip label attached to each HetznerBareMetalHost

### Bug Fixes

- 09870fd79 fix(graylog): use bitnamilegacy/mongodb to avoid deleted Docker Hub tags
- f0247251f fix(kubeaid-addons): add commonName to leaf cert in certmanager-tls template
- 6560534be fix(kyverno): harbor-proxy-cache policy template : variable declaration inside if block

### Configuration Changes

- 839bc2932 chore: removing duplicate replace-container-image-registries Kyverno policy directory

### Other Changes

- bf8e18754 remove alert NodeDiskIOSaturation for aks clusters
- 490925631 add support for kube2iam roles in postgres logical backups
- 322eb0e34 Improved CNPGClusterWALArchivingStale alert expression to prevent false positive alerts

## KubeAid Release Version 29.1.1

### Other Changes

- 9e7d65edb exclude noisy alerts NodeCPUHighUsage, NodeSystemSaturation, and NodeMemoryMajorPagesFaults on aks clusters

## KubeAid Release Version 29.1.0

### Minor Version Upgrades

- 4c6bf2831 Updated argocd-image-updater from version 1.1.5 to 1.2.1
- 4c6bf2831 Updated aws-ebs-csi-driver from version 2.59.0 to 2.60.0
- 4c6bf2831 Updated aws-efs-csi-driver from version 4.1.0 to 4.2.0
- 4c6bf2831 Updated cloud-provider-azure from version 1.35.3 to 1.36.0
- 4c6bf2831 Updated cluster-api-operator from version 0.26.0 to 0.27.0
- 4c6bf2831 Updated gitea from version 12.5.3 to 12.6.0
- 4c6bf2831 Updated hcloud-csi from version 2.20.2 to 2.21.0
- 4c6bf2831 Updated seaweedfs from version 4.23.0 to 4.26.0

### Patch Version Upgrades

- 4c6bf2831 Updated argo-cd from version 9.5.13 to 9.5.14
- 4c6bf2831 Updated cilium from version 1.19.3 to 1.19.4
- 4c6bf2831 Updated cloudnative-pg from version 0.28.0 to 0.28.2
- 4c6bf2831 Updated erpnext from version 8.0.47 to 8.0.51
- 4c6bf2831 Updated gitlab-runner from version 0.88.2 to 0.88.3
- 4c6bf2831 Updated graylog from version 3.0.19 to 3.0.20
- 4c6bf2831 Updated kyverno from version 3.8.0 to 3.8.1
- 4c6bf2831 Updated prometheus-smartctl-exporter from version 0.16.0 to 0.16.1

No changes in this release.
## KubeAid Release Version 29.0.9

### Configuration Changes

- 7d6834816 chore(netbird-operator): update kubeaid wrapper to upstream v0.4.1

### Other Changes

- 2c48fcfbe change in cilium harbor netpolicy

## KubeAid Release Version 29.0.8

### Features

- 926f96be4 feat(graylog): implement and refine Cilium network policies

### Bug Fixes

- 70288407d fix(ci): fix yamllint errors and mongodb.yaml labels key
- 14ee80b01 fix the suggested changes
- 69e3ede15 fix the suggested changes
- cc9fa9b61 fix(blackbox-exporter): remove ip flapping alert
- 8a696aa63 fix(capi-cluster): prepend InternalIP to kubelet-preferred-address-types
- 0a2956d5a fix(capi-cluster): raise inotify limits on kubeadm nodes
- 5156063bb fix(netbird): disable postgresql backups by default
- 25db4793c fix helm template error in kyverno

### Other Changes

- b555a1766 (chore): fix requested issues in network policies for Graylog and MongoDB
- 948aa6c81 Add Cilium network policies for prometheus-linuxaid stack
- bb84f39ec changes in cilium policy sonarqube
- 3a918982a Improve Keycloak readme to set custom authentication flow for clients
- ac927ce9e update image tag to v0.4.2 for kubeaid-agent
- 587159939 add cilium netpol for sonarqube using kubeaid-addons
- 4a342027d Added functionality to disable servicemonitors incase of test instances

## KubeAid Release Version 29.0.7

### Features

- 8a4a63ddc feat(blackbox): group blackbox probes by module

### Bug Fixes

- 09407b6a9 fix(capi-cluster): drop LB-exclusion label on worker-less clusters
- 385b3e823 fix: enabled logical backup for keycloak and netbird and fixed nil pointer error during logical backup template compilation
- e3a068f21 fix(keycloakx): drop hardcoded `storageClass: default` from cnpg postgres spec
- 16995a5c3 fix(capi-cluster/hetzner): postKubeadm cilium + CCM via helm template, not helm install

### Configuration Changes

- 2e3476bf7 chore(fix): typo in kubeaid-agent tag
- b80c9011d chore(fix): bumped kubeaid agent version

## KubeAid Release Version 29.0.6

### Bug Fixes

- b33284f76 fix(capi-cluster/hetzner): add kubeadm-required fields to KCP KubeletConfiguration

## KubeAid Release Version 29.0.5

### Features

- b502c65d5 feat(capi-cluster): pin postKubeadm `git clone kubeaid` to global.kubeaid.version

## KubeAid Release Version 29.0.4

### Features

- 4337e369f feat(capi-cluster/hetzner): add worker MachineHealthCheck per HCloud nodeGroup
- 0d7103f85 feat(capi-cluster/hetzner): trim KubeadmControlPlane to match upstream + helm install refactor
- 47f426fa8 feat(capi-cluster/hetzner): align MachineDeployment shape with upstream cluster-template
- 55a8de878 feat(capi-cluster/hetzner): parameterize NAT gateway script values
- b8e353f57 feat(capi-cluster/hetzner): align kubelet config + runtime versions with upstream CAPH
- a84e83c77 feat(capi-cluster/hetzner): migrate object refs to apiGroup (CAPI v1beta2)
- e8c64b013 feat(capi-cluster/hetzner): migrate extraArgs from map to []Arg for CAPI v1beta2

### Bug Fixes

- 8f20df1b1 fix(capi-cluster/hetzner): migrate MachineHealthCheck body to v1beta2 schema

### Other Changes

- 7ba2c1311 refactor(capi-cluster/hetzner): tidy MachineDeployment cluster-autoscaler annotations

## KubeAid Release Version 29.0.3

### Bug Fixes

- cf82ad495 fix(capi-cluster): bump cross-provider API groups to v1beta2

### Other Changes

- 581083ec7 add support for blackbox exporter modules

## KubeAid Release Version 29.0.2

### Bug Fixes

- f441e94e3 fix(capi-cluster): wget kubeaid-storagectl from Obmondo releases, not personal fork
- ac7186b65 fix(capi-cluster): drop Obmondo CAPH fork image for multi-subnet support

## KubeAid Release Version 29.0.1

### Bug Fixes

- e60819c46 fix(capi): bump CAPI to v1.11.10 and CAPH to v1.1.3

## KubeAid Release Version 29.0.0

### Major Version Upgrades

- 8df704667 Updated traefik from version 39.0.9 to 40.0.1

### Minor Version Upgrades

- 8df704667 Updated hcloud-cloud-controller-manager from version 1.30.1 to 1.31.0
- 8df704667 Updated garage from version 0.5.0 to 0.6.0
- 8df704667 Updated harbor from version 1.18.3 to 1.19.0
- 8df704667 Updated opentelemetry-operator from version 0.111.0 to 0.112.1

### Patch Version Upgrades

- 8df704667 Updated argo-cd from version 9.5.11 to 9.5.13
- 8df704667 Updated erpnext from version 8.0.46 to 8.0.47
- 8df704667 Updated graylog from version 3.0.18 to 3.0.19
- 8df704667 Updated kubescape-operator from version 1.40.0 to 1.40.1

### Features

- 6ececd117 feat: add blackbox resource

### Bug Fixes

- 95db79d7c fix(postgresql-object-store): accept both cloud and provider field for S3 credentials
- 22fc45492 fix(netpol): use endpointURL hostname for S3 FQDN egress in cnpg netpol

## KubeAid Release Version 28.1.0

### Features

- b057b78b5 feat: use subscribed certname for alert validation in prometheus-linuxaid
- 8ab26717d feat: inject product and certname labels into alerts in prometheus-linuxaid
- f891cb2cb feat(hetzner): apiServer.certSANs for control-plane endpoint

### Bug Fixes

- 5d2fa1ed2 fix: fixing prom query
- 04d6a17c1 fix: let pgsql instance come from cnpg operator instead of hardcoding values

### Other Changes

- 48d3e938f remove redundant blackbox probes in charts.
- 97ecdf35e remove the postgress template , as we are using from kubeaid-addons so argocd was showing duplicate warning
- 6c3c31ca3 harbor kubeaid-addons policy
- af44c7667 docs(netbird): document Keycloak realm prerequisites for external mode

## KubeAid Release Version 28.0.0

### New Charts Added

- 50ef514b3 chore(new): Added new helm chart version-checker 0.10.0

### Major Version Upgrades

- bcc81d6d4 Updated strimzi-kafka-operator from version 0.51.0 to 1.0.0

### Minor Version Upgrades

- bcc81d6d4 Updated aws-efs-csi-driver from version 4.0.1 to 4.1.0
- bcc81d6d4 Updated external-dns from version 1.20.0 to 1.21.1
- bcc81d6d4 Updated kubescape-operator from version 1.30.7 to 1.40.0
- bcc81d6d4 Updated kyverno from version 3.7.2 to 3.8.0
- bcc81d6d4 Updated opentelemetry-operator from version 0.110.0 to 0.111.0
- bcc81d6d4 Updated opentelemetry-collector from version 0.152.0 to 0.153.0
- bcc81d6d4 Updated seaweedfs from version 4.21.0 to 4.23.0
- bcc81d6d4 Updated tigera-operator from version v3.31.5 to v3.32.0

### Patch Version Upgrades

- bcc81d6d4 Updated argo-cd from version 9.5.4 to 9.5.11
- bcc81d6d4 Updated erpnext from version 8.0.45 to 8.0.46
- bcc81d6d4 Updated funkwhale from version 3.0.0 to 3.0.1
- bcc81d6d4 Updated gatekeeper from version 3.22.0 to 3.22.2
- bcc81d6d4 Updated gitlab-runner from version 0.88.1 to 0.88.2
- bcc81d6d4 Updated rook-ceph from version v1.19.4 to v1.19.5
- bcc81d6d4 Updated rook-ceph-cluster from version v1.19.4 to v1.19.5
- bcc81d6d4 Updated snapshot-controller from version 5.0.3 to 5.0.4
- bcc81d6d4 Updated teleport-cluster from version 18.7.5 to 18.7.6
- bcc81d6d4 Updated teleport-kube-agent from version 18.7.5 to 18.7.6
- bcc81d6d4 Updated traefik from version 39.0.8 to 39.0.9
- bcc81d6d4 Updated velero from version 12.0.0 to 12.0.1

### Features

- 12fbf2847 feat(kubeaid-agent): add kubeaidUpdate.checkInterval values default
- f51d74e0a feat(trivy-operator): add chart for cluster-wide image CVE scanning
- 8e8a327a6 feat: netpol for keycloak and some related fixes
- 76ce5a98b feat(kubeaid-addons): add blackbox probe template

### Bug Fixes

- f347804cd fix(relate): remove legacy barmanObjectStore ScheduledBackup
- 19b303011 fix: current version does not support the used configuration
- dc0f5658f fix: private IP binding using netplan, and, selecting correct host for each Bare Metal machine
- e00cb587f fix: remove 4xx code alert traefik
- a15bf6ed0 fix(cert-manager): use http01.solvers.ingress.ingressClassName field name
- 4f8757ab1 fix(kube-prometheus): avoid double mixin name prefix in grafana dashboard keys
- 65ce6b3c1 fix(argocd-alerts): join on (name, project) so alerts only fire for kubeaid project apps
- bfc4183c4 fix more lint issues and disable it in some places
- 1a72b1eae fix lint

### Configuration Changes

- 16a4fdd51 chore(kubeaid-agent): drop dead kubeaidConfig from helm chart
- f0ec9ba6e chore: update guide with harbor cli support

### Other Changes

- 2463b8535 Use correct cluster issuer
- cbaa6f0fc Improve cert_expiry alert stability by adding 15m delay
- 61f50b775 build trivy-operator dependency
- ef799a5d8 Added the values for version checker
- d673ebf37 Fix network configuration in CAPI KubeAdm for hetzner clusters.
- 002d71154 Added Alert Rule for Unused Bounded PVCs
- a843e1227 set harbor pgsql to 2 to fix pdb stopping node draining
- 74a9d297b lint fixes in Readme
- 3a36e005e Migrate mongodb and its backup to kubeaid-addons helm chart
- 290d0ca0a Fix: modified VeleroNoFirstSuccessfulBackup alert rule to stop throwing false positive alerts
- 93003cdc2 ignore .release-notes.md with markdownlint
- 811619175 Fix: remove stale postgresql template from kubeaid-addons + rename podMonitor to postgresql-podMonitor
- 3e8920dc7 Fix: grafana currently sitting at 96% MEM/L, 8Mi from crashing
- 71e727567 Add velero exclude labels to prevent volume snapshots of mongo, alertmanager and postgres
- 8b4264d54 add support to exclude resources

## KubeAid Release Version 27.0.1

### Features

- 1b3a9a694 feat:add cilium network policy for argocd

### Bug Fixes

- 9f7fefab3 fix(kubeaid-agent): split RBAC per file, add cluster-view + secret-reader, drop argocd-reader
- 61c40fc4b fix: correct 6hrly backup staleness alert expression
- 12084cb8c fix(traefik-alerts): tighten immediate 4xx alerts and add promtool tests

### Other Changes

- c8ae784ee docs: add installation video link to READMEs
- d052268c0 docs: rewrite README with value-prop lead and cleaner structure
- 9d93b794e docs: add value-prop intro and navigation to docs landing page
- f4f2ebe57 docs: rewrite why-kubeaid.md with clear narrative and diagrams
- 3c4dc1c7e Remove redundant nginx annotations

## KubeAid Release Version 27.0.0

### Major Version Upgrades

- 3fcea9a78 Updated funkwhale from version 2.0.6 to 3.0.0

### Minor Version Upgrades

- 3fcea9a78 Updated aws-ebs-csi-driver from version 2.58.0 to 2.59.0
- 3fcea9a78 Updated cluster-autoscaler from version 9.56.0 to 9.57.0
- 3fcea9a78 Updated garage from version 0.4.2 to 0.5.0
- 3fcea9a78 Updated gitlab-runner from version 0.87.1 to 0.88.1
- 3fcea9a78 Updated opentelemetry-operator from version 0.109.2 to 0.110.0
- 3fcea9a78 Updated opentelemetry-collector from version 0.150.0 to 0.152.0
- 3fcea9a78 Updated seaweedfs from version 4.20.0 to 4.21.0

### Patch Version Upgrades

- 3fcea9a78 Updated argo-cd from version 9.5.0 to 9.5.4
- 3fcea9a78 Updated aws-efs-csi-driver from version 4.0.0 to 4.0.1
- 3fcea9a78 Updated azuredisk-csi-driver from version 1.34.2 to 1.34.3
- 3fcea9a78 Updated cilium from version 1.19.2 to 1.19.3
- 3fcea9a78 Updated crossplane from version 2.2.0 to 2.2.1
- 3fcea9a78 Updated erpnext from version 8.0.43 to 8.0.45
- 3fcea9a78 Updated fluent-bit from version 0.57.2 to 0.57.3
- 3fcea9a78 Updated gitea from version 12.5.1 to 12.5.3
- 3fcea9a78 Updated hcloud-csi from version 2.20.1 to 2.20.2
- 3fcea9a78 Updated keycloakx from version 7.1.9 to 7.1.11
- 3fcea9a78 Updated kubescape-operator from version 1.30.6 to 1.30.7
- 3fcea9a78 Updated kyverno from version 3.7.1 to 3.7.2
- 3fcea9a78 Updated lemmy from version 0.6.12 to 0.6.13
- 3fcea9a78 Updated mattermost-team-edition from version 6.6.94 to 6.6.96
- 3fcea9a78 Updated opencost from version 2.5.12 to 2.5.14
- 3fcea9a78 Updated trust-manager from version v0.22.0 to v0.22.1
- 3fcea9a78 Updated teleport-cluster from version 18.7.4 to 18.7.5
- 3fcea9a78 Updated teleport-kube-agent from version 18.7.4 to 18.7.5
- 3fcea9a78 Updated traefik from version 39.0.7 to 39.0.8

### Features

- b2270f52a feat(kube-prometheus): opt-in remote-write receiver
- 5620517d6 feat(prometheus-linuxaid): add OS security-support alert
- 137236bce feat(kube-prometheus): honor pinned kubeaid version from ArgoCD app
- 1354a8537 feat(capi-cluster/hetzner): schema, deployment modes, examples and unit tests (#1449)
- 3e10a17e6 feat(capi-cluster/hetzner): add values schema, example, and hybrid-mode tests

### Bug Fixes

- 53e2987b3 fix(kube-prometheus): allow kubeaid-agent to reach alertmanager
- 6b7762d16 fix(kube-prometheus): allow kubeaid-agent to reach prometheus
- 84bc1660d fix: add eno+ in the cilium extra args
- 4ae0c7983 fix(postgresql): add default instanceName and fix PodMonitor template
- 4844dfaad fix: added a default authTokenSecretName for kubeaid-agent, if the cluster is setup by kubeaid-cli
- ace1bac25 fix: changed the secret name for the kubeaid-agent to match up against the kube-promtheues

### Configuration Changes

- e898741e8 chore: removed kuberentes-dashoard, since its deprecated
- 104df639c chore: import ceph-mixin from our fork, Upstream URL: https://github.com/obmondo/ceph (751699c)

### Other Changes

- 6ccfec7db add alert for constant node name for bare metal hosts , as node name changes from CAPI restarts break PVC (PersistentVolumeClaim) attachments, causing data access issues
- f1c9d5e24 increase firstRecoverabilityPointMaxAgeSeconds value to 30days as per our compliance and fix a bug in oncall helm
- 25e1aaad1 abort helm update if tgz download failed
- 6c8eb3c3d kubeaid-addons rollout to more apps
- 17f1a46f2 Updated CNPG to use latest plugin-based method for barman backups and updated few applications helm chart
- d2860edc5 Update graylog readme
- 44b8ea4b1 replace randInt with configurable hour for daily backup schedule, as it causes the schedule to change on every ArgoCD sync which led to persistent diff
- 438437a66 Fix markdownlint flags release-notes with errors
- 26647d731 Add DeepWiki URL to README
- 5e527ca49 Create  doc for resizing opensearch volume
- b185a9265 Add HostNotReporting alert for silent edge Prometheus agents
- c409356a3 Extend harbor proxy-cache mutation for Docker hub, ghcr and registry.k8s.io

## KubeAid Release Version 26.1.0\n
### Minor Version Upgrades
- 038393263 Updated plugin-barman-cloud from version 0.5.0 to 0.6.0

- 038393263 Updated opentelemetry-collector from version 0.148.0 to 0.150.0

- 038393263 Updated seaweedfs from version 4.19.0 to 4.20.0

### Patch Version Upgrades
- 038393263 Updated cloud-provider-azure from version 1.35.1 to 1.35.3

- 038393263 Updated cert-manager from version v1.20.1 to v1.20.2

- 038393263 Updated erpnext from version 8.0.40 to 8.0.43

- 038393263 Updated garage from version 0.4.1 to 0.4.2

- 038393263 Updated gitea from version 12.5.0 to 12.5.1

- 038393263 Updated hcloud-csi from version 2.20.0 to 2.20.1

- 038393263 Updated mattermost-operator from version 1.0.4 to 1.0.5

- 038393263 Updated opentelemetry-operator from version 0.109.0 to 0.109.2

- 038393263 Updated reloader from version 2.2.9 to 2.2.11

- 038393263 Updated rook-ceph from version v1.19.3 to v1.19.4

- 038393263 Updated rook-ceph-cluster from version v1.19.3 to v1.19.4

- 038393263 Updated sealed-secrets from version 2.18.4 to 2.18.5

- 038393263 Updated tigera-operator from version v3.31.4 to v3.31.5

### Bug Fixes
- 8dfed4a53 fix: Fix busybox error in kubeaid cli remove the flag -P and used grep -E with sed

- d41d6f117 fix(docs): consolidate release docs and remove outdated release-procedure.md

- 20f8d4ebe fix: image tag for vuls exporter

### Other Changes
- 213dc7fe0 add support for dynamic update of default_vars.jsonnet

- 2f4779fdb Fix kyvernos CRDs not rendering because of behaviour mismatch between argo and k8s

- 56d44968e Fix argocd unable to sync because of invalid manifest

- cfe67a3cd Fix: lint libsonnet files and use -prune instead of -not -path

- 470acaab0 Fix: indentation and import order make jsonnetfmt fail

- 61e0d6708 Update vuls-exporter tag from 1.1.0 to 1.2.0.

- d19c5a43e Add cert-manager Issuer for snapshot-controller

- 5d93e9f99 Fix Cal.com Helm chart issues discovered during KubeAid deployment

- a3fa2610c disable ceph monitoring rules coming from ceph helm chart

- ef1932583 Fix: lint-jsonnetfmt passing with format errors

## KubeAid Release Version 26.0.0\n
### Major Version Upgrades
- 5cb76745a Updated aws-efs-csi-driver from version 3.4.1 to 4.0.0

### Minor Version Upgrades
- 5cb76745a Updated argo-cd from version 9.4.15 to 9.5.0

- 5cb76745a Updated aws-ebs-csi-driver from version 2.57.1 to 2.58.0

- 5cb76745a Updated cloud-provider-azure from version 1.34.5 to 1.35.1

- 5cb76745a Updated cerebro from version 2.2.0 to 2.3.0

- 5cb76745a Updated cloudnative-pg from version 0.27.1 to 0.28.0

- 5cb76745a Updated fluent-bit from version 0.56.0 to 0.57.2

- 5cb76745a Updated garage from version 0.2.1 to 0.4.1

- 5cb76745a Updated opensearch from version 3.5.0 to 3.6.0

- 5cb76745a Updated opensearch-dashboards from version 3.5.0 to 3.6.0

- 5cb76745a Updated opentelemetry-operator from version 0.108.0 to 0.109.0

- 5cb76745a Updated opentelemetry-collector from version 0.147.1 to 0.148.0

- 5cb76745a Updated seaweedfs from version 4.17.0 to 4.19.0

- 5cb76745a Updated sonarqube from version 2026.1.0 to 2026.2.1

### Patch Version Upgrades
- 5cb76745a Updated argocd-image-updater from version 1.1.3 to 1.1.5

- 5cb76745a Updated aws-cloud-controller-manager from version 0.0.10 to 0.0.11

- 5cb76745a Updated ccm-hetzner from version 2.0.5 to 2.0.6

- 5cb76745a Updated cert-manager from version v1.20.0 to v1.20.1

- 5cb76745a Updated cilium from version 1.19.1 to 1.19.2

- 5cb76745a Updated erpnext from version 8.0.36 to 8.0.40

- 5cb76745a Updated gitlab-runner from version 0.87.0 to 0.87.1

- 5cb76745a Updated graylog from version 3.0.15 to 3.0.18

- 5cb76745a Updated haproxy from version 1.28.0 to 1.28.1

- 5cb76745a Updated kubescape-operator from version 1.30.5 to 1.30.6

- 5cb76745a Updated lemmy from version 0.6.11 to 0.6.12

- 5cb76745a Updated opensearch-operator from version 3.0.1 to 3.0.2

- 5cb76745a Updated peertube from version 1.7.1 to 1.7.2

- 5cb76745a Updated rook-ceph from version v1.19.2 to v1.19.3

- 5cb76745a Updated rook-ceph-cluster from version v1.19.2 to v1.19.3

- 5cb76745a Updated step-issuer from version 1.10.1 to 1.10.2

- 5cb76745a Updated step-certificates from version 1.30.0 to 1.30.1

- 5cb76745a Updated autocert from version 1.20.6 to 1.20.7

- 5cb76745a Updated teleport-cluster from version 18.7.3 to 18.7.4

- 5cb76745a Updated teleport-kube-agent from version 18.7.3 to 18.7.4

- 5cb76745a Updated traefik from version 39.0.6 to 39.0.7

### Features
- e03c877fb feat(prometheus-linuxaid): add security exporter scan alerts

- d69ab3c3a feat(capi-cluster/hetzner): adding support for provisioning Hetzner hybrid clusters

- b996cc246 feat(oncall): add kubeaid-addons as full dep (postgres, rabbitmq, netpols)

### Bug Fixes
- f2613e892 fix(zfs-localpv): add disk=nvme label instruction for NVMe nodes in README

- e6d246d7d fix: clean up YAML formatting for NFS device error alert and test

- 2dd56e84f fix(haproxy): restrict daemonset to control-plane nodes via nodeAffinity

- 8e930224a fix(capi-cluster/hetzner): removing G and passing OS and ZFS pool size as integers to capi-cluster Helm chart

- baa45eabd fix(capi-cluster/hetzner): removing G and passing OS and ZFS pool size as integers to capi-cluster Helm chart

- 946626266 fix(kube-prometheus): drop kubelet /metrics/probes endpoint and extract reusable endpoint-utils

- fb0eab946 fix(kube-prometheus): drop duplicate process_start_time_seconds from kubelet /metrics/probes

- 25cccc899 fix: add blank lines around headings in release notes to pass markdownlint

- 7d5b74b37 fix: yamlint

- b0aa95118 fix: adding crontimeinterval variable to hetzner-robot-failover deployment

- d04ffc6b1 fix(capi-cluster/hetzner): kubeaid-storagectl execution commands

- 46ede289a fix:mardownlint CI and the then the lint errors.

### Configuration Changes
- 6b5e8aced chore(fix): removed v0.14.0 and v0.15.0, since we v0.16.0 is the default now

- 0cf3cf3d7 chore(oncall): force-add network-policies tgz (bypasses .gitignore *.tgz rule)

- ab90f7597 chore(oncall): force-add network-policies tgz (bypasses .gitignore *.tgz rule)

### Other Changes
- 6b91c7404 Improve docs for sonarqube migration and specify pgsql image for sonarqube cnpg template

- e2519bf83 Add blackbox-exporter monitoring mixin

- fcba366f9 Fixed the docker down alert expression

- 0937166ef add relate pod monitor

- 4a7b99d58 Added an alert when an NFS mount is not reachable

- d485709f9 Fix markdownlint flagging release-notes as invalid markdown

- 6468fface docs:add documentation for harbor proxy-cache kyverno policy with local testing instructions

- 95077f54b bump kubeaid-agent version to 0.0.3

- 8c470663a Add opsbridge

- a78111cab Added support for traefik 4XX code alerts

- b9beaee4b (chore): improve kubeaid-addons helm chart - update readme, values and standardize names

- ae14a1943 gfetch only the tags release after v1.5.0

- 3ec247a38 kube-prometheus: expand mixins doc with step-by-step guide for adding new mixins

- 9c86afba9 Add TTL for daily and weekly velero backup as per Supporting Control 8.13 — ISO 27001:2022. Daily retained for 30 Days and Weekly for 90 Days. Few markdownlint fix

- e3d594f05 removed old obsolete files

- 5572853e7 kube-prometheus: fix addmixin crash when prometheusRules exists but has no groups

- baa8f8d7f kube-prometheus: replace kops e2e fixtures with kubeadm for v0.13.0

- bff6de79b kube-prometheus: add --all flag to update-mixin.sh

- 04bc9eac9 kube-prometheus: simplify update-mixin.sh and setup-version.sh

- 54c30a2f1 kube-prometheus: replace add-version.sh and update.sh with setup-version.sh and update-mixin.sh

- 4f53b5434 kube-prometheus: add v0.17.0 vendor libraries

- 6c58b9e75 kube-prometheus: add v0.17.0 support with compatibility table and AKS e2e fixtures

- 790c96fae Added support for aks validation in kube-prometheus

- 081458c29 e2e: fix failing tests

- 2c3a780a5 docs: split README into structured docs/

- 24447836b ci: run jsonnet unit tests against all library versions

- cd0a5e8cd e2e: reorganize fixtures by kube-prometheus version

- 1bcd6a047 tests: add lint, unit tests and import e2e fixtures

- c04222f30 build.sh: clean up flags, improve output and add --commit

- 83bebce0f kube-prometheus: add default vars and validation library

- ecb0c1be8 Update puppet blackbox probe path to /status/v1/services

- f6f0e6867 (chore): migrate oncall netpols to kubeaid-addons

- c9c14a201 Fix a typo in ccm-hetzner values file

- b318759d7 (chore): migrate oncall netpols to kubeaid-addons

- 882fa70a8 (chore): add kubeaid-addons helm chart and netpols subchart and populate it will oncall netpols

- 2eb5cb363 docs: Guide for migrating the SonarQube Zolando to CNPG

- e790f5fff Added default kubeprometheus version which can be overridden by cluster vars jsonnet

- 191c8a989 Fix: current limit is 1 so when we start troubleshooting the job is no longer there

- 4ac5f572c (chore): move network-policy config to global: values for subchart access

- 4a823a6e7 (chore): added networkpolicy for oncall application

- 9a1d36780 (chore): add netpol firewall for oncall application

- a2f47c923 Allow external datasources in grafana

- b8b5d025b Disable velero backup monitoring in argocd to avoid huge diffs


## KubeAid Release Version 25.0.0

### Major Version Upgrades
- 3afcb918e Updated mariadb-operator from version 25.10.4 to 26.3.0
- 3afcb918e Updated opensearch-operator from version 2.8.4 to 3.0.1
- 3afcb918e Updated velero from version 11.4.0 to 12.0.0

### Minor Version Upgrades
- 3afcb918e Updated aws-ebs-csi-driver from version 2.56.1 to 2.57.1
- 3afcb918e Updated cert-manager from version v1.19.4 to v1.20.0
- 3afcb918e Updated gatekeeper from version 3.21.1 to 3.22.0
- 3afcb918e Updated gitlab-runner from version 0.86.0 to 0.87.0
- 3afcb918e Updated ingress-nginx from version 4.14.3 to 4.15.1
- 3afcb918e Updated opentelemetry-operator from version 0.106.0 to 0.108.0
- 3afcb918e Updated opentelemetry-collector from version 0.146.1 to 0.147.1
- 3afcb918e Updated peertube from version 1.6.2 to 1.7.1
- 3afcb918e Updated redis-operator from version 0.23.0 to 0.24.0
- 3afcb918e Updated seaweedfs from version 4.15.0 to 4.17.0
- 3afcb918e Updated step-issuer from version 1.9.11 to 1.10.1
- 3afcb918e Updated step-certificates from version 1.29.0 to 1.30.0
- 3afcb918e Updated trust-manager from version v0.21.1 to v0.22.0

### Patch Version Upgrades
- 3afcb918e Updated argo-cd from version 9.4.9 to 9.4.15
- 3afcb918e Updated argocd-image-updater from version 1.1.1 to 1.1.3
- 3afcb918e Updated aws-efs-csi-driver from version 3.4.0 to 3.4.1
- 3afcb918e Updated ccm-hetzner from version 2.0.4 to 2.0.5
- 3afcb918e Updated erpnext from version 8.0.31 to 8.0.36
- 3afcb918e Updated harbor from version 1.18.2 to 1.18.3
- 3afcb918e Updated keycloakx from version 7.1.8 to 7.1.9
- 3afcb918e Updated mattermost-team-edition from version 6.6.93 to 6.6.94
- 3afcb918e Updated opencost from version 2.5.10 to 2.5.12
- 3afcb918e Updated sealed-secrets from version 2.18.3 to 2.18.4
- 3afcb918e Updated autocert from version 1.20.5 to 1.20.6
- 3afcb918e Updated teleport-cluster from version 18.7.2 to 18.7.3
- 3afcb918e Updated teleport-kube-agent from version 18.7.2 to 18.7.3
- 3afcb918e Updated traefik from version 39.0.5 to 39.0.6
- 3afcb918e Updated yetibot from version 1.0.120 to 1.0.173

### Features
- 804b29269 feat: add registry secret for label images

### Other Changes
- eb543c715 loki version bump
- 912b9f612 Fix: mailcow-backup container has a short execution time (~3 mins), which trips the generic 'monitor::system::docker::status' alert
- fc573a5ce Add support for setting resources to mongodb
- 0671a266f Improve restore and backup logic for CNPG

## KubeAid Release Version 24.4.0

### New Charts Added

- e45166d19 chore(new): Added new helm chart kubescape-operator 1.30.5

### Minor Version Upgrades

- cd83704fa Updated cluster-api-operator from version 0.25.0 to 0.26.0
- cd83704fa Updated cluster-autoscaler from version 9.55.1 to 9.56.0
- cd83704fa Updated fluent-bit from version 0.55.0 to 0.56.0
- cd83704fa Updated hcloud-csi from version 2.19.1 to 2.20.0
- cd83704fa Updated kubernetes-operator from version 0.1.15 to 0.2.2
- cd83704fa Updated seaweedfs from version 4.0.413 to 4.15.0
- cd83704fa Updated strimzi-kafka-operator from version 0.50.1 to 0.51.0

### Patch Version Upgrades

- cd83704fa Updated argo-cd from version 9.4.4 to 9.4.9
- cd83704fa Updated azuredisk-csi-driver from version 1.34.1 to 1.34.2
- cd83704fa Updated erpnext from version 8.0.24 to 8.0.31
- cd83704fa Updated graylog from version 3.0.13 to 3.0.15
- cd83704fa Updated lemmy from version 0.6.10 to 0.6.11
- cd83704fa Updated mattermost-team-edition from version 6.6.92 to 6.6.93
- cd83704fa Updated opencost from version 2.5.9 to 2.5.10
- cd83704fa Updated opensearch-operator from version 2.8.1 to 2.8.4
- cd83704fa Updated opentelemetry-collector from version 0.146.0 to 0.146.1
- cd83704fa Updated reloader from version 2.2.8 to 2.2.9
- cd83704fa Updated rook-ceph from version v1.19.1 to v1.19.2
- cd83704fa Updated rook-ceph-cluster from version v1.19.1 to v1.19.2
- cd83704fa Updated sealed-secrets from version 2.18.1 to 2.18.3
- cd83704fa Updated teleport-cluster from version 18.7.0 to 18.7.2
- cd83704fa Updated teleport-kube-agent from version 18.7.0 to 18.7.2
- cd83704fa Updated traefik from version 39.0.2 to 39.0.5

### Features

- 30d83362c feat: add CNPG support for sonarqube PostgreSQL
- b1c026ce6 feat: set custom openvox worker count per repo basis
- 7f375cd5b feat: add readiness probe, service, and service monitor for gfetch
- 359e085d6 feat: added support for openvox, branches and tags in gfetch configmap
- d22a78501 feat: adding support for gfetch to sync git repos

### Bug Fixes

- b8453eecc fix health probe paths for dictionary server containers
- 80d0c346e fix dictionary servers to listen on all interfaces
- 3f1dea835 fix find regex to pick up proper tar file
- 44dc2f27d fix capi cluster helm
- 150d4dacd fix: prevent empty map rendering in keycloakx cluster monitoring template
- f5eeeb8c5 fix: release notes and CHANGELOG
- 1f0a2c6bd fix: gfetch remove the old stale branch and support in helm template
- a7e53f109 fix: added local_path support in defaults
- 4a6250bea fix: change the repos type from list to map, so we can merge the repos from multiple values file

### Configuration Changes

- 6308a695c chore(fix): removed the check of vuls-db in the init container, its a small image to download
- 49fbd1391 chore: fixed shellcheck related bugs in opendesk build.sh script
- 85f55b308 chore: uncomment git switch comment
- 04b7b8b0d chore: update gfetch image tag to v1.0.0
- bc01b69cd chore: address the lint issue in kubeaid-addons chart
- b88996547 chore(fix): handle linuxaid tag with a simple regex
- 6bfa1b39d chore: added a sane default for linuxaid url
- cbfe54710 chore: added some sane defaults for gfetch in openvox fix: added required securitycontext and default setting
  for git clone
- b9b13c8f5 chore: removed old g10k implementation
- 06fdd4d55 chore(fix): updated the beta tag
- f2d7bcc62 chore(fix): moved branches into global section
- 75874947a chore(fix): dont run as root, rather as gfetch user
- 50b46ed34 chore(fix): code pvc claim name

### Other Changes

- d7007e949 Allow disabling cnpg barman backups
- ec0efd161 use latest kubectl image for velero
- 0b6b8cbcc rewrite vuls-dictionary README for clarity
- 21c886b38 remove legacy CVE dictionary, PostgreSQL, and dict-server
- ed0f6665c add vuls2 support with db caching, init containers, and size validation
- a80be77d2 scope NVD CVE fetch to 2022–current year on a 15-day schedule
- 6aadbf076 drop mitre, jvn, and fortinet from CVE fetch sources
- 9dca52177 add vuls-exporter sidecar with mTLS support to vuls-server
- b9ac2ecac remove CPU limits from batch jobs and harden CronJob defaults
- a121b7246 add dedicated cve.resources to prevent OOMKilled on NVD fetch
- 667ad1aa7 fire CVE seed hook on upgrades to prevent CrashLoopBackOff
- f07e2fb20 switch vulsServer results PVC default to ReadWriteOnce
- 33aee5bfd migrate vuls-dictionary from SQLite to PostgreSQL (CNPG)
- 4ca0bb7dc rename dict deployment and service to -dict-server for consistent naming
- a616f15b5 stagger oval cronjob schedules to spread load
- a3a85f885 use empty storageClass default to let clusters pick their own
- 3572f76ac refactor oval cronjobs: single container per distro, trim EOL versions
- b366dc714 add vuls-server to vuls-dictionary helm chart
- da0d70235 add tests for recent hpaMaxedOut changes
- dd8d734b8 Update hpa maxed out expression to reduce false alert when keda is used
- 627bb8e89 add rook-ceph dependency in rook-ceph charts
- e1f979e78 Update Openobserve Readme - Add external link on mem management
- 108e48b70 add kyverno policy for secret duplication
- 2187f759e Add a cronjob to Enable MariaDB logical backup for Matomo
- 37020652a update opendesk build script to use master_password
- 671b1fbd6 Doc: Grafana OnCall talks to grafana.com at startup to download UI plugin - we need make it work
  for air-gapped clusters
- cb92ebf5b add service window handling guide
- 6ab6a5c21 (chore): use configmap to provide the init contianer with the script
- 39439f75d Add missing vales.yaml for netbird operator
- 38e3e52a5 (chore): create kubeaid-addons chart and add cnpg-pgsql netpol as a common template
- 313964677 Added procedure for k8s node rename using CAPI
- 1386857e4 add update master branch, check for new tag in VERSION file in release script and update docs accordingly

## KubeAid Release Version 24.3.0

### Minor Version Upgrades

- 198444315 Updated fluent-bit from version 0.55.0 to 0.56.0
- 198444315 Updated hcloud-csi from version 2.19.1 to 2.20.0
- 198444315 Updated kubernetes-operator from version 0.1.15 to 0.2.2

### Patch Version Upgrades

- 198444315 Updated argo-cd from version 9.4.4 to 9.4.6
- 198444315 Updated erpnext from version 8.0.24 to 8.0.28
- 198444315 Updated mattermost-team-edition from version 6.6.92 to 6.6.93
- 198444315 Updated opensearch-operator from version 2.8.1 to 2.8.2
- 198444315 Updated opentelemetry-collector from version 0.146.0 to 0.146.1
- 198444315 Updated rook-ceph from version v1.19.1 to v1.19.2
- 198444315 Updated rook-ceph-cluster from version v1.19.1 to v1.19.2
- 198444315 Updated sealed-secrets from version 2.18.1 to 2.18.3
- 198444315 Updated teleport-cluster from version 18.7.0 to 18.7.1
- 198444315 Updated teleport-kube-agent from version 18.7.0 to 18.7.1

### Bug Fixes

- 249599fdd fix(localpv-provisioner): Make OpenEBS dynamic LocalPV provisioner StorageClass non-default

### Other Changes

- 2b370b663 Update argocd-helm-charts/sealed-secrets/README.md
- 732b2cc06 (chore): add a doc on how customers can enable Grafana OnCall to not download UI plugin for air-gapped clusters
- e3e7637ea Add values file
- d9327c7ef bump: kubeaid agent tag to v0.0.2
- 3771bfb5c reduce ccm-hetzner wrapper values file to only values that we are overriding

## KubeAid Release Version 24.2.0

### Minor Version Upgrades

- 5e2ff9ecd Updated aws-ebs-csi-driver from version 2.55.1 to 2.56.1
- 5e2ff9ecd Updated gitlab-runner from version 0.85.0 to 0.86.0
- 5e2ff9ecd Updated opentelemetry-operator from version 0.105.1 to 0.106.0
- 5e2ff9ecd Updated opentelemetry-collector from version 0.145.0 to 0.146.0
- 5e2ff9ecd Updated prometheus-adapter from version 5.2.1 to 5.3.0
- 5e2ff9ecd Updated trust-manager from version v0.20.3 to v0.21.1
- 5e2ff9ecd Updated velero from version 11.3.2 to 11.4.0

### Patch Version Upgrades

- 5e2ff9ecd Updated argo-cd from version 9.4.3 to 9.4.4
- 5e2ff9ecd Updated hcloud-cloud-controller-manager from version 1.30.0 to 1.30.1
- 5e2ff9ecd Updated cert-manager from version v1.19.3 to v1.19.4
- 5e2ff9ecd Updated graylog from version 3.0.12 to 3.0.13
- 5e2ff9ecd Updated mattermost-team-edition from version 6.6.91 to 6.6.92
- 5e2ff9ecd Updated opencost from version 2.5.8 to 2.5.9
- 5e2ff9ecd Updated tigera-operator from version v3.31.3 to v3.31.4
- 5e2ff9ecd Updated traefik from version 39.0.1 to 39.0.2
- a60a6f9ef chore(patch update): Updated ccm-hetzner from version 2.0.1 to 2.0.4

### Features

- 6b79d349c feat(lemmy): Add secret injection via ArgoCD PostSync Job
- 53a007b16 feat(funkwhale): Presync job to remove plain text secrets
- c46c90e0e feat(castopod): Add PVC template with storageClass support
- 715c2d070 feat(castopod): Add Castopod chart with MariaDB and Redis operator support
- 5fe872121 feat(keycloakx): enable pod monitoring by default if backups are enabled
- 1ebcf87df feat: Add comprehensive CNPG backup monitoring and alerting

### Other Changes

- 14ebb0d54 add how to buy hetzner servers guide
- 51a70bd78 lint fix
- 51062bff3 convert ccm-hetzner helm chart to wrapper style
- c140ffd53 update: add kubeaid agent service account with access to secrets in argocd namespace to be able to read secrets and configmap for s sshPrivateKey and hostkeys

## KubeAid Release Version 24.1.1

### Features

- c7b727b6a feat(erpnext): add podMetadata support to MariaDB template for velero backup annotations

### Other Changes

- 39f963fb4 update release.md with edgecase of new release without helm update
- 9d12ce359 Fix kyverno chart breaking the helm template

## KubeAid Release Version 24.1.0

### Bug Fixes

- edfe138b8 fix: alert expression fixed to look only tag and fixed the prom reporter to read all the environment
- de260b819 fix: add secret references for hostkey and sshprivatekey for kubeaid agent
- 75dd30d6a fix broken helm render

### Configuration Changes

- b00ff82dc chore: update k8s act runner image version to dind-0.3.0
- dded72f0a chore: update netbird image version to latest
- dd045bf9e chore(doc): updated git commit msg for changelog update

### Other Changes

- 9505fc107 add ports config back to traefik
- db185449f add backup and restore section in opendesk readme
- ee315bcbf update build.sh to render specific applicationa and updated opendesk doc
- 3c29b508d update script to use latest version
- 22d440a87 enable Jibri and override JVB STUN servers
- c46cff50d add v1.11.4
- da52b66ff Increase default memory req and limit for argocd controller
- 931666bc7 Add CONTRIBUTING.md community guidelines

## KubeAid Release Version 24.0.1

### Bug Fixes

- 67d95252d fix: lets take tag from positional args, if none given, pick from the VERSION file

### Other Changes

- 1e9260f30 remove deprecated traefik values

## KubeAid Release Version 24.0.0

### New Charts Added

- ecc532894 chore(new): Added new helm chart garage 0.2.1
- 81d5d6027 chore(new): Added new helm chart calcom 0.8.6

### Features

- a2905d029 feat: add support for HPA maxed out alerts and update prometheus rule filtering
- 2fc829267 feat(capi-cluster/hetzner): allow disabling public IPs for HCloud instances
- 6652e112b feat: added garage helm chart manually from a git clone
- edd6c8f96 feat: add ingress-only cilium netpols for ciso-assistant frontend and backend
- 9f657aa9a feat: added release doc

### Bug Fixes

- 5263a98d0 fix in the hardcoded namespace
- c84ab227f fix: typo in doc and renamed the readme files
- bc7f0acb7 fix(ci): add credentials for pulling private ci image
- 92a54328b fix(capi-cluster/hetzner): applying constant-hostnames annotation to the Cluster resource
- 77a96ab15 fix the logs/errors of the pod

### Configuration Changes

- ffb9ddd25 chore: add kubeaid agent helm chart

### Other Changes

- 8405e64b4 upgrade traefik chart and fix update script
- 3d8507cef remove traefik and fix argocd from helm cache
- b3ae470c9 Upgrade helm charts
- b098899e1 add docs for mac os release
- 3aa581ed1 add doc for odoo user password reset
- 822aaa882 Upgraded postgres logical backup to latest in Odoo
- 7e86090d2 add if else block to the fileStore for mattermost
- 5657137bc Update procedure to restore cloudnative DB
- ae947a8b0 add documentation for Keycloak webhook event integration
- aa16d067c Tested and Updated mastodon, pixelfed, peertube pgsql cronjob template
- e40bf3152 Added s3 config secret management tips in seaweedfs docs
- 6b5cc48c8 Remove pinned version of autoscaler
- 051a6a6dc docs: Add comprehensive KubeAid cluster design guide
- 3fc8869b8 Revert "fix the logs/errors of the pod"
- ce1d3e7fc remove: redundant toServices rule for Kubernetes API
- 70287ea43 Fix HPA template to use autoscaling/v2 API instead of deprecated v2beta1
- 8184cde87 Adding Cal.com Helm Chart

## KubeAid Release Version 23.0.0

### New Charts Added

- 07c0076c9 chore(new): Added new helm chart castopod 1.12.10
- 7aa0b82db chore(new): Added new helm chart lemmy 0.6.10

### Major Version Upgrades

- 2ffbe15ad Updated snapshot-controller from version 4.2.0 to 5.0.1

### Minor Version Upgrades

- 2ffbe15ad Updated opentelemetry-collector from version 0.142.2 to 0.143.0
- 2ffbe15ad Updated redis-operator from version 0.22.2 to 0.23.0
- 2ffbe15ad Updated strimzi-kafka-operator from version 0.49.1 to 0.50.0
- 2ffbe15ad Updated traefik-forward-auth from version <empty string> to 0.3.10

### Patch Version Upgrades

- 2ffbe15ad Updated mariadb-operator from version 25.10.3 to 25.10.4
- 2ffbe15ad Updated mattermost-team-edition from version 6.6.89 to 6.6.90
- 2ffbe15ad Updated opencost from version 2.5.1 to 2.5.3
- 2ffbe15ad Updated rook-ceph-cluster from version v1.18.8 to v1.18.9
- 2ffbe15ad Updated seaweedfs from version 4.0.405 to 4.0.407
- 2ffbe15ad Updated teleport-kube-agent from version 18.6.2 to 18.6.3
- 2ffbe15ad Updated traefik from version 38.0.1 to 38.0.2

### Features

- ae840535f feat(friendica): Add Friendica helm chart v1.0.0 with latest image
- ccc1439c3 feat: add opendesk version 1.11.2
- 1e4e48ccb feat: Add Lemmy helm chart with CNPG support
- 9bf1626b7 feat: Add Funkwhale helm chart with CNPG and Redis operator support
- 9d1f63d49 feat:- Add alerts for slurmjob, slurm node failure and pending jobs for long time

### Bug Fixes

- 7eebee3bd fix: handled more edge cases in kubeaid helm chart script
- a8414980b fix links for backup and recovery docs
- b831e921f fix: opendesk build script and ignore opendesk helmfiles yamllint
- 13aa5cbff fix(odoo): disable bundled postgresql subchart to prevent unwanted StatefulSet
- 818e06d43 fixed readme links and addressed comments
- fd83b372c fix lint

### Configuration Changes

- ee2d1630d chore: update global group interval for alertmanager alerts
- 4f627942d chore: add o2 troubleshooting guide
- de464eee7 chore: add flexible configuration of queue config for prometheus

### Other Changes

- f3d261369 doc: fix kube config secret generation in gitea/gitlab runner
- 4a3bbcd3c Removed the grafana ingressroute since we will now use ingress directly and updated the grafana root_url
- 0170069ee Upgraded odoo logical backup image
- f5e75d0d6 added the postgresql-logical-backup for mastodon , pixelfed , peertube , erpnext
- 13bb2c6d0 docs(odoo): Add Recovery/Troubleshooting section to Readme
- 1a836bcff doc: remove extra space between ordered list item in docs/development/ci-cd-setup.md
- 82fbfa4bb update kube prometheus doc with link to example yaml for enabling admin api for prometheus
- 0841e1bcb trivial grammatical fix
- b041a8cba Addressed comments for why kubeaid section
- ae6106e66 Added air gapped writeup
- 61998dd48 renamed operations tips file
- 9cd6140fe Add prometheus config
- 8c14301bb Added helm umbrella patterns
- 49f6b4d11 Add gitops drift detection
- d7edbb8d4 update technical features doc addressing comments
- c03522df3 Added mermaid diagram for kubeaid
- 03240878a Updated refs to Obmondo, camelCase for KubeAid, restructure docs
- 0f5e8b811 Removed redundant docs and blog posts
- 60bdd2b03 Updated package URLs, refs to files, moved aws private link setup to ops
- 6ba14b56b Fix renewal period for barman self signed certs
- be4018c4e Add ed25519 vs rsa key note
- fb578745b Fix mermaid diag, add what commands exit for kubeaid
- 1a9607701 Add tip for saving general yaml file
- ae017da51 Install with tar gz and update installation script with ref to new naming convention
- 0c1aa334a Update installation script with ref to new naming convention
- ae97afa75 Adjust Odoo pgsql logical backup template for the newer image
- a9779af06 Changed cleanup file name to basic-operations
- 9e330b73b Worked upon changes requested - prerequisites doc
- 1f2e5acc9 Worked upon changes requested - preconfiguration doc
- 37cdc1ea8 Worked upon changes requested - installation doc
- cbd6fec12 Worked on changes requested
- 00734ca37 Added mermaid diag for what gets deleted with the cluster delete commands
- 542bff199 Added mermaid diag for repo structure overview
- aee150af8 Added mermaid diag for post config dir structure
- b70b32d61 Added mermaid diag for bootstrap architecture
- 003c02b1b Added mermaid diag for kubeaid features
- f4e9db764 Added explanation as notes in cluster deletion
- 1130e463f Updated the pre-requisite section with deployment architecture and sys requirements
- 4a91f5937 Added ssh key generation instructions, link to appropriate URL
- 84cbfcaf1 Restructure docs getting started and provider-agnostic docs
- 9e9fe3567 Updated refs according to review comments
- 7ab0946e6 Added installation instructions for all hosting providers
- d7d9e9c13 Added pre-requisites doc

## KubeAid Release Version 22.0.0

### Major Version Upgrades

- 7668fab2c Updated traefik from version 37.4.0 to 38.0.1

### Minor Version Upgrades

- 7668fab2c Updated argo-cd from version 9.1.6 to 9.2.4
- 7668fab2c Updated aws-ebs-csi-driver from version 2.53.0 to 2.54.1
- 7668fab2c Updated aws-efs-csi-driver from version 3.2.6 to 3.3.0
- 7668fab2c Updated hcloud-cloud-controller-manager from version 1.28.0 to 1.29.0
- 7668fab2c Updated cloudnative-pg from version 0.26.1 to 0.27.0
- 7668fab2c Updated cluster-autoscaler from version 9.53.0 to 9.54.0
- 7668fab2c Updated gitlab-runner from version 0.83.3 to 0.84.1
- 7668fab2c Updated ingress-nginx from version 4.12.2 to 4.14.1
- 7668fab2c Updated metal3 from version 0.12.9 to 0.13.0
- 7668fab2c Updated opencost from version 2.4.1 to 2.5.1
- 7668fab2c Updated opensearch from version 3.3.2 to 3.4.0
- 7668fab2c Updated opensearch-dashboards from version 3.3.0 to 3.4.0
- 7668fab2c Updated opentelemetry-operator from version 0.99.2 to 0.102.0
- 7668fab2c Updated opentelemetry-collector from version 0.140.1 to 0.142.2
- 7668fab2c Updated postgres-operator from version 1.14.0 to 1.15.1
- 7668fab2c Updated sealed-secrets from version 2.17.9 to 2.18.0
- 7668fab2c Updated sonarqube from version 2025.5.0 to 2025.6.1
- 7668fab2c Updated teleport-cluster from version 18.5.0 to 18.6.2
- 7668fab2c Updated teleport-kube-agent from version 18.5.0 to 18.6.2
- 7668fab2c Updated velero from version 11.2.0 to 11.3.2

### Patch Version Upgrades

- 7668fab2c Updated argocd-image-updater from version 1.0.1 to 1.0.4
- 7668fab2c Updated cloud-provider-azure from version 1.34.2 to 1.34.3
- 7668fab2c Updated cert-manager from version v1.19.1 to v1.19.2
- 7668fab2c Updated cilium from version 1.18.4 to 1.18.5
- 7668fab2c Updated erpnext from version 8.0.0 to 8.0.13
- 7668fab2c Updated fluent-bit from version 0.54.0 to 0.54.1
- 7668fab2c Updated graylog from version 3.0.8 to 3.0.10
- 7668fab2c Updated harbor from version 1.18.0 to 1.18.1
- 7668fab2c Updated keda from version 2.18.1 to 2.18.3
- 7668fab2c Updated mariadb-operator from version 25.10.2 to 25.10.3
- 7668fab2c Updated mattermost-team-edition from version 6.6.88 to 6.6.89
- 7668fab2c Updated reloader from version 2.2.5 to 2.2.7
- 7668fab2c Updated rook-ceph from version v1.18.4 to v1.18.8
- 7668fab2c Updated seaweedfs from version 4.0.401 to 4.0.405
- 7668fab2c Updated trust-manager from version v0.20.2 to v0.20.3
- 7668fab2c Updated tigera-operator from version v3.31.2 to v3.31.3

### Features

- db517617d feat: add sealed-secrets support with cpng backup for openobserve
- a0cc8dae3 feat: Update Odoo chart defaults for Odoo 19
- 6f50ab527 feat: add product and certname labels to all alerts
- 6afd6abbe feat(cnpg): adding the plugin-barman-cloud subchart
- f3f1a2cbf feat: add Kyverno policies for Harbor proxy cache management
- 2aeea136b feat(pixelfed): add KubeAid integration templates and default values
- 13e0bfc81 feat(pixelfed): add Pixelfed helm chart with patched upstream v0.23.0

### Bug Fixes

- 7f14afc30 fix: release script can handle individual helm chart addition/updation commits as well and some sanity check
- 3e97956bd fix: yamllint in pixelfed helm chart.yaml
- 0f0c2d495 fix: handle the helm update script to match correct helm chart name in the cache file, grep was missing the end character
- 4c117f8d7 fix: added correct support for new helm chart, update a specific helm chart and update all the helm chart
- a9d30343a fix(rbac): add pods list permission for prometheus-k8s service account
- 49b317c0d fix: removed the extra character that was getting added in the helm cache file
- ffa99f599 fix: handle the duplicate entry in the .helm_version_last_update
- 8677d592f fix: build script to generate proper helmfile template for each opendesk app
- 348ee89b3 fix: lint fix
- acfc1feb9 fix: helm repo update script bugs
- fff49a79a fix: update the logical backup template to accommodate o2 changes
- 156cc7c26 fix: increase the remote write timeout and decrease the max sample rate to reduce load on promtheus
- da5dc6ab0 fix: add specific k8s service discovery with role endpointSlice
- a3d7b47e9 fix: bitnami for openobserve
- d655d862d fix: added all the netbird image tag to 60.8
- 1d580713d fix: updated netbird image tag
- 0937e7cf3 fix(qa/keycloakx): removing requirement of unnecessary azure credentials
- 2b03ab03d fix: update the g10k cron configs to only use g10k and remove dependency from the rsync
- 0f8bfb8ce fix: handle the empty securityContext in openvox
- 43db942dc fix: converge g10k commands under single arg
- 52a561699 fix: update g10k job to run it in /tmp directory and then rsync on the actual path
- 026a4bb02 fix: added fsGroupChangePolicy on puppetserver deployment as well
- a57a01339 fix: the updatestrategy, where it can end up with multiattach error
- d6669112d fix: mount the eyaml on puppetserver
- aa7f87ad2 fix: speed up volume mount on pvc which has more file, like g10k code

### Configuration Changes

- cf01cf32b chore: update helm charts to v21.1.0
- ae53e55f6 chore: add keycloak user guide in netbird guide
- 864d6ac55 chore: update netbird docs with client setup
- 237c5057f chore(lint): yaml .gitea/workflows/helm-update.yaml

### Other Changes

- f32a607b7 Revert "fix(rbac): add pods list permission for prometheus-k8s service account"
- 5eed0ccb5 docs: remove setup guide link and placeholder section as per review
- d0386f9c4 add opendesk coturn helm chart
- 8ec2e23c8 add flag to create and add new chart
- 5807787f4 Doc: Cmd line to test Prometheus rules using promtool
- 9f8c77279 Fix VeleroUnsuccessfulBackup falsely triggering on mondays and at random for 6hrly
- 852966121 docs: add Harbor registry guide content
- bed7feb9d docs: add guides structure and reorganize access token docs
- bf441ce91 Added the alert for slurm node being down
- 6fb32bb72 Added a backup and restore guide for Odoo
- d068fe7a2 Consolidated cloud provider docs under hosting subsections
- ae9028ef9 Fixed encyption value set up in relate helm chart
- 85eff46e4 add restore and backup procedure for relate
- d9851405f Added fileStore support in mattermost helm
- 63c2ba0e5 Added relevant sections under development subsection
- e1249b1b0 Restructured docs in the operations and monitoring sub folders
- 26b02172f Retrigger CI
- ed8814fd5 Fix: Hardcoded mariadb config to make imagePullSecrets optional for private registry
- 2d3983a1b docs: update README as per review comments
- d1342e3f7 docs: update README
- ef339f0ea docs: update README
- 4de528c05 docs: update README
- 0fe244eeb Remove system namespace from prometheus scrape
- c1ee6f88f Updated the autosign script logic
- a23325126 doc(bare-metal): adding pre-requisites for each server
- 7127e8a5b add skip module in deployment https://gitea.obmondo.com/EnableIT/a0hu8x41ng/issues/113:

## KubeAid Release Version 21.0.0

### Major Version Upgrades

- 44217e3b3 Updated argocd-image-updater from version 1.0.1 to 1.0.1
- 44217e3b3 Updated erpnext from version 8.0.0 to 8.0.0
- 44217e3b3 Updated matomo from version 11.0.0 to 11.0.0

### Minor Version Upgrades

- 44217e3b3 Updated argo-cd from version 9.1.6 to 9.1.6
- 44217e3b3 Updated aws-ebs-csi-driver from version 2.53.0 to 2.53.0
- 44217e3b3 Updated hcloud-cloud-controller-manager from version 1.28.0 to 1.28.0
- 44217e3b3 Updated cluster-autoscaler from version 9.53.0 to 9.53.0
- 44217e3b3 Updated crossplane from version 2.1.3 to 2.1.3
- 44217e3b3 Updated gatekeeper from version 3.21.0 to 3.21.0
- 44217e3b3 Updated gitlab-runner from version 0.83.3 to 0.83.3
- 44217e3b3 Updated grafana-operator from version v5.20.0 to v5.20.0
- 44217e3b3 Updated haproxy from version 1.27.0 to 1.27.0
- 44217e3b3 Updated kubernetes-dashboard from version 7.14.0 to 7.14.0
- 44217e3b3 Updated kyverno from version 3.6.1 to 3.6.1
- 44217e3b3 Updated localpv-provisioner from version 4.5.0-develop to 4.5.0-develop
- 44217e3b3 Updated opentelemetry-operator from version 0.99.2 to 0.99.2
- 44217e3b3 Updated opentelemetry-collector from version 0.140.1 to 0.140.1
- 44217e3b3 Updated redis-operator from version 0.22.2 to 0.22.2
- 44217e3b3 Updated snapshot-controller from version 4.2.0 to 4.2.0
- 44217e3b3 Updated step-certificates from version 1.29.0 to 1.29.0
- 44217e3b3 Updated strimzi-kafka-operator from version 0.49.1 to 0.49.1
- 44217e3b3 Updated teleport-cluster from version 18.5.0 to 18.5.0
- 44217e3b3 Updated teleport-kube-agent from version 18.5.0 to 18.5.0
- 44217e3b3 Updated traefik from version 37.4.0 to 37.4.0
- 44217e3b3 Updated velero from version 11.2.0 to 11.2.0
- 44217e3b3 Updated zfs-localpv from version 2.9.0 to 2.9.0

### Patch Version Upgrades

- 44217e3b3 Updated aws-efs-csi-driver from version 3.2.6 to 3.2.6
- 44217e3b3 Updated azuredisk-csi-driver from version 1.33.7 to 1.33.7
- 44217e3b3 Updated cloud-provider-azure from version 1.34.2 to 1.34.2
- 44217e3b3 Updated cilium from version 1.18.4 to 1.18.4
- 44217e3b3 Updated cluster-api-operator from version 0.24.1 to 0.24.1
- 44217e3b3 Updated graylog from version 3.0.8 to 3.0.8
- 44217e3b3 Updated hcloud-csi from version 2.18.3 to 2.18.3
- 44217e3b3 Updated keda from version 2.18.1 to 2.18.1
- 44217e3b3 Updated keycloakx from version 7.1.5 to 7.1.5
- 44217e3b3 Updated loki-stack from version 2.10.3 to 2.10.3
- 44217e3b3 Updated mariadb-operator from version 25.10.2 to 25.10.2
- 44217e3b3 Updated mattermost-team-edition from version 6.6.88 to 6.6.88
- 44217e3b3 Updated metal3 from version 0.12.9 to 0.12.9
- 44217e3b3 Updated kubernetes-operator from version 0.1.15 to 0.1.15
- 44217e3b3 Updated opencost from version 2.4.1 to 2.4.1
- 44217e3b3 Updated opensearch from version 3.3.2 to 3.3.2
- 44217e3b3 Updated reloader from version 2.2.5 to 2.2.5
- 44217e3b3 Updated rook-ceph from version v1.18.4 to v1.18.8
- 44217e3b3 Updated rook-ceph-cluster from version v1.18.8 to v1.18.8
- 44217e3b3 Updated sealed-secrets from version 2.17.9 to 2.17.9
- 44217e3b3 Updated seaweedfs from version 4.0.401 to 4.0.401
- 44217e3b3 Updated step-issuer from version 1.9.11 to 1.9.11
- 44217e3b3 Updated autocert from version 1.20.5 to 1.20.5
- 44217e3b3 Updated tigera-operator from version v3.31.2 to v3.31.2

### Features

- 633f904c2 feat: add changelog and release not via git commit in release script
- 52085f5ab feat: add changelog.md changes via git commit in release script
- eea77b0e1 feat: removed commented lines in the release script
- 1ef621001 feat: script fix
- fc5649134 feat: the helm repo update script is much faster on re-run and removed old function with better handling and go-release can read the commit and add it in release notes as well.
- cf6f9182f feat: added gorelease setup

### Bug Fixes

- f9af16217 fix: changelog and gorelease config and workflow fix: removed release section from gorelease, since we have our own release note feat: added CI to run on schedule on Sunday
- 2be7ad6d9 fix(cert-manager): remove cached readme.md file
- 346d91596 fix: add the version file in git, so it can be tracked
- 1965b5318 fix: the helm repo update script to get correct version
- b5b74a01f fix: removed unwanted git-push workflow

### Configuration Changes

- bcacb5320 chore(doc): changelog removed, which was added by the script while testing
- 44217e3b3 chore: update helm charts to v21.0.0
- d47555a7e chore(ci): removed some obsolete workflow and fixed some
- 9be977f0c chore: added a echo statement for jsonnetfmt ci check script, to know that it worked fine
- a364b9eef chore: helm-diff, we cant compare with kubeaid-config directly from here
- 0eba80fd0 chore: delete old .gitlab-ci
- acf987300 chore: we never want to uninstall the argocd
- 30c2e6205 chore: deleted generate-puppet-hiera.sh since its not used anymore
- 3b35e8e0c chore: static script for internal usecase

## 20.1.2

### Features

- [`4e23594a81ea25d125ac0cd56ebee84f17998b7e`](../../commit/4e23594a81ea25d125ac0cd56ebee84f17998b7e) Add support for adding extra ports
- [`95222a31d6d5814b5603c8e8bff802fd8bed1c36`](../../commit/95222a31d6d5814b5603c8e8bff802fd8bed1c36) feat: Add Mastodon Helm chart
- [`a171cd469544fffe023e880ee7c733cc631a89f1`](../../commit/a171cd469544fffe023e880ee7c733cc631a89f1) feat: g10k puppet/openvox code support added
- [`285bdc712fb6bccc1b002566c1f4eab9d7204ac8`](../../commit/285bdc712fb6bccc1b002566c1f4eab9d7204ac8) feat: g10k hiera support
- [`65da6ad7b2a53b882ed1485561f6d734006da7c4`](../../commit/65da6ad7b2a53b882ed1485561f6d734006da7c4) Add standalone Redis support for Mastodon
- [`3f1c05353346f323b8cc0be1640f41314406d616`](../../commit/3f1c05353346f323b8cc0be1640f41314406d616) implemeted redis-mode
- [`362ed16db29f225673534e218e024c76054c9be6`](../../commit/362ed16db29f225673534e218e024c76054c9be6) mastodon: Consolidate Redis config with mode option
- [`8b006109f8148174aed509d6cd5a28b9d20b071c`](../../commit/8b006109f8148174aed509d6cd5a28b9d20b071c) Support CAPI clusters with different folder and cluster names

### Fixes

- [`174588109c4fcaae893e08720efd132b3dda70ef`](../../commit/174588109c4fcaae893e08720efd132b3dda70ef) Add: out of shared memory case
- [`caa524960d4aa06721dd883a2c8e6895c7028403`](../../commit/caa524960d4aa06721dd883a2c8e6895c7028403) fix(keycloakx): creating ObjectStore and BackupSchedule resources only when backups are enabled
- [`85bece48c8f1ab09a8b18bb7e051046f460bc6a8`](../../commit/85bece48c8f1ab09a8b18bb7e051046f460bc6a8) fix: Hardcoded AWS_ACCESS_KEY_ID  and mount from Kubernetes Secret
- [`dfbea0aaab6541e3499eea4e8a1c021df1c56450`](../../commit/dfbea0aaab6541e3499eea4e8a1c021df1c56450) fix(rook-ceph): remove null cpu limits from resource configurations to comply with Kubernetes standards
- [`d6ef0fc4658164583fe439d3e3cb660d73a8ae76`](../../commit/d6ef0fc4658164583fe439d3e3cb660d73a8ae76) fix: yamllint
- [`497845b9d18fbffe7856b4a9ca987fb15815383c`](../../commit/497845b9d18fbffe7856b4a9ca987fb15815383c) fix: identation issue for code setup in openvox/g10k
- [`84901d64a7b72f39a53e4c7ebe0dd14629380ebe`](../../commit/84901d64a7b72f39a53e4c7ebe0dd14629380ebe) fix: removed the https setup in g10k, since it does not support netrc
- [`5d7708e0b0c22574f9cc1827d34c3a80f306e564`](../../commit/5d7708e0b0c22574f9cc1827d34c3a80f306e564) fix: dont add r10k configmap and secret, if r10k is disabled
- [`633f4bb370bf5f2a78a2cf08dfac519b4ccc07aa`](../../commit/633f4bb370bf5f2a78a2cf08dfac519b4ccc07aa) Remove legacy redisCluster section from Mastodon - not needed here

### Docs

- [`9961e7bcd1fd267a1855109b8eaaa56736fb391e`](../../commit/9961e7bcd1fd267a1855109b8eaaa56736fb391e) feat: add certificate issuer configuration documentation and example templates for cert-manager
- [`b9cc8928a6d891b934c1742efbe9ffcbea670a9d`](../../commit/b9cc8928a6d891b934c1742efbe9ffcbea670a9d) Added docs for rebooting a kubernetes node
- [`86c67bca9f3e6e1547e54c1a7be66ca8ada45852`](../../commit/86c67bca9f3e6e1547e54c1a7be66ca8ada45852) Improved guide of redis-operator helm chart
- [`8c33bf5b15ce0f9b4b90e295abf8f8509325ad7e`](../../commit/8c33bf5b15ce0f9b4b90e295abf8f8509325ad7e) feat: unbound var resolved and improved docs
- [`1198f6e77116767c62d7cd7be0f6c4112ae8e9b0`](../../commit/1198f6e77116767c62d7cd7be0f6c4112ae8e9b0) WIP: improving argocd keycloak docs..
- [`638bb44ebb672e19ea7acd7472779d7258a8aa58`](../../commit/638bb44ebb672e19ea7acd7472779d7258a8aa58) add note  on kubeaid-argocd-apps.sh script usage

## 20.1.1

### Fixes

- [`fa2628f34235afc67392f8b9d0a5ca11462d7a76`](../../commit/fa2628f34235afc67392f8b9d0a5ca11462d7a76) fix(capi-cluster/hetzner): disabling Hetzner network for HCloud servers | upgrading ClusterAPI component versions
- [`60e412b6fe0bc767484cffe95d6dd56d2863b60b`](../../commit/60e412b6fe0bc767484cffe95d6dd56d2863b60b) fix(capi-cluster/hetzner): Cilium installation command in postKubeadm section

## 20.1.0

### Minor Version Upgrades

- Updated traefik from version 37.1.2 to 37.2.0
- Updated tigera-operator from version v3.30.4 to v3.31.0
- Updated prometheus-adapter from version 5.1.0 to 5.2.0
- Updated opentelemetry-collector from version 0.137.0 to 0.138.0
- Updated opentelemetry-operator from version 0.97.1 to 0.98.0
- Updated opencost from version 2.3.2 to 2.4.0
- Updated mariadb-operator from version 25.8.4 to 25.10.1
- Updated argocd-image-updater from version 0.13.0 to 0.14.0

### Patch Version Upgrades

- Updated teleport-kube-agent from version 18.2.7 to 18.2.10
- Updated teleport-cluster from version 18.2.7 to 18.2.10
- Updated seaweedfs from version 4.0.393 to 4.0.399
- Updated rook-ceph-cluster from version v1.18.4 to v1.18.5
- Added rook-ceph from version v1.18.4 to v1.18.4
- Updated opensearch from version 3.3.0 to 3.3.1
- Updated metal3 from version 0.12.7 to 0.12.8
- Updated graylog from version 3.0.1 to 3.0.3
- Updated erpnext from version 7.0.246 to 7.0.247
- Updated cluster-autoscaler from version 9.52.0 to 9.52.1
- Updated cloudnative-pg from version 0.26.0 to 0.26.1
- Updated cilium from version 1.18.2 to 1.18.3
- Updated argo-cd from version 9.0.3 to 9.0.5

### Improvements

- [`813aa6ef`](../../commit/813aa6ef) Add seaweedfs to Kubeaid
- [`fc2defaa`](../../commit/fc2defaa) add support for Adding Cpu and Mem resources for mattermost
- [`b7e9570d`](../../commit/b7e9570d) docs: add instructions for restoring Mattermost DB and updating DB connection string in version 10.11.4
- [`54edbbcd`](../../commit/54edbbcd) add restore scripts for mongodb and postgres logical backups and update readme in cnpg and mongodb operators
- [`ba85c47a`](../../commit/ba85c47a) add persistence in alertmanager https://gitea.obmondo.com/EnableIT/KubeAid/issues/989

## 20.0.0

### Major Version Upgrades

- Updated argo-cd from version 8.6.1 to 9.0.3

### Minor Version Upgrades

- Updated opentelemetry-collector from version 0.136.1 to 0.137.0
- Updated opensearch-dashboards from version 3.2.2 to 3.3.0
- Updated opensearch from version 3.2.1 to 3.3.0
- Updated gitlab-runner from version 0.81.0 to 0.82.0
- Updated cluster-autoscaler from version 9.51.0 to 9.52.0

### Patch Version Upgrades

- Updated velero from version 11.1.0 to 11.1.1
- Updated tigera-operator from version v3.30.3 to v3.30.4
- Updated trust-manager from version v0.20.1 to v0.20.2
- Updated snapshot-controller from version 4.1.0 to 4.1.1
- Added rook-ceph from version v1.18.4 to v1.18.4
- Updated mattermost-team-edition from version 6.6.84 to 6.6.85
- Updated erpnext from version 7.0.244 to 7.0.246
- Updated cert-manager from version v1.19.0 to v1.19.1

### Improvements

- [`6a9c904a`](../../commit/6a9c904a) fixing odoo image
- [`b73121f6`](../../commit/b73121f6) changing ignore to ignore_mountpoint
- [`2a44addd`](../../commit/2a44addd) Updated the disk alert to ignore mountpoints for which we don't want the alert for
- [`936a1f6d`](../../commit/936a1f6d) Add tls support fixed error in logical backup

## 19.1.0

### Minor Version Upgrades

- Updated velero from version 11.0.0 to 11.1.0
- Updated rook-ceph from version v1.17.2 to v1.18.4
- Updated cluster-autoscaler from version 9.50.1 to 9.51.0
- Updated aws-ebs-csi-driver from version 2.50.1 to 2.51.0

### Patch Version Upgrades

- Updated trust-manager from version v0.20.0 to v0.20.1
- Updated opencost from version 2.3.1 to 2.3.2
- Updated erpnext from version 7.0.243 to 7.0.244
- Updated argo-cd from version 8.6.0 to 8.6.1

### Improvements

- [`aeb7c435`](../../commit/aeb7c435) fix: run r10k as a diff pod, if r10k dies, puppet client would fail to connect to puppetserver, since liveness is broken
- [`cc9de2dc`](../../commit/cc9de2dc) adding container image with helm installed
- [`45b06a17`](../../commit/45b06a17) lint fix
- [`f2ab8247`](../../commit/f2ab8247) kept only one monday workflow
- [`f2e15c9d`](../../commit/f2e15c9d) Enable matternelle domain

## 19.0.0

### Major Version Upgrades

- Updated velero from version 10.1.3 to 11.0.0

### Minor Version Upgrades

- Updated strimzi-kafka-operator from version 0.47.0 to 0.48.0
- Updated trust-manager from version v0.19.0 to v0.20.0
- Updated sonarqube from version 2025.4.2 to 2025.5.0
- Updated prometheus-smartctl-exporter from version 0.15.4 to 0.16.0
- Updated opentelemetry-collector from version 0.134.0 to 0.136.1
- Updated opentelemetry-operator from version 0.95.1 to 0.97.1
- Updated opencost from version 2.2.7 to 2.3.1
- Updated keda from version 2.17.2 to 2.18.0
- Updated hcloud-csi from version 2.17.0 to 2.18.0
- Updated haproxy from version 1.24.0 to 1.26.1
- Updated gitea from version 12.3.0 to 12.4.0
- Updated fluent-bit from version 0.53.0 to 0.54.0
- Updated external-dns from version 1.18.0 to 1.19.0
- Updated cluster-api-operator from version 0.23.0 to 0.24.0
- Updated cert-manager from version v1.18.2 to v1.19.0
- Updated hcloud-cloud-controller-manager from version 1.26.0 to 1.27.0
- Updated argocd-image-updater from version 0.12.3 to 0.13.0
- Updated argo-cd from version 8.5.10 to 8.6.0

### Patch Version Upgrades

- Updated traefik from version 37.1.1 to 37.1.2
- Updated teleport-kube-agent from version 18.2.2 to 18.2.7
- Updated teleport-cluster from version 18.2.2 to 18.2.7
- Updated sealed-secrets from version 2.17.1 to 2.17.7
- Updated rook-ceph-cluster from version v1.18.2 to v1.18.4
- Added rook-ceph from version v1.17.2 to v1.17.2
- Updated keycloakx from version 7.1.3 to 7.1.4
- Updated graylog from version 3.0.0 to 3.0.1
- Updated erpnext from version 7.0.234 to 7.0.243
- Updated aws-cloud-controller-manager from version 0.0.9 to 0.0.10
- Updated aws-efs-csi-driver from version 3.2.3 to 3.2.4
- Added puppetserver from version 10.0.0 to 10.0.0

## 18.0.0

### Major Version Upgrades

- Updated graylog from version 2.4.1 to 3.0.0

### Minor Version Upgrades

- Updated opentelemetry-collector from version 0.133.0 to 0.134.0
- Updated metal3 from version 0.11.6 to 0.12.7
- Updated harbor from version 1.17.2 to 1.18.0
- Updated gitlab-runner from version 0.80.1 to 0.81.0
- Updated gitea from version 12.2.0 to 12.3.0
- Updated cloud-provider-azure from version 1.33.3 to 1.34.1
- Updated argo-cd from version 8.3.7 to 8.5.3

### Patch Version Upgrades

- Updated velero from version 10.1.2 to 10.1.3
- Updated teleport-kube-agent from version 18.2.1 to 18.2.2
- Updated teleport-cluster from version 18.2.1 to 18.2.2
- Added rook-ceph from version v1.17.2 to v1.17.2
- Updated opentelemetry-operator from version 0.95.0 to 0.95.1
- Updated mattermost-team-edition from version 6.6.83 to 6.6.84
- Updated mariadb-operator from version 25.8.3 to 25.8.4
- Updated kyverno from version 3.5.1 to 3.5.2
- Updated erpnext from version 7.0.232 to 7.0.234
- Updated cilium from version 1.18.1 to 1.18.2
- Updated aws-efs-csi-driver from version 3.2.2 to 3.2.3

### Improvements

- [`b613073a`](../../commit/b613073a) update readme
- [`bc4dcbaf`](../../commit/bc4dcbaf) feat: added kube-prom v0.16.0 with a release fix
- [`8a45ab17`](../../commit/8a45ab17) Updated the opendesk so its handled the same way as Kube promethues
- [`9f59c891`](../../commit/9f59c891) fix: handle the kube-prom strict v0.13.0 check gracefully using equality operator
- [`eb20d70f`](../../commit/eb20d70f) fix: Add 10-minute delay to domain status alerts
- [`730d01e3`](../../commit/730d01e3) feat: Added support for ruleNamespaceSelector in common template
- [`3078f816`](../../commit/3078f816) Split Grafana dashboards into per-dashboard ConfigMaps https://gitea.obmondo.com/EnableIT/KubeAid/issues/901
- [`263a8584`](../../commit/263a8584) feat: rabbitmq mixin is coming from a diff upstream repo for v0.13.0, so lets handle that accordingly

## 17.2.0

### Minor Version Upgrades

- Updated traefik from version 37.0.0 to 37.1.1
- Updated teleport-kube-agent from version 18.1.6 to 18.2.1
- Updated teleport-cluster from version 18.1.6 to 18.2.1
- Updated opentelemetry-collector from version 0.131.0 to 0.133.0
- Updated opentelemetry-operator from version 0.93.0 to 0.95.0
- Updated graylog from version 2.3.17 to 2.4.1
- Updated fluent-bit from version 0.52.0 to 0.53.0

### Patch Version Upgrades

- Updated velero from version 10.1.0 to 10.1.2
- Updated rook-ceph-cluster from version v1.18.0 to v1.18.2
- Added rook-ceph from version v1.17.2 to v1.17.2
- Updated reloader from version 2.2.2 to 2.2.3
- Updated opensearch-dashboards from version 3.2.1 to 3.2.2
- Updated opencost from version 2.2.4 to 2.2.7
- Updated gitlab-runner from version 0.80.0 to 0.80.1
- Updated gatekeeper from version 3.20.0 to 3.20.1
- Updated erpnext from version 7.0.230 to 7.0.232
- Updated argo-cd from version 8.3.0 to 8.3.7
- Added external-dns from version 1.18.0 to 1.18.0
- Added external-dns from version 1.8.0 to 1.8.0

### Improvements

- [`704be0b5`](../../commit/704be0b5) updating docs acc. to kubeaid cli and removing old procedures
- [`123cd7c9`](../../commit/123cd7c9) Add docs on monitoringPasscode in Sonarqube
- [`0d630359`](../../commit/0d630359) set pgsql to 14 to maintain compatibility
- [`8008b2d8`](../../commit/8008b2d8) chore: add external ip handling for tcp and dup services for netbird setup
- [`8ad0fd1d`](../../commit/8ad0fd1d) chore: add steps for multi platform container images
- [`b77475fb`](../../commit/b77475fb) chore: format the readme to address lint issues
- [`429c53f8`](../../commit/429c53f8) chore: remove deprecated image pull secrets configuration
- [`7420741d`](../../commit/7420741d) chore: update obmondo-k8s-agent app version to v1.1.6
- [`9ef4dfcd`](../../commit/9ef4dfcd) removed awk and used more verbose commands now
- [`91149771`](../../commit/91149771) init
- [`29e3784d`](../../commit/29e3784d) feat: added a default env variable for autosign to get the client cert and private key and updated relevant doc as well
- [`6e91d759`](../../commit/6e91d759) docs: moving user guide for KubeAid CLI here
- [`e9bdc204`](../../commit/e9bdc204) Make TTL for velero weekly schedules configurable
- [`649ed239`](../../commit/649ed239) Added the promethues rule for gitlab runner alert
- [`35add591`](../../commit/35add591) Added the alerts for gitlab runners failing
- [`d435ff36`](../../commit/d435ff36) Updated the readme to explain the variables
- [`b0552b25`](../../commit/b0552b25) Added the examples for the templates
- [`c1a5d045`](../../commit/c1a5d045) Added the templates for secrets required by metal3 for server provisioning
- [`d76f3b09`](../../commit/d76f3b09) fixup! fix: updated puppetserver helm chart, based on custom fixes, which is present in Obmondo git repo, and respective PR has been raised already
- [`c76f751a`](../../commit/c76f751a) chore: removed unwanted postgres chart from puppetserver, since we are using cnpg postgres operator to setup postgres
- [`3ac2fe4c`](../../commit/3ac2fe4c) fix: updated puppetserver helm chart, based on custom fixes, which is present in Obmondo git repo, and respective PR has been raised already
- [`28749b7d`](../../commit/28749b7d) chore: added a comment to NOTE, that upstream puppetserver helm chart is quite behind and PR are not getting merged, so will wait for the upstream guys to do that, for now manual changes from the Obmondo git repos to get going
- [`6da5826f`](../../commit/6da5826f) feat: updated metal3 documentation
- [`73da157a`](../../commit/73da157a) doc: updated readme, on how to create the tlsoption and add puppetca cert, so we can verify the client request coming on to puppetdb
- [`e0668838`](../../commit/e0668838) feat: added support to setup ingressroute without customerid
- [`1caf77ea`](../../commit/1caf77ea) Remove misplaced alert rule from LinuxAid
- [`89f93149`](../../commit/89f93149) feat: set netbird default chart values with examples and setup ingress
- [`9abd4322`](../../commit/9abd4322) add coturn realm support
- [`edd656e0`](../../commit/edd656e0) fix name of coturn pgsql backup
- [`7e9b0de4`](../../commit/7e9b0de4) fix lint
- [`f1cf3134`](../../commit/f1cf3134) Add coturn pgqsl and logical backup Fix minor issues in helm chart
- [`34ea4c01`](../../commit/34ea4c01) Improve readme of netbird and add examples
- [`87de6fd0`](../../commit/87de6fd0) chore(sealed-secrets): having an enabled field in the backup section
- [`2113f858`](../../commit/2113f858) fix(cluster-autoscaler): disabling clusterAPIScaleToZeroSupport by default
- [`11c41d41`](../../commit/11c41d41) Move external-dns helm chart to k8s repo from bitnami
- [`078245e1`](../../commit/078245e1) fix(velero): override daily schedule TTL to prevent snapshot accumulation

## 17.1.0

### Minor Version Upgrades

- Updated redmine from version 33.0.6 to 34.0.0
- Updated rook-ceph-cluster from version v1.17.7 to v1.18.0
- Updated opentelemetry-collector from version 0.130.2 to 0.131.0
- Updated opentelemetry-operator from version 0.84.1 to 0.93.0
- Updated opensearch-dashboards from version 3.1.0 to 3.2.1
- Updated opensearch from version 3.1.0 to 3.2.1
- Updated gitlab-runner from version 0.79.1 to 0.80.0
- Updated gitea from version 12.1.3 to 12.2.0
- Updated fluent-bit from version 0.51.0 to 0.52.0
- Updated cluster-api-operator from version 0.22.0 to 0.23.0
- Updated cloudnative-pg from version 0.25.0 to 0.26.0
- Updated aws-ebs-csi-driver from version 2.47.0 to 2.48.0
- Updated argo-cd from version 8.2.5 to 8.3.0

### Patch Version Upgrades

- Updated tigera-operator from version v3.30.2 to v3.30.3
- Updated teleport-kube-agent from version 18.1.4 to 18.1.6
- Updated teleport-cluster from version 18.1.4 to 18.1.6
- Added rook-ceph from version v1.17.2 to v1.17.2
- Updated reloader from version 2.2.0 to 2.2.2
- Updated rabbitmq-cluster-operator from version 4.4.31 to 4.4.34
- Updated opencost from version 2.2.0 to 2.2.4
- Updated oncall from version 1.16.4 to 1.16.5
- Updated metallb from version 6.4.21 to 6.4.22
- Updated mattermost-team-edition from version 6.6.81 to 6.6.83
- Updated kyverno from version 3.5.0 to 3.5.1
- Updated keycloakx from version 7.1.1 to 7.1.3
- Updated graylog from version 2.3.16 to 2.3.17
- Updated external-dns from version 9.0.2 to 9.0.3
- Updated erpnext from version 7.0.227 to 7.0.230
- Updated cluster-autoscaler from version 9.50.0 to 9.50.1
- Updated cilium from version 1.18.0 to 1.18.1
- Updated azuredisk-csi-driver from version 1.33.2 to 1.33.4
- Updated aws-efs-csi-driver from version 3.2.1 to 3.2.2

### Improvements

- [`3cfe6bc5`](../../commit/3cfe6bc5) Adding sftpgo helm chart default values in KubeAid.
- [`3c3ca94e`](../../commit/3c3ca94e) feat: add support for configuring Prometheus replicas fix: set replicas to 1 to conditionally disable PodDisruptionBudget creation
- [`524e9c99`](../../commit/524e9c99) doc: updated readme with correct steps and added an example values file as well
- [`5132d839`](../../commit/5132d839) fix: max duration of the cert issued via step-issuer
- [`dab5ff28`](../../commit/dab5ff28) fix: removed default cluster-issuer, since it can be any other cluster issuer
- [`9d5cd235`](../../commit/9d5cd235) fix: changed the trust.namespace for trust manager
- [`015f071a`](../../commit/015f071a) fix: removed namespace from the step-ca-bundle, since that is not supported by the crd
- [`cbe6c066`](../../commit/cbe6c066) fix: yaml structure for step-ca values file, so it takes correct input
- [`cac8d8dc`](../../commit/cac8d8dc) fix: removed extra chart, which got added in the kubeaid, and its already present in the kubeaid
- [`df2cbf13`](../../commit/df2cbf13) fix: url for stepclusterissuer and get namespace from release.name in step-ca, so one can deploy in a diff namespace
- [`28c82829`](../../commit/28c82829) fix: updated act_runner image to current latest to 0.2.12 again in the kubeaid values file
- [`7625cabf`](../../commit/7625cabf) fix: updated act_runner image to current latest to 0.2.12
- [`9e1222ea`](../../commit/9e1222ea) feat: Added Guide for Odoo
- [`dc82208a`](../../commit/dc82208a) chore(netbird-dashboard): bump version to v2.17.0
- [`8e7c4913`](../../commit/8e7c4913) fix: shell check fix for git branch command in the helm-repo update
- [`642ec92e`](../../commit/642ec92e) fix: readme.yaml should have been readme.md
- [`e2ee70f1`](../../commit/e2ee70f1) feat: added some sane default for autocert, in step-ca doc: Updated readme with some instruction to setup the step-ca feat: added support for bundle and stepclusterissuer from values file feat: added a posthook to create cert with 90 days expiry fix: enabled secret target for trust manager, since cert-manager can inject the root ca in the pod, and it can read only secret
- [`c6ecc167`](../../commit/c6ecc167) feat: added autocert helm chart
- [`150fa8ea`](../../commit/150fa8ea) feat: enabled autocert helm chart and added a WIP readme
- [`df4c5aa3`](../../commit/df4c5aa3) feat: added bundle object for default step-ca setup, and didnt templatized it yet
- [`67329969`](../../commit/67329969) feat: added trust-manager helm chart as dependency, since its required when one is doing a step-ca setup on their cluster
- [`544bf24c`](../../commit/544bf24c) feat: added step-ca readme, and support for step-ca in cert-manager
- [`c9878e8f`](../../commit/c9878e8f) chore(netbird): add installation tips to replicate the same configs
- [`80802c78`](../../commit/80802c78) chore(netbird): add installation tips to replicate the same configs
- [`6a15f6d7`](../../commit/6a15f6d7) adding redirect-to-www middleware in Odoo
- [`b09fedda`](../../commit/b09fedda) adding sftpgo helm chart to kubeaid
- [`93925b76`](../../commit/93925b76) feat: added step-certificates helm chart
- [`9f94ab63`](../../commit/9f94ab63) fix: helm update script when there is more then 1 dependencies and added stepca-certificates in the chart.yaml for step-ca helm chart
- [`1526cb17`](../../commit/1526cb17) Allow adding labels to keycloak zalando postgres db

## 17.0.0

### Major Version Upgrades

- Updated whoami from version 5.3.0 to 6.0.0
- Updated traefik from version 36.3.0 to 37.0.0
- Updated prometheus-adapter from version 4.14.1 to 5.1.0
- Updated mariadb-operator from version 0.38.1 to 25.8.3
- Updated external-dns from version 8.9.2 to 9.0.2
- Updated crossplane from version 1.20.0 to 2.0.2

### Minor Version Upgrades

- Updated velero from version 10.0.9 to 10.1.0
- Updated teleport-kube-agent from version 18.0.0 to 18.1.4
- Updated teleport-cluster from version 18.0.0 to 18.1.4
- Updated strimzi-kafka-operator from version 0.46.1 to 0.47.0
- Updated sonarqube from version 2025.3.1 to 2025.4.2
- Updated reloader from version 2.1.5 to 2.2.0
- Updated opentelemetry-collector from version 0.127.3 to 0.130.2
- Updated opencost from version 2.1.6 to 2.2.0
- Updated metrics-server from version 3.12.2 to 3.13.0
- Updated kyverno from version 3.4.4 to 3.5.0
- Updated keycloakx from version 7.0.1 to 7.1.1
- Updated hcloud-csi from version 2.16.0 to 2.17.0
- Updated gitlab-runner from version 0.78.1 to 0.79.1
- Updated gatekeeper from version 3.19.2 to 3.20.0
- Updated fluent-bit from version 0.50.0 to 0.51.0
- Updated cluster-autoscaler from version 9.48.0 to 9.50.0
- Updated cluster-api-operator from version 0.21.0 to 0.22.0
- Updated cloudnative-pg from version 0.24.0 to 0.25.0
- Updated cilium from version 1.17.5 to 1.18.0
- Updated cerebro from version 2.1.0 to 2.2.0
- Updated aws-ebs-csi-driver from version 2.45.1 to 2.47.0
- Updated argo-cd from version 8.1.3 to 8.2.5

### Patch Version Upgrades

- Updated prometheus-smartctl-exporter from version 0.15.3 to 0.15.4
- Updated rook-ceph-cluster from version v1.17.6 to v1.17.7
- Added rook-ceph from version v1.17.2 to v1.17.2
- Updated redmine from version 33.0.2 to 33.0.6
- Updated rabbitmq-cluster-operator from version 4.4.25 to 4.4.31
- Added opentelemetry-operator from version 0.84.1 to 0.84.1
- Updated oncall from version 1.16.1 to 1.16.4
- Updated odoo from version 28.2.7 to 28.2.10
- Updated kubernetes-operator from version 0.1.10 to 0.1.13
- Updated metallb from version 6.4.19 to 6.4.21
- Updated mattermost-team-edition from version 6.6.80 to 6.6.81
- Updated mattermost-operator from version 1.0.3 to 1.0.4
- Updated harbor from version 1.17.1 to 1.17.2
- Updated graylog from version 2.3.15 to 2.3.16
- Updated gitea from version 12.1.1 to 12.1.3
- Updated erpnext from version 7.0.214 to 7.0.227
- Updated cloud-provider-azure from version 1.33.0 to 1.33.3
- Updated aws-cloud-controller-manager from version 0.0.8 to 0.0.9
- Updated aws-efs-csi-driver from version 3.2.0 to 3.2.1

### Patch Version Upgrades

- Updated prometheus-smartctl-exporter from version 0.15.3 to 0.15.4
- Updated rook-ceph-cluster from version v1.17.6 to v1.17.7
- Added rook-ceph from version v1.17.2 to v1.17.2
- Updated redmine from version 33.0.2 to 33.0.6
- Updated rabbitmq-cluster-operator from version 4.4.25 to 4.4.31
- Added opentelemetry-operator from version 0.84.1 to 0.84.1
- Updated oncall from version 1.16.1 to 1.16.4
- Updated odoo from version 28.2.7 to 28.2.10
- Updated kubernetes-operator from version 0.1.10 to 0.1.13
- Updated metallb from version 6.4.19 to 6.4.21
- Updated mattermost-team-edition from version 6.6.80 to 6.6.81
- Updated mattermost-operator from version 1.0.3 to 1.0.4
- Updated harbor from version 1.17.1 to 1.17.2
- Updated graylog from version 2.3.15 to 2.3.16
- Updated gitea from version 12.1.1 to 12.1.3
- Updated erpnext from version 7.0.214 to 7.0.227
- Updated cloud-provider-azure from version 1.33.0 to 1.33.3
- Updated aws-cloud-controller-manager from version 0.0.8 to 0.0.9
- Updated aws-efs-csi-driver from version 3.2.0 to 3.2.1
- Added step-issuer from version 1.9.9 to 1.9.9

### Improvements

- [`48b2d915`](../../commit/48b2d915) feat: added step-ca/step-issuer helm chart
- [`0ef5efd7`](../../commit/0ef5efd7) feat: improved doc, readme for harbor and removed ceph tool cpu limit
- [`f03eb805`](../../commit/f03eb805) feat: cert-manager clusterissue with self-signed support
- [`b3c094da`](../../commit/b3c094da) doc: updated readme on how to generate eyaml keys and added it as a secret
- [`12d28114`](../../commit/12d28114) fix: image for puppet-agent exporter is pointing to a public repo now
- [`0dcb3f96`](../../commit/0dcb3f96) fix: removed storageclass which is specific for a user, so users can give their own storageclass for puppetserver
- [`f3551d84`](../../commit/f3551d84) fix: HostSNI for puppetserver role, so it picks up the entire fqdns
- [`3fdd367a`](../../commit/3fdd367a) feat: added sane defaults for puppetserver helm chart
- [`88aeeff2`](../../commit/88aeeff2) Updated the README
- [`d8639d36`](../../commit/d8639d36) chore: disable chart openobserve updates since it doesn't have support for client secrets
- [`ecc562ed`](../../commit/ecc562ed) Added the wiki and script to build opendesk
- [`f101927e`](../../commit/f101927e) update
- [`ff271eaa`](../../commit/ff271eaa) update
- [`6208f8db`](../../commit/6208f8db) update
- [`70826070`](../../commit/70826070) update
- [`9f8b5a52`](../../commit/9f8b5a52) enable
- [`2c95a55c`](../../commit/2c95a55c) templatized mattermost
- [`c4311342`](../../commit/c4311342) Add mattermost-operator
- [`40126ed8`](../../commit/40126ed8) feat(kube-prometheus): add remoteWrite config
- [`de03e52a`](../../commit/de03e52a) update node count alert interval to 24hr
- [`012b83fe`](../../commit/012b83fe) update: obmondo-k8s-agent image tag to v1.1.5
- [`c5168b0e`](../../commit/c5168b0e) feat(obmondo-k8s-agent): update image tag to v1.1.4
- [`18d88e76`](../../commit/18d88e76) added postgres cluster
- [`828fb058`](../../commit/828fb058) enabled postgres
- [`1d557b29`](../../commit/1d557b29) added postgres
- [`d726b682`](../../commit/d726b682) feat(obmondo-k8s-agent): update image tag to v1.1.2
- [`a37cb3e7`](../../commit/a37cb3e7) chore(helm-charts): add and update few default values in argo-cd and sealed-secrets apps
- [`ef474927`](../../commit/ef474927) feat : using subchart pattern for CrossPlane Helm charts | Making infrastructure provisioning using CrossPlane idempotent | Updating default version for Kubernetes and ClusterAPI components
- [`246dd2dd`](../../commit/246dd2dd) feat(kubeaid-bootstrap-script/crossplane) : removing the crossplane-provider Helm chart | adding crossplane, crossplane-providers-and-functions and crossplane-compositions Helm charts for creating Azure workload-identity and disaster-recovery infrastructure
- [`093c8727`](../../commit/093c8727) updating the ccm-azure KubeAid Helm chart
- [`50d5a2a7`](../../commit/50d5a2a7) feat: update image tag to v1.1.0 and add additional environment variables
- [`4cd8324c`](../../commit/4cd8324c) fix: correct image tag format in values.yaml
- [`2e6839b1`](../../commit/2e6839b1) chore: update obmondo-k8s-agent image tag to 1.1.0
- [`c334ffaf`](../../commit/c334ffaf) Updated opendesk version
- [`531ce269`](../../commit/531ce269) increasing postgres instance to 2 for Odoo
- [`b46098a1`](../../commit/b46098a1) fix: switch redis replication to singleton redis
- [`5c3e8f07`](../../commit/5c3e8f07) chore: add documentation describing the extra configurations needed with secrets for setting up harbor
- [`b9b0737d`](../../commit/b9b0737d) feat: add init container for harbor job service while checking for harbor core service
- [`629b13f1`](../../commit/629b13f1) fix: clean the redis replication configurations
- [`7352540f`](../../commit/7352540f) feat: add init containers for postgres and redis
- [`fe98d590`](../../commit/fe98d590) fix: change redis cluster to redis replication
- [`c1c87d89`](../../commit/c1c87d89) fix: update the redis service to attach with it
- [`7002b5d9`](../../commit/7002b5d9) fix: enable external redis cluster for harbor
- [`82f28104`](../../commit/82f28104) feat: add redis cluster to harbor
- [`d2625f09`](../../commit/d2625f09) fix: change the harbor logical backup retention time type to string

## 16.1.0

### Minor Version Upgrades

- Updated cluster-autoscaler from version 9.47.0 to 9.48.0

### Patch Version Upgrades

- Updated velero from version 10.0.8 to 10.0.9
- Updated rook-ceph-cluster from version v1.17.5 to v1.17.6
- Added rook-ceph from version v1.17.2 to v1.17.2
- Updated redmine from version 33.0.0 to 33.0.2
- Updated rabbitmq-cluster-operator from version 4.4.24 to 4.4.25
- Updated opentelemetry-collector from version 0.127.2 to 0.127.3
- Added opentelemetry-operator from version 0.84.1 to 0.84.1
- Added openobserve-collector from version 0.3.22 to 0.3.22
- Updated metallb from version 6.4.18 to 6.4.19
- Updated external-dns from version 8.9.1 to 8.9.2
- Updated erpnext from version 7.0.211 to 7.0.214
- Updated azuredisk-csi-driver from version 1.33.1 to 1.33.2
- Updated argo-cd from version 8.1.2 to 8.1.3

### Improvements

- [`f5ba05b2`](../../commit/f5ba05b2) chore: bump the hetzner failover script tag version to v1.1.0
- [`8114c1d7`](../../commit/8114c1d7) fix: changed the image.tag and fixed env

## 16.0.1

### Improvements

- [`b0aed250`](../../commit/b0aed250) chore(kube-prometheus) : we don't need the ceph mixin by default
- [`05157ec5`](../../commit/05157ec5) fix(capi-cluster/hetzner) : explicitly specifying the routing device to Cilium, only in case of HCloud control-plane
- [`74c8eb01`](../../commit/74c8eb01) chore(capi-cluster/hetzner) : not having cloud-provider labels in control-plane nodes (for now)

## 16.0.0

### Major Version Upgrades

- Updated teleport-kube-agent from version 17.5.2 to 18.0.0
- Updated teleport-cluster from version 17.5.2 to 18.0.0

### Minor Version Upgrades

- Updated traefik from version 36.2.0 to 36.3.0
- Updated fluent-bit from version 0.49.1 to 0.50.0
- Updated external-dns from version 8.8.6 to 8.9.1
- Updated cluster-autoscaler from version 9.46.6 to 9.47.0
- Updated cluster-api-operator from version 0.20.0 to 0.21.0
- Updated hcloud-cloud-controller-manager from version 1.25.1 to 1.26.0
- Updated aws-efs-csi-driver from version 3.1.9 to 3.2.0

### Patch Version Upgrades

- Added rook-ceph from version v1.17.2 to v1.17.2
- Updated reloader from version 2.1.4 to 2.1.5
- Updated rabbitmq-cluster-operator from version 4.4.23 to 4.4.24
- Added opentelemetry-operator from version 0.84.1 to 0.84.1
- Added openobserve-collector from version 0.3.22 to 0.3.22
- Updated opencost from version 2.1.5 to 2.1.6
- Updated odoo from version 28.2.6 to 28.2.7
- Updated graylog from version 2.3.14 to 2.3.15
- Updated gitlab-runner from version 0.78.0 to 0.78.1
- Updated gitea from version 12.1.0 to 12.1.1
- Updated erpnext from version 7.0.208 to 7.0.211
- Updated cert-manager from version v1.18.1 to v1.18.2
- Updated argo-cd from version 8.1.1 to 8.1.2

## 15.1.0

### Improvements

- [`df63ed62`](../../commit/df63ed62) feat(kyverno) : adding the Kyverno Helm chart

## 15.0.0

### Major Version Upgrades

- Updated redmine from version 32.2.6 to 33.0.0

### Minor Version Upgrades

- Updated opensearch-operator from version 2.7.0 to 2.8.0
- Updated opensearch-dashboards from version 3.0.0 to 3.1.0
- Updated opensearch from version 3.0.0 to 3.1.0
- Updated netbird from version 1.6.1 to 1.8.0

### Patch Version Upgrades

- Updated velero from version 10.0.7 to 10.0.8
- Updated strimzi-kafka-operator from version 0.46.0 to 0.46.1
- Added rook-ceph from version v1.17.2 to v1.17.2
- Updated rabbitmq-cluster-operator from version 4.4.22 to 4.4.23
- Updated opentelemetry-collector from version 0.127.1 to 0.127.2
- Added openobserve-collector from version 0.3.22 to 0.3.22
- Added coturn from version 9.1.0 to 9.1.0

### Improvements

- [`e7cff8b3`](../../commit/e7cff8b3) feat(capi-cluster/hetzner) : ClusterAPI managed cloud-provider label for each node
- [`c5b55eb3`](../../commit/c5b55eb3) fix(capi-cluster/hetzner) : using specific routing device names for Cilium
- [`ad4ad3dd`](../../commit/ad4ad3dd) fix(capi-cluster/hetzner) : considering Hetzner Bare Metal node-groups if mode is set to bare-metal or hybrid
- [`9f61874e`](../../commit/9f61874e) fix(capi-cluster/hetzner) : not specifying Hetzner Bare Metal SSH Key in sshKeys.hcloud section
- [`fb890f5f`](../../commit/fb890f5f) add release procedure doc
- [`295411af`](../../commit/295411af) fix(capi-cluster/hetzner) : increasing node-startup timeout in MachineHealthChecks | Removing remediation | installing socat and mtr at last
- [`2053a670`](../../commit/2053a670) fix(capi-cluster/hetzner) : in second or remainig master nodes, creating and applying the netplan config after 'kubeadm join' execution
- [`323a513c`](../../commit/323a513c) chore: added coturn helm chart
- [`c3694db5`](../../commit/c3694db5) chore: netbird helm chart update
- [`5125d06b`](../../commit/5125d06b) create kubeaid-security-config chart and add resource quota template
- [`1ce224ad`](../../commit/1ce224ad) chore(capi-cluster/hetzner) : Upgrade ContainerD and ClusterAPI components version
- [`815b0471`](../../commit/815b0471) fix(capi-cluster/hetzner) : KubeadmConfigTemplates for Hetzner Bare Metal worker nodes
- [`7b04245e`](../../commit/7b04245e) fix(capi-cluster/hetzner) : removing netplan config for worker nodes
- [`6c4892ec`](../../commit/6c4892ec) feat(helm): add pg_dump toggle and backup CronJob config
- [`c5243bc9`](../../commit/c5243bc9) fix(capi-cluster/hetzner) : increasing time-out to 30m for each Hetzner bare-metal machine

## 14.2.0

### Minor Version Upgrades

- Updated traefik from version 36.1.0 to 36.2.0
- Updated snapshot-controller from version 4.0.2 to 4.1.0
- Updated opentelemetry-collector from version 0.126.0 to 0.127.1
- Updated hcloud-csi from version 2.15.0 to 2.16.0
- Updated gitlab-runner from version 0.77.3 to 0.78.0
- Updated aws-ebs-csi-driver from version 2.44.0 to 2.45.1

### Patch Version Upgrades

- Updated velero from version 10.0.5 to 10.0.7
- Updated tigera-operator from version v3.30.1 to v3.30.2
- Updated sonarqube from version 2025.3.0 to 2025.3.1
- Updated prometheus-smartctl-exporter from version 0.15.1 to 0.15.3
- Updated rook-ceph-cluster from version v1.17.4 to v1.17.5
- Added rook-ceph from version v1.17.2 to v1.17.2
- Updated reloader from version 2.1.3 to 2.1.4
- Updated redmine from version 32.2.5 to 32.2.6
- Added opentelemetry-operator from version 0.84.1 to 0.84.1
- Added openobserve-collector from version 0.3.22 to 0.3.22
- Updated metal3 from version 0.11.5 to 0.11.6
- Updated mattermost-team-edition from version 6.6.79 to 6.6.80
- Updated keda from version 2.17.1 to 2.17.2
- Updated graylog from version 2.3.11 to 2.3.14
- Updated gatekeeper from version 3.19.1 to 3.19.2
- Updated erpnext from version 7.0.205 to 7.0.208
- Updated cilium from version 1.17.4 to 1.17.5
- Updated cert-manager from version v1.18.0 to v1.18.1
- Updated argocd-image-updater from version 0.12.2 to 0.12.3
- Updated argo-cd from version 8.1.0 to 8.1.1

### Improvements

- [`a5838310`](../../commit/a5838310) fix(cert-manager) : indentation issue in ClusterIssuer template
- [`38d05a64`](../../commit/38d05a64) chore(capi-cluster/hetzner) : not installing Hetzner Failover Script using CAPI's postKubeadm hook
- [`cc7115a8`](../../commit/cc7115a8) chore: remove redundant logical backup provider env var
- [`3ac189b8`](../../commit/3ac189b8) fix(capi-cluster/hetzner) : deploying hetzner-robot to kube-system namespace
- [`299a4ebb`](../../commit/299a4ebb) bug fixes
- [`84cbafc9`](../../commit/84cbafc9) adding parameter for wiping all disks | adding host selector for each HetznerBareMetalMachineTemplate | restructuring | bug fixes
- [`b8fa20ce`](../../commit/b8fa20ce) fixes(capi-cluster/hetzner)

## 14.1.0

### Minor Version Upgrades

- Updated traefik from version 36.0.0 to 36.1.0
- Updated gitea from version 12.0.0 to 12.1.0
- Updated argo-cd from version 8.0.17 to 8.1.0

### Patch Version Upgrades

- Updated velero from version 10.0.4 to 10.0.5
- Added rook-ceph from version v1.17.2 to v1.17.2
- Updated rabbitmq-cluster-operator from version 4.4.21 to 4.4.22
- Added opentelemetry-operator from version 0.84.1 to 0.84.1
- Added openobserve-collector from version 0.3.22 to 0.3.22
- Updated openobserve from version 0.14.75 to 0.14.78
- Updated metallb from version 6.4.16 to 6.4.18
- Updated mattermost-team-edition from version 6.6.78 to 6.6.79
- Updated gitlab-runner from version 0.77.2 to 0.77.3
- Updated external-dns from version 8.8.4 to 8.8.6
- Updated erpnext from version 7.0.204 to 7.0.205
- Updated workload-identity-webhook from version 1.5.0 to 1.5.1

### Improvements

- [`2a48ca74`](../../commit/2a48ca74) fix: added chart.yaml for netbird, after migrating to official helm chart
- [`af00f780`](../../commit/af00f780) chore: migrated netbird to official helm chart
- [`f385dadf`](../../commit/f385dadf) fix: kube-prom, the rabbitmq-mixin lib from the correct upstream

## 14.0.0

### Major Version Upgrades

- Updated traefik from version 35.4.0 to 36.0.0

### Minor Version Upgrades

- Updated teleport-kube-agent from version 17.4.10 to 17.5.2
- Updated teleport-cluster from version 17.4.10 to 17.5.2
- Updated localpv-provisioner from version 4.3.0-prerelease to 4.4.0-develop
- Updated hcloud-csi from version 2.14.0 to 2.15.0
- Updated cert-manager from version v1.17.2 to v1.18.0

### Patch Version Upgrades

- Updated velero from version 10.0.1 to 10.0.4
- Updated rook-ceph-cluster from version v1.17.3 to v1.17.4
- Added rook-ceph from version v1.17.2 to v1.17.2
- Updated rabbitmq-cluster-operator from version 4.4.15 to 4.4.21
- Added opentelemetry-operator from version 0.84.1 to 0.84.1
- Added openobserve-collector from version 0.3.22 to 0.3.22
- Updated openobserve from version 0.14.73 to 0.14.75
- Updated opencost from version 2.1.3 to 2.1.5
- Updated odoo from version 28.2.4 to 28.2.6
- Updated metallb from version 6.4.13 to 6.4.16
- Updated metal3 from version 0.11.4 to 0.11.5
- Updated graylog from version 2.3.10 to 2.3.11
- Updated fluent-bit from version 0.49.0 to 0.49.1
- Updated external-dns from version 8.8.3 to 8.8.4
- Updated erpnext from version 7.0.201 to 7.0.204
- Updated argo-cd from version 8.0.14 to 8.0.17
- Added localpv-provisioner from version 4.3.0-prerelease to 4.3.0-prerelease

### Improvements

- [`834453b0`](../../commit/834453b0) adding v0.15.0 of kube-prometheus-stack
- [`8430762b`](../../commit/8430762b) fix: renamed the chart to follow the standard partice and added some sane default in values file
- [`678e31b1`](../../commit/678e31b1) feat: added localpv support from openebs helm chart
- [`33109399`](../../commit/33109399) fix: cilium can figure out the k8s service host by itself using a configmap and kubeaid clone should checkout to a latest tag of kubeaid
- [`db36d5b7`](../../commit/db36d5b7) fix: removed the set commands for the cilium setup, since cilium can figure it out by reading the cluster-info configmap, and install the ccm chart based on the mode
- [`4feabfdc`](../../commit/4feabfdc) Added the ingress nginx chart supported by Opendesk
- [`f664df51`](../../commit/f664df51) Added the chartname for ccm-hetzner and cilium
- [`d52afed2`](../../commit/d52afed2) Updated the secret name since thats what bootstrap script creates
- [`defe6695`](../../commit/defe6695) Updated the chart for ccm-hetzner and renamed older ccm-hetzner chart to ccm-hcloud
- [`8ca3168d`](../../commit/8ca3168d) added a default image.tag, since the helm chart is on master(When it was copied from), which is pointing to 5.1.0, for which image is not build yet
- [`21722044`](../../commit/21722044) fix: added missing crds for nginx
- [`b213cd7a`](../../commit/b213cd7a) feat: added nginx-ingress controller in kubeaid, manually
- [`62040801`](../../commit/62040801) fix: hetzner-robot helm chart only if control plane is more then 1 and removed the Archi kubeaid clone
- [`608bc259`](../../commit/608bc259) fix: renamed cluster-api to cluster-api-operator
- [`0c475902`](../../commit/0c475902) added missing coturn helm chart
- [`a3cf7451`](../../commit/a3cf7451) fixed bad Chart.yaml
- [`9dcae2e2`](../../commit/9dcae2e2) feat: added netbid chart for setting up management server
- [`83ccda69`](../../commit/83ccda69) adding support for Hetzner bare-metal

## 13.1.0

### Minor Version Upgrades

- Updated zfs-localpv from version 2.7.1 to 2.8.0
- Updated sonarqube from version 2025.2.0 to 2025.3.0
- Updated opentelemetry-collector from version 0.125.0 to 0.126.0
- Updated kubernetes-dashboard from version 7.12.0 to 7.13.0
- Updated cluster-api-operator from version 0.19.0 to 0.20.0

### Patch Version Upgrades

- Updated tigera-operator from version v3.30.0 to v3.30.1
- Updated rook-ceph-cluster from version v1.17.2 to v1.17.3
- Added rook-ceph from version v1.17.2 to v1.17.2
- Updated rabbitmq-cluster-operator from version 4.4.11 to 4.4.15
- Added opentelemetry-operator from version 0.84.1 to 0.84.1
- Added openobserve-collector from version 0.3.22 to 0.3.22
- Updated opencost from version 2.1.2 to 2.1.3
- Updated metal3 from version 0.11.3 to 0.11.4
- Updated harbor from version 1.17.0 to 1.17.1
- Updated erpnext from version 7.0.200 to 7.0.201
- Updated azuredisk-csi-driver from version 1.33.0 to 1.33.1
- Updated argocd-image-updater from version 0.12.1 to 0.12.2
- Updated argo-cd from version 8.0.10 to 8.0.14

### Improvements

- [`ed01bde7`](../../commit/ed01bde7) feat: added netbird operator helm chart
- [`1705a6dc`](../../commit/1705a6dc) fix: change blackbox probe static config type from string to array
- [`0db217e8`](../../commit/0db217e8) feat: added opendesk support, with helmfile and apps of apps pattern
- [`f5c60858`](../../commit/f5c60858) adding opensearch-operator helm chart

## 13.0.0

### Major Version Upgrades

- Updated velero from version 9.1.2 to 10.0.1
- Updated gitea from version 11.0.1 to 12.0.0

### Minor Version Upgrades

- Updated traefik from version 35.2.0 to 35.4.0
- Updated opentelemetry-collector from version 0.122.5 to 0.125.0
- Updated hcloud-csi from version 2.13.0 to 2.14.0
- Updated gitlab-runner from version 0.76.1 to 0.77.2
- Updated crossplane from version 1.19.1 to 1.20.0
- Updated cloudnative-pg from version 0.23.2 to 0.24.0
- Updated cloud-provider-azure from version 1.32.4 to 1.33.0
- Updated azuredisk-csi-driver from version 1.32.1 to 1.33.0
- Updated aws-ebs-csi-driver from version 2.43.0 to 2.44.0

### Patch Version Upgrades

- Updated teleport-kube-agent from version 17.4.9 to 17.4.10
- Updated teleport-cluster from version 17.4.9 to 17.4.10
- Added rook-ceph from version v1.17.2 to v1.17.2
- Updated redmine from version 32.2.4 to 32.2.5
- Updated rabbitmq-cluster-operator from version 4.4.10 to 4.4.11
- Added opentelemetry-operator from version 0.84.1 to 0.84.1
- Added openobserve-collector from version 0.3.22 to 0.3.22
- Updated openobserve from version 0.14.71 to 0.14.73
- Updated oncall from version 1.16.0 to 1.16.1
- Updated metallb from version 6.4.12 to 6.4.13
- Updated metal3 from version 0.11.1 to 0.11.3
- Updated mattermost-team-edition from version 6.6.76 to 6.6.78
- Updated keda from version 2.17.0 to 2.17.1
- Updated external-dns from version 8.8.2 to 8.8.3
- Updated erpnext from version 7.0.197 to 7.0.200
- Updated cilium from version 1.17.3 to 1.17.4
- Updated hcloud-cloud-controller-manager from version 1.25.0 to 1.25.1
- Updated argo-cd from version 8.0.1 to 8.0.10

### Improvements

- [`7b1d36f4`](../../commit/7b1d36f4) fix(graylog) : disabling opensearch and mongodb | increasing memory request and limit
- [`f54794e6`](../../commit/f54794e6) Update yamllint to skip helm templates
- [`a6d7e26c`](../../commit/a6d7e26c) Add backup and Restore Document
- [`1bdb248e`](../../commit/1bdb248e) doc: updated readme for ciso superuser account recovery
- [`52d03023`](../../commit/52d03023) added a small readme and removed the annotations part from here
- [`08572692`](../../commit/08572692) WIP
- [`c029e53d`](../../commit/c029e53d) WIP
- [`439e6ab7`](../../commit/439e6ab7) WIP
- [`04f05bb2`](../../commit/04f05bb2) WIP: minor change
- [`a566839b`](../../commit/a566839b) WIP: updated ingress
- [`9acbdeec`](../../commit/9acbdeec) WIP: making change in port
- [`d2978306`](../../commit/d2978306) chore: added zfs-localpv as storage class for vuls PV
- [`95e8d0f0`](../../commit/95e8d0f0) fix: changed the PVC mode to RWM
- [`699620ef`](../../commit/699620ef) fix: updated the value file for ciso-assitant based on the new chart
- [`62f7b0c5`](../../commit/62f7b0c5) migrated the ciso helm chart to newer chart, since old one is deprecated
- [`c172adb4`](../../commit/c172adb4) making KubePrometheus build script compatible with MacOS
- [`0698f2e0`](../../commit/0698f2e0) Enable postgres wal backup on mattermost
- [`a63c3845`](../../commit/a63c3845) chore: updated cve-dictionary verision
- [`51edfbee`](../../commit/51edfbee) granting read allowance for resources in storage APIGroup to Cluster AutoScaler
- [`363e6de8`](../../commit/363e6de8) shifting from Syself's to HCloud's CCM Helm chart
- [`3ffe1324`](../../commit/3ffe1324) adding cnpg support to odoo
- [`9f669d9e`](../../commit/9f669d9e) fix(capi-cluster/hetzner)
- [`0a0554e7`](../../commit/0a0554e7) capi-cluster/hetzner subchart streamlining and fixes | adding hcloud-csi-driver chart
- [`9e18088d`](../../commit/9e18088d) adding odoo helm chart
- [`6b90c9b8`](../../commit/6b90c9b8) fix: the sealed secret for alertmanager, needs an empty hash for spec.encryptedData
- [`e853fdb9`](../../commit/e853fdb9) readme on hrms module
- [`75c16733`](../../commit/75c16733) adding hetzner capi templates
- [`efef8e9d`](../../commit/efef8e9d) Ignore exported_certname label while ignoring the blacklist services from the service down alert
- [`404f7599`](../../commit/404f7599) chore(capi-cluster) : updating versions
- [`f9aa5ea6`](../../commit/f9aa5ea6) feat(capi-cluster/azure) : adding option to specify image ID
- [`5076551f`](../../commit/5076551f) added azuredisk-csi-driver Helm chart
- [`3065973a`](../../commit/3065973a) feat: add recommendation to back up prometheus data

## 12.0.0

### Major Version Upgrades

- Updated opensearch-dashboards from version 2.28.0 to 3.0.0
- Updated opensearch from version 2.32.0 to 3.0.0
- Updated argo-cd from version 7.8.27 to 8.0.1

### Minor Version Upgrades

- Updated velero from version 9.0.0 to 9.1.2
- Updated traefik from version 35.0.1 to 35.2.0
- Updated tigera-operator from version v3.29.3 to v3.30.0
- Updated strimzi-kafka-operator from version 0.45.0 to 0.46.0
- Updated prometheus-smartctl-exporter from version 0.13.0 to 0.15.1
- Updated rook-ceph-cluster from version v1.16.0 to v1.17.2
- Updated opencost from version 2.0.2 to 2.1.2
- Updated oncall from version 1.15.6 to 1.16.0
- Updated fluent-bit from version 0.48.10 to 0.49.0
- Updated external-dns from version 8.7.11 to 8.8.2
- Updated cluster-api-operator from version 0.18.1 to 0.19.0
- Updated aws-ebs-csi-driver from version 2.42.0 to 2.43.0

### Patch Version Upgrades

- Updated teleport-kube-agent from version 17.4.5 to 17.4.9
- Updated teleport-cluster from version 17.4.5 to 17.4.9
- Updated rook-ceph from version v1.17.0 to v1.17.2
- Updated reloader from version 2.1.1 to 2.1.3
- Updated redmine from version 32.2.2 to 32.2.4
- Updated rabbitmq-cluster-operator from version 4.4.7 to 4.4.10
- Updated opentelemetry-collector from version 0.122.1 to 0.122.5
- Added openobserve-collector from version 0.3.22 to 0.3.22
- Updated openobserve from version 0.14.53 to 0.14.71
- Updated metallb from version 6.4.9 to 6.4.12
- Updated metal3 from version 0.11.0 to 0.11.1
- Updated mattermost-team-edition from version 6.6.74 to 6.6.76
- Updated gitlab-runner from version 0.76.0 to 0.76.1
- Updated gatekeeper from version 3.19.0 to 3.19.1
- Updated erpnext from version 7.0.193 to 7.0.197
- Updated cert-manager from version v1.17.1 to v1.17.2
- Updated cloud-provider-azure from version 1.32.3 to 1.32.4
- Updated aws-efs-csi-driver from version 3.1.8 to 3.1.9

### Improvements

- [`df5caa0a`](../../commit/df5caa0a) chore: remove old monitoring stack rules
- [`10df1661`](../../commit/10df1661) chore: remove old opsmondo rules
- [`99727ddc`](../../commit/99727ddc) chore: lint the yaml formatting
- [`e93a0392`](../../commit/e93a0392) fix: reduce repeat_interval to 5m for obmondo route
- [`367ba05d`](../../commit/367ba05d) update tag noble generic build in dockerfile
- [`8ad021e6`](../../commit/8ad021e6) renaming velero alert expressions test file from rules.yaml to tests.yaml
- [`f8e1440f`](../../commit/f8e1440f) fix(keycloakx/backup) : updated keycloakx's postgres logical backup container image
- [`16aef75e`](../../commit/16aef75e) Add Loki stack Helm chart with dependencies and configuration
- [`51d259a3`](../../commit/51d259a3) fix: correct file names
- [`3271b72d`](../../commit/3271b72d) Update postgres wiki
- [`c08cfa44`](../../commit/c08cfa44) feat(capi-cluster/azure) : adding the azure-workload-identity-webhook KubeAid chart
- [`6d3d3879`](../../commit/6d3d3879) feat(capi-cluster/azure) : consuming service account issuer keys from Kubernetes Secret | removing root account password for each node
- [`5a5beacf`](../../commit/5a5beacf) Enable logical backup for harbor
- [`5da4825b`](../../commit/5da4825b) fix: puppetboard worker is increased to 2
- [`a6e61128`](../../commit/a6e61128) fix: added the default image.tag for puppetserver and puppetdb
- [`4a5a455e`](../../commit/4a5a455e) fix: updated puppetboard image.tag to 6.0.1
- [`d336600c`](../../commit/d336600c) feat: added harbor blog and examples
- [`168f7683`](../../commit/168f7683) added improved velero alerts and Prometheus unit tests
- [`6ab3bbb1`](../../commit/6ab3bbb1) feat(alerting/velero) : alerts should be generated when there are no successfull backups / snapshots for a schedule
- [`7ef1ce15`](../../commit/7ef1ce15) feat(velero) : adding VolumeSnapshotClass template
- [`7348ec29`](../../commit/7348ec29) increase memory request and limit for Velero pod
- [`79611254`](../../commit/79611254) feat: moved Harbor DB migration doc to wiki
- [`30244101`](../../commit/30244101) fix HELM_UPSTREAM_CHART_VERSION unbound error when no upstream chart is present
- [`fe405a27`](../../commit/fe405a27) changes done locally to ensure required SANs are there in kafka certificates
- [`ae1790db`](../../commit/ae1790db) migrating harbor database to postgress cnpg
- [`0d228919`](../../commit/0d228919) fix(capi-cluster/azure) : fixed the subchart
- [`631b14a4`](../../commit/631b14a4) capu-cluster/azure chart changes
- [`bd159817`](../../commit/bd159817) Updated Readme
- [`fd542e54`](../../commit/fd542e54) adding metal3 readme, hostupdatepolicy crd, and baremetal-operaor rbac rules

## 11.0.0

### Major Version Upgrades

- Updated velero from version 8.7.1 to 9.0.0
- Updated traefik from version 34.5.0 to 35.0.1

### Minor Version Upgrades

- Updated rook-ceph from version v1.16.6 to v1.17.0
- Updated reloader from version 2.0.0 to 2.1.1
- Updated prometheus-adapter from version 4.13.0 to 4.14.1
- Updated opentelemetry-collector from version 0.120.2 to 0.122.1
- Updated community-operator from version 0.12.1 to 0.13.0
- Updated kubernetes-dashboard from version 7.11.1 to 7.12.0
- Updated keda from version 2.16.1 to 2.17.0
- Updated harbor from version 1.16.2 to 1.17.0
- Updated gitlab-runner from version 0.75.1 to 0.76.0
- Updated gatekeeper from version 3.18.2 to 3.19.0
- Updated aws-ebs-csi-driver from version 2.41.0 to 2.42.0

### Patch Version Upgrades

- Updated teleport-kube-agent from version 17.4.2 to 17.4.5
- Updated teleport-cluster from version 17.4.2 to 17.4.5
- Added rook-ceph-cluster from version v1.16.0 to v1.16.0
- Updated redmine from version 32.2.0 to 32.2.2
- Added opentelemetry-operator from version 0.84.1 to 0.84.1
- Added openobserve-collector from version 0.3.22 to 0.3.22
- Updated openobserve from version 0.14.42 to 0.14.53
- Updated opencost from version 2.0.1 to 2.0.2
- Updated oncall from version 1.15.2 to 1.15.6
- Updated mattermost-team-edition from version 6.6.73 to 6.6.74
- Updated mariadb-operator from version 0.38.0 to 0.38.1
- Updated fluent-bit from version 0.48.9 to 0.48.10
- Updated external-dns from version 8.7.10 to 8.7.11
- Updated erpnext from version 7.0.183 to 7.0.193
- Updated cilium from version 1.17.2 to 1.17.3
- Updated cloud-provider-azure from version 1.32.0 to 1.32.3
- Updated argo-cd from version 7.8.23 to 7.8.27

### Improvements

- [`a02aeefb`](../../commit/a02aeefb) ignore monitoring buildx container
- [`c1a0eee8`](../../commit/c1a0eee8) ignore docker container down alerts for gitea actions task
- [`9211891c`](../../commit/9211891c) feat(capi-cluster/azure) : support provisioning self-managed Azure based Kubernetes cluster using ClusterAPI
- [`cca9be4e`](../../commit/cca9be4e) Add docs for fluent bit DNS issue

## 10.4.0

### Minor Version Upgrades

- Updated redmine from version 32.1.6 to 32.2.0
- Updated metal3 from version 0.10.1 to 0.11.0

### Patch Version Upgrades

- Updated velero from version 8.7.0 to 8.7.1
- Updated teleport-kube-agent from version 17.4.1 to 17.4.2
- Updated teleport-cluster from version 17.4.1 to 17.4.2
- Added rook-ceph-cluster from version v1.16.0 to v1.16.0
- Updated rabbitmq-cluster-operator from version 4.4.6 to 4.4.7
- Updated opentelemetry-collector from version 0.120.0 to 0.120.2
- Added opentelemetry-operator from version 0.84.1 to 0.84.1
- Added openobserve-collector from version 0.3.22 to 0.3.22
- Updated openobserve from version 0.14.40 to 0.14.42
- Updated community-operator from version 0.12.0 to 0.12.1
- Updated metallb from version 6.4.8 to 6.4.9
- Updated external-dns from version 8.7.8 to 8.7.10
- Updated erpnext from version 7.0.182 to 7.0.183
- Updated cluster-api-operator from version 0.18.0 to 0.18.1
- Updated argocd-image-updater from version 0.12.0 to 0.12.1
- Updated argo-cd from version 7.8.15 to 7.8.23

### Improvements

- [`7127e98e`](../../commit/7127e98e) Add steps to setup keycloak with azure ad
- [`50bef534`](../../commit/50bef534) KubeAid release '10.3.0'
- [`28e32acf`](../../commit/28e32acf) Add commit since 10.2.0 tag to CHANGELOG.md
- [`fc1695d7`](../../commit/fc1695d7) feat: added kubeaid-agent user for argocd, so kubeaid-agent can talk to argocd

## 10.3.0

### Minor Version Upgrades

- Updated velero from version 8.5.0 to 8.7.0
- Updated traefik from version 34.4.1 to 34.5.0
- Updated teleport-kube-agent from version 17.3.3 to 17.4.1
- Updated teleport-cluster from version 17.3.3 to 17.4.1
- Updated sonarqube from version 2025.1.1 to 2025.2.0
- Updated opentelemetry-collector from version 0.117.0 to 0.120.0
- Updated opentelemetry-operator from version 0.83.0 to 0.84.1
- Updated opencost from version 1.43.2 to 2.0.1
- Updated metal3 from version 0.9.3 to 0.10.1
- Updated mariadb-operator from version 0.37.1 to 0.38.0
- Updated gitlab-runner from version 0.74.1 to 0.75.1
- Updated cluster-api-operator from version 0.17.1 to 0.18.0

### Patch Version Upgrades

- Updated tigera-operator from version v3.29.2 to v3.29.3
- Updated snapshot-controller from version 4.0.1 to 4.0.2
- Added rook-ceph-cluster from version v1.16.0 to v1.16.0
- Updated rook-ceph from version v1.16.5 to v1.16.6
- Added openobserve-collector from version 0.3.22 to 0.3.22
- Updated openobserve from version 0.14.31 to 0.14.40
- Updated gitea from version 11.0.0 to 11.0.1
- Updated external-dns from version 8.7.7 to 8.7.8
- Updated erpnext from version 7.0.176 to 7.0.182
- Updated crossplane from version 1.19.0 to 1.19.1
- Updated cluster-autoscaler from version 9.46.3 to 9.46.6
- Updated aws-efs-csi-driver from version 3.1.7 to 3.1.8
- Updated argo-cd from version 7.8.11 to 7.8.15

### Improvements

- [`165f0ea0`](../../commit/165f0ea0) revert argocd image updater file deletion
- [`9fee0318`](../../commit/9fee0318) fix: changed it to ttyS1 for ironic agent
- [`0a2fa253`](../../commit/0a2fa253) adding metal3 helm chart

## 10.2.0

### Minor Version Upgrades

- Updated whoami from version 5.2.1 to 5.3.0
- Updated opentelemetry-operator from version 0.82.0 to 0.83.0
- Updated aws-ebs-csi-driver from version 2.40.3 to 2.41.0

### Patch Version Upgrades

- Updated sonarqube from version 2025.1.0 to 2025.1.1
- Added rook-ceph-cluster from version v1.16.0 to v1.16.0
- Added opentelemetry-collector from version 0.117.0 to 0.117.0
- Added openobserve-collector from version 0.3.22 to 0.3.22
- Updated mattermost-team-edition from version 6.6.71 to 6.6.73
- Updated erpnext from version 7.0.175 to 7.0.176
- Updated cluster-autoscaler from version 9.46.2 to 9.46.3
- Updated cluster-api-operator from version 0.17.0 to 0.17.1
- Updated cilium from version 1.17.1 to 1.17.2
- Updated argo-cd from version 7.8.10 to 7.8.11

### Improvements

- [`0e60e5da`](../../commit/0e60e5da) Revert "add for clause for the domain status alert"
- [`a39e6426`](../../commit/a39e6426) add for clause for the domain status alert

## 10.1.0

### Minor Version Upgrades

- Updated velero from version 8.4.0 to 8.5.0
- Updated reloader from version 1.3.0 to 2.0.0
- Updated prometheus-adapter from version 4.11.0 to 4.13.0
- Updated opentelemetry-operator from version 0.81.0 to 0.82.0
- Updated kubernetes-dashboard from version 7.10.5 to 7.11.1

### Patch Version Upgrades

- Updated traefik from version 34.4.0 to 34.4.1
- Updated teleport-kube-agent from version 17.3.0 to 17.3.3
- Updated teleport-cluster from version 17.3.0 to 17.3.3
- Added rook-ceph-cluster from version v1.16.0 to v1.16.0
- Updated rook-ceph from version v1.16.4 to v1.16.5
- Updated redmine from version 32.1.5 to 32.1.6
- Updated rabbitmq-cluster-operator from version 4.4.5 to 4.4.6
- Added opentelemetry-collector from version 0.117.0 to 0.117.0
- Added openobserve-collector from version 0.3.22 to 0.3.22
- Updated oncall from version 1.15.0 to 1.15.2
- Updated metallb from version 6.4.7 to 6.4.8
- Updated gitlab-runner from version 0.74.0 to 0.74.1
- Updated fluent-bit from version 0.48.8 to 0.48.9
- Updated external-dns from version 8.7.5 to 8.7.7
- Updated erpnext from version 7.0.171 to 7.0.175
- Updated cloudnative-pg from version 0.23.0 to 0.23.2
- Updated aws-ebs-csi-driver from version 2.40.2 to 2.40.3
- Updated argo-cd from version 7.8.7 to 7.8.10

### Improvements

- [`29ddc747`](../../commit/29ddc747) fix(capi-cluster/aws) : user must specify subnet IDs when using an existing VPC
- [`5d41a062`](../../commit/5d41a062) fix: typo bug in jsonnet, which was causing kube build to fail when generating the config file

## 10.0.1

### Improvements

- [`b17fc1c7`](../../commit/b17fc1c7) fix(kube-prometheus) : setting ruleNamespaceSelector to {} instead of null
- [`8b6e0d95`](../../commit/8b6e0d95) fix(kube-prometheus) : check whether vars.prometheus.storage.classname exists or not
- [`fc86d47e`](../../commit/fc86d47e) traefik fix

## 10.0.0

### Major Version Upgrades

- Updated gitea from version 10.6.0 to 11.0.0

### Minor Version Upgrades

- Updated teleport-kube-agent from version 17.2.8 to 17.3.0
- Updated teleport-cluster from version 17.2.8 to 17.3.0
- Updated opentelemetry-operator from version 0.80.1 to 0.81.0
- Updated opensearch-dashboards from version 2.27.1 to 2.28.0
- Updated opensearch from version 2.31.0 to 2.32.0
- Updated cluster-api-operator from version 0.16.0 to 0.17.0

### Patch Version Upgrades

- Added rook-ceph-cluster from version v1.16.0 to v1.16.0
- Updated redmine from version 32.1.4 to 32.1.5
- Added opentelemetry-collector from version 0.117.0 to 0.117.0
- Added openobserve-collector from version 0.3.22 to 0.3.22
- Updated openobserve from version 0.14.20 to 0.14.31
- Updated kubernetes-dashboard from version 7.10.4 to 7.10.5
- Updated fluent-bit from version 0.48.6 to 0.48.8
- Updated erpnext from version 7.0.168 to 7.0.171
- Updated cluster-autoscaler from version 9.46.0 to 9.46.2
- Updated aws-ebs-csi-driver from version 2.40.0 to 2.40.2
- Updated argo-cd from version 7.8.5 to 7.8.7

### Improvements

- [`d97438bd`](../../commit/d97438bd) fix(blogs/capi/aws) : fixed a command
- [`cba37bb2`](../../commit/cba37bb2) chore(docs) : updating part 1 of the KubeAid demonstration blog series for AWS

## 9.4.0

### Minor Version Upgrades

- Updated velero from version 8.3.0 to 8.4.0
- Updated traefik from version 34.3.0 to 34.4.0
- Updated reloader from version 1.2.1 to 1.3.0
- Updated opentelemetry-collector from version 0.116.0 to 0.117.0
- Updated oncall from version 1.14.4 to 1.15.0
- Updated haproxy from version 1.23.0 to 1.24.0
- Updated gitlab-runner from version 0.73.3 to 0.74.0
- Updated aws-ebs-csi-driver from version 2.39.3 to 2.40.0

### Patch Version Upgrades

- Updated yetibot from version 1.0.107 to 1.0.108
- Updated teleport-kube-agent from version 17.2.7 to 17.2.8
- Updated teleport-cluster from version 17.2.7 to 17.2.8
- Added rook-ceph-cluster from version v1.16.0 to v1.16.0
- Updated rook-ceph from version v1.16.3 to v1.16.4
- Added opentelemetry-operator from version 0.80.1 to 0.80.1
- Updated opensearch-dashboards from version 2.27.0 to 2.27.1
- Added openobserve-collector from version 0.3.22 to 0.3.22
- Updated metallb from version 6.4.6 to 6.4.7
- Updated mattermost-team-edition from version 6.6.70 to 6.6.71
- Updated external-dns from version 8.7.4 to 8.7.5
- Updated erpnext from version 7.0.166 to 7.0.168
- Updated aws-efs-csi-driver from version 3.1.6 to 3.1.7
- Updated argo-cd from version 7.8.2 to 7.8.5

### Improvements

- [`9d02ac9c`](../../commit/9d02ac9c) feat(capi-cluster/aws) : added support to specify additional users, each with corresponding SSH public key | fixed scale from 0 support and node cordoning issue
- [`87c451b1`](../../commit/87c451b1) fix(sealed-secrets) : using correct container image and service-account name
- [`69127059`](../../commit/69127059) updates from my KubeAid fork
- [`a0541c48`](../../commit/a0541c48) (fix/hetzner-failover) : Adjust envs
- [`f108bb10`](../../commit/f108bb10) (fix/capi-cluster) : default values file structure | using super-admin.conf as the kubeconfig file

## 9.3.0

### Minor Version Upgrades

- Updated opentelemetry-operator from version 0.79.0 to 0.80.1
- Updated opensearch-dashboards from version 2.26.0 to 2.27.0
- Updated opensearch from version 2.30.1 to 2.31.0
- Updated crossplane from version 1.18.2 to 1.19.0

### Patch Version Upgrades

- Updated zfs-localpv from version 2.7.0 to 2.7.1
- Updated teleport-kube-agent from version 17.2.6 to 17.2.7
- Updated teleport-cluster from version 17.2.6 to 17.2.7
- Added rook-ceph-cluster from version v1.16.0 to v1.16.0
- Updated rabbitmq-cluster-operator from version 4.4.3 to 4.4.5
- Added openobserve-collector from version 0.3.22 to 0.3.22
- Updated oncall from version 1.14.3 to 1.14.4
- Updated metallb from version 6.4.5 to 6.4.6
- Updated fluent-bit from version 0.48.5 to 0.48.6
- Updated erpnext from version 7.0.164 to 7.0.166
- Updated cilium from version 1.17.0 to 1.17.1
- Updated cert-manager from version v1.17.0 to v1.17.1
- Updated aws-efs-csi-driver from version 3.1.5 to 3.1.6

## 9.2.0

### Minor Version Upgrades

- Updated zfs-localpv from version 2.6.2 to 2.7.0
- Updated traefik from version 34.2.0 to 34.3.0
- Updated opentelemetry-collector from version 0.115.0 to 0.116.0
- Updated cilium from version 1.16.6 to 1.17.0
- Updated cert-manager from version v1.16.3 to v1.17.0
- Updated argo-cd from version 7.7.22 to 7.8.2

### Patch Version Upgrades

- Updated tigera-operator from version v3.29.1 to v3.29.2
- Updated teleport-kube-agent from version 17.2.3 to 17.2.6
- Updated teleport-cluster from version 17.2.3 to 17.2.6
- Added rook-ceph-cluster from version v1.16.0 to v1.16.0
- Updated rook-ceph from version v1.16.2 to v1.16.3
- Added openobserve-collector from version 0.3.22 to 0.3.22
- Updated openobserve from version 0.14.18 to 0.14.20
- Updated oncall from version 1.14.1 to 1.14.3
- Updated metallb from version 6.4.4 to 6.4.5
- Updated kubernetes-dashboard from version 7.10.3 to 7.10.4
- Updated keycloakx from version 7.0.0 to 7.0.1
- Updated external-dns from version 8.7.3 to 8.7.4
- Updated erpnext from version 7.0.161 to 7.0.164

### Improvements

- [`86cc10d7`](../../commit/86cc10d7) [Fix] Install promtool v2.55.0
- [`d4371a7d`](../../commit/d4371a7d) add nvme percentage used rule in smartmon
- [`d6aa5338`](../../commit/d6aa5338) fix kubeaid build script: remove unknown monitoring mixin

## 9.1.0

### Minor Version Upgrades

- Updated traefik from version 34.1.0 to 34.2.0
- Updated mariadb-operator from version 0.36.0 to 0.37.1
- Updated keycloakx from version 6.0.0 to 7.0.0
- Updated cluster-api-operator from version 0.15.1 to 0.16.0

### Patch Version Upgrades

- Updated teleport-kube-agent from version 17.2.2 to 17.2.3
- Updated teleport-cluster from version 17.2.2 to 17.2.3
- Added rook-ceph-cluster from version v1.16.0 to v1.16.0
- Updated redmine from version 32.1.2 to 32.1.4
- Updated openobserve-collector from version 0.3.21 to 0.3.22
- Updated openobserve from version 0.14.7 to 0.14.18
- Updated kubernetes-dashboard from version 7.10.1 to 7.10.3
- Updated erpnext from version 7.0.160 to 7.0.161
- Updated aws-ebs-csi-driver from version 2.39.1 to 2.39.3
- Updated argo-cd from version 7.7.17 to 7.7.22

### Improvements

- [`3f135670`](../../commit/3f135670) fix: changed the resources to have a decent load working with it
- [`fc45ac62`](../../commit/fc45ac62) Add opentelemetry collector chart
- [`91d9d45f`](../../commit/91d9d45f) feat(capi-cluster/aws) : accepting existing VPC ID from the user
- [`bb2de70e`](../../commit/bb2de70e) use postInitApplicationSQL instead of postInitSQL in puppet psql to add extensions
- [`a9ba19cd`](../../commit/a9ba19cd) add postInitSQL key in puppetserver psql to add psql extensions required for puppet 8
- [`1593d7cc`](../../commit/1593d7cc) Move opentelemetry operator outside of openobserve

## 9.0.0

### Major Version Upgrades

- Updated sonarqube from version 10.8.1 to 2025.1.0

### Minor Version Upgrades

- Updated velero from version 8.2.0 to 8.3.0
- Updated traefik from version 33.2.1 to 34.1.0
- Updated teleport-kube-agent from version 17.1.5 to 17.2.2
- Updated teleport-cluster from version 17.1.5 to 17.2.2
- Updated opentelemetry-operator from version 0.78.1 to 0.79.0
- Updated gitlab-runner from version 0.72.0 to 0.73.3
- Updated cluster-autoscaler from version 9.45.0 to 9.46.0
- Updated aws-ebs-csi-driver from version 2.38.1 to 2.39.1
- Updated argocd-image-updater from version 0.11.4 to 0.12.0

### Patch Version Upgrades

- Updated whoami from version 5.2.0 to 5.2.1
- Updated snapshot-controller from version 4.0.0 to 4.0.1
- Updated sealed-secrets from version 2.17.0 to 2.17.1
- Added rook-ceph-cluster from version v1.16.0 to v1.16.0
- Updated rook-ceph from version v1.16.1 to v1.16.2
- Updated reloader from version 1.2.0 to 1.2.1
- Updated redmine from version 32.1.1 to 32.1.2
- Updated rabbitmq-cluster-operator from version 4.4.1 to 4.4.3
- Updated opensearch from version 2.30.0 to 2.30.1
- Added openobserve from version 0.14.7 to 0.14.7
- Updated opencost from version 1.43.0 to 1.43.2
- Updated metallb from version 6.4.2 to 6.4.4
- Updated mattermost-team-edition from version 6.6.67 to 6.6.70
- Updated harbor from version 1.16.1 to 1.16.2
- Updated fluent-bit from version 0.48.4 to 0.48.5
- Updated external-dns from version 8.7.1 to 8.7.3
- Updated erpnext from version 7.0.155 to 7.0.160
- Updated cilium from version 1.16.5 to 1.16.6
- Updated cert-manager from version v1.16.2 to v1.16.3
- Updated argo-cd from version 7.7.15 to 7.7.17

### Improvements

- [`85a48265`](../../commit/85a48265) Migrating cnpg in mattermost and updating the logical backup templates.
- [`3a498a67`](../../commit/3a498a67) fix: yamllint fix
- [`54d4431e`](../../commit/54d4431e) feat: split the cronjob, so all the container does not get spawned on a single node
- [`05cb0098`](../../commit/05cb0098) feat: added pvc support
- [`09a33c39`](../../commit/09a33c39) feat: added instruction to download the dbs
- [`9ce10d93`](../../commit/9ce10d93) chore: renamed from cve-dict to vuls-dict
- [`47ab3474`](../../commit/47ab3474) fix: the appversion and correct key to lookup to find the image.tag
- [`b1088620`](../../commit/b1088620) fix: deleted unwanted files from helm chart of cve-dictionary
- [`8075b92c`](../../commit/8075b92c) feat: added vuls-cve and oval db
- [`6d899590`](../../commit/6d899590) Fix project name in jsonnet for ArgoCD kubeaid apps
- [`9d77e0f5`](../../commit/9d77e0f5) fixing probe name for puppetserver
- [`b2db6ed7`](../../commit/b2db6ed7) adding ingress template for ciso-assistant
- [`93444600`](../../commit/93444600) (fix/capi-cluster) : MachineDeployment min-size defaults to 0
- [`df9eeb99`](../../commit/df9eeb99) (feat/capi-cluster) : add ClusterRole and ClusterRoleBinding, to support ClusterAPI scale from zero feature

## 8.1.0

### Minor Version Upgrades

- Updated velero from version 8.1.0 to 8.2.0
- Updated prometheus-smartctl-exporter from version 0.11.0 to 0.13.0
- Updated postgres-operator from version 1.13.0 to 1.14.0
- Updated opensearch-dashboards from version 2.25.0 to 2.26.0
- Updated opensearch from version 2.28.0 to 2.30.0
- Updated opentelemetry-operator from version 0.75.1 to 0.78.1
- Updated opencost from version 1.42.3 to 1.43.0
- Updated oncall from version 1.13.11 to 1.14.1
- Updated keycloakx from version 4.0.0 to 6.0.0
- Updated cluster-autoscaler from version 9.43.2 to 9.45.0
- Updated cloudnative-pg from version 0.22.1 to 0.23.0

### Patch Version Upgrades

- Updated teleport-kube-agent from version 17.1.1 to 17.1.5
- Updated teleport-cluster from version 17.1.1 to 17.1.5
- Added rook-ceph-cluster from version v1.16.0 to v1.16.0
- Updated rook-ceph from version v1.16.0 to v1.16.1
- Updated openobserve-collector from version 0.3.18 to 0.3.21
- Added openobserve from version 0.14.7 to 0.14.7
- Updated kubernetes-dashboard from version 7.10.0 to 7.10.1
- Updated keda from version 2.16.0 to 2.16.1
- Updated harbor from version 1.16.0 to 1.16.1
- Updated gatekeeper from version 3.18.1 to 3.18.2
- Updated fluent-bit from version 0.48.3 to 0.48.4
- Updated erpnext from version 7.0.146 to 7.0.155
- Updated aws-efs-csi-driver from version 3.1.4 to 3.1.5
- Updated argocd-image-updater from version 0.11.3 to 0.11.4
- Updated argo-cd from version 7.7.11 to 7.7.15

### Improvements

- [`4241f405`](../../commit/4241f405) (chore/capi-cluster) : minor UX improve by modifying a Helm parameter path
- [`f665ed21`](../../commit/f665ed21) (fix/capi-cluster) : using extraArgs instead of extraEnvs to enable ETCD metrics
- [`3a7a104a`](../../commit/3a7a104a) fix: moving the opsmondo alert into respective git repo
- [`3ca6d588`](../../commit/3ca6d588) fix: watchdog alerts should come from opsmondo helm chart
- [`09df8811`](../../commit/09df8811) (traefik) : enabling ServiceMonitor
- [`bc851e4d`](../../commit/bc851e4d) (capi-cluster) : using cluster-name + control-plane as label selectors in MachineHealthcheck
- [`1f947eef`](../../commit/1f947eef) (cluster-api) : Updating cluster-api-operator subchart to v0.15.1
- [`377a47af`](../../commit/377a47af) Updating container image versions in cluster-api and capi-cluster Helm chart
- [`8d444ae6`](../../commit/8d444ae6) (capi-cluster) : syncing Chart.lock with Chart.yaml
- [`72e80d21`](../../commit/72e80d21) (capi-cluster) : AWS Infrastructure Provider component should run in a master node
- [`4c9661a0`](../../commit/4c9661a0) (capi-cluster) : Helm chart error fixes
- [`a3563a80`](../../commit/a3563a80) (capi-cluster) : Always having ETCD metrics enabled
- [`064f1c48`](../../commit/064f1c48) (feat/capi-cluster) : allowing users to pass : extraArgs and extraVolumes to KubeAPI | files to be added in master nodes
- [`f2deec6e`](../../commit/f2deec6e) Update the README for relate chart Add nginx to relate deployment templated velero schedule's includenamespaces field
- [`452c1edf`](../../commit/452c1edf) adding ciso-assistant in helm charts
- [`bbcca257`](../../commit/bbcca257) fixed all blackbox probes
- [`ffcdb71a`](../../commit/ffcdb71a) remove commit for each helm update
- [`3a5d13af`](../../commit/3a5d13af) update kafka-operator chart, add steps in doc to use go with kafka
- [`4d7095be`](../../commit/4d7095be) adding templates to setup mariadb and redis instance using corresponding operators for erpnext
- [`dfea13b8`](../../commit/dfea13b8) adding erpnext helm chart under kubeaid to enable sales support data collection
- [`dc1641de`](../../commit/dc1641de) add smartmon disk relocated sector alert, move all smartmon alert rules to one file
- [`619be769`](../../commit/619be769) bug fix: mount eyaml secret on /tmp/puppet/configmap/eyaml/keys upstream pr - https://github.com/puppetlabs/puppetserver-helm-chart/pull/239
- [`0e64d89d`](../../commit/0e64d89d) update default volume
- [`86572b42`](../../commit/86572b42) add cnpg backup and ngnix server to serve static files

## 8.0.0

### Major Version Upgrades

- Updated keycloakx from version 3.0.0 to 4.0.0
- Updated ccm-hetzner from version 1.1.15 to 2.0.1

### Minor Version Upgrades

- Updated teleport-kube-agent from version 17.0.5 to 17.1.1
- Updated teleport-cluster from version 17.0.5 to 17.1.1
- Updated strimzi-kafka-operator from version 0.44.0 to 0.45.0
- Updated rook-ceph-cluster from version v1.15.6 to v1.16.0
- Updated rook-ceph from version v1.15.6 to v1.16.0
- Updated opensearch from version 2.27.1 to 2.28.0
- Updated community-operator from version 0.11.0 to 0.12.0
- Updated gitlab-runner from version 0.71.0 to 0.72.0
- Updated cluster-api-operator from version 0.14.0 to 0.15.0

### Patch Version Upgrades

- Updated sonarqube from version 10.8.0 to 10.8.1
- Updated rabbitmq-cluster-operator from version 4.4.0 to 4.4.1
- Added openobserve from version 0.14.7 to 0.14.7
- Updated metallb from version 6.4.1 to 6.4.2
- Updated gatekeeper from version 3.18.0 to 3.18.1
- Updated external-dns from version 8.7.0 to 8.7.1
- Updated crossplane from version 1.18.1 to 1.18.2
- Updated cilium from version 1.16.4 to 1.16.5
- Updated aws-efs-csi-driver from version 3.1.2 to 3.1.4
- Updated argo-cd from version 7.7.10 to 7.7.11

### Improvements

- [`109b8841`](../../commit/109b8841) Fixing hetzner-robot Helm chart
- [`26b6539e`](../../commit/26b6539e) Adding the hetzner-robot KubeAid App
- [`8fb9ab22`](../../commit/8fb9ab22) Updated the docker rules and fixed the test case for docker container status
- [`66d3c0ad`](../../commit/66d3c0ad) update from pg operator from zalando to cncf for relate in kbm
- [`75ecc54e`](../../commit/75ecc54e) Update helm chart update script to handle individual helm update logging properly and fix name change bug

## 7.0.0

### Major Version Upgrades

- Updated snapshot-controller from version 3.0.6 to 4.0.0
- Updated keycloakx from version 2.6.0 to 3.0.0

### Minor Version Upgrades

- Updated traefik from version 33.1.0 to 33.2.1
- Updated redmine from version 32.0.1 to 32.1.1
- Updated rabbitmq-cluster-operator from version 4.3.29 to 4.4.0
- Updated metallb from version 6.3.16 to 6.4.1
- Updated gatekeeper from version 3.17.1 to 3.18.0
- Updated external-dns from version 8.6.1 to 8.7.0
- Updated aws-ebs-csi-driver from version 2.37.0 to 2.38.1
- Updated strimzi-kafka-operator from version 0.38.0 to 0.44.0

### Patch Version Upgrades

- Updated teleport-kube-agent from version 17.0.4 to 17.0.5
- Updated teleport-cluster from version 17.0.4 to 17.0.5
- Updated openobserve-collector from version 0.3.15 to 0.3.18
- Updated openobserve from version 0.14.1 to 0.14.7
- Updated oncall from version 1.13.9 to 1.13.11
- Updated mattermost-team-edition from version 6.6.66 to 6.6.67
- Updated argocd-image-updater from version 0.11.2 to 0.11.3
- Updated argo-cd from version 7.7.7 to 7.7.10
- Added opentelemetry-operator from version 0.75.1 to 0.75.1
- Added opentelemetry-operator from version 0.75.1 to 0.75.1
- Updated openobserve-collector from version 0.3.14 to 0.3.15
- Added opentelemetry-operator from version 0.75.1 to 0.75.1
- Added opentelemetry-operator from version 0.75.1 to 0.75.1
- Updated openobserve-collector from version 0.3.14 to 0.3.15

### Improvements

- [`832a1406`](../../commit/832a1406) add kafka operator chart and templates
- [`a84f8da7`](../../commit/a84f8da7) Add proxy mode to keycloak chart due to upgrade to v25
- [`14d71e97`](../../commit/14d71e97) 730 Add openserve-collector & opentelemetry-operator
- [`78691fcc`](../../commit/78691fcc) removing explicit resource namespaces and templatizing secret names
- [`2a6f45c5`](../../commit/2a6f45c5) fix: Update tar command to use updated name after renaming

## 6.3.0

### Minor Version Upgrades

- Updated traefik from version 33.0.0 to 33.1.0
- Updated sonarqube from version 10.7.0+3598 to 10.8.0
- Updated sealed-secrets from version 2.16.2 to 2.17.0
- Updated aws-efs-csi-driver from version 3.0.8 to 3.1.2

### Patch Version Upgrades

- Updated teleport-kube-agent from version 17.0.2 to 17.0.4
- Updated teleport-cluster from version 17.0.2 to 17.0.4
- Added strimzi-kafka-operator from version 0.38.0 to 0.38.0
- Updated rabbitmq-cluster-operator from version 4.3.27 to 4.3.29
- Updated openobserve-collector from version 0.3.14 to 0.3.15
- Updated openobserve-standalone from version 0.13.5 to 0.13.6
- Updated openobserve from version 0.13.5 to 0.13.8
- Updated oncall from version 1.13.3 to 1.13.9
- Updated metallb from version 6.3.15 to 6.3.16
- Updated fluent-bit from version 0.48.1 to 0.48.3
- Updated external-dns from version 8.6.0 to 8.6.1
- Updated crossplane from version 1.18.0 to 1.18.1
- Updated argo-cd from version 7.7.5 to 7.7.7

### Improvements

- [`27bc985d`](../../commit/27bc985d) fix helm repo update script failing to untar newly downloaded chart tar files when naming is different and HELM_UPSTREAM_CHART_VERSION giving unbound variable error when there is no upstream chart already present
- [`59cd0be3`](../../commit/59cd0be3) adding blackbox prober for important services
- [`f906eef5`](../../commit/f906eef5) add steps to add new alerts for servers
- [`c763329f`](../../commit/c763329f) feat: add dashboard if the upstream mixin support it
- [`05ed13ba`](../../commit/05ed13ba) Fix netpol for cert-manager to allow prometheus scrapes
- [`b3e5b381`](../../commit/b3e5b381) add zfs state degrade rule in prometheus linuxaid
- [`0ef419fe`](../../commit/0ef419fe) add mixtool lint check in ci for jsonnet files
- [`877edfda`](../../commit/877edfda) fix mixtool lint
- [`5b1c6824`](../../commit/5b1c6824) Add keycloak Upgrade guide
- [`01982f7d`](../../commit/01982f7d) Make dnszone and dns hostedzone optional for cloudflare
- [`ad626322`](../../commit/ad626322) Add recovery doc for cnpg cluster

## 6.2.0

### Minor Version Upgrades

- Updated velero from version 8.0.0 to 8.1.0

### Patch Version Upgrades

- Updated teleport-kube-agent from version 17.0.1 to 17.0.2
- Updated teleport-cluster from version 17.0.1 to 17.0.2

### Improvements

- [`fdea4476`](../../commit/fdea4476) add mixtool in kubeai ci docker image
- [`a6864eea`](../../commit/a6864eea) feat: build dashboard for all the mixins kubeaid supports
- [`a055b063`](../../commit/a055b063) chore: added mixin-utils needed for grafonnet
- [`8c2bd877`](../../commit/8c2bd877) doc: fix for adding new mixins
- [`2ff09013`](../../commit/2ff09013) chore: added opencost-mixin and mixin-utils v0.14.0 for kube-prom
- [`2d044d25`](../../commit/2d044d25) chore: updated grafananet under v0.13.0 for kube-prom
- [`472b74b4`](../../commit/472b74b4) chore: updated kube-prom libaries
- [`bbf03557`](../../commit/bbf03557) fix: changed the promtool check format in gitea workflow
- [`a8ec4018`](../../commit/a8ec4018) add ci promtool checks for kube-prometheus mixins
- [`d8d9da91`](../../commit/d8d9da91) add missing prometheus rule in mixins
- [`20e85887`](../../commit/20e85887) Fix the spelling mistake
- [`b5b34c84`](../../commit/b5b34c84) deleting main folder from build/kube-prometheus/libraries/main
- [`95313f89`](../../commit/95313f89) fix: expr for mdraid promql rule
- [`10ecae3b`](../../commit/10ecae3b) add mdraid mixin in kube prometheus
- [`3bdc0fc7`](../../commit/3bdc0fc7) add new rule monitor::raid::mdraid::failed, update epr of monitor::raid::mdraid::degraded, and add tests
- [`4f6bcb14`](../../commit/4f6bcb14) feat: mdraid monitoring
- [`ef3de665`](../../commit/ef3de665) (add) : postgresql, redis, and gitea configurations https://gitea.obmondo.com/EnableIT/opsmondo/issues/261
- [`cfa568bd`](../../commit/cfa568bd) (remove) : postgresql and redis dependencies from gitea chart https://gitea.obmondo.com/EnableIT/opsmondo/issues/261
- [`c561f701`](../../commit/c561f701) (add) : gitea chart https://gitea.obmondo.com/EnableIT/opsmondo/issues/261

## 6.1.0

### Minor Version Upgrades

- Updated reloader from version 1.1.0 to 1.2.0
- Updated oncall from version 1.12.1 to 1.13.3
- Updated keycloakx from version 2.5.1 to 2.6.0
- Updated harbor from version 1.15.1 to 1.16.0
- Updated gitlab-runner from version 0.70.3 to 0.71.0
- Updated fluent-bit from version 0.47.10 to 0.48.1

### Patch Version Upgrades

- Updated tigera-operator from version v3.29.0 to v3.29.1
- Updated rook-ceph-cluster from version v1.15.5 to v1.15.6
- Updated rook-ceph from version v1.15.5 to v1.15.6
- Updated opensearch from version 2.27.0 to 2.27.1
- Updated openobserve-standalone from version 0.13.4 to 0.13.5
- Updated openobserve from version 0.13.4 to 0.13.5
- Updated cilium from version 1.16.3 to 1.16.4
- Updated cert-manager from version v1.16.1 to v1.16.2
- Updated argo-cd from version 7.7.3 to 7.7.5

### Improvements

- [`f82edb4b`](../../commit/f82edb4b) fix: added some default resource for puppet-server/db
- [`518ab125`](../../commit/518ab125) fix: tunned puppetserver and puppetdb, so it does not eat too much of memory
- [`3f2140b7`](../../commit/3f2140b7) Add openobserve helm chart
- [`9d52c555`](../../commit/9d52c555) remove zfs exporter
- [`1316dce1`](../../commit/1316dce1) feat: added zfs pool status monitoring
- [`53dbbc78`](../../commit/53dbbc78) add smartmon_sata failure as a mixin in kube-prometheus
- [`5af854dd`](../../commit/5af854dd) add relabeling in prometheus smartctl exporter servicemonitor
- [`82041ba4`](../../commit/82041ba4) add role and rolebinding for prom to scrape it from a respective prometheus namespace
- [`d7ee3cab`](../../commit/d7ee3cab) fix: look for servicemonitor under monitoring and puppetserver for customers

## 6.0.0

### Major Version Upgrades

- Updated velero from version 7.2.2 to 8.0.0
- Updated teleport-kube-agent from version 16.4.6 to 17.0.1
- Updated teleport-cluster from version 16.4.6 to 17.0.1
- Updated redmine from version 30.0.4 to 32.0.1

### Minor Version Upgrades

- Updated whoami from version 5.1.2 to 5.2.0
- Updated external-dns from version 8.5.1 to 8.6.0
- Updated aws-ebs-csi-driver from version 2.36.0 to 2.37.0

### Patch Version Upgrades

- Updated mattermost-team-edition from version 6.6.65 to 6.6.66
- Updated argocd-image-updater from version 0.11.1 to 0.11.2
- Updated argo-cd from version 7.7.0 to 7.7.3

### Improvements

- [`ab5f35b2`](../../commit/ab5f35b2) Fixed the alert query for domains status
- [`6a27021f`](../../commit/6a27021f) bug fix: fixed the env for puppet-agent status monitoring, since default env is master
- [`f678f88f`](../../commit/f678f88f) Added the template file for domain rule
- [`ed1216e8`](../../commit/ed1216e8) Enable domain monitoring
- [`7c06efc9`](../../commit/7c06efc9) Added the alert for domain down
- [`7812104a`](../../commit/7812104a) Fixing AWS InfrastructureProvider Helm template
- [`ddeaa441`](../../commit/ddeaa441) Adding blog : Demonstrating KubeAid (part 0)
- [`4979745e`](../../commit/4979745e) Adding Terraform code for creating a VPC setup for building custom AMIs
- [`9cd9b8c3`](../../commit/9cd9b8c3) fix smartmon disk rule name
- [`6d369aff`](../../commit/6d369aff) rename smart rule to smartmon_disk_health, add doc on how to test rule locally
- [`9288b25c`](../../commit/9288b25c) add smartmon_sata rule to handle sata cable failures
- [`485280ac`](../../commit/485280ac) Fixing KubeadmConfigTemplate not rendering
- [`39e5082d`](../../commit/39e5082d) Fixing indentation for taints in KubeadmConfigTemplate in capi-cluster app
- [`48a75a78`](../../commit/48a75a78) add puppet agent exporter deployment
- [`8142b396`](../../commit/8142b396) add steps for setting up keycloak and giving super user access in matomo
- [`726a1c64`](../../commit/726a1c64) Support Cluster API - Cluster AutoScaler integration

## 5.1.0

### Minor Version Upgrades

- Updated opensearch-dashboards from version 2.24.1 to 2.25.0
- Updated opensearch from version 2.26.1 to 2.27.0
- Updated oncall from version 1.11.5 to 1.12.1
- Updated mariadb-operator from version 0.35.1 to 0.36.0
- Updated keda from version 2.15.2 to 2.16.0
- Updated external-dns from version 8.3.12 to 8.5.1
- Updated crossplane from version 1.17.2 to 1.18.0
- Updated argo-cd from version 7.6.12 to 7.7.0

### Patch Version Upgrades

- Updated sealed-secrets from version 2.16.1 to 2.16.2
- Updated rook-ceph-cluster from version v1.15.4 to v1.15.5
- Updated rook-ceph from version v1.15.4 to v1.15.5
- Updated redmine from version 30.0.2 to 30.0.4
- Updated rabbitmq-cluster-operator from version 4.3.25 to 4.3.27
- Updated opencost from version 1.42.2 to 1.42.3
- Updated metallb from version 6.3.13 to 6.3.15
- Updated cluster-autoscaler from version 9.43.1 to 9.43.2

## 5.0.0

### Major Version Upgrades

- Updated traefik from version 32.1.1 to 33.0.0

### Minor Version Upgrades

- Updated tigera-operator from version v3.28.2 to v3.29.0
- Updated kubernetes-dashboard from version 7.9.0 to 7.10.0

### Patch Version Upgrades

- Updated velero from version 7.2.1 to 7.2.2
- Updated redmine from version 30.0.0 to 30.0.2
- Updated opencost from version 1.42.0 to 1.42.2
- Updated gitlab-runner from version 0.70.2 to 0.70.3
- Updated external-dns from version 8.3.11 to 8.3.12
- Updated argocd-image-updater from version 0.11.0 to 0.11.1

### Improvements

- [`81ba9fea`](../../commit/81ba9fea) fix: cert-manager failed to get parsed, due to templating issue feat: added dnszone support
- [`a40f15a6`](../../commit/a40f15a6) Adding support for specifying root EBS volume size
- [`c9b77dd0`](../../commit/c9b77dd0) fixed the golang version in the dockerfile, after changing the base image
- [`ab50d689`](../../commit/ab50d689) updated the dockerfile to use a noble base image
- [`74a1636e`](../../commit/74a1636e) fix: the context for docker build and removed obsolete options for template workflow
- [`3c0141b3`](../../commit/3c0141b3) fix: run the ci, when the workflow file is change for container image build
- [`32ef499c`](../../commit/32ef499c) fix: the image tag for the kubeaid-ci container image
- [`146230ad`](../../commit/146230ad) removed the bin/tag-update.sh script
- [`fef4c5cb`](../../commit/fef4c5cb) feat: added a support for updating argocd template file with correct tag and added doc as well
- [`38ba0c12`](../../commit/38ba0c12) Add config repo tag updater script and install yq
- [`885d9982`](../../commit/885d9982) update add-commits script to support github commit hash link by adding relative link to commit hash
- [`86107ac2`](../../commit/86107ac2) remove : and add local commit hash linking in changelog for github
- [`7b703a29`](../../commit/7b703a29) Add comment for kubeaid managed apps from cluster specific jsonnet
- [`0405d178`](../../commit/0405d178) Remove redmine app from list of kubeaid apps in Prometheus recording rule
- [`d9e08469`](../../commit/d9e08469) Fix and rename kubeaid managed apps and recording rules for Prometheus
- [`d9153b41`](../../commit/d9153b41) Fixing link to the KubeAid Bootstrap Script container image in KubeAid demo blog (Part 1)

## 4.3.0

### Minor Version Upgrades

- Updated mariadb-operator from version 0.34.0 to 0.35.1
- Updated kubernetes-dashboard from version 7.8.0 to 7.9.0

### Patch Version Upgrades

- Updated yetibot from version 1.0.106 to 1.0.107
- Updated teleport-kube-agent from version 16.4.3 to 16.4.6
- Updated teleport-cluster from version 16.4.3 to 16.4.6
- Updated opensearch-dashboards from version 2.24.0 to 2.24.1
- Updated opensearch from version 2.26.0 to 2.26.1
- Updated oncall from version 1.11.3 to 1.11.5
- Updated mattermost-team-edition from version 6.6.64 to 6.6.65
- Updated gitlab-runner from version 0.70.1 to 0.70.2
- Updated external-dns from version 8.3.9 to 8.3.11
- Updated crossplane from version 1.17.1 to 1.17.2

### Improvements

- [`8f8b179f`](../../commit/8f8b179f) Support for changing memory requests and limits for PostgreSQL in KeycloakX Helm Chart
- [`0acaed4d`](../../commit/0acaed4d) Removed CPU limit for CNPG cluster in KeycloakX helm chart
- [`733f95dc`](../../commit/733f95dc) fixing hbk prometheus
- [`4fb88b73`](../../commit/4fb88b73) (cert-manager) : Simplifying the ClusterIssuer template | Fixes for making the wildcard certificates feature work
- [`1fca8b8c`](../../commit/1fca8b8c) Specifying AWS CLI command to create SSH KeyPair

## 4.2.0

### Minor Version Upgrades

- Updated gitlab-runner from version 0.69.0 to 0.70.1
- Updated aws-ebs-csi-driver from version 2.35.1 to 2.36.0

### Patch Version Upgrades

- Updated teleport-kube-agent from version 16.4.2 to 16.4.3
- Updated teleport-cluster from version 16.4.2 to 16.4.3
- Updated rook-ceph-cluster from version v1.15.3 to v1.15.4
- Updated rook-ceph from version v1.15.3 to v1.15.4
- Updated rabbitmq-cluster-operator from version 4.3.24 to 4.3.25
- Updated oncall from version 1.11.0 to 1.11.3
- Updated mattermost-team-edition from version 6.6.63 to 6.6.64
- Updated keda from version 2.15.1 to 2.15.2
- Updated cluster-autoscaler from version 9.43.0 to 9.43.1
- Updated cloudnative-pg from version 0.22.0 to 0.22.1
- Updated cilium from version 1.16.2 to 1.16.3
- Updated argo-cd from version 7.6.8 to 7.6.12

### Improvements

- [`2c76119b`](../../commit/2c76119b) Adding KubeAid demo blog (Part 1)

## 4.1.0

### Minor Version Upgrades

- Updated oncall from version 1.10.2 to 1.11.0
- Updated mariadb-operator from version 0.33.0 to 0.34.0
- Updated kubernetes-dashboard from version 7.7.0 to 7.8.0
- Updated cluster-api-operator from version 0.13.0 to 0.14.0

### Patch Version Upgrades

- Updated traefik from version 32.1.0 to 32.1.1
- Updated metrics-server from version 3.12.1 to 3.12.2
- Updated k8s-event-logger from version 1.1.7 to 1.1.8
- Updated cert-manager from version v1.16.0 to v1.16.1

### Improvements

- [`d289c927`](../../commit/d289c927) Making CAPI Cluster App's default values file compatible with the optional customerid feature
- [`64f72b7b`](../../commit/64f72b7b) Make customerid optional in CAPI Cluster Helm values
- [`9d18cb83`](../../commit/9d18cb83) add/renamed the references and links to kubeaid
- [`618f0bf3`](../../commit/618f0bf3) Add support for storage blob network rules
- [`261f66a1`](../../commit/261f66a1) enable azure policy

## 4.0.0

### Major Version Upgrades

- Updated redmine from version 29.0.6 to 30.0.0

### Minor Version Upgrades

- Updated traefik from version 32.0.0 to 32.1.0
- Updated sonarqube from version 10.6.1+3163 to 10.7.0+3598
- Updated opensearch-dashboards from version 2.23.0 to 2.24.0
- Updated opensearch from version 2.25.0 to 2.26.0
- Updated oncall from version 1.9.30 to 1.10.2
- Updated kubernetes-dashboard from version 7.6.1 to 7.7.0
- Updated cluster-autoscaler from version 9.41.0 to 9.43.0
- Updated cert-manager from version v1.15.3 to v1.16.0

### Patch Version Upgrades

- Updated rook-ceph-cluster from version v1.15.2 to v1.15.3
- Updated rook-ceph from version v1.15.2 to v1.15.3
- Updated rabbitmq-cluster-operator from version 4.3.23 to 4.3.24
- Updated metallb from version 6.3.12 to 6.3.13
- Updated fluent-bit from version 0.47.9 to 0.47.10
- Updated external-dns from version 8.3.8 to 8.3.9
- Updated argo-cd from version 7.6.5 to 7.6.8

### Improvements

- [`85759c07`](../../commit/85759c07) MachinePool annotation required for the AWS native autoscaler to autoscale it
- [`f43f1e77`](../../commit/f43f1e77) bootstrap crossplane
- [`84054ce6`](../../commit/84054ce6) Change deployment.revisionHistoryLimit type to int from string for Traefik KubeAid app

## 3.0.0

### Major Version Upgrades

- Updated traefik from version 31.1.1 to 32.0.0

### Minor Version Upgrades

- Updated mariadb-operator from version 0.31.0 to 0.33.0
- Updated cluster-autoscaler from version 9.37.0 to 9.41.0

### Patch Version Upgrades

- Updated zfs-localpv from version 2.6.1 to 2.6.2
- Updated teleport-kube-agent from version 16.4.0 to 16.4.2
- Updated teleport-cluster from version 16.4.0 to 16.4.2
- Updated rabbitmq-cluster-operator from version 4.3.22 to 4.3.23
- Updated oncall from version 1.9.25 to 1.9.30
- Updated k8s-event-logger from version 1.1.6 to 1.1.7
- Updated graylog from version 2.3.9 to 2.3.10
- Updated cilium from version 1.16.1 to 1.16.2
- Updated argo-cd from version 7.6.1 to 7.6.5

### Improvements

- [`c0dc582b`](../../commit/c0dc582b) Add network rules for private link access
- [`5854e551`](../../commit/5854e551) Add coredns chart for custom DNS servers (#424)
- [`20683255`](../../commit/20683255) Fix template to allow custom ingressClass for http solver in cert-manager https://gitea.obmondo.com/EnableIT/qd2xcggwag/issues/449

## 2.2.0

### Minor Version Upgrades

- Updated traefik from version 31.0.0 to 31.1.1
- Updated teleport-kube-agent from version 16.3.0 to 16.4.0
- Updated teleport-cluster from version 16.3.0 to 16.4.0
- Updated opensearch-dashboards from version 2.22.0 to 2.23.0
- Updated opensearch from version 2.24.0 to 2.25.0
- Updated haproxy from version 1.22.0 to 1.23.0
- Updated gitlab-runner from version 0.68.1 to 0.69.0
- Updated argo-cd from version 7.5.2 to 7.6.1

### Patch Version Upgrades

- Updated zfs-localpv from version 2.6.0 to 2.6.1
- Updated tigera-operator from version v3.28.1 to v3.28.2
- Updated rook-ceph-cluster from version v1.15.1 to v1.15.2
- Updated rook-ceph from version v1.15.1 to v1.15.2
- Updated redmine from version 29.0.5 to 29.0.6
- Updated metallb from version 6.3.11 to 6.3.12
- Updated crossplane from version 1.17.0 to 1.17.1
- Updated aws-ebs-csi-driver from version 2.35.0 to 2.35.1

### Improvements

- [`f7e69e6c`](../../commit/f7e69e6c) Remove CPU Limits from CrossPlane KubeAid app
- [`def0201d`](../../commit/def0201d) Support for specifying taints for a MachinePool | Adding a NOTE about MachinePool labels
- [`101fadc5`](../../commit/101fadc5) add service monitoring to errbot and update image link

## 2.1.0

### Minor Version Upgrades

- Updated teleport-kube-agent from version 16.2.1 to 16.3.0
- Updated teleport-cluster from version 16.2.1 to 16.3.0
- Updated opensearch-dashboards from version 2.21.2 to 2.22.0
- Updated opensearch from version 2.23.2 to 2.24.0
- Updated mariadb-operator from version 0.30.0 to 0.31.0
- Updated kubernetes-dashboard from version 7.5.0 to 7.6.1
- Updated aws-ebs-csi-driver from version 2.34.0 to 2.35.0

### Patch Version Upgrades

- Updated redmine from version 29.0.4 to 29.0.5
- Updated oncall from version 1.9.22 to 1.9.25
- Updated mattermost-team-edition from version 6.6.62 to 6.6.63
- Updated gatekeeper from version 3.17.0 to 3.17.1
- Updated external-dns from version 8.3.7 to 8.3.8

### Improvements

- [`976335cd`](../../commit/976335cd) (add) : kube-prometheus version 0.14.0 and add-version script
- [`a4b6de55`](../../commit/a4b6de55) Using user specified secret name instead of capi-cluster-token in AWS InfrastructureProvider
- [`9cb20e84`](../../commit/9cb20e84) Using user specified secret name instead of capi-cluster-token in AWS InfrastructureProvider
- [`75a1144a`](../../commit/75a1144a) Upgrade keycloak and remove discarded param
- [`14bad7f9`](../../commit/14bad7f9) Update graylog/upgrading.md with compatibility matrix and reference link
- [`8d6c7028`](../../commit/8d6c7028) Rename graylog6.0.5.md to upgrading.md and update instructions for Graylog and MongoDB upgrade
- [`6784ef4e`](../../commit/6784ef4e) Add readme to Upgrade Graylog and MongoDB to version 6.0.5 and 6.0.16 respectively

## 2.0.0

### Major Version Upgrades

- Updated traefik from version 30.1.0 to 31.0.0

### Minor Version Upgrades

- Updated velero from version 7.1.5 to 7.2.1
- Updated cluster-api-operator from version 0.12.0 to 0.13.0

### Patch Version Upgrades

- Updated teleport-kube-agent from version 16.2.0 to 16.2.1
- Updated teleport-cluster from version 16.2.0 to 16.2.1
- Updated snapshot-controller from version 3.0.5 to 3.0.6
- Updated rook-ceph-cluster from version v1.15.0 to v1.15.1
- Updated rook-ceph from version v1.15.0 to v1.15.1
- Updated rabbitmq-cluster-operator from version 4.3.21 to 4.3.22
- Updated opensearch-dashboards from version 2.21.1 to 2.21.2
- Updated opensearch from version 2.23.1 to 2.23.2
- Updated oncall from version 1.9.20 to 1.9.22
- Updated metallb from version 6.3.10 to 6.3.11
- Updated keycloakx from version 2.5.0 to 2.5.1
- Updated fluent-bit from version 0.47.7 to 0.47.9
- Updated external-dns from version 8.3.5 to 8.3.7

### Improvements

- [`350661b0`](../../commit/350661b0) chore: Remove Middleware and Use Ingress Route
- [`ace356f0`](../../commit/ace356f0) (fix/multiple-machinepool-support) Having multiple KubeadmConfigs - one for each MachinePool
- [`f9d42b03`](../../commit/f9d42b03) Adding AWS CCM as a KubeAid managed app | Removing AWS CCM, Hetzner CCM and Cilium HelmChartProxies | Removing Helm ClusterAPI addon | Installing Cilium and AWS CCM using postKubeadm commands
- [`729be650`](../../commit/729be650) chore: Update middleware name to puppetdb-middlewaretcp.yaml (#398)
- [`cf63dc37`](../../commit/cf63dc37) (fix) : kubeaid-config in example commands
- [`85f13bea`](../../commit/85f13bea) (fix) : kubernetes-config-enableit to kubeaid-config
- [`a07d8448`](../../commit/a07d8448) (clean + update) : remove 7e.. commit and add main vendor files
- [`b550d973`](../../commit/b550d973) (clean) : keeping the generic kubeaid-config repo name
- [`fcc52055`](../../commit/fcc52055) (add) : the latest kube-prom deps https://github.com/prometheus-operator/kube-prometheus/commit/74e445ae4a2582f978bae2e0e9b63024d7f759d6
- [`589fe91f`](../../commit/589fe91f) (docs) : addressing to comment
- [`63d71261`](../../commit/63d71261) (update) : readme with more info
- [`04557af4`](../../commit/04557af4) (docs) : default version
- [`3f35ac66`](../../commit/3f35ac66) (clean) : main stuff
- [`fc236715`](../../commit/fc236715) (fix) : build script with default commit/tag
- [`88bce270`](../../commit/88bce270) (add) : kube-prom main
- [`36529fc6`](../../commit/36529fc6) Adding support for user specified labels for a MachinePool
- [`409aa7d7`](../../commit/409aa7d7) chore: Rename middleware.yaml to puppetdb-middlewaretcp.yaml
- [`a934cf33`](../../commit/a934cf33) chore: Rename middleware.yaml to puppetdb-middlewaretcp.yaml
- [`8e027ee9`](../../commit/8e027ee9) Adding support for multiple MachinePools
- [`1a55b3ea`](../../commit/1a55b3ea) Removing CertManager, ArgoCD, SealedSecrets and AWS EBS HelmChartProxies (they'll be installed using KubeAid)
- [`84694ba7`](../../commit/84694ba7) upgrade argocd

## 1.4.0

### Minor Version Upgrades

- Updated teleport-kube-agent from version 16.1.7 to 16.2.0
- Updated teleport-cluster from version 16.1.7 to 16.2.0
- Updated reloader from version 1.0.121 to 1.1.0
- Updated mariadb-operator from version 0.29.0 to 0.30.0
- Updated crossplane from version 1.16.0 to 1.17.0
- Updated aws-ebs-csi-driver from version 2.33.0 to 2.34.0
- Updated argo-cd from version 7.4.5 to 7.5.2

### Patch Version Upgrades

- Updated whoami from version 5.1.1 to 5.1.2
- Updated rabbitmq-cluster-operator from version 4.3.19 to 4.3.21
- Updated opensearch-dashboards from version 2.21.0 to 2.21.1
- Updated opensearch from version 2.23.0 to 2.23.1
- Updated oncall from version 1.9.12 to 1.9.20
- Updated mattermost-team-edition from version 6.6.61 to 6.6.62
- Updated harbor from version 1.15.0 to 1.15.1

### Improvements

- [`a6d60f64`](../../commit/a6d60f64) Update titles in CHANGELOG, script and add patch dump codition when no helm updates are available since last update
- [`5afabefd`](../../commit/5afabefd) wiki for keycloak custom theme
- [`ed933e77`](../../commit/ed933e77) install cni and ccm as a part of post kubadm commands since its needed for the other nodes to be provisioned
- [`9d5cf60c`](../../commit/9d5cf60c) Update caph version
- [`be13744c`](../../commit/be13744c) use ubuntu 24.04
- [`ca8e8c8f`](../../commit/ca8e8c8f) :no-diff Add procedure for Traefik chart upgrade
- [`84dc17f2`](../../commit/84dc17f2) Revert "Fixed the template to read the correct value for nodes"
- [`9476b6f5`](../../commit/9476b6f5) Fixed the template to read the correct value for nodes
- [`85f033dd`](../../commit/85f033dd) Update the version of k8s and caph
- [`3c192d85`](../../commit/3c192d85) fix: bumped the prometheus version in prom-linuxaid
- [`7146d88c`](../../commit/7146d88c) Fixed lint
- [`5a1ce66e`](../../commit/5a1ce66e) fixed machineDeployment SystemManagedMachiePool
- [`ea3df458`](../../commit/ea3df458) fixed machineDeployment
- [`c492a438`](../../commit/c492a438) Added example value file
- [`81cdd6e8`](../../commit/81cdd6e8) Make default value of azure provider as false
- [`099ab8db`](../../commit/099ab8db) Added loop for machinePool
- [`a113f5cb`](../../commit/a113f5cb) Added loop for machineDeployment
- [`03274d7c`](../../commit/03274d7c) Fixing value file
- [`85326b52`](../../commit/85326b52) Updated readmefile
- [`3875c4b1`](../../commit/3875c4b1) Updated readmefile
- [`16ae93c3`](../../commit/16ae93c3) Added subchart info in chart.yaml
- [`9b9dedf2`](../../commit/9b9dedf2) Added SelfManaged azureClusterAPi
- [`6406970e`](../../commit/6406970e) fix: cert_expiry prom rule fixed in prom-linuxaid, since pushprox is depcrecated now
- [`9c22d854`](../../commit/9c22d854) Adding commented out code for Cilium NetKit support
- [`3ec5e9c3`](../../commit/3ec5e9c3) Removing unnecessary ClusterAPI HelmChartProxy
- [`31bc6afa`](../../commit/31bc6afa) Updating CertManager version and enabling CertManager CRDs to be installed - in HelmChartProxy for ClusterAPI
- [`d924b26c`](../../commit/d924b26c) Adding Cilium specific CNI ingress rules in AWSCluster for ClusterAPI
- [`a15d1f66`](../../commit/a15d1f66) Updating Cilium version to 1.16.0 in ClusterAPI HelmChartProxy

## 1.3.0

### Minor Version Upgrades

- Updated traefik from version 30.0.2 to 30.1.0
- Updated rook-ceph-cluster from version v1.14.9 to v1.15.0
- Updated rook-ceph from version v1.14.9 to v1.15.0
- Updated prometheus-adapter from version 4.10.0 to 4.11.0
- Updated postgres-operator from version 1.12.2 to 1.13.0
- Updated opensearch-dashboards from version 2.20.0 to 2.21.0
- Updated opensearch from version 2.22.0 to 2.23.0
- Updated opencost from version 1.41.0 to 1.42.0
- Updated oncall from version 1.8.9 to 1.9.12
- Updated keycloakx from version 2.4.4 to 2.5.0
- Updated gitlab-runner from version 0.67.1 to 0.68.1
- Updated gatekeeper from version 3.16.3 to 3.17.0
- Updated cloudnative-pg from version 0.21.6 to 0.22.0
- Updated cerebro from version 2.0.5 to 2.1.0

### Patch Version Upgrades

- Updated velero from version 7.1.4 to 7.1.5
- Updated teleport-kube-agent from version 16.1.4 to 16.1.7
- Updated teleport-cluster from version 16.1.4 to 16.1.7
- Updated redmine from version 29.0.3 to 29.0.4
- Updated rabbitmq-cluster-operator from version 4.3.18 to 4.3.19
- Updated mattermost-team-edition from version 6.6.60 to 6.6.61
- Updated keda from version 2.15.0 to 2.15.1
- Updated graylog from version 2.3.8 to 2.3.9
- Updated fluent-bit from version 0.47.5 to 0.47.7
- Updated external-dns from version 8.3.4 to 8.3.5
- Updated cilium from version 1.16.0 to 1.16.1
- Updated cert-manager from version v1.15.2 to v1.15.3
- Updated argo-cd from version 7.4.2 to 7.4.5

### Improvements

- [`f931fffe`](../../commit/f931fffe) updated the prometheus metrics alert to handle boot time as well
- [`44a0e0ec`](../../commit/44a0e0ec) Add add-commit bash script and call it in helm-repo-update script and update CHANGELOG with commits as per new standard
- [`a3293137`](../../commit/a3293137) refactor: Update TCP ingress route for puppetdb to use new domain name
- [`e40cfb96`](../../commit/e40cfb96) fixed the alert expression for node which are not sending metrics within the timefram
- [`a74fb76d`](../../commit/a74fb76d) feat: Add TCP ingress route for puppetdb
- [`5be86fec`](../../commit/5be86fec) refactor: Update IP allowlist in puppetserver middleware.yaml
- [`6ad2a8ae`](../../commit/6ad2a8ae) feat: Add middleware for IP allowlist in puppetserver ingress route
- [`d706ddce`](../../commit/d706ddce) fixed the watchdog alert to alert if alertmanager are not sending the watchdog alert within a time-frame
- [`2780a6f2`](../../commit/2780a6f2) fix: job name of opsmondo
- [`1c8c9ab0`](../../commit/1c8c9ab0) [FEAT] add default value for networkpolicies
- [`0baf17c1`](../../commit/0baf17c1) change matomo version to 5.1.1
- [`cb080daf`](../../commit/cb080daf) wildcard certificates should be set to disabled as a default
- [`35adfd74`](../../commit/35adfd74) need kind in ingressroute object
- [`4019afc4`](../../commit/4019afc4) removed middleware from ingressroute, it was never working, and its moved to client cert auth
- [`dcf43853`](../../commit/dcf43853) upgrade prom/alertmanager and grafana version in prom-linuxaid helm chart
- [`e6c69984`](../../commit/e6c69984) [FEAT] add netpol template to fluentbit
- [`730161c0`](../../commit/730161c0) changed the alert expr for arogcd-app which are unhealthy and outofsync
- [`f1e1a7d6`](../../commit/f1e1a7d6) removed .gitignore from the kubeaid list and fixed metadata.name for promrule and added a default project
- [`2973d15b`](../../commit/2973d15b) added support for monitoring oosync apps of argocd, for now only kubeaid apps
- [`16945fb8`](../../commit/16945fb8) removed puppetserver image and tag and let it come from upstream default values file
- [`0f3414e4`](../../commit/0f3414e4) removed mastersfor ingressroute for puppetserver, since we cant generate new CA cert, if new customer/users comes up. otherwise we will have re-gen all the cert of the puppet agent, which is not feasible
- [`70d0b5c3`](../../commit/70d0b5c3) fixed puppetserver values file to be more generic
- [`70c04e7c`](../../commit/70c04e7c) changed the cron time for puppet git pull
- [`dd69e2ca`](../../commit/dd69e2ca) Installing tzinfo-data to puppet server
- [`cc87bbec`](../../commit/cc87bbec) fixed the puppetserver helm chart bug when mounting eyaml
- [`3711dd68`](../../commit/3711dd68) added an empty value for ingressrotue for puppetserver
- [`468c7076`](../../commit/468c7076) fix: handle puppet agent for user which has few puppet agent
- [`2b6dee6d`](../../commit/2b6dee6d) removed prometheus report setting, since its not setup entirely
- [`c6a9b090`](../../commit/c6a9b090) added a custom gem to be installed, need by one of the puppet function on linuxaid
- [`0207de09`](../../commit/0207de09) added node_terminus setting in puppet server section
- [`43ef8c98`](../../commit/43ef8c98) fixed the customentrypoints bug in values file for puppetserver
- [`3a1d5010`](../../commit/3a1d5010) added enc support and updated readme as well
- [`7f02e48e`](../../commit/7f02e48e) removed options from ingressroutetcp as its not wanted
- [`fda279cd`](../../commit/fda279cd) fixed the autosign path for puppetserver
- [`8ed24a46`](../../commit/8ed24a46) added autosign script puppetserver
- [`3d92261b`](../../commit/3d92261b) migrated the ingressroute to ingressroutetcp and removed options as per the tcp spec
- [`af1ff6c7`](../../commit/af1ff6c7) changed the object name from ingressroute to ingressroutetcp
- [`16a606ea`](../../commit/16a606ea) added passthrough and remove certresolver, since we dont need it
- [`fde8302d`](../../commit/fde8302d) added ingressroute and disabled ingress
- [`7d742f78`](../../commit/7d742f78) Fix providers and upgrad vpc module
- [`76b51ba3`](../../commit/76b51ba3) update helm-repo-update script with logging in changelog, auto tag bumping according to helm charts being updated and update commit structure
- [`0edee695`](../../commit/0edee695) doc: updated readme and an example netrc file
- [`f8f23501`](../../commit/f8f23501) lets not run r10k as sidecar, to avoid multiple container for it and fixed the r10k spec issue, entered in the wrong place
- [`967e92d8`](../../commit/967e92d8) added puppeturl and secret to access the puppet git repo
- [`a0bf9874`](../../commit/a0bf9874) wip
- [`a553cce0`](../../commit/a553cce0) fixed the ingress alignment
- [`2e5db425`](../../commit/2e5db425) fix: fixed the env and secret name as per new object name for puppetserver
- [`86a3774a`](../../commit/86a3774a) fix: added namespace support to postgresql puppetserver
- [`334bfb84`](../../commit/334bfb84) fixes:

## 1.2.0

### Minor Version Upgrades

- Updated opensearch-dashboards from version 2.19.1 to 2.20.0
- Updated opensearch from version 2.21.0 to 2.22.0
- Updated community-operator from version 0.10.0 to 0.11.0

### Patch Version Upgrades

- Updated teleport-kube-agent from version 16.1.3 to 16.1.4
- Updated teleport-cluster from version 16.1.3 to 16.1.4
- Updated rabbitmq-cluster-operator from version 4.3.17 to 4.3.18
- Updated metallb from version 6.3.9 to 6.3.10
- Updated aws-efs-csi-driver from version 3.0.7 to 3.0.8
- Updated argo-cd from version 7.4.1 to 7.4.2

### Improvements

- [`ca279e10`](../../commit/ca279e10) Update changelog format
- [`a553cce0`](../../commit/a553cce0) fixed the ingress alignment
- [`c78a3a5b`](../../commit/c78a3a5b) small spelling fix and add log delition and garbage collection history
- [`52b24a6d`](../../commit/52b24a6d) harbor clean up doc
- [`ca004f96`](../../commit/ca004f96) Fixed cilium template condition
- [`044ed1b6`](../../commit/044ed1b6) Added a readme file for azure cluster api
- [`2e5db425`](../../commit/2e5db425) fix: fixed the env and secret name as per new object name for puppetserver
- [`86a3774a`](../../commit/86a3774a) fix: added namespace support to postgresql puppetserver
- [`334bfb84`](../../commit/334bfb84) fixes:
- [`62e841a7`](../../commit/62e841a7) Added a helm chart for azure cluster api
- [`98f94caa`](../../commit/98f94caa) Fixed Yaml linting
- [`d6f40a65`](../../commit/d6f40a65) Added capz version
- [`edf3a588`](../../commit/edf3a588) Added Azure capz helm chart
- [`5c93bc15`](../../commit/5c93bc15) setup matomo in k8s

## 1.1.0

### Minor Version Upgrades

- Updated keda from version 2.14.2 to 2.15.0
- Updated cluster-api-operator from version 0.11.0 to 0.12.0
- Updated argo-cd from version 7.3.11 to 7.4.1

### Patch Version Upgrades

- Updated teleport-kube-agent from version 16.1.0 to 16.1.3
- Updated teleport-cluster from version 16.1.0 to 16.1.3
- Updated reloader from version 1.0.119 to 1.0.121
- Updated rabbitmq-cluster-operator from version 4.3.16 to 4.3.17
- Updated oncall from version 1.8.8 to 1.8.9
- Updated keycloakx from version 2.4.3 to 2.4.4
- Updated external-dns from version 8.3.3 to 8.3.4
- Updated dokuwiki from version 16.2.10 to 16.2.11

## 1.0.0

### Major Version Upgrades

- Updated matomo from version 7.3.7 to 8.0.5
- Updated redmine from version 28.2.7 to 29.0.3
- Updated traefik from version 29.0.0 to 30.0.2

### Minor Version Upgrades

- Updated aws-ebs-csi-driver from version 2.32.0 to 2.33.0
- Updated cilium from version 1.15.6 to 1.16.0
- Updated external-dns from version 8.1.0 to 8.3.3
- Updated fluent-bit from version 0.46.11 to 0.47.5
- Updated gitlab-runner from version 0.66.0 to 0.67.1
- Updated opencost from version 1.40.0 to 1.41.0

### Patch Version Upgrades

- Updated argo-cd from version 7.3.4 to 7.3.11
- Updated aws-efs-csi-driver from version 3.0.6 to 3.0.7
- Updated cert-manager from version v1.15.1 to v1.15.2
- Updated cloudnative-pg from version 0.21.5 to 0.21.6
- Updated dokuwiki from version 16.2.6 to 16.2.10
- Updated mattermost-team-edition from version 6.6.58 to 6.6.60
- Updated metallb from version 6.3.7 to 6.3.9
- Updated oncall from version 1.8.1 to 1.8.8
- Updated opensearch-dashboards from version 2.19.0 to 2.19.1
- Updated rabbitmq-cluster-operator from version 4.3.13 to 4.3.16
- Updated reloader from version 1.0.116 to 1.0.119
- Updated rook-ceph from version v1.14.8 to v1.14.9
- Updated rook-ceph-cluster from version v1.14.4 to v1.14.9
- Updated sealed-secrets from version 2.16.0 to 2.16.1
- Updated sonarqube from version 10.6.0+3033 to 10.6.1+3163
- Updated tigera-operator from version v3.28.0 to v3.28.1
- Updated velero from version 7.1.0 to 7.1.4
