#!/usr/bin/env bash
# Vendors Platform9 BYOH's infrastructure-components.yaml for one version.
#
# Platform9 publishes the controller image, Helm chart and agent bundle to
# quay.io on every commit to main, but its GitHub releases carry no
# infrastructure-components.yaml. The cluster-api-operator therefore can't
# fetch BYOH from a URL the way it fetches CAPA/CAPZ/CAPH, so we build the
# components from the source at the published commit and serve them to the
# operator from a ConfigMap (templates/provider-byoh.yaml).
#
# Usage: generate.sh <version>
#   <version> is a published controller-manager tag, e.g. v2026.12.0-55-g70b60ec5
#   (git describe output: the commit is the part after "-g").
#   Set BYOH_SRC to an existing checkout to skip the clone.
set -euo pipefail

version=${1:?usage: generate.sh <version>}
image="quay.io/platform9/cluster-api-provider-bringyourownhost/controller-manager:${version}"
out_dir="$(cd "$(dirname "$0")" && pwd)/${version}"

# A release tag names itself; a main build ends in -g<sha>.
ref=${version}
if [[ ${version} =~ -g([0-9a-f]+)$ ]]; then
  ref=${BASH_REMATCH[1]}
fi

work=$(mktemp -d)
trap 'rm -rf "${work}"' EXIT

src=${BYOH_SRC:-}
if [[ -z ${src} ]]; then
  src=${work}/src
  git clone --quiet https://github.com/platform9/cluster-api-provider-bringyourownhost.git "${src}"
fi
git -C "${src}" worktree add --quiet --detach "${work}/tree" "${ref}"
trap 'git -C "${src}" worktree remove --force "${work}/tree"; rm -rf "${work}"' EXIT

(
  cd "${work}/tree/config/manager"
  kustomize edit set image "gcr.io/k8s-staging-cluster-api/cluster-api-byoh-controller=${image}"
)

mkdir -p "${out_dir}"
kustomize build "${work}/tree/config/default" > "${out_dir}/infrastructure-components.yaml"

# BYOH's own metadata.yaml only lists the 0.x series. The operator matches
# the version's major.minor against these series, so declare the calendar
# series the tag belongs to.
if [[ ! ${version} =~ ^v([0-9]+)\.([0-9]+)\. ]]; then
  echo "version ${version} is not vMAJOR.MINOR.PATCH[-...]" >&2
  exit 1
fi
cat > "${out_dir}/metadata.yaml" <<EOF
apiVersion: clusterctl.cluster.x-k8s.io/v1alpha3
kind: Metadata
releaseSeries:
  - major: ${BASH_REMATCH[1]}
    minor: ${BASH_REMATCH[2]}
    contract: v1beta1
EOF

grep -q "image: ${image}" "${out_dir}/infrastructure-components.yaml" || {
  echo "controller image ${image} not found in the generated components" >&2
  exit 1
}
echo "wrote ${out_dir}"
