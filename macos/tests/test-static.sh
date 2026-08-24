#!/bin/zsh

set -euo pipefail

readonly ROOT="${0:A:h:h:h}"
readonly GUARD="$ROOT/macos/codex-chrome-guard.sh"
readonly TEMPLATE="$ROOT/macos/com.openai.codex-chrome-guard.plist.template"

[[ "$(/usr/bin/uname -s)" == "Darwin" ]] || { print "static tests require macOS"; exit 1; }
/bin/zsh -n "$GUARD"
/bin/zsh -n "$ROOT/macos/install.sh"
/bin/zsh -n "$ROOT/macos/uninstall.sh"
/bin/zsh -n "$ROOT/macos/diagnose.sh"
/usr/bin/plutil -lint "$TEMPLATE" >/dev/null

/usr/bin/grep -q '__USER_HOME__' "$TEMPLATE"
/usr/bin/grep -q '__SCRIPT_PATH__' "$TEMPLATE"

if /usr/bin/grep -R -n -E '(/Users/[^/[:space:]]+|gho_[A-Za-z0-9_]+|sk-[A-Za-z0-9]|client_secret|BEGIN (RSA|OPENSSH|EC) PRIVATE KEY)' \
  "$ROOT" --exclude-dir=.git --exclude='test-static.sh' >/dev/null 2>&1; then
  print -u2 -- "possível caminho privado ou segredo encontrado"
  exit 1
fi

print "static tests: OK"
