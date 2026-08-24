#!/bin/zsh

set -u

readonly USER_HOME="${HOME:?HOME is required}"
readonly LABEL="com.openai.codex-chrome-guard"
readonly USER_UID=$(/usr/bin/id -u)
readonly DOMAIN="gui/$USER_UID"
readonly PLIST="$USER_HOME/Library/LaunchAgents/$LABEL.plist"
readonly INSTALLED_GUARD="$USER_HOME/.codex/bin/codex-chrome-guard.sh"
readonly LOG_DIR="$USER_HOME/.codex/chrome-native-host-guard-logs"

print "== Sistema =="
/usr/bin/sw_vers 2>/dev/null || true
print "arquitetura: $(/usr/bin/uname -m)"
print "usuário: $USER_HOME"

print "== Arquivos =="
for file_path in "$PLIST" "$INSTALLED_GUARD"; do
  if [[ -f "$file_path" ]]; then
    /usr/bin/stat -f '%N %z bytes' "$file_path"
  else
    print "ausente: $file_path"
  fi
done

print "== Validações estáticas =="
if [[ -f "$INSTALLED_GUARD" ]]; then
  /bin/zsh -n "$INSTALLED_GUARD" && print "zsh: OK" || print "zsh: FALHOU"
fi
if [[ -f "$PLIST" ]]; then
  /usr/bin/plutil -lint "$PLIST" || true
fi

print "== launchd =="
/usr/bin/launchctl print "$DOMAIN/$LABEL" 2>&1 | /usr/bin/sed -n '1,80p' || true

print "== Processo =="
/bin/ps -axo pid,ppid,state,etime,command | /usr/bin/grep -E 'codex-chrome-guard|PID' || true

print "== Logs recentes =="
for log_file in "$LOG_DIR/guard.log" "$LOG_DIR/launchd.out.log" "$LOG_DIR/launchd.err.log"; do
  if [[ -f "$log_file" ]]; then
    print "--- $log_file"
    /usr/bin/tail -n 20 "$log_file"
  fi
done
