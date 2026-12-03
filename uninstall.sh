#!/bin/bash
# Removes the mouse buttons from Hammerspoon: its lines in init.lua and its folder. The buttons
# go back to what they did before (Back and Forward in a browser, wheel click on links).
#   ./uninstall.sh [--no-restart]
set -euo pipefail

HS_DIR="$HOME/.hammerspoon"
DEST="$HS_DIR/mouse-buttons"
INIT="$HS_DIR/init.lua"
BEGIN="-- >>> claude-mouse-buttons (written by install.sh; run it again to change these lines)"
END="-- <<< claude-mouse-buttons"

if [ -f "$INIT" ]; then
  awk -v b="$BEGIN" -v e="$END" '$0 == b { inside = 1; next } $0 == e { inside = 0; next } !inside' "$INIT" > "$INIT.tmp"
  awk '{ lines[NR] = $0 } END { n = NR; while (n > 0 && lines[n] == "") n--; for (i = 1; i <= n; i++) print lines[i] }' "$INIT.tmp" > "$INIT"
  rm -f "$INIT.tmp"
fi
# Only the files install.sh put there, then the folder if nothing else is in it.
rm -f "$DEST/mouse_buttons.lua" "$DEST/which-button.lua" "$DEST/run/new-claude-session.command"
rmdir "$DEST/run" "$DEST" 2>/dev/null || true
echo "Removed the mouse buttons from $INIT."

[ "${1:-}" = "--no-restart" ] && { echo "Restart Hammerspoon to switch them off."; exit 0; }
for app in "/Applications/Hammerspoon.app" "$HOME/Applications/Hammerspoon.app"; do
  if [ -d "$app" ] && pkill -f "^$app/Contents/MacOS/Hammerspoon" 2>/dev/null; then
    sleep 1; open -g "$app"; echo "Restarted Hammerspoon."
  fi
done
