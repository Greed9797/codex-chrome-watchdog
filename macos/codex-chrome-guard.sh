#!/bin/zsh

# Local resilience guard for the ChatGPT/Codex Chrome native host.
#
# This is a community-maintained helper. It does not ship or replace any
# ChatGPT/Codex component; it only invokes the official installer already
# present on the machine.
# It repairs only the official native-messaging manifest and sidecar when
# the installed bundle is present, and never force-quits Chrome.

set -euo pipefail
umask 077

readonly USER_HOME="${HOME:?HOME is required}"
readonly GUARD_HOME="${CODEX_GUARD_HOME:-$USER_HOME/.codex}"
readonly LOG_DIR="$GUARD_HOME/chrome-native-host-guard-logs"
readonly LOG_FILE="$LOG_DIR/guard.log"
readonly STATE_FILE="$GUARD_HOME/chrome-native-host-guard.state.json"
readonly APP_ROOT="${CODEX_APP_ROOT:-/Applications/ChatGPT.app}"
readonly PLUGIN_ROOT="${CODEX_PLUGIN_ROOT:-$GUARD_HOME/plugins/cache/openai-bundled/chrome/latest}"
readonly NATIVE_ARCH=$(/usr/bin/uname -m)
if [[ "$NATIVE_ARCH" == "arm64" ]]; then
  readonly HOST_ARCH="arm64"
elif [[ "$NATIVE_ARCH" == "x86_64" ]]; then
  readonly HOST_ARCH="x64"
else
  print -u2 -- "codex-chrome-guard: unsupported macOS architecture: $NATIVE_ARCH"
  exit 1
fi
readonly HOST_DIR="$PLUGIN_ROOT/extension-host/macos/$HOST_ARCH"
readonly HOST_BINARY="$HOST_DIR/ChatGPT for Chrome"
readonly SIDECAR="$HOST_DIR/extension-host-config.json"
readonly INSTALLER="$PLUGIN_ROOT/scripts/installManifest.mjs"
readonly CHROME_RUNNING="$PLUGIN_ROOT/scripts/chrome-is-running.js"
readonly EXTENSION_CHECK="$PLUGIN_ROOT/scripts/check-extension-installed.js"
readonly EXTENSION_IDS_CONFIG="$PLUGIN_ROOT/scripts/extension-ids.json"
readonly MANIFEST="$USER_HOME/Library/Application Support/Google/Chrome/NativeMessagingHosts/com.openai.codexextension.json"
readonly CODEX_CLI="$GUARD_HOME/plugins/.plugin-appserver/codex"
readonly NODE_BIN="$APP_ROOT/Contents/Resources/cua_node/bin/node"
readonly NODE_REPL="$APP_ROOT/Contents/Resources/cua_node/bin/node_repl"
readonly BROWSER_CLIENT="$PLUGIN_ROOT/scripts/browser-client.mjs"
readonly CHECK_INTERVAL=30
readonly MIN_REPAIR_GAP=60
readonly MAX_REPAIRS_PER_HOUR=3
readonly MAX_LOG_BYTES=10485760

if [[ -x "/opt/homebrew/bin/jq" ]]; then
  JQ_BIN="/opt/homebrew/bin/jq"
elif [[ -x "/usr/local/bin/jq" ]]; then
  JQ_BIN="/usr/local/bin/jq"
else
  JQ_BIN="${commands[jq]:-}"
fi
if [[ -z "$JQ_BIN" || ! -x "$JQ_BIN" ]]; then
  print -u2 -- "codex-chrome-guard: jq is required"
  exit 1
fi

integer NOW=0

rotate_log() {
  if [[ -f "$LOG_FILE" ]]; then
    local size
    size=$(/usr/bin/stat -f %z "$LOG_FILE" 2>/dev/null || print -r -- 0)
    if [[ "$size" == <-> ]] && (( size >= MAX_LOG_BYTES )); then
      /bin/mv -f "$LOG_FILE" "$LOG_FILE.1"
    fi
  fi
}

log() {
  /bin/mkdir -p "$LOG_DIR"
  rotate_log
  local stamp
  stamp=$(/bin/date -u '+%Y-%m-%dT%H:%M:%SZ')
  print -r -- "[$stamp] $*" >> "$LOG_FILE"
}

write_initial_state() {
  local tmp="${STATE_FILE}.tmp.$$.${RANDOM}"
  "$JQ_BIN" -n \
    '{schemaVersion:1, windowStartEpoch:0, repairCount:0, lastRepairEpoch:0, lastStatus:"unknown", lastStatusEpoch:0}' \
    > "$tmp"
  /bin/mv -f "$tmp" "$STATE_FILE"
}

ensure_state() {
  if [[ ! -s "$STATE_FILE" ]] || ! "$JQ_BIN" -e 'type == "object" and .schemaVersion == 1' "$STATE_FILE" >/dev/null 2>&1; then
    write_initial_state
  fi
}

state_value() {
  local expression="$1"
  "$JQ_BIN" -r "${expression} // empty" "$STATE_FILE" 2>/dev/null || true
}

state_patch() {
  local filter="$1"
  shift
  local tmp="${STATE_FILE}.tmp.$$.${RANDOM}"
  "$JQ_BIN" "$@" "$filter" "$STATE_FILE" > "$tmp"
  /bin/mv -f "$tmp" "$STATE_FILE"
}

set_status() {
  local new_status="$1"
  NOW=$(/bin/date +%s)
  state_patch '.lastStatus = $newStatus | .lastStatusEpoch = $now' \
    --arg newStatus "$new_status" --argjson now "$NOW"
}

transition_status() {
  local new_status="$1"
  local previous
  previous="$(state_value '.lastStatus')"
  if [[ "$previous" != "$new_status" ]]; then
    log "status=$new_status"
  fi
  set_status "$new_status"
}

paths_ok() {
  [[ -x "$HOST_BINARY" ]] || return 1
  [[ -s "$SIDECAR" ]] || return 1
  [[ -s "$INSTALLER" ]] || return 1
  [[ -s "$EXTENSION_IDS_CONFIG" ]] || return 1
  [[ -x "$CODEX_CLI" ]] || return 1
  [[ -x "$NODE_BIN" ]] || return 1
  [[ -x "$NODE_REPL" ]] || return 1
  [[ -s "$BROWSER_CLIENT" ]] || return 1
}

manifest_ok() {
  [[ -s "$MANIFEST" ]] || return 1
  "$JQ_BIN" -e \
    --arg host "$HOST_BINARY" \
    --slurpfile extensionConfig "$EXTENSION_IDS_CONFIG" \
    '($extensionConfig[0].browserDiagnostics[]
       | select(.browserFamily == "chrome")
       | .extensionIds
       | map("chrome-extension://" + . + "/")) as $expected
     | (.allowed_origins | if type == "array" then . else [] end) as $allowed
     | (.name == "com.openai.codexextension")
     and (.type == "stdio")
     and (.path == $host)
     and (($expected - $allowed) | length == 0)' \
    "$MANIFEST" >/dev/null 2>&1
}

sidecar_ok() {
  "$JQ_BIN" -e \
    --arg browserClient "$BROWSER_CLIENT" \
    --arg cli "$CODEX_CLI" \
    --arg node "$NODE_BIN" \
    --arg nodeRepl "$NODE_REPL" \
    '.schemaVersion == 1
     and .browserClientPath == $browserClient
     and .codexCliPath == $cli
     and .nodePath == $node
     and .nodeReplPath == $nodeRepl
     and .proxyHost == "127.0.0.1"
     and .proxyPort == 0' \
    "$SIDECAR" >/dev/null 2>&1
}

chrome_is_running() {
  "$NODE_BIN" "$CHROME_RUNNING" --browser chrome --check >/dev/null 2>&1
}

extension_is_ready() {
  local result
  result=$("$NODE_BIN" "$EXTENSION_CHECK" --browser chrome --json 2>> "$LOG_FILE" || true)
  [[ -n "$result" ]] || return 1
  print -r -- "$result" | "$JQ_BIN" -e '.installed == true and .enabled == true' >/dev/null 2>&1
}

reserve_repair_slot() {
  NOW=$(/bin/date +%s)
  local window_start count last_repair
  window_start="$(state_value '.windowStartEpoch')"
  count="$(state_value '.repairCount')"
  last_repair="$(state_value '.lastRepairEpoch')"
  [[ "$window_start" == <-> ]] || window_start=$NOW
  [[ "$count" == <-> ]] || count=0
  [[ "$last_repair" == <-> ]] || last_repair=0

  if (( NOW - window_start >= 3600 )); then
    window_start=$NOW
    count=0
    state_patch '.windowStartEpoch = $start | .repairCount = 0' \
      --argjson start "$window_start"
  fi

  if (( count >= MAX_REPAIRS_PER_HOUR )); then
    transition_status "repair-throttled"
    log "repair skipped: maximum of $MAX_REPAIRS_PER_HOUR attempts per hour reached"
    return 1
  fi

  if (( NOW - last_repair < MIN_REPAIR_GAP )); then
    return 1
  fi

  count=$(( count + 1 ))
  state_patch '.windowStartEpoch = $start | .repairCount = $count | .lastRepairEpoch = $now' \
    --argjson start "$window_start" --argjson count "$count" --argjson now "$NOW"
  return 0
}

stop_active_native_hosts() {
  local pids pid
  pids=$(/usr/bin/pgrep -f "$HOST_BINARY" 2>/dev/null || true)
  for pid in ${(f)pids}; do
    [[ "$pid" == <-> ]] || continue
    [[ "$pid" == "$$" ]] && continue
    /bin/kill -TERM "$pid" 2>/dev/null || true
    log "requested native host restart pid=$pid"
  done
}

repair_native_host() {
  if ! reserve_repair_slot; then
    return 1
  fi

  log "repair started using official installer"
  if CHG_INSTALLER="$INSTALLER" \
    CHG_CODEX_CLI="$CODEX_CLI" \
    CHG_NODE="$NODE_BIN" \
    CHG_NODE_REPL="$NODE_REPL" \
    "$NODE_BIN" --input-type=module -e '
      const { install } = await import(process.env.CHG_INSTALLER);
      await install({
        appServerRuntimePaths: {
          codexCliPath: process.env.CHG_CODEX_CLI,
          nodePath: process.env.CHG_NODE,
          nodeReplPath: process.env.CHG_NODE_REPL,
        },
      });
    ' >> "$LOG_FILE" 2>&1; then
    stop_active_native_hosts
    log "repair completed"
    return 0
  fi

  log "repair failed"
  return 1
}

check_once() {
  ensure_state

  if ! chrome_is_running; then
    transition_status "chrome-not-running"
    return 0
  fi

  if ! extension_is_ready; then
    transition_status "extension-not-ready"
    return 0
  fi

  if paths_ok && manifest_ok && sidecar_ok; then
    transition_status "healthy"
    return 0
  fi

  transition_status "host-config-invalid"
  if repair_native_host && paths_ok && manifest_ok && sidecar_ok; then
    transition_status "healthy-after-repair"
  else
    transition_status "repair-incomplete"
  fi
}

log "started pid=$$ interval=${CHECK_INTERVAL}s"
on_exit() {
  local exit_code=$?
  if (( exit_code != 0 )); then
    log "exited unexpectedly code=$exit_code"
  fi
}
trap on_exit EXIT
trap 'log "stopped"; exit 0' INT TERM

if [[ "${1:-}" == "--once" ]]; then
  check_once
  exit 0
fi

while true; do
  check_once
  /bin/sleep "$CHECK_INTERVAL"
done
