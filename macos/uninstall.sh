#!/bin/zsh

set -euo pipefail
umask 077

readonly USER_HOME="${HOME:?HOME is required}"
readonly LABEL="com.openai.codex-chrome-guard"
readonly USER_UID=$(/usr/bin/id -u)
readonly DOMAIN="gui/$USER_UID"
readonly PLIST="$USER_HOME/Library/LaunchAgents/$LABEL.plist"
readonly INSTALLED_GUARD="$USER_HOME/.codex/bin/codex-chrome-guard.sh"

/usr/bin/launchctl bootout "$DOMAIN/$LABEL" >/dev/null 2>&1 || true
/usr/bin/launchctl disable "$DOMAIN/$LABEL" >/dev/null 2>&1 || true
/bin/rm -f "$PLIST" "$INSTALLED_GUARD"

print "Watchdog removido. Logs e estado foram preservados em ~/.codex para diagnóstico."
