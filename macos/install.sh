#!/bin/zsh

set -euo pipefail
umask 077

readonly SCRIPT_DIR="${0:A:h}"
readonly SOURCE_GUARD="$SCRIPT_DIR/codex-chrome-guard.sh"
readonly TEMPLATE="$SCRIPT_DIR/com.openai.codex-chrome-guard.plist.template"
readonly USER_HOME="${HOME:?HOME is required}"
readonly GUARD_HOME="$USER_HOME/.codex"
readonly DEST_DIR="$GUARD_HOME/bin"
readonly LOG_DIR="$GUARD_HOME/chrome-native-host-guard-logs"
readonly DEST_GUARD="$DEST_DIR/codex-chrome-guard.sh"
readonly LAUNCH_AGENTS_DIR="$USER_HOME/Library/LaunchAgents"
readonly PLIST="$LAUNCH_AGENTS_DIR/com.openai.codex-chrome-guard.plist"
readonly LABEL="com.openai.codex-chrome-guard"
readonly USER_UID=$(/usr/bin/id -u)
readonly DOMAIN="gui/$USER_UID"
readonly TEMP_PLIST="$PLIST.tmp.$$.${RANDOM}"

cleanup() {
  /bin/rm -f "$TEMP_PLIST"
}
trap cleanup EXIT

if [[ "$(/usr/bin/uname -s)" != "Darwin" ]]; then
  print -u2 -- "Este instalador requer macOS."
  exit 1
fi

if [[ ! -x "$SOURCE_GUARD" || ! -f "$TEMPLATE" ]]; then
  print -u2 -- "Arquivos do pacote estão incompletos."
  exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
  print -u2 -- "jq não encontrado. Instale com 'brew install jq' e execute novamente."
  exit 1
fi

/bin/mkdir -p "$DEST_DIR" "$LOG_DIR" "$LAUNCH_AGENTS_DIR"
/usr/bin/install -m 700 "$SOURCE_GUARD" "$DEST_GUARD"

escape_sed_replacement() {
  /usr/bin/sed 's/[&|]/\\&/g' <<< "$1"
}

home_escaped="$(escape_sed_replacement "$USER_HOME")"
guard_escaped="$(escape_sed_replacement "$DEST_GUARD")"
/usr/bin/sed \
  -e "s|__USER_HOME__|$home_escaped|g" \
  -e "s|__SCRIPT_PATH__|$guard_escaped|g" \
  "$TEMPLATE" > "$TEMP_PLIST"
/bin/mv -f "$TEMP_PLIST" "$PLIST"
/usr/bin/chmod 600 "$PLIST"
/usr/bin/plutil -lint "$PLIST"

/usr/bin/launchctl bootout "$DOMAIN/$LABEL" >/dev/null 2>&1 || true
/usr/bin/launchctl bootstrap "$DOMAIN" "$PLIST"
/usr/bin/launchctl enable "$DOMAIN/$LABEL"
/usr/bin/launchctl kickstart -k "$DOMAIN/$LABEL"

print "Instalação concluída."
print "LaunchAgent: $PLIST"
print "Status:"
/usr/bin/launchctl print "$DOMAIN/$LABEL" | /usr/bin/sed -n '1,28p'
