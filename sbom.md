# KubeAid Project - Software Bill of Materials (SBOM)

**Date:** December 28, 2026

## Summary of Dependencies

- alloy
- argo-cd
- argocd-image-updater
- aws-ebs-csi-driver
- aws-efs-csi-driver
- azure-workload-identity-webhook
- azuredisk-csi-driver
- bulwark-mail
- buzz
- calcom
- capi-cluster
- castopod
- ccm-aws
- ccm-azure
- ccm-hetzner
- cerebro
- cert-manager
- cilium
- ciso-assistant
- cloudnative-pg
- cluster-api-operator
- cluster-autoscaler
- collabora-online
- coredns
- crossplane
- crossplane-compositions
- dokuwiki
- erpnext
- errbot
- etcd-backup
- external-dns
- filebeat
- fluent-bit
- friendica
- funkwhale
- garage
- gatekeeper
- gitea
- gitea-actions
- gitlab-runner
- goalerts
- gpu-operator
- grafana-operator
- graylog
- hami
- haproxy
- harbor
- hcloud-csi-driver
- homeassistant-operator
- ingress-nginx
- k8s-event-logger
- keda
- keycloakx
- kserve
- kube2iam
- kubeaid-addons
- kubeaid-agent
- kubeaid-backup-exporter
- kubeaid-custom-azure
- kubeaid-security-config
- kubeaid-security-exporter
- kubearmor
- kubelet-csr-approver
- kubescape-operator
- kyverno
- lemmy
- linuxaid-agents
- linuxaid-security-exporter
- localpv-provisioner
- mail
- mariadb-operator
- matomo
- mattermost-operator
- metal3
- metallb
- metrics-server
- mimir
- mongodb-kubernetes
- netbird
- netbird-operator
- nextcloud
- ntfy
- obmondo-k8s-agent
- odoo
- openbao
- opencost
- opendesk-coturn
- openobserve
- openolat
- opensearch
- opensearch-dashboards
- opensearch-operator
- opentelemetry-operator
- openvox
- opsbridge
- peertube
- postgres-operator
- prometheus-adapter
- prometheus-linuxaid
- qdrant
- rabbitmq-operator
- redis-operator
- redmine
- relate
- reloader
- rook-ceph
- sealed-secrets
- seaweedfs
- sftpgo
- smartmon-exporter
- snapshot-controller
- sonarqube
- spegel
- stalwart
- step-ca
- strimzi-kafka-operator
- teleport-cluster
- teleport-kube-agent
- tetragon
- tigera-operator
- traefik
- traefik-forward-auth
- trivy-operator
- twenty
- velero
- version-checker
- vuls-dictionary
- whoami
- zfs-localpv

## Dependency Details

### alloy

- **Images:**
  - docker.io/grafana/alloy:v1.23.0
  - quay.io/prometheus-operator/prometheus-config-reloader:v0.94.2@sha256:a1897c67478bc23434534e91ad3855280771196b1daf17144db9dbcb655bef71

### argo-cd

- **Images:**
  - ecr-public.aws.com/docker/library/redis:8.6.4-alpine
  - quay.io/argoproj/argocd:v3.6.7

### argocd-image-updater

- **Images:**
  - quay.io/argoprojlabs/argocd-image-updater:v1.5.1

### aws-ebs-csi-driver

- **Images:**
  - public.ecr.aws/csi-components/csi-attacher:v4.13.1-eksbuild.1
  - public.ecr.aws/csi-components/csi-node-driver-registrar:v2.18.1-eksbuild.1
  - public.ecr.aws/csi-components/csi-provisioner:v6.4.1-eksbuild.1
  - public.ecr.aws/csi-components/csi-resizer:v2.3.1-eksbuild.1
  - public.ecr.aws/csi-components/livenessprobe:v2.20.1-eksbuild.1
  - public.ecr.aws/ebs-csi-driver/aws-ebs-csi-driver:v1.70.0
  - us-central1-docker.pkg.dev/k8s-staging-test-infra/images/kubekins-e2e:v20261207-169851b161-master@sha256:be932fc7cd173a4390dec67bf05a1301c9f1a702a5e6fe389bd6aa4ecb215b2d

### aws-efs-csi-driver

- **Images:**
  - public.ecr.aws/csi-components/csi-node-driver-registrar:v2.18.1-eksbuild.1
  - public.ecr.aws/csi-components/csi-provisioner:v6.4.1-eksbuild.1
  - public.ecr.aws/csi-components/livenessprobe:v2.20.1-eksbuild.1
  - public.ecr.aws/efs-csi-driver/amazon/aws-efs-csi-driver:v4.0.1

### azure-workload-identity-webhook

- **Images:**
  - mcr.microsoft.com/oss/v2/azure/workload-identity/webhook:v1.6.3

### azuredisk-csi-driver

- **Images:**
  - mcr.microsoft.com/oss/v2/kubernetes-csi/azuredisk-csi:v1.36.0
  - mcr.microsoft.com/oss/v2/kubernetes-csi/azuredisk-csi:v1.36.0-windows-hp
  - mcr.microsoft.com/oss/v2/kubernetes-csi/csi-attacher:v4.12.0
  - mcr.microsoft.com/oss/v2/kubernetes-csi/csi-node-driver-registrar:v2.17.0
  - mcr.microsoft.com/oss/v2/kubernetes-csi/csi-provisioner:v6.3.0
  - mcr.microsoft.com/oss/v2/kubernetes-csi/csi-resizer:v2.2.1
  - mcr.microsoft.com/oss/v2/kubernetes-csi/csi-snapshotter:v8.6.0
  - mcr.microsoft.com/oss/v2/kubernetes-csi/livenessprobe:v2.19.0

### bulwark-mail

- **Images:**
  - ghcr.io/bulwarkmail/webmail:1.23.0-always
  - quay.io/opstree/redis-sentinel:v8.10.1
  - quay.io/opstree/redis:v8.10.1

### buzz

- **Images:**
  - ghcr.io/block/buzz:0.3.0
  - postgres:16-alpine
  - quay.io/opstree/redis-exporter:v1.44.0
  - quay.io/opstree/redis:v7.2.6

### calcom

- **Images:**
  - busybox
  - harbor.obmondo.com/obmondo/calcom:0.0.6

### castopod

- **Images:**
  - busybox
  - castopod/castopod:1.12.10
  - mariadb:11.6.2-noble
  - quay.io/opstree/redis-exporter:v1.44.0
  - quay.io/opstree/redis:v7.2.6

### ccm-aws

- **Images:**
  - registry.k8s.io/provider-aws/cloud-controller-manager:v1.30.0

### ccm-azure

- **Images:**
  - mcr.microsoft.com/oss/v2/kubernetes/azure-cloud-controller-manager:v1.36.12
  - mcr.microsoft.com/oss/v2/kubernetes/azure-cloud-node-manager:v1.36.12

### ccm-hetzner

- **Images:**
  - docker.io/hetznercloud/hcloud-cloud-controller-manager:v1.39.3 # x-releaser-pleaser-version

### cerebro

- **Images:**
  - lmenezes/cerebro:0.9.4

### cert-manager

- **Images:**
  - quay.io/jetstack/cert-manager-cainjector:v1.22.0
  - quay.io/jetstack/cert-manager-controller:v1.22.0
  - quay.io/jetstack/cert-manager-startupapicheck:v1.22.0
  - quay.io/jetstack/cert-manager-webhook:v1.22.0

### cilium

- **Images:**
  - quay.io/cilium/cilium-envoy:v1.39.6-1797429936-be3ad306cce229ce1db92133f22896ce20ebaae8@sha256:1e8c95f83ea8b4837790e8277d0cacf585e8dfca29bcb0807967bc1a2c6e8411
  - quay.io/cilium/cilium:v1.20.6@sha256:1c74d06a0214bb81b427a4b1f975834664348aad8519b0a1b070b90a0db6fee7
  - quay.io/cilium/hubble-relay:v1.20.6@sha256:7fbe96cdbc3662a598a8dfb3e547f877822402a108b617d757041d0f1a0166b6
  - quay.io/cilium/hubble-ui-backend:v0.13.7@sha256:e47a10fb74ee01ac6230895dafb2f180558fbfc4ff3cc0409e767ee995525b0f
  - quay.io/cilium/hubble-ui:v0.13.7@sha256:1773bca237e3fc3d922b50f6d0e40ef17f8eca3fe5cd1abc6620eef88a640346
  - quay.io/cilium/operator-generic:v1.20.6@sha256:f921e4fa5085f5b9f4d58778e41abe523c67ddc06903968c28554506fb37ad6c

### ciso-assistant

- **Images:**
  - ghcr.io/intuitem/ciso-assistant-community/backend:v2.5.4
  - ghcr.io/intuitem/ciso-assistant-community/frontend:v2.5.4

### cloudnative-pg

- **Images:**
  - ghcr.io/cloudnative-pg/cloudnative-pg:1.31.0
  - ghcr.io/cloudnative-pg/plugin-barman-cloud:v0.16.0

### cluster-api-operator

- **Images:**
  - registry.k8s.io/capi-operator/cluster-api-operator:v0.30.1

### collabora-online

- **Images:**
  - docker.io/collabora/code:26.04.7.1.1

### crossplane

- **Images:**
  - busybox
  - ghcr.io/crossplane-contrib/crossview:v4.8.0
  - xpkg.crossplane.io/crossplane/crossplane:v2.5.0

### dokuwiki

- **Images:**
  - docker.io/bitnami/dokuwiki:20240206.1.0-debian-12-r24

### erpnext

- **Images:**
  - busybox
  - docker.io/valkey/valkey:7.2
  - frappe/erpnext:v16.64.1
  - mariadb:11.6.2-noble
  - quay.io/opstree/redis-exporter:v1.44.0
  - quay.io/opstree/redis:v7.2.6

### errbot

- **Images:**
  - docker.io/alpine:3
  - harbor.obmondo.com/obmondo/errbot:6.1.10

### etcd-backup

- **Images:**
  - europe-docker.pkg.dev/gardener-project/releases/gardener/etcdbrctl:v0.45.3

### external-dns

- **Images:**
  - registry.k8s.io/external-dns/external-dns:v0.24.0

### filebeat

- **Images:**
  - docker.elastic.co/beats/filebeat:8.7.1

### fluent-bit

- **Images:**
  - busybox:latest
  - cr.fluentbit.io/fluent/fluent-bit:5.2.2

### friendica

- **Images:**
  - friendica:2024.12
  - mariadb:11.6.2-noble

### funkwhale

- **Images:**
  - busybox
  - docker.io/funkwhale/api:2.0.18
  - docker.io/funkwhale/front:2.0.18
  - quay.io/opstree/redis-exporter:v1.44.0
  - quay.io/opstree/redis:v7.2.6

### garage

- **Images:**
  - dxflrs/garage:v2.6.0

### gatekeeper

- **Images:**
  - curlimages/curl:8.23.0
  - openpolicyagent/gatekeeper-crds:v3.24.0
  - openpolicyagent/gatekeeper:v3.24.0

### gitea

- **Images:**
  - busybox:latest
  - docker.gitea.com/gitea:1.27.0-rootless
  - quay.io/opstree/redis-exporter:v1.44.0
  - quay.io/opstree/redis:v7.2.6

### gitea-actions

- **Images:**
  - busybox:1.38.0
  - docker.gitea.com/runner:5.2.3
  - docker.io/docker:29.9.2-dind

### gitlab-runner

- **Images:**
  - registry.gitlab.com/gitlab-org/gitlab-runner:alpine-v19.7.0

### goalerts

- **Images:**
  - busybox:1.37
  - goalert/goalert:v0.32.0

### gpu-operator

- **Images:**
  - container-toolkit
  - dcgm
  - dcgm-exporter
  - driver
  - gdrdrv
  - gpu-operator
  - k8s-cc-manager
  - k8s-device-plugin
  - k8s-driver-manager
  - k8s-mig-manager
  - kubevirt-gpu-device-plugin
  - nvcr.io/nvidia/gpu-operator:v26.7.3
  - nvidia-fs
  - nvidia-sandbox-device-plugin
  - registry.k8s.io/nfd/node-feature-discovery:v0.20.1
  - vgpu-device-manager
  - vgpu-manager

### grafana-operator

- **Images:**
  - ghcr.io/grafana/grafana-operator:v5.26.0

### graylog

- **Images:**
  - alpine
  - graylog/graylog:7.2.3

### hami

- **Images:**
  - docker.io/projecthami/hami:v2.11.1
  - registry.k8s.io/ingress-nginx/kube-webhook-certgen:v1.6.9@sha256:01038e7de14b78d702d2849c3aad72fd25903c4765af63cf16aa3398f5d5f2dd
  - registry.k8s.io/kube-scheduler:v1.36.0

### haproxy

- **Images:**
  - docker.io/haproxytech/haproxy-alpine:3.5.2

### harbor

- **Images:**
  - docker.io/busybox:latest
  - docker.io/goharbor/harbor-core:v2.16.0
  - docker.io/goharbor/harbor-jobservice:v2.16.0
  - docker.io/goharbor/harbor-portal:v2.16.0
  - docker.io/goharbor/harbor-registryctl:v2.16.0
  - docker.io/goharbor/registry-photon:v2.16.0
  - docker.io/goharbor/trivy-adapter-photon:v2.16.0
  - quay.io/opstree/redis-exporter:v1.48.0
  - quay.io/opstree/redis:v8.0.2

### hcloud-csi-driver

- **Images:**
  - docker.io/hetznercloud/hcloud-csi-driver:v2.25.0 # x-releaser-pleaser-version
  - registry.k8s.io/sig-storage/csi-attacher:v4.13.1
  - registry.k8s.io/sig-storage/csi-node-driver-registrar:v2.18.1
  - registry.k8s.io/sig-storage/csi-provisioner:v6.4.1
  - registry.k8s.io/sig-storage/csi-resizer:v2.3.1
  - registry.k8s.io/sig-storage/livenessprobe:v2.20.1

### homeassistant-operator

- **Images:**
  - ghcr.io/przemekhys/homeassistant-operator:1.8.1

### ingress-nginx

- **Images:**
  - registry.k8s.io/ingress-nginx/controller:v1.15.1@sha256:594ceea76b01c592858f803f9ff4d2cb40542cae2060410b2c95f75907d659e1
  - registry.k8s.io/ingress-nginx/kube-webhook-certgen:v1.6.9@sha256:01038e7de14b78d702d2849c3aad72fd25903c4765af63cf16aa3398f5d5f2dd

### k8s-event-logger

- **Images:**
  - maxrocketinternet/k8s-event-logger:2.1

### keda

- **Images:**
  - ghcr.io/kedacore/keda-admission-webhooks:2.21.2
  - ghcr.io/kedacore/keda-metrics-apiserver:2.21.2
  - ghcr.io/kedacore/keda:2.21.2

### keycloakx

- **Images:**
  - docker.io/busybox:1.37
  - ghcr.io/obmondo/postgres-logical-backup:26.12.54-s3
  - quay.io/keycloak/keycloak:26.8.3

### kserve

- **Images:**
  - kserve/kserve-localmodel-controller:v0.21.0
  - kserve/kserve-localmodelnode-agent:v0.21.0
  - kserve/llmisvc-controller:v0.21.0
  - kserve/storage-initializer:v0.21.0

### kube2iam

- **Images:**
  - jtblin/kube2iam:0.11.1

### kubeaid-agent

- **Images:**
  - docker.io/curlimages/curl:8.24.0
  - ghcr.io/obmondo/kubeaid-agent:v1.2.1

### kubeaid-backup-exporter

- **Images:**
  - ghcr.io/obmondo/backup-exporter:v1.3.2

### kubeaid-security-exporter

- **Images:**
  - ghcr.io/obmondo/kubeaid-security-exporter:v0.2.1

### kubearmor

- **Images:**
  - docker.io/kubearmor/kubearmor-operator:v1.7.8

### kubelet-csr-approver

- **Images:**
  - busybox
  - ghcr.io/postfinance/kubelet-csr-approver:v1.2.16

### kubescape-operator

- **Images:**
  - quay.io/kubescape/kubescape-ops-tool:0.2.0-r1
  - quay.io/kubescape/kubescape:v4.0.23
  - quay.io/kubescape/kubevuln:v0.3.615
  - quay.io/kubescape/node-agent:v0.3.474
  - quay.io/kubescape/operator:v0.2.307
  - quay.io/kubescape/storage:v0.0.451

### kyverno

- **Images:**
  - ghcr.io/kyverno/readiness-checker:v1.20.0
  - reg.kyverno.io/kyverno/background-controller:v1.20.0
  - reg.kyverno.io/kyverno/cleanup-controller:v1.20.0
  - reg.kyverno.io/kyverno/kyverno-cli:v1.20.0
  - reg.kyverno.io/kyverno/kyverno:v1.20.0
  - reg.kyverno.io/kyverno/kyvernopre:v1.20.0
  - reg.kyverno.io/kyverno/reports-controller:v1.20.0

### lemmy

- **Images:**
  - busybox
  - docker.io/asonix/pictrs:0.4.0-beta.19
  - docker.io/dessalines/lemmy-ui:0.19.22
  - docker.io/dessalines/lemmy:0.19.22
  - nginx:1-alpine

### linuxaid-agents

- **Images:**
  - ghcr.io/obmondo/linuxaid-agent:v1.13.0

### linuxaid-security-exporter

- **Images:**
  - ghcr.io/obmondo/linuxaid-security-exporter:v2.5.1

### localpv-provisioner

- **Images:**
  - docker.io/openebs/provisioner-localpv:4.6.0

### mail

- **Images:**
  - ghcr.io/bokysan/postfix:5.2.1

### mariadb-operator

- **Images:**
  - ghcr.io/mariadb-operator/mariadb-operator:26.10.2

### matomo

- **Images:**
  - docker.io/library/matomo:5.14.0-apache
  - mariadb:latest

### mattermost-operator

- **Images:**
  - mattermost/mattermost-enterprise-edition
  - mattermost/mattermost-operator:v1.25.4

### metal3

- **Images:**
  - registry.opensuse.org/isv/suse/edge/containers/images/baremetal-operator:0.9.0
  - registry.opensuse.org/isv/suse/edge/containers/images/ironic-ipa-downloader:3.1.2
  - registry.opensuse.org/isv/suse/edge/containers/images/ironic:38.0.0.0

### metallb

- **Images:**
  - docker.io/bitnami/metallb-controller:0.15.2-debian-12-r7
  - docker.io/bitnami/metallb-speaker:0.15.2-debian-12-r6

### metrics-server

- **Images:**
  - registry.k8s.io/metrics-server/metrics-server:v0.9.0

### mimir

- **Images:**
  - docker.io/grafana/mimir:3.2.7
  - docker.io/grafana/rollout-operator:v0.38.1
  - docker.io/nginxinc/nginx-unprivileged:1.29-alpine

### mongodb-kubernetes

- **Images:**
  - quay.io/mongodb/mongodb-kubernetes:1.17.0

### netbird

- **Images:**
  - coturn/coturn:4.19.2-alpine
  - ghcr.io/obmondo/postgres-logical-backup:26.12.54-s3
  - mikefarah/yq:4.55.1
  - netbirdio/dashboard:v2.104.0
  - netbirdio/management:0.86.0
  - netbirdio/relay:0.86.0
  - netbirdio/signal:0.86.0

### netbird-operator

- **Images:**
  - ghcr.io/netbirdio/netbird-operator:v0.10.0

### nextcloud

- **Images:**
  - docker.io/library/nextcloud:35.0.4-apache
  - quay.io/opstree/redis-exporter:v1.44.0
  - quay.io/opstree/redis:v7.2.6

### ntfy

- **Images:**
  - binwiederhier/ntfy:v2.38.4
  - busybox

### obmondo-k8s-agent

- **Images:**
  - ghcr.io/obmondo/obmondo-k8s-agent:v1.1.6

### odoo

- **Images:**
  - docker.io/odoo:19.0

### openbao

- **Images:**
  - docker.io/hashicorp/vault-k8s:1.7.6
  - quay.io/openbao/openbao:2.7.4

### opencost

- **Images:**
  - ghcr.io/opencost/opencost-ui:1.122.0@sha256:18a87fb496cd854f35d0d20ae0d0aec11645759afcc712747a4fcdbe2bb26efc
  - ghcr.io/opencost/opencost:1.122.0@sha256:8e8f5ef74550f15878689de8ed57bafa3205e1a11e2f8c8b71f8f14b17ee65a1

### opendesk-coturn

- **Images:**
  - dockeri.io/coturn/coturn:4.6.2-alpine@sha256:cecbd85f5b27ce5bf00901192c9fe565c4be631f285411e5625427372a3a2f8b

### openobserve

- **Images:**
  - ghcr.io/open-telemetry/opentelemetry-collector-releases/opentelemetry-collector-contrib:0.166.0
  - ghcr.io/open-telemetry/opentelemetry-go-instrumentation/autoinstrumentation-go:v0.23.0
  - nats:2.14.2-alpine
  - natsio/nats-box:0.19.7
  - natsio/nats-server-config-reloader:0.23.0
  - natsio/prometheus-nats-exporter:0.20.1
  - o2cr.ai/openobserve/openobserve-enterprise:v1.3.0
  - o2cr.ai/openobserve/report-server:v0.11.4
  - openfga/openfga:v1.22.1
  - public.ecr.aws/docker/library/busybox:1.36.1

### openolat

- **Images:**
  - frentix/openolat:19.1.6

### opensearch

- **Images:**
  - busybox:latest
  - opensearchproject/opensearch:3.7.0

### opensearch-dashboards

- **Images:**
  - opensearchproject/opensearch-dashboards:3.7.0

### opensearch-operator

- **Images:**
  - opensearchproject/opensearch-operator:3.0.0

### opentelemetry-operator

- **Images:**
  - busybox:latest
  - ghcr.io/open-telemetry/opentelemetry-operator/opentelemetry-operator:0.165.0
  - otel/opentelemetry-collector-k8s:0.167.0

### openvox

- **Images:**
  - camptocamp/prometheus-puppetdb-exporter:1.1.0
  - curlimages/curl:8.11.1
  - docker.io/busybox:1.37
  - ghcr.io/obmondo/gfetch:v1.4.1
  - ghcr.io/obmondo/puppet-agent-exporter:v0.0.1
  - ghcr.io/openvoxproject/openvoxdb:8.18.0
  - ghcr.io/openvoxproject/openvoxserver:8.19.0-2
  - ghcr.io/voxpupuli/puppetboard:6.0.1

### opsbridge

- **Images:**
  - harbor.obmondo.com/obmondo/opsbridge:v1.0.0

### peertube

- **Images:**
  - busybox
  - chocobozzz/peertube:v8.3.2
  - docker.io/library/busybox
  - quay.io/opstree/redis-exporter:v1.44.0
  - quay.io/opstree/redis:v7.2.6

### postgres-operator

- **Images:**
  - ghcr.io/zalando/postgres-operator/logical-backup:v2.0.3
  - ghcr.io/zalando/postgres-operator/pgbouncer:v2.0.3
  - ghcr.io/zalando/postgres-operator:v2.0.3
  - ghcr.io/zalando/spilo-18:4.1-p2

### prometheus-adapter

- **Images:**
  - registry.k8s.io/prometheus-adapter/prometheus-adapter:v0.12.0

### prometheus-linuxaid

- **Images:**
  - grafana/grafana:12.2.0

### qdrant

- **Images:**
  - docker.io/qdrant/qdrant:v1.21.0
  - registry.suse.com/bci/bci-base:latest

### rabbitmq-operator

- **Images:**
  - docker.io/bitnamilegacy/rabbitmq-cluster-operator:2.16.1-debian-12-r0
  - docker.io/bitnamilegacy/rmq-messaging-topology-operator:1.17.4-debian-12-r0

### redis-operator

- **Images:**
  - quay.io/opstree/redis-operator:v0.28.1

### redmine

- **Images:**
  - docker.io/bitnami/redmine:6.0.6-debian-12-r6

### relate

- **Images:**
  - nginx:latest
  - registry.example.com/obmondo/dockerfiles/relate:latest

### reloader

- **Images:**
  - ghcr.io/stakater/reloader:v1.4.25

### rook-ceph

- **Images:**
  - docker.io/rook/ceph:v1.21.5
  - quay.io/ceph/ceph:v20.2.5
  - quay.io/cephcsi/ceph-csi-operator:v1.1.0

### sealed-secrets

- **Images:**
  - docker.io/bitnami/sealed-secrets-controller:0.41.2

### seaweedfs

- **Images:**
  - chrislusf/seaweedfs:4.59

### sftpgo

- **Images:**
  - ghcr.io/drakkan/sftpgo:v2.6.2

### smartmon-exporter

- **Images:**
  - quay.io/prometheuscommunity/smartctl-exporter:v0.15.0

### snapshot-controller

- **Images:**
  - registry.k8s.io/sig-storage/snapshot-controller:v8.7.1

### sonarqube

- **Images:**
  - sonarqube:26.12.0.136340-community

### spegel

- **Images:**
  - ghcr.io/spegel-org/spegel@sha256:c89c82cf699e160fb027d83e00e81547b77cbf083d0f8877a6992ecad49da6f4

### stalwart

- **Images:**
  - docker.io/curlimages/curl:8.16.0
  - docker.io/stalwartlabs/stalwart:v1.3.0
  - quay.io/opstree/redis-exporter:v1.44.0
  - quay.io/opstree/redis:v7.2.6
  - stalwartlabs/cli:2.0.0

### step-ca

- **Images:**
  - alpine/curl:latest
  - busybox:latest
  - cr.smallstep.com/smallstep/step-ca-bootstrap:latest
  - cr.smallstep.com/smallstep/step-ca:0.31.0
  - cr.step.sm/smallstep/step-issuer:0.12.1
  - quay.io/jetstack/trust-manager:v0.26.0
  - quay.io/jetstack/trust-pkg-debian-trixie:20250419-deb13u1.1

### strimzi-kafka-operator

- **Images:**
  - quay.io/strimzi/operator:1.4.0

### teleport-cluster

- **Images:**
  - public.ecr.aws/gravitational/teleport-distroless:19.1.0

### teleport-kube-agent

- **Images:**
  - public.ecr.aws/gravitational/teleport-distroless:19.1.0

### tetragon

- **Images:**
  - quay.io/cilium/hubble-export-stdout:v1.1.1
  - quay.io/cilium/tetragon-operator:v1.8.0
  - quay.io/cilium/tetragon:v1.8.0

### tigera-operator

- **Images:**
  - quay.io/tigera/operator:v1.44.1

### traefik

- **Images:**
  - docker.io/traefik:v3.8.3

### traefik-forward-auth

- **Images:**
  - busybox
  - mesosphere/kubeaddons-addon-initializer:v0.5.1
  - mesosphere/traefik-forward-auth:v3.3.0

### trivy-operator

- **Images:**
  - mirror.gcr.io/aquasec/trivy-operator:0.37.0
  - mirror.gcr.io/aquasec/trivy:0.77.0

### twenty

- **Images:**
  - postgres:16-alpine
  - quay.io/opstree/redis-exporter:v1.44.0
  - quay.io/opstree/redis:v7.2.6
  - twentycrm/twenty:v2.8.3

### velero

- **Images:**
  - docker.io/velero/velero:v1.18.5

### version-checker

- **Images:**
  - quay.io/jetstack/version-checker:v0.12.0

### vuls-dictionary

- **Images:**
  - alpine:3.21
  - ghcr.io/oras-project/oras:v1.2.2
  - vuls/vuls:v0.41.0

### whoami

- **Images:**
  - docker.io/traefik/whoami:v1.12.0
  - ghcr.io/cowboysysop/pytest:1.2.0

### zfs-localpv

- **Images:**
  - docker.io/openebs/zfs-driver:2.11.2
  - registry.k8s.io/sig-storage/csi-node-driver-registrar:v2.13.0
  - registry.k8s.io/sig-storage/csi-provisioner:v5.2.0
  - registry.k8s.io/sig-storage/csi-resizer:v1.13.2
  - registry.k8s.io/sig-storage/csi-snapshotter:v8.2.0
