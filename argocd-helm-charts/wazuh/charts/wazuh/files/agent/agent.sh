#!/bin/bash
# Entrypoint of the Wazuh 5.0 agent DaemonSet (official wazuh/wazuh-agent image).
#
# /var/ossec/etc is a hostPath, so the agent keeps its identity (client.keys,
# reenroll.secret, the manager trust anchor in certs/) across pod restarts.
# Without a key it mints a single-use enrollment token on the master API and
# enrolls with wazuh-agent-auth. When the manager no longer knows the key the
# agent drops it and exits; the next start enrolls again under the same name.
set -u

OSSEC=/var/ossec
ETC=$OSSEC/etc
CONFIG=/agent-config
LOG=$OSSEC/logs/ossec.log

log() { echo "agent.sh: $*"; }

# 1. Seed etc from the image on first start, refresh image-owned files.
cp -an "$OSSEC/data_tmp/permanent$ETC/." "$ETC/"
cp -p "$OSSEC/data_tmp/exclusion$ETC/internal_options.conf" "$ETC/internal_options.conf"
cp "$CONFIG/local_internal_options.conf" "$ETC/local_internal_options.conf"

# 2. ossec.conf from the chart. The endpoint is the one the agent enrolled to
#    (wazuh-agent-auth writes it), else the configured address.
endpoint="$MANAGER_ADDRESS"
if [ -s "$ETC/client.keys" ] && [ -f "$ETC/ossec.conf" ]; then
  current=$(sed -n 's#.*<endpoint>\(.*\)</endpoint>.*#\1#p' "$ETC/ossec.conf" | head -1)
  [ -n "$current" ] && [ "$current" != "MANAGER_ENDPOINT" ] && endpoint="$current"
fi
sed -e "s#AGENT_NAME#${AGENT_NAME}#" -e "s#MANAGER_ENDPOINT#${endpoint}#" \
  "$CONFIG/ossec.conf" > "$ETC/ossec.conf"
chown root:wazuh "$ETC/ossec.conf" "$ETC/local_internal_options.conf"
chmod 640 "$ETC/ossec.conf" "$ETC/local_internal_options.conf"

api_login() {
  curl -sSfk --max-time 20 -u "$API_USER:$API_PASSWORD" \
    -X POST "$API_URL/security/user/authenticate?raw=true"
}

# The node lost its agent state but the manager still has an agent of this
# name, whose key nobody holds any more: delete it so the name can enroll.
delete_stale_agent() {
  local jwt ids
  jwt=$(api_login) || return 1
  ids=$(curl -sSfk --max-time 20 -H "Authorization: Bearer $jwt" \
    "$API_URL/agents?name=$AGENT_NAME&select=id&pretty=false" |
    grep -o '"id": *"[0-9]*"' | grep -o '[0-9][0-9]*' | grep -vx 000 | paste -sd, -)
  [ -n "$ids" ] || return 0
  log "deleting stale agent registration(s) $ids named $AGENT_NAME"
  curl -sSfk --max-time 20 -H "Authorization: Bearer $jwt" -X DELETE \
    "$API_URL/agents?agents_list=$ids&status=all&older_than=0s" >/dev/null
}

mint_token() {
  local jwt resp
  jwt=$(api_login) || return 1
  resp=$(curl -sSfk --max-time 20 -H "Authorization: Bearer $jwt" \
    -H "Content-Type: application/json" -X POST "$API_URL/agents/enrollment-tokens" \
    -d "{\"address\":\"$MANAGER_ADDRESS\",\"ttl\":\"1h\",\"max_uses\":1,\"description\":\"DaemonSet agent $AGENT_NAME\"}") || return 1
  printf '%s' "$resp" | sed -n 's/.*"token": *"\([^"]*\)".*/\1/p'
}

# 3. Enroll when there is no key.
if [ ! -s "$ETC/client.keys" ]; then
  rm -f "$ETC/reenroll.secret"
  tokfile=$(mktemp)
  enrolled=""
  for attempt in $(seq 1 30); do
    token=$(mint_token)
    if [ -z "$token" ]; then
      log "could not mint an enrollment token on $API_URL (attempt $attempt), retrying"
      sleep 10; continue
    fi
    printf '%s' "$token" > "$tokfile"
    # A fresh token takes a few seconds to reach the workers.
    for try in $(seq 1 6); do
      sleep 5
      out=$("$OSSEC/bin/wazuh-agent-auth" --token-file "$tokfile" 2>&1); rc=$?
      echo "$out"
      [ $rc -eq 0 ] && { enrolled=1; break; }
      if echo "$out" | grep -q "Duplicate name"; then
        delete_stale_agent
        break
      fi
      echo "$out" | grep -q "does not know this token" || break
    done
    [ -n "$enrolled" ] && break
    sleep 5
  done
  rm -f "$tokfile"
  [ -n "$enrolled" ] || { log "enrollment failed"; exit 1; }
fi

# 4. Start and supervise.
mkdir -p "$(dirname "$LOG")"; touch "$LOG"
start_line=$(wc -l < "$LOG")
tail -n0 -F "$LOG" &
TAIL_PID=$!

stop() {
  "$OSSEC/bin/wazuh-control" stop >/dev/null 2>&1 || true
  kill "$TAIL_PID" 2>/dev/null || true
  exit "${1:-0}"
}
trap 'stop 0' TERM INT QUIT

"$OSSEC/bin/wazuh-control" start || stop 1
touch /tmp/agent-started

while true; do
  sleep 15 & wait $!
  # The manager no longer knows this agent (deleted, or a new manager): forget
  # the key so the next start enrolls again.
  if tail -n +"$((start_line + 1))" "$LOG" | grep -q "re-enrollment secret was rejected\|Enrollment rejected by the manager"; then
    log "the manager rejected this agent's key; dropping it and restarting to enroll again"
    rm -f "$ETC/client.keys" "$ETC/reenroll.secret"
    stop 1
  fi
  if timeout 10 "$OSSEC/bin/wazuh-control" status 2>/dev/null | grep -q "not running"; then
    if [ ! -e "$OSSEC/var/start-script-lock/pid" ]; then
      log "a Wazuh daemon is not running, exiting"
      timeout 10 "$OSSEC/bin/wazuh-control" status
      stop 1
    fi
  fi
done
