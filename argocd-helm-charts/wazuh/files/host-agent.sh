#!/bin/bash
# Runs the Wazuh agent shipped in this image on the node itself (hostAgent, see README.md).
#
# Wazuh reads the OS, the package databases, processes and ports from fixed paths under /,
# so an agent running in a container reports on that container. This script copies the agent
# from the image to /var/ossec on the node and starts it in the node's mount, UTS, IPC,
# network and PID namespaces. The pod needs hostPID and a privileged container. The agent's
# processes stay in this container's cgroup: deleting the pod stops them.
set -euo pipefail

: "${AGENT_NAME:?}" "${MANAGER_HOST:?}" "${ENROLLMENT_HOST:?}"

OSSEC=/var/ossec
MARKER="$OSSEC/.kubeaid-host-agent"
CONFIG=/opt/host-agent
SCA=/opt/host-agent-sca
AUTHD_PASS=/opt/host-agent-authd/authd.pass

log() { echo "host-agent: $*"; }

# Run a command in the node's namespaces.
host() { nsenter --target 1 --mount --uts --ipc --net --pid -- "$@"; }

# Write stdin to a file on the node.
# shellcheck disable=SC2016 # $1 expands in the node's sh
host_write() { host sh -c 'cat > "$1"' sh "$1"; }

# The agent runs in the node's network namespace, where cluster DNS names do not resolve, so
# it gets the Services' addresses.
resolve() {
  local ip
  ip=$(getent ahostsv4 "$1" | awk 'NR == 1 { print $1 }')
  if [ -z "$ip" ]; then
    log "cannot resolve $1"
    exit 1
  fi
  echo "$ip"
}

# Without hostPID this script is PID 1 and nsenter would enter the container itself.
if [ "$$" -eq 1 ]; then
  log "the pod needs hostPID"
  exit 1
fi

# Leave an agent alone that this DaemonSet did not install (from packages, say).
if host test -e "$OSSEC" && ! host test -e "$MARKER"; then
  log "$OSSEC on the node was not installed by this DaemonSet; not touching it"
  exit 1
fi

manager_ip=$(resolve "$MANAGER_HOST")
enrollment_ip=$(resolve "$ENROLLMENT_HOST")

# A previous pod's agent is normally gone with its cgroup; stop it in case it is not.
if host test -x "$OSSEC/bin/wazuh-control"; then
  host "$OSSEC/bin/wazuh-control" stop > /dev/null 2>&1 || true
fi

# The agent drops privileges to wazuh:wazuh, as with the packages.
host sh -c 'getent group wazuh > /dev/null || groupadd --system wazuh'
host sh -c 'getent passwd wazuh > /dev/null || useradd --system --gid wazuh --home-dir /var/ossec --shell /usr/sbin/nologin wazuh'

# Copy the agent. The enrolment key always stays; queues, logs, state and the files the
# manager pushes (etc/shared) stay once there.
# The image's own entrypoint scripts are left out.
host mkdir -p "$OSSEC"
host touch "$MARKER"
excludes=(--exclude=./etc/client.keys --exclude=./.kubeaid-host-agent --exclude='./*.py' --exclude='./*.jinja2')
if host test -d "$OSSEC/queue"; then
  excludes+=(--exclude=./queue --exclude=./logs --exclude=./var --exclude=./etc/shared)
fi
tar -C "$OSSEC" "${excludes[@]}" -cf - . | host tar -C "$OSSEC" --no-same-owner -xf -

# The packages install the configuration assessment (SCA) policy of the distribution they are
# installed on, so the image only has its own. Add the chart's; the agent skips the ones that
# do not match the node. Each comes in parts, as it is too large for one ConfigMap.
for first in "$SCA"/*.part00; do
  [ -e "$first" ] || continue
  policy=${first%.part00}
  cat "$policy".part* | host_write "$OSSEC/ruleset/sca/${policy##*/}"
  host chmod 640 "$OSSEC/ruleset/sca/${policy##*/}"
done

# Rootcheck looks for strings like "bash" or "/dev/" in system tools. The Rust coreutils of
# newer Ubuntu releases contain them, so ls, cat and others would be reported as trojaned on
# every scan. Leave out the tools that link to them; a tool replaced by another file is
# checked again.
rust_coreutils=$(host find /usr/bin -type l -lname '*/cargo/bin/coreutils/*' -printf '%f\n')
awk 'NR == FNR { skip[$1]; next } !($1 in skip)' \
  <(echo "$rust_coreutils") "$OSSEC/etc/shared/rootkit_trojans.txt" \
  | host_write "$OSSEC/etc/rootkit_trojans.txt"
host chmod 640 "$OSSEC/etc/rootkit_trojans.txt"

# Ownership as the packages set it: root:wazuh, with the queues, logs and shared files owned
# by wazuh. The modes come from the image.
host chgrp -R wazuh "$OSSEC"
host find "$OSSEC/queue" "$OSSEC/logs" "$OSSEC/etc/shared" -mindepth 1 -exec chown wazuh {} +

sed -e "s/@MANAGER_ADDRESS@/$manager_ip/g" \
    -e "s/@ENROLLMENT_ADDRESS@/$enrollment_ip/g" \
    -e "s/@AGENT_NAME@/$AGENT_NAME/g" \
    "$CONFIG/ossec.conf" | host_write "$OSSEC/etc/ossec.conf"
host chmod 660 "$OSSEC/etc/ossec.conf"

if [ -s "$CONFIG/local_internal_options.conf" ]; then
  host_write "$OSSEC/etc/local_internal_options.conf" < "$CONFIG/local_internal_options.conf"
  host chmod 640 "$OSSEC/etc/local_internal_options.conf"
fi

if [ -f "$AUTHD_PASS" ]; then
  host_write "$OSSEC/etc/authd.pass" < "$AUTHD_PASS"
  host chmod 640 "$OSSEC/etc/authd.pass"
fi
host chgrp wazuh "$OSSEC/etc/ossec.conf" "$OSSEC/etc/local_internal_options.conf"
if host test -e "$OSSEC/etc/authd.pass"; then
  host chgrp wazuh "$OSSEC/etc/authd.pass"
fi

stop() {
  log "stopping the agent"
  host "$OSSEC/bin/wazuh-control" stop || true
  exit 0
}
trap stop TERM INT

log "starting $AGENT_NAME: events to $MANAGER_HOST ($manager_ip), enrolment at $ENROLLMENT_HOST ($enrollment_ip)"
host "$OSSEC/bin/wazuh-control" start

# Restart the pod when a daemon stays down, so the kubelet's backoff and the pod status show
# it. Two checks in a row: the agent restarts itself when the manager pushes new shared config.
failures=0
while true; do
  sleep 30 &
  wait $! || true
  status=$(host "$OSSEC/bin/wazuh-control" status || true)
  if grep -q 'not running' <<< "$status"; then
    failures=$((failures + 1))
  else
    failures=0
  fi
  if [ "$failures" -ge 2 ]; then
    log "a daemon stopped:"
    echo "$status"
    host "$OSSEC/bin/wazuh-control" stop || true
    exit 1
  fi
done
