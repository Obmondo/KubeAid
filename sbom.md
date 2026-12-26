# KubeAid Project - Software Bill of Materials (SBOM)

**Date:** December 22, 2026

## Summary of Dependencies

- alloy
- argo-cd
- argocd-image-updater
- aws-ebs-csi-driver
- aws-efs-csi-driver
- azure-workload-identity-webhook
- azuredisk-csi-driver
- bulwark-mail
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
- docker-mailserver
- dokuwiki
- erpnext
- errbot
- etcd-backup
- external-dns
- filebeat
- fluent-bit
- friendica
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
- velero
- version-checker
- vuls-dictionary
- whoami
- zfs-localpv

## Dependency Details

### alloy

- **Images:**
  - docker.io/grafana/alloy:v1.22.0
  - quay.io/prometheus-operator/prometheus-config-reloader:v0.94.2@sha256:a1897c67478bc23434534e91ad3855280771196b1daf17144db9dbcb655bef71

### argo-cd

- **Images:**
  - ecr-public.aws.com/docker/library/redis:8.6.4-alpine
  - quay.io/argoproj/argocd:v3.6.6

### argocd-image-updater

- **Images:**
  - quay.io/argoprojlabs/argocd-image-updater:v1.5.0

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
  - public.ecr.aws/csi-components/csi-node-driver-registrar:v2.18.0-eksbuild.6
  - public.ecr.aws/csi-components/csi-provisioner:v6.4.0-eksbuild.6
  - public.ecr.aws/csi-components/livenessprobe:v2.20.0-eksbuild.6
  - public.ecr.aws/efs-csi-driver/amazon/aws-efs-csi-driver:v4.0.0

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
  - mcr.microsoft.com/oss/v2/kubernetes/azure-cloud-controller-manager:v1.36.11
  - mcr.microsoft.com/oss/v2/kubernetes/azure-cloud-node-manager:v1.36.11

### ccm-hetzner

- **Images:**
  - docker.io/hetznercloud/hcloud-cloud-controller-manager:v1.39.3 # x-releaser-pleaser-version

### cerebro

- **Images:**
  - lmenezes/cerebro:0.9.4

### cert-manager

- **Images:**
  - quay.io/jetstack/cert-manager-cainjector:v1.21.3
  - quay.io/jetstack/cert-manager-controller:v1.21.3
  - quay.io/jetstack/cert-manager-startupapicheck:v1.21.3
  - quay.io/jetstack/cert-manager-webhook:v1.21.3

### cilium

- **Images:**
  - quay.io/cilium/cilium-envoy:v1.39.6-1794557904-dee711ff0e84b106edd0abcdd71961af1b870359@sha256:bdef13043ebaa7b9dcd8e3a86be41080bb5369e017cd759a12daf89e2b8fafe7
  - quay.io/cilium/cilium:v1.20.5@sha256:aa72499f075ad729947ea91b026218aceba24f1a8e4534bf36b8368c7c561526
  - quay.io/cilium/hubble-relay:v1.20.5@sha256:d0b3f5b944adc4a79f82ac51bcdc2d723b734c2c97872d8551626ad48b3c5538
  - quay.io/cilium/hubble-ui-backend:v0.13.6@sha256:83b3fc763f3d49948c306bf49b08277383e195904b9ca5c0c0022b2112628787
  - quay.io/cilium/hubble-ui:v0.13.6@sha256:049a80a03585c043d0c3121bdc518c72b0fd42bae07e4bcce0fdb8f1e88041d0
  - quay.io/cilium/operator-generic:v1.20.5@sha256:c6e7de6665aa9701db86c4fe46828a75a0d167afe084a9ffb5bce34b2c4fa8c4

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
  - docker.io/collabora/code:26.04.6.2.1

### crossplane

- **Images:**
  - busybox
  - ghcr.io/crossplane-contrib/crossview:v4.8.0
  - xpkg.crossplane.io/crossplane/crossplane:v2.5.0

### docker-mailserver

- **Images:**
  - mailserver/docker-mailserver:17.0.0

### dokuwiki

- **Images:**
  - docker.io/bitnami/dokuwiki:20240206.1.0-debian-12-r24

### erpnext

- **Images:**
  - busybox
  - docker.io/valkey/valkey:7.2
  - frappe/erpnext:v16.63.0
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
  - cr.fluentbit.io/fluent/fluent-bit:5.2.1

### friendica

- **Images:**
  - friendica:2024.12
  - mariadb:11.6.2-noble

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
  - registry.gitlab.com/gitlab-org/gitlab-runner:alpine-v19.6.2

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
  - docker.io/haproxytech/haproxy-alpine:3.5.0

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
  - ghcr.io/przemekhys/homeassistant-operator:1.7.2

### ingress-nginx

- **Images:**
  - registry.k8s.io/ingress-nginx/controller:v1.15.1@sha256:594ceea76b01c592858f803f9ff4d2cb40542cae2060410b2c95f75907d659e1
  - registry.k8s.io/ingress-nginx/kube-webhook-certgen:v1.6.9@sha256:01038e7de14b78d702d2849c3aad72fd25903c4765af63cf16aa3398f5d5f2dd

### k8s-event-logger

- **Images:**
  - maxrocketinternet/k8s-event-logger:2.1

### keda

- **Images:**
  - ghcr.io/kedacore/keda-admission-webhooks:2.21.1
  - ghcr.io/kedacore/keda-metrics-apiserver:2.21.1
  - ghcr.io/kedacore/keda:2.21.1

### keycloakx

- **Images:**
  - docker.io/busybox:1.37
  - ghcr.io/obmondo/postgres-logical-backup:26.10.0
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
  - docker.io/curlimages/curl:8.14.1
  - ghcr.io/obmondo/kubeaid-agent:v1.2.1

### kubeaid-backup-exporter

- **Images:**
  - ghcr.io/obmondo/backup-exporter:v1.3.2

### kubeaid-security-exporter

- **Images:**
  - ghcr.io/obmondo/kubeaid-security-exporter:v0.2.1

### kubearmor

- **Images:**
  - docker.io/kubearmor/kubearmor-operator:v1.7.7

### kubelet-csr-approver

- **Images:**
  - busybox
  - ghcr.io/postfinance/kubelet-csr-approver:v1.2.16

### kubescape-operator

- **Images:**
  - quay.io/kubescape/kubescape-ops-tool:0.2.0-r1
  - quay.io/kubescape/kubescape:v4.0.20
  - quay.io/kubescape/kubevuln:v0.3.578
  - quay.io/kubescape/node-agent:v0.3.310
  - quay.io/kubescape/operator:v0.2.209
  - quay.io/kubescape/storage:v0.0.382

### kyverno

- **Images:**
  - ghcr.io/kyverno/readiness-checker:v1.20.0
  - reg.kyverno.io/kyverno/background-controller:v1.20.0
  - reg.kyverno.io/kyverno/cleanup-controller:v1.20.0
  - reg.kyverno.io/kyverno/kyverno-cli:v1.20.0
  - reg.kyverno.io/kyverno/kyverno:v1.20.0
  - reg.kyverno.io/kyverno/kyvernopre:v1.20.0
  - reg.kyverno.io/kyverno/reports-controller:v1.20.0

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
  - coturn/coturn:4.14.0
  - ghcr.io/obmondo/postgres-logical-backup:26.10.0
  - mikefarah/yq:4.53.6
  - netbirdio/dashboard:v2.90.9
  - netbirdio/management:0.76.1
  - netbirdio/relay:0.76.1
  - netbirdio/signal:0.76.1

### netbird-operator

- **Images:**
  - ghcr.io/netbirdio/netbird-operator:v0.10.0

### nextcloud

- **Images:**
  - docker.io/library/nextcloud:35.0.3-apache
  - quay.io/opstree/redis-exporter:v1.44.0
  - quay.io/opstree/redis:v7.2.6

### ntfy

- **Images:**
  - binwiederhier/ntfy:v2.38.4
  - busybox

### obmondo-k8s-agent

- **Images:**
  - ghcr.io/obmondo/obmondo-k8s-agent:v1.1.6

### openbao

- **Images:**
  - docker.io/hashicorp/vault-k8s:1.7.6
  - quay.io/openbao/openbao:2.7.3

### opencost

- **Images:**
  - ghcr.io/opencost/opencost-ui:1.121.5@sha256:ead6e6dc09c84b34aeb850dfeef84dca9410c9d85fe980d2359a66a14ccde809
  - ghcr.io/opencost/opencost:1.121.5@sha256:29e7becb7b04b935d85031c7fb43bb3731b53899b3f05353c83c5850619ade3e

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
  - o2cr.ai/openobserve/openobserve-enterprise:v1.1.2
  - o2cr.ai/openobserve/report-server:v0.11.4
  - openfga/openfga:latest
  - public.ecr.aws/docker/library/busybox:1.36.1
  - registry.k8s.io/kube-state-metrics/kube-state-metrics:v2.15.0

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
  - otel/opentelemetry-collector-k8s:0.166.0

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
  - docker.io/qdrant/qdrant:v1.20.3
  - registry.suse.com/bci/bci-base:latest

### rabbitmq-operator

- **Images:**
  - docker.io/bitnamilegacy/rabbitmq-cluster-operator:2.16.1-debian-12-r0
  - docker.io/bitnamilegacy/rmq-messaging-topology-operator:1.17.4-debian-12-r0

### redis-operator

- **Images:**
  - quay.io/opstree/redis-operator:v0.28.0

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
  - docker.io/rook/ceph:v1.21.4
  - quay.io/ceph/ceph:v20.2.5
  - quay.io/cephcsi/ceph-csi-operator:v1.1.0

### sealed-secrets

- **Images:**
  - docker.io/bitnami/sealed-secrets-controller:0.41.2

### seaweedfs

- **Images:**
  - chrislusf/seaweedfs:4.57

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
  - cr.smallstep.com/smallstep/step-ca:0.30.2
  - cr.step.sm/smallstep/step-issuer:0.11.0
  - quay.io/jetstack/trust-manager:v0.26.0
  - quay.io/jetstack/trust-pkg-debian-trixie:20250419-deb13u1.1

### strimzi-kafka-operator

- **Images:**
  - quay.io/strimzi/operator:1.3.1

### teleport-cluster

- **Images:**
  - public.ecr.aws/gravitational/teleport-distroless:19.0.3

### teleport-kube-agent

- **Images:**
  - public.ecr.aws/gravitational/teleport-distroless:19.0.3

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
  - docker.io/traefik:v3.8.1

### traefik-forward-auth

- **Images:**
  - busybox
  - mesosphere/kubeaddons-addon-initializer:v0.5.1
  - mesosphere/traefik-forward-auth:v3.3.0

### trivy-operator

- **Images:**
  - mirror.gcr.io/aquasec/trivy-operator:0.37.0
  - mirror.gcr.io/aquasec/trivy:0.77.0

### velero

- **Images:**
  - docker.io/velero/velero:v1.18.2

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
