#!/usr/bin/env bash
# Merge managed prefs into existing Zen user.js files.
# Does nothing unless Zen is installed AND a profile already has a user.js.
# Idempotent: updates the value if the pref exists, appends if missing,
# leaves every other line untouched.
set -euo pipefail

PREFS=(
  'widget.use-xdg-desktop-portal.file-picker|1'
)

if ! command -v zen-browser >/dev/null 2>&1 && [ ! -x /opt/zen-browser-bin/zen-bin ]; then
  exit 0
fi

shopt -s nullglob
for userjs in "$HOME"/.config/zen/*/user.js "$HOME"/.zen/*/user.js; do
  [ -f "$userjs" ] || continue
  for entry in "${PREFS[@]}"; do
    name="${entry%%|*}"
    value="${entry#*|}"
    line="user_pref(\"$name\", $value);"
    if grep -qxF "$line" "$userjs"; then
      continue
    elif grep -qF "user_pref(\"$name\"," "$userjs"; then
      tmp="$(mktemp)"
      awk -v n="user_pref(\"$name\"," -v l="$line" \
        'index($0, n) == 1 { print l; next } { print }' "$userjs" > "$tmp"
      cat "$tmp" > "$userjs" && rm -f "$tmp"
      echo "zen: updated $name in $userjs"
    else
      [ -s "$userjs" ] && [ -n "$(tail -c1 "$userjs")" ] && echo >> "$userjs"
      echo "$line" >> "$userjs"
      echo "zen: added $name to $userjs"
    fi
  done
done
