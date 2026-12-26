#!/bin/sh
# Copy of deploy/envoy/run-envoy.sh from kubescape/sandbox-gateway; keep the two in step.
# Starts Envoy with the overload manager's heap limit set from the container's memory limit.
# Envoy must be started this way: the bootstrap's max_heap_size_bytes is only a placeholder.
#
#   ENVOY_HEAP_PERCENT    share of the memory limit the heap may use (default 80)
#   ENVOY_MAX_HEAP_BYTES  the heap limit itself, for a container with no memory limit;
#                         it must stay under the memory limit when there is one
#   ENVOY_BOOTSTRAP       the bootstrap (default /etc/envoy/envoy.yaml)
#   ENVOY_RENDERED        where the bootstrap with the limit is written (default
#                         /run/sandbox-gateway/envoy.yaml)
#   SANDBOX_GATEWAY_NETNS_UPSTREAM  true runs Envoy with CAP_SYS_ADMIN, for the node
#                         controller's -netns-upstream: after the steps below, which run
#                         unprivileged, envoy-netns-launch raises it to ambient and execs envoy,
#                         or refuses to. The container must add SYS_ADMIN and allow privilege
#                         escalation. Unset or false runs envoy with no capability, as before.
#
# With neither a memory limit nor ENVOY_MAX_HEAP_BYTES, Envoy does not start. Arguments are
# passed to Envoy. Hot restart is off: on the host network its socket would clash with
# another Envoy's on the node, such as cilium-envoy's.
set -eu

netns=${SANDBOX_GATEWAY_NETNS_UPSTREAM:-false}
case "$netns" in
true | false) ;;
*)
  echo "run-envoy: SANDBOX_GATEWAY_NETNS_UPSTREAM '$netns' is neither true nor false" >&2
  exit 1
  ;;
esac

cg=${CGROUP_DIR:-/sys/fs/cgroup}
limit=
if [ -r "$cg/memory.max" ]; then
  limit=$(cat "$cg/memory.max")
elif [ -r "$cg/memory/memory.limit_in_bytes" ]; then
  limit=$(cat "$cg/memory/memory.limit_in_bytes")
fi
case "$limit" in '' | max | *[!0-9]*) limit= ;; esac
# cgroup v1 reports no limit as a number near 2^63.
if [ ${#limit} -ge 19 ]; then limit=; fi

percent=${ENVOY_HEAP_PERCENT:-80}
case "$percent" in '' | *[!0-9]*)
  echo "run-envoy: ENVOY_HEAP_PERCENT '$percent' is not a whole number" >&2
  exit 1
  ;;
esac
if [ "$percent" -lt 1 ] || [ "$percent" -gt 99 ]; then
  echo "run-envoy: ENVOY_HEAP_PERCENT $percent is not between 1 and 99" >&2
  exit 1
fi

if [ -n "${ENVOY_MAX_HEAP_BYTES:-}" ]; then
  heap=$ENVOY_MAX_HEAP_BYTES
elif [ -n "$limit" ]; then
  heap=$((limit / 100 * percent))
else
  echo "run-envoy: no container memory limit; set one, or ENVOY_MAX_HEAP_BYTES" >&2
  exit 1
fi
case "$heap" in '' | 0 | *[!0-9]*)
  echo "run-envoy: bad heap limit '$heap'" >&2
  exit 1
  ;;
esac
if [ -n "$limit" ] && [ "$heap" -ge "$limit" ]; then
  echo "run-envoy: heap limit $heap is not under the memory limit $limit" >&2
  exit 1
fi

out=${ENVOY_RENDERED:-/run/sandbox-gateway/envoy.yaml}
sed "s/^\( *max_heap_size_bytes:\) [0-9]*\(.*\)$/\1 $heap\2/" "${ENVOY_BOOTSTRAP:-/etc/envoy/envoy.yaml}" >"$out"
if ! grep -Eq "max_heap_size_bytes: $heap( |$)" "$out"; then
  echo "run-envoy: the bootstrap has no max_heap_size_bytes" >&2
  exit 1
fi
echo "run-envoy: heap limit $heap bytes (memory limit ${limit:-none}), netns upstream $netns" >&2
if [ "$netns" = true ]; then
  exec "${ENVOY_NETNS_LAUNCH:-envoy-netns-launch}" -- -c "$out" --disable-hot-restart "$@"
fi
exec "${ENVOY_BIN:-envoy}" -c "$out" --disable-hot-restart "$@"
