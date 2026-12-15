#!/bin/bash

set -eou pipefail

# This script requires Linux and bash to run
if [[ "$(uname -s)" != "Linux" ]]; then
  echo "Error: This script must be run on Linux"
  echo "Current OS: $(uname -s)"
  echo "This script uses GNU sed which is not compatible with BSD sed (macOS)"
  exit 1
fi

# Ensure we're running in bash
if [[ -z "$BASH_VERSION" ]]; then
  echo "Error: This script must be run in bash"
  echo "Current shell: $SHELL"
  echo "This script uses bash-specific features and syntax"
  exit 1
fi

for program in helm tar yq git; do
  if ! command -v "$program" >/dev/null; then
    echo "Error: Required program '$program' is not installed or not in PATH"
    echo "Please install $program and try again"
    exit 1
  fi
done

helm_version_full=$(helm version --template="{{.Version}}" | sed 's/^v//')
helm_version=$(echo "$helm_version_full" | awk -F. '{printf "%d%02d%02d", $1, $2, $3}')

if [ "$helm_version" -lt "30800" ] ; then
  echo "Error: Helm version must be >= 3.8.0 (found: $helm_version_full)"
  exit 1
fi

# Generate by claude to make it better readable
function ARGFAIL() {
  cat << 'EOF'
Usage: ./manage-helm-chart.sh [OPTIONS]

OPTIONS:
  --add-helm-chart NAME REPO_URL CHART_VERSION
                               Add a new Helm chart to the ArgoCD charts directory
                               Requires: Name, Repository URL, Chart Version

  --update-helm-chart CHART    Update a specific Helm chart
                               Requires: Path or name of the chart

  --update-all                 Update all Helm charts
                               Default: false

  --actions                    Run in CI/CD mode (GitHub/Gitea Actions)
                               Default: false
                               Note: Only use this flag in CI environments
                               [Not Tested]

  --skip-charts CHARTS         Comma-separated list of charts to skip
                               Default: none
                               Example: 'chart1,chart2,chart3'

  --chart-version VERSION      Specify Helm chart version to update to
                               Default: latest

  --verify-patches [CHART]     Check that each vendored chart with patches/*.patch
                               equals its pinned upstream plus those patches
                               Default: every chart that has patches
                               Exits non-zero on drift; makes no git changes

  -h, --help                   Display this help message

EXAMPLES:
  # Add a new Helm chart
  ./manage-helm-chart.sh --add-helm-chart my-chart https://example.com/charts 1.2.3

  # Update a single chart
  ./manage-helm-chart.sh --update-helm-chart traefik

  # Update a specific chart to a specific version
  ./manage-helm-chart.sh --update-helm-chart traefik --chart-version 25.0.0

  # Update all charts
  ./manage-helm-chart.sh --update-all

  # Update all charts except specific ones
  ./manage-helm-chart.sh --update-all --skip-charts 'aws-efs-csi-driver,capi-cluster,grafana-operator,strimzi-kafka-operator'

  # Run in CI/CD mode
  ./manage-helm-chart.sh --update-all --actions

  # Check the vendored wazuh chart against upstream + patches/*.patch
  ./manage-helm-chart.sh --verify-patches wazuh

VENDORED CHARTS:
  A chart whose argocd-helm-charts/<chart>/patches/ holds *.patch files carries
  local changes to its subchart charts/<chart>. The patches apply with
  `patch -p1 -d argocd-helm-charts/<chart>/charts/<chart>` and are re-applied, in
  lexical order, whenever --update-helm-chart replaces that subchart; the update
  stops with an error if one no longer applies. A chart with a .helm-update-skip
  file is left out of --update-all and must be updated with --update-helm-chart.

EOF
}

declare UPDATE_ALL=false
declare UPDATE_HELM_CHART=
declare SKIP_CHARTS=
declare ARGOCD_CHART_PATH="argocd-helm-charts"
declare HELM_VERSION_LAST_UPDATE_FILE="./.helm_version_last_update"
declare CHART_VERSION=
declare NEW_CHART=false
declare VERIFY_PATCHES=false
declare VERIFY_PATCHES_CHART=

# Arrays to track updates
declare -a MINOR_UPDATES
declare -a PATCH_UPDATES
declare -a MAJOR_UPDATES

# Flags to track highest version bump needed
HAS_MAJOR=false
HAS_MINOR=false
HAS_PATCH=false

MINOR_UPDATES=()
PATCH_UPDATES=()
MAJOR_UPDATES=()

[ $# -eq 0 ] && { ARGFAIL; exit 1; }

while [[ $# -gt 0 ]]; do
  arg="$1"
  shift

  case "$arg" in
    --update-all)
      UPDATE_ALL=true
      ;;
    --add-helm-chart)
      if [[ $# -lt 3 || "$1" =~ ^-- || "$2" =~ ^-- || "$3" =~ ^-- ]]; then
        echo "Error: --add-helm-chart requires: <name> <repo-url> <chart-version>"
        ARGFAIL
        exit 1
      fi

      NEW_CHART=true
      CHART_NAME=$1
      CHART_URL=$2
      CHART_VERSION=$3

      shift 3
      ;;
    --update-helm-chart)
      if [[ $# -eq 0 || "$1" =~ ^-- ]]; then
        echo "Error: --update-helm-chart requires a chart name"
        ARGFAIL
        exit 1
      fi

      UPDATE_HELM_CHART=$1

      if ! test -d "$ARGOCD_CHART_PATH/$UPDATE_HELM_CHART"; then
        echo "Chart ${UPDATE_HELM_CHART} under $ARGOCD_CHART_PATH dir does not exist, please make sure directory exists."
        exit 1
      fi

      shift
      ;;
    --skip-charts)
      if [[ $# -gt 0 && ! "$1" =~ ^-- ]]; then
        SKIP_CHARTS=$1
        shift
      else
        echo "Warning: --skip-charts provided without value, skipping no charts"
      fi
      ;;
    --chart-version)
      if [[ $# -eq 0 || "$1" =~ ^-- ]]; then
        echo "Error: --chart-version requires a version number"
        ARGFAIL
        exit 1
      fi

      CHART_VERSION=$1

      shift
      ;;
    --verify-patches)
      VERIFY_PATCHES=true

      if [[ $# -gt 0 && ! "$1" =~ ^-- ]]; then
        VERIFY_PATCHES_CHART=$1
        shift
      fi
      ;;
    -h|--help)
      ARGFAIL
      exit
      ;;
    *)
      echo "Error: wrong argument given"
      ARGFAIL
      exit 1
      ;;
  esac
done

# Build an array based on the input (safe for empty values)
if [ -n "$SKIP_CHARTS" ]; then
  IFS=',' read -ra SKIP_HELM_CHARTS <<< "$SKIP_CHARTS"
else
  SKIP_HELM_CHARTS=()
fi

# Function to create new chart.yaml
function create_new_chart() {
  mkdir -p "$ARGOCD_CHART_PATH/$CHART_NAME"
  cat > "$ARGOCD_CHART_PATH/$CHART_NAME/Chart.yaml" <<EOF
apiVersion: v2
name: $CHART_NAME
version: 1.0.0
dependencies:
  - name: $CHART_NAME
    version: $CHART_VERSION
    repository: $CHART_URL
EOF
}

# Function to determine update type
function get_update_type() {
    local old_version=$1
    local new_version=$2

    local old_major
    local old_minor
    local old_patch

    local new_major
    local new_minor
    local new_patch

    # Remove 'v' prefix if present
    old_version=${old_version#v}
    new_version=${new_version#v}

    # Extract major, minor, patch
    old_major=$(echo "$old_version" | cut -d. -f1)
    old_minor=$(echo "$old_version" | cut -d. -f2)
    old_patch=$(echo "$old_version" | cut -d. -f3)

    new_major=$(echo "$new_version" | cut -d. -f1)
    new_minor=$(echo "$new_version" | cut -d. -f2)
    new_patch=$(echo "$new_version" | cut -d. -f3)

    # Strip any remaining non-numeric characters from patch
    # some charts have 0-develop in patch
    old_patch=$(echo "$old_patch" | grep -o '^[0-9]*' || echo "0")
    new_patch=$(echo "$new_patch" | grep -o '^[0-9]*' || echo "0")

    # Compare versions
    if [[ "$new_major" -gt "$old_major" ]]; then
      echo "major"
    elif [[ "$new_major" -eq "$old_major" ]] && [[ "$new_minor" -gt "$old_minor" ]]; then
      echo "minor"
    elif [[ "$new_major" -eq "$old_major" ]] && [[ "$new_minor" -eq "$old_minor" ]] && [[ "$new_patch" -gt "$old_patch" ]]; then
      echo "patch"
    else
      echo "none"
    fi
}


# Function to bump version based on update type
# Note: semver tool is readily available as a package in linux
# with this we can survive with a small function and not a proud one.
function bump_version() {
    local version=$1
    local bump_type=$2

    # Remove 'v' prefix if present
    version=${version#v}

    IFS='.' read -ra VER <<< "$version"
    local major="${VER[0]}"
    local minor="${VER[1]}"
    local patch="${VER[2]}"

    case $bump_type in
        major)
            major=$((major + 1))
            minor=0
            patch=0
            ;;
        minor)
            minor=$((minor + 1))
            patch=0
            ;;
        patch)
            patch=$((patch + 1))
            ;;
    esac

    echo "${major}.${minor}.${patch}"
}

# Function to get current KubeAid version
function get_current_kubeaid_version() {
  git describe --tags --abbrev=0 2>/dev/null | sed 's/^v//' || echo "0.0.0"
}

# Function to compare two dates
function compare_dates() {
  # Convert dates to seconds since epoch for easy comparison
  timestamp1=$(date -d "$HELM_LAST_UPDATE_DATE" +%s)
  timestamp2=$(date -d "$CURRENT_DATE" +%s)

  # Perform comparisons
  [[ "$timestamp1" -ge "$timestamp2" ]]
}

# Function check if helm chart has newer version in cache
function compare_version() {
  [ "$HELM_CHART_NEW_VERSION" != "$HELM_CHART_CURRENT_VERSION" ]
}

# Function to find the date in the .helm_version_last_update file
# so we dont have to helm repo search, since it was update today locally
# on the node, so next re-run is faster
function get_repo_last_update_date() {
  # Only a line for the pinned version counts, the same key the cache lookup uses,
  # so a blank version still gets its repo. A duplicate entry should not fail
  UPDATE_DATE=$(grep " $HELM_CHART_CURRENT_VERSION $HELM_CHART_NAME$" "$HELM_VERSION_LAST_UPDATE_FILE" | uniq | awk '{print $1}' || true)

  if [ -z "$UPDATE_DATE" ]; then
    date -d "1 day ago" '+%Y-%m-%d'
  else
    echo "$UPDATE_DATE"
  fi
}

function get_helm_latest_version_from_cache() {
  # Note: we only need to check if chart is present or not, if someone add duplicate entry
  # it should not fail
  _NEW_VERSION="$CURRENT_DATE $HELM_CHART_CURRENT_VERSION $HELM_CHART_NAME$"

  # Check if we have an upstream chart already present or not
  # Note: cut is on purpose, since some chart might end up empty string in place of version
  # in the cache file
  HELM_CHART_NEW_VERSION_FROM_CACHE=$(grep "$_NEW_VERSION" "$HELM_VERSION_LAST_UPDATE_FILE" | uniq | cut -d ' ' -f2 || true )
  if [ -z "$HELM_CHART_NEW_VERSION_FROM_CACHE" ]; then
    if [ "$HELM_REPOSITORY_URL" = "null" ]; then
      HELM_CHART_NEW_VERSION=$HELM_CHART_CURRENT_VERSION
    elif [[ "$HELM_REPOSITORY_URL" =~ ^oci:// ]]; then
      # helm search does not work against OCI registries (not even on helm 4),
      # but helm show chart without --version resolves the highest semver tag,
      # skipping pre-releases and v-prefixed tags.
      HELM_CHART_NEW_VERSION=$(helm show chart "$HELM_REPOSITORY_URL/$HELM_CHART_NAME" 2>/dev/null | yq eval '.version' - || true)
      if [ -z "$HELM_CHART_NEW_VERSION" ] || [ "$HELM_CHART_NEW_VERSION" = "null" ]; then
        echo "Could not look up the latest $HELM_CHART_NAME version in $HELM_REPOSITORY_URL, keeping $HELM_CHART_CURRENT_VERSION"
        HELM_CHART_NEW_VERSION=$HELM_CHART_CURRENT_VERSION
      elif [ "$(get_update_type "$HELM_CHART_CURRENT_VERSION" "$HELM_CHART_NEW_VERSION")" = "none" ]; then
        # Only move forward: the pinned version can be a v-prefixed tag helm
        # ignores, or a release upstream has since deleted.
        if [ "${HELM_CHART_NEW_VERSION#v}" != "${HELM_CHART_CURRENT_VERSION#v}" ]; then
          echo "Latest $HELM_CHART_NAME in $HELM_REPOSITORY_URL is $HELM_CHART_NEW_VERSION, older than $HELM_CHART_CURRENT_VERSION, not downgrading"
        fi
        HELM_CHART_NEW_VERSION=$HELM_CHART_CURRENT_VERSION
      fi
    else
      if [ -n "$HELM_REPOSITORY_URL" ]; then
        # FIX: Use standard search and filter strictly with yq for exact name match
        # This avoids regex issues and correctly distinguishes 'traefik/traefik' from 'traefik/traefikee'
        SEARCH_QUERY="${HELM_CHART_NAME}/${HELM_CHART_NAME}"
        HELM_CHART_NEW_VERSION=$(helm search repo "$SEARCH_QUERY" --output yaml | yq eval ".[] | select(.name == \"$SEARCH_QUERY\") | .version" -)
        if [ -z "$HELM_CHART_NEW_VERSION" ]; then
          echo "Could not look up the latest $HELM_CHART_NAME version in $HELM_REPOSITORY_URL, keeping $HELM_CHART_DEP_CURRENT_VERSION"
          HELM_CHART_NEW_VERSION=$HELM_CHART_DEP_CURRENT_VERSION
        fi
      else
        HELM_CHART_NEW_VERSION="$HELM_CHART_DEP_CURRENT_VERSION"
      fi
    fi
  else
    HELM_CHART_NEW_VERSION=$HELM_CHART_NEW_VERSION_FROM_CACHE
  fi
}


function add_last_update_date() {
  HELM_CHART_LINE="$CURRENT_DATE $HELM_CHART_NEW_VERSION $HELM_CHART_NAME"

  if [ "$(grep -c "$HELM_CHART_NAME$" "$HELM_VERSION_LAST_UPDATE_FILE")" -eq 0 ]; then
    echo "$HELM_CHART_LINE" >> "$HELM_VERSION_LAST_UPDATE_FILE"
  else
    # Remove duplicate line if its present for any reason
    sed -i "/ $HELM_CHART_NAME\$/d" "$HELM_VERSION_LAST_UPDATE_FILE"
    echo "$HELM_CHART_LINE" >> "$HELM_VERSION_LAST_UPDATE_FILE"
  fi
}

# Function to delete paths listed in a chart's .helm-prune file.
#
# `helm dependency update` unpacks whatever the upstream tarball happens to
# contain, including subcharts we deliberately do not ship (a conditional
# dependency left disabled, for example). Deleting those by hand does not
# survive, because the next version bump untars them again. Listing them in
# .helm-prune makes the removal stick.
function prune_vendored_paths() {
  local chart_path="$1"
  local prune_file="$chart_path/.helm-prune"
  local target

  test -f "$prune_file" || return 0

  while read -r target; do
    # Never let an entry escape the chart directory.
    if [[ "$target" = /* || "$target" == *..* ]]; then
      echo "Refusing to prune '$target', path must stay inside $chart_path"
      continue
    fi

    if test -e "$chart_path/$target"; then
      echo "Pruning $chart_path/$target"
      rm -rf "${chart_path:?}/${target:?}"
    fi
  done < <(sed 's/#.*//' "$prune_file" | awk 'NF {print $1}')
}

# Function to move linuxaid-agents to the latest LinuxAid release, which the
# chart pins in values.yaml rather than as a chart dependency
function update_linuxaid_agents() {
  local values="$1/values.yaml"
  local current latest

  current=$(yq eval '.controlRepo.ref' "$values")
  latest=$(gh api repos/Obmondo/linuxaid/releases/latest --jq .tag_name 2>/dev/null || true)

  if [ -z "$latest" ]; then
    echo "Could not look up the latest LinuxAid release, keeping linuxaid-agents on $current"
  elif [ "$latest" != "$current" ]; then
    echo "Updating linuxaid-agents from LinuxAid $current to $latest"
    sed -i "s/^  ref: ${current}\$/  ref: ${latest}/" "$values"
    UPDATE_LINE="Updated linuxaid-agents LinuxAid from version $current to $latest"
    PATCH_UPDATES+=("$UPDATE_LINE")
    HAS_PATCH=true
  fi
}

# Vendored charts with local changes keep them as patch files under
# <chart>/patches/*.patch, made against the upstream subchart charts/<chart>.
function has_vendored_patches() {
  local chart_path="$1"

  compgen -G "$chart_path/patches/*.patch" >/dev/null
}

# Apply <chart>/patches/*.patch in lexical order onto a subchart directory.
# Each patch is dry-run first, so a patch that no longer applies leaves the
# directory as the previous patch left it and nothing is half-applied.
# Fuzz is off: a patch whose context moved must be refreshed by hand.
function apply_vendored_patches() {
  local chart_path="$1"
  local target_dir="$2"
  local patch_file
  local output

  if ! command -v patch >/dev/null; then
    echo "Error: Required program 'patch' is not installed or not in PATH"
    return 1
  fi

  while read -r patch_file; do
    if ! output=$(patch --dry-run --batch --forward --fuzz=0 -p1 -d "$target_dir" < "$patch_file" 2>&1); then
      echo "Error: patch $patch_file no longer applies to chart $(basename "$chart_path")"
      echo "$output"
      echo "Refresh the patch by hand, see $chart_path/README.md"
      return 1
    fi

    echo "Applying $patch_file"
    patch --batch --forward --fuzz=0 --no-backup-if-mismatch -s -p1 -d "$target_dir" < "$patch_file" || return 1
  done < <(find "$chart_path/patches" -maxdepth 1 -type f -name '*.patch' | LC_ALL=C sort)
}

# Fetch the pinned upstream of a vendored chart into a temp dir, apply its
# patches and compare the result with charts/<chart>. Helm repository and OCI
# charts are pulled at the version pinned in Chart.yaml; a chart that is not
# published anywhere names its git source in patches/upstream.yaml.
function verify_vendored_patches() {
  local chart_path="$1"
  local chart_name
  local vendored_dir
  local work_dir
  local upstream_dir
  local upstream_file
  local repository
  local version
  local git_url
  local git_ref
  local git_path
  local exclude
  local tar_file
  local rc=0

  chart_name=$(basename "$chart_path")
  vendored_dir="$chart_path/charts/$chart_name"
  upstream_file="$chart_path/patches/upstream.yaml"

  if ! has_vendored_patches "$chart_path"; then
    echo "Error: $chart_path has no patches/*.patch"
    return 1
  fi

  if ! test -d "$vendored_dir"; then
    echo "Error: $vendored_dir does not exist"
    return 1
  fi

  work_dir=$(mktemp -d)
  upstream_dir="$work_dir/$chart_name"

  if test -f "$upstream_file"; then
    git_url=$(yq eval '.url' "$upstream_file")
    git_ref=$(yq eval '.ref' "$upstream_file")
    git_path=$(yq eval '.path // "."' "$upstream_file")

    echo "Cloning $git_url at $git_ref"
    if ! git clone --quiet "$git_url" "$work_dir/src" || ! git -C "$work_dir/src" -c advice.detachedHead=false checkout --quiet "$git_ref"; then
      echo "Error: could not fetch $git_url at $git_ref"
      rm -rf "$work_dir"
      return 1
    fi

    cp -R "$work_dir/src/$git_path" "$upstream_dir"

    while read -r exclude; do
      if [[ "$exclude" = /* || "$exclude" == *..* ]]; then
        echo "Refusing to exclude '$exclude', path must stay inside the chart"
        continue
      fi

      rm -rf "${upstream_dir:?}/${exclude:?}"
    done < <(yq eval '.exclude[]' "$upstream_file")
  else
    repository=$(yq eval ".dependencies[] | select(.name == \"$chart_name\") | .repository" "$chart_path/Chart.yaml")
    version=$(yq eval ".dependencies[] | select(.name == \"$chart_name\") | .version" "$chart_path/Chart.yaml")

    if [ -z "$repository" ] || [ -z "$version" ]; then
      echo "Error: $chart_path/Chart.yaml has no dependency named $chart_name"
      rm -rf "$work_dir"
      return 1
    fi

    echo "Pulling $chart_name $version from $repository"
    if [[ "$repository" =~ ^oci:// ]]; then
      helm pull "$repository/$chart_name" --version "$version" --untar --destination "$work_dir" >/dev/null || rc=1
    else
      helm pull "$chart_name" --repo "$repository" --version "$version" --untar --destination "$work_dir" >/dev/null || rc=1
    fi

    if [ "$rc" -ne 0 ]; then
      echo "Error: could not pull $chart_name $version from $repository"
      rm -rf "$work_dir"
      return 1
    fi
  fi

  if ! apply_vendored_patches "$chart_path" "$upstream_dir"; then
    rm -rf "$work_dir"
    return 1
  fi

  # A chart copied from git carries no subcharts; rebuild them from the
  # vendored Chart.lock, which also fails if the lock no longer matches the
  # patched Chart.yaml.
  if test -f "$upstream_file" && test -f "$vendored_dir/Chart.lock"; then
    cp "$vendored_dir/Chart.lock" "$upstream_dir/Chart.lock"

    if ! helm dependency build "$upstream_dir" >/dev/null; then
      echo "Error: helm dependency build failed for $chart_name"
      rm -rf "$work_dir"
      return 1
    fi

    while read -r tar_file; do
      tar -C "$upstream_dir/charts" -xf "$tar_file"
      rm -f "$tar_file"
    done < <(find "$upstream_dir/charts" -maxdepth 1 -type f -name '*.tgz')
  fi

  if diff -r "$upstream_dir" "$vendored_dir" >/dev/null; then
    echo "$chart_name: vendored chart matches upstream plus patches"
  else
    echo "Error: $vendored_dir differs from upstream plus patches:"
    diff -ruN "$upstream_dir" "$vendored_dir" || true
    rc=1
  fi

  rm -rf "$work_dir"
  return "$rc"
}

function update_helm_chart {

  HELM_CHART_PATH="$1"
  HELM_CHART_YAML="$HELM_CHART_PATH/Chart.yaml"
  HELM_CHART_NEW_VERSION="${2:-}"
  HELM_CHART_REQUESTED_VERSION="${2:-}"

  # Exit if no chart.yaml is present
  if ! test -f "$HELM_CHART_YAML"; then
    echo "No $HELM_CHART_YAML present, please fix it"
    return
  fi

  if [ "$(basename "$HELM_CHART_PATH")" = "linuxaid-agents" ]; then
    update_linuxaid_agents "$HELM_CHART_PATH"
  fi

  HELM_CHART_DEP_PRESENT=$(yq eval '.dependencies | length' "$HELM_CHART_YAML")
  HELM_CHART_DEP_PATH="$HELM_CHART_PATH/charts"

  # This chart does not have any dependencies, so lets not do helm dep up
  if [ "$HELM_CHART_DEP_PRESENT" -ne 0 ]; then
    # It support helm chart updation for multiple dependencies
    # Iterate over each dependency and extract the desired values
    for ((i = 0; i < "$HELM_CHART_DEP_PRESENT"; i++)); do
      HELM_CHART_NAME=$(yq eval ".dependencies[$i].name" "$HELM_CHART_YAML")
      HELM_REPOSITORY_URL=$(yq eval ".dependencies[$i].repository" "$HELM_CHART_YAML")
      HELM_CHART_CURRENT_VERSION=$(yq eval ".dependencies[$i].version" "$HELM_CHART_YAML")

      # skip if the helm chart is locally available and not on a repo:
      # file://, an empty repository, or none at all (yq prints null)
      if [[ -z "$HELM_REPOSITORY_URL" || "$HELM_REPOSITORY_URL" = "null" \
        || "$HELM_REPOSITORY_URL" =~ ^file:// ]]; then
        continue
      fi

      HELM_CHART_DEP_CHART_YAML="$HELM_CHART_DEP_PATH/$HELM_CHART_NAME/Chart.yaml"
      HELM_CHART_DEP_CURRENT_VERSION="" # default is empty string, i.e, new chart is being added

      # If the dependency chart has already been added
      if ! $NEW_CHART; then
        HELM_CHART_DEP_CURRENT_VERSION=$(yq eval ".version" "$HELM_CHART_DEP_CHART_YAML")
      fi

      CURRENT_DATE="$(date '+%Y-%m-%d')"
      HELM_LAST_UPDATE_DATE="$(get_repo_last_update_date "$HELM_CHART_NAME")"

      # OCI support from 3.8 helm, we will default to v4 now
      if [[ ! "$HELM_REPOSITORY_URL" =~ ^oci:// ]]; then
        # Compare the dates first, if date is not matching current date, update the cache file
        # Add the repo
        if ! compare_dates; then
          if ! helm repo list -o yaml | yq eval '.[].name' | grep -Fx "$HELM_CHART_NAME" >/dev/null 2>&1; then
            echo "Adding Helm repository $HELM_REPOSITORY_URL"
            helm repo add "$HELM_CHART_NAME" "$HELM_REPOSITORY_URL" >/dev/null || {
              echo "Failed to add repository $HELM_REPOSITORY_URL for chart $HELM_CHART_NAME. Skipping."
              continue
            }
          fi
        fi
      fi

      get_helm_latest_version_from_cache

      # --chart-version (or --add-helm-chart's version) pins the dependency
      # named after the chart instead of the latest upstream version.
      if [ -n "$HELM_CHART_REQUESTED_VERSION" ] && [ "$HELM_CHART_NAME" = "$(basename "$HELM_CHART_PATH")" ]; then
        HELM_CHART_NEW_VERSION=$HELM_CHART_REQUESTED_VERSION
      fi

      add_last_update_date

      # Compare the dates first, if date is not matching current date, update the cache file
      # Add the repo

      # Compare the version of upstream chart and our local chart
      # if there is difference, run helm dep up or else skip
      if [ "$HELM_CHART_NEW_VERSION" != "$HELM_CHART_DEP_CURRENT_VERSION" ]; then
        echo "Helming $HELM_CHART_NAME on version $HELM_CHART_CURRENT_VERSION"

        # Update the chart.yaml file
        yq eval -i ".dependencies[$i].version = \"$HELM_CHART_NEW_VERSION\"" "$HELM_CHART_YAML"

        # Go to helm chart, 1st layer
        helm dependencies update "$HELM_CHART_PATH" >/dev/null 2>&1 || {
          echo "Failed to update dependencies for $HELM_CHART_NAME"

          # revert the chart.yaml, since helm dep failed
          yq eval -i ".dependencies[$i].version = \"$HELM_CHART_CURRENT_VERSION\"" "$HELM_CHART_YAML"

          continue
        }

        # make sure a tgz actually got downloaded before we wipe the old chart.
        # If repository URL is missing or wrong, helm dep up can silently skip the download
        # and we'd end up deleting the existing chart with nothing to replace it
        if ! find "$HELM_CHART_DEP_PATH" -maxdepth 1 -type f -name "${HELM_CHART_NAME}-*.tgz" -print -quit | grep -q .; then
          echo "No tgz found for $HELM_CHART_NAME — download likely failed. Skipping to avoid wiping existing chart."
          yq eval -i ".dependencies[$i].version = \"$HELM_CHART_CURRENT_VERSION\"" "$HELM_CHART_YAML"
          continue
        fi

        # rename the downloaded tar file so that it matches what we want during untar.
        # For example for strimzi kafka operator downloaded tar file has name strimzi-kafka-operator-helm-3-chart-0.38.0.tgz
        # while we look for strimzi-kafka-operator-0.38.0.tgz

        # tar_file=$(find "$HELM_CHART_DEP_PATH" -maxdepth 1 -type f -name "*${HELM_CHART_NAME}*.tgz" -print -quit)

        # First, try an exact version-anchored match (handles rook-ceph vs rook-ceph-cluster ambiguity)
        tar_file=$(find "$HELM_CHART_DEP_PATH" -maxdepth 1 -type f -name "${HELM_CHART_NAME}-[v0-9]*.tgz" -print -quit)

        # Fall back to broad match if not found (handles strimzi-style non-standard tar names)
        if [ -z "$tar_file" ]; then
          tar_file=$(find "$HELM_CHART_DEP_PATH" -maxdepth 1 -type f -name "${HELM_CHART_NAME}-*.tgz" -print -quit)
        fi
        expected_tar_file="$HELM_CHART_DEP_PATH/$HELM_CHART_NAME-$HELM_CHART_NEW_VERSION.tgz"

        # Check if the downloaded tar file matches the expected name
        if [ "$tar_file" != "$expected_tar_file" ]; then
            echo "Renaming $tar_file to $expected_tar_file"
            mv "$tar_file" "$expected_tar_file"
        fi

        if [ "$HELM_CHART_NAME" = "$(basename "$HELM_CHART_PATH")" ] && has_vendored_patches "$HELM_CHART_PATH"; then
          # Vendored chart with local changes: untar and patch in a scratch
          # dir, and only replace the vendored copy once every patch applied.
          HELM_CHART_STAGE_DIR=$(mktemp -d)

          if ! tar -C "$HELM_CHART_STAGE_DIR" -xf "$expected_tar_file" >/dev/null || \
             ! apply_vendored_patches "$HELM_CHART_PATH" "$HELM_CHART_STAGE_DIR/$HELM_CHART_NAME"; then
            echo "Error: could not update vendored chart $HELM_CHART_NAME to $HELM_CHART_NEW_VERSION, $HELM_CHART_DEP_PATH/$HELM_CHART_NAME is left as it was"

            rm -rf "$HELM_CHART_STAGE_DIR"
            rm -f "$expected_tar_file"
            yq eval -i ".dependencies[$i].version = \"$HELM_CHART_CURRENT_VERSION\"" "$HELM_CHART_YAML"
            git checkout --quiet -- "$HELM_CHART_PATH/Chart.lock" 2>/dev/null || true

            exit 1
          fi

          rm -rf "${HELM_CHART_DEP_PATH:?}/${HELM_CHART_NAME}"
          mv "$HELM_CHART_STAGE_DIR/$HELM_CHART_NAME" "$HELM_CHART_DEP_PATH/$HELM_CHART_NAME"
          rm -rf "$HELM_CHART_STAGE_DIR"
        else
          # Deleting old helm before untar
          rm -rf "${HELM_CHART_DEP_PATH:?}/${HELM_CHART_NAME}" || {
            echo "Failed to remove the $HELM_CHART_NAME tar. Skipping."
            continue
          }

          # Untar the tgz file
          tar -C "$HELM_CHART_DEP_PATH" -xvf "$expected_tar_file" >/dev/null || {
            echo "Failed to extract $expected_tar_file. Skipping."
            continue
          }
        fi
      else
        echo "Helm chart $HELM_CHART_NAME is cached and on latest version $HELM_CHART_CURRENT_VERSION, locally on the filesystem"
      fi

      # Runs whether or not we just untarred, so a stray subchart cannot
      # survive by arriving through some other route.
      prune_vendored_paths "$HELM_CHART_PATH"

      UPDATE_TYPE=""
      # Check if the file is present in the old tag, this could be when a new helm chart was added.
      if git show "$CURRENT_VERSION:$HELM_CHART_YAML" >/dev/null 2>&1; then
        # Incase of updates, i.e, chart is already added
        CURRENT_VERSION=$(get_current_kubeaid_version)
        HELM_CHART_CURRENT_TAG_VERSION=$(git show "$CURRENT_VERSION:$HELM_CHART_YAML" | yq eval ".dependencies[$i].version")

        # The older tag has no dependency, or less dependency then current chart.yaml
        if [ "$HELM_CHART_CURRENT_TAG_VERSION" != "null" ] && [ "$HELM_CHART_CURRENT_TAG_VERSION" != "$HELM_CHART_NEW_VERSION" ] ; then
          UPDATE_TYPE=$(get_update_type "$HELM_CHART_CURRENT_TAG_VERSION" "$HELM_CHART_NEW_VERSION")
          if [ -z "$HELM_CHART_CURRENT_TAG_VERSION" ]; then
            UPDATE_LINE="Updated $HELM_CHART_NAME from version <empty string> to $HELM_CHART_NEW_VERSION"
          else
            UPDATE_LINE="Updated $HELM_CHART_NAME from version $HELM_CHART_CURRENT_TAG_VERSION to $HELM_CHART_NEW_VERSION"
          fi
        fi
      else
        continue
      fi

      case $UPDATE_TYPE in
        major)
          MAJOR_UPDATES+=("$UPDATE_LINE")
          HAS_MAJOR=true
          ;;
        minor)
          MINOR_UPDATES+=("$UPDATE_LINE")
          if [ "$HAS_MAJOR" = false ]; then
            HAS_MINOR=true
          fi
          ;;
        patch)
          PATCH_UPDATES+=("$UPDATE_LINE")
          if [ "$HAS_MAJOR" = false ] && [ "$HAS_MINOR" = false ]; then
            HAS_PATCH=true
          fi
          ;;
      esac

    done
  fi
}

function main (){

  # Generate a unique branch name
  GIT_BRANCH_NAME="Helm_Update"_$(date +"%Y%m%d")_$(echo $RANDOM | base64)
  COMMIT_MSG_FILE=$(mktemp)
  CURRENT_VERSION=$(get_current_kubeaid_version)

  git switch -c "$GIT_BRANCH_NAME" --track origin/master

  if $NEW_CHART; then
    create_new_chart "$CHART_NAME $CHART_URL $CHART_VERSION"
    update_helm_chart "$ARGOCD_CHART_PATH/$CHART_NAME" "$CHART_VERSION"

    # Generate commit message
    {
      echo "chore(new): Added new helm chart $CHART_NAME $CHART_VERSION"
    } > "$COMMIT_MSG_FILE"
  fi

  if [ -n "$UPDATE_HELM_CHART" ]; then
    update_helm_chart "$ARGOCD_CHART_PATH/$UPDATE_HELM_CHART" "$CHART_VERSION"
    BUMP_TYPE=""
    if [ "$HAS_MAJOR" = true ]; then
      BUMP_TYPE="major"
    elif [ "$HAS_MINOR" = true ]; then
      BUMP_TYPE="minor"
    elif [ "$HAS_PATCH" = true ]; then
      BUMP_TYPE="patch"
    fi

    {
      # No update type is recorded for a chart that is not in the latest
      # release tag, or whose version matches it
      if [ -n "$BUMP_TYPE" ]; then
        echo "chore($BUMP_TYPE update): $UPDATE_LINE"
      else
        echo "chore(update): Updated helm chart $UPDATE_HELM_CHART"
      fi
    } > "$COMMIT_MSG_FILE"
  fi

  if "$UPDATE_ALL"; then
    # Determine KubeAid version bump
    echo "Current KubeAid version: $CURRENT_VERSION"

    echo "Removing all the existing helm repo"
    # `helm repo list` exits non-zero when no repositories are configured
    # (always the case on a fresh CI runner), which would abort under set -e.
    helm repo list 2>/dev/null | awk 'NR>1 {print $1}' | xargs -I {} helm repo remove {} || true

    while read -r HELM_CHART_NAME; do
      for SKIP_HELM_CHART in "${SKIP_HELM_CHARTS[@]}"; do
        if [ "$HELM_CHART_NAME" == "$SKIP_HELM_CHART" ]; then
          echo "Skipping $SKIP_HELM_CHART"
          continue 2
        fi
      done

      # Vendored charts with local patches are pinned, see VENDORED CHARTS in --help
      if test -f "$ARGOCD_CHART_PATH/$HELM_CHART_NAME/.helm-update-skip"; then
        echo "skipping $HELM_CHART_NAME: vendored with local patches, update by hand (see README)"
        continue
      fi

      update_helm_chart "$ARGOCD_CHART_PATH/$HELM_CHART_NAME"
    done < <(find ./"$ARGOCD_CHART_PATH" -maxdepth 1 -mindepth 1 -type d -exec basename {} \; | sort)

    if [ "$HAS_MAJOR" = true ]; then
      BUMP_TYPE="major"
    elif [ "$HAS_MINOR" = true ]; then
      BUMP_TYPE="minor"
    elif [ "$HAS_PATCH" = true ]; then
      BUMP_TYPE="patch"
    fi

    # Generate commit message
    {
      echo "chore(chart): Updated kubeaid helm charts"
      echo ""

      if [ ${#MAJOR_UPDATES[@]} -gt 0 ]; then
        echo "### Major Version Upgrades"
        printf '%s\n' "${MAJOR_UPDATES[@]}"
        echo ""
      fi

      if [ ${#MINOR_UPDATES[@]} -gt 0 ]; then
        echo "### Minor Version Upgrades"
        printf '%s\n' "${MINOR_UPDATES[@]}"
        echo ""
      fi

      if [ ${#PATCH_UPDATES[@]} -gt 0 ]; then
        echo "### Patch Version Upgrades"
        printf '%s\n' "${PATCH_UPDATES[@]}"
        echo ""
      fi
    } > "$COMMIT_MSG_FILE"

    # Update the version file
    # go release script can update with the correct tag
    # BUMP_TYPE stays unset when no chart changed version (every chart
    # current, skipped or vendored); keep VERSION as it is then.
    if [ -n "${BUMP_TYPE:-}" ]; then
      NEW_VERSION=$(bump_version "$CURRENT_VERSION" "$BUMP_TYPE")
      echo "$NEW_VERSION" > VERSION
    fi
    git add VERSION .helm_version_last_update
  fi

  git add -A "$ARGOCD_CHART_PATH"
  # .helm_version_last_update changes on every run, so commit only when
  # something is staged
  if ! git diff --cached --quiet; then
    git commit -F "$COMMIT_MSG_FILE"
  fi

  rm -f "$COMMIT_MSG_FILE"

  find . -name '*.tgz' -delete
}

if "$VERIFY_PATCHES"; then
  VERIFY_FAILED=false

  if [ -n "$VERIFY_PATCHES_CHART" ]; then
    VERIFY_CHARTS=("$VERIFY_PATCHES_CHART")
  else
    VERIFY_CHARTS=()
    while read -r VERIFY_CHART; do
      if has_vendored_patches "$ARGOCD_CHART_PATH/$VERIFY_CHART"; then
        VERIFY_CHARTS+=("$VERIFY_CHART")
      fi
    done < <(find "$ARGOCD_CHART_PATH" -mindepth 1 -maxdepth 1 -type d -exec basename {} \; | sort)
  fi

  for VERIFY_CHART in "${VERIFY_CHARTS[@]}"; do
    verify_vendored_patches "$ARGOCD_CHART_PATH/$VERIFY_CHART" || VERIFY_FAILED=true
  done

  if "$VERIFY_FAILED"; then
    echo "Error: vendored chart patches do not match, see above"
    exit 1
  fi

  exit 0
fi

# Run main function
main "$@"
