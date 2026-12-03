#!/bin/bash
# Installs the mouse buttons into Hammerspoon. Safe to run again: it replaces its own lines.
#   ./install.sh                         wheel click = Claude Code session, rear thumb = Return
#   ./install.sh --talk-key f18          also: front thumb holds F18 (push-to-talk for dictation)
#   ./install.sh --help                  every option
set -euo pipefail

CLAUDE=3 ENTER=4 TALK=5 TALK_KEY="" FOLDER="~" REMOTE=false RESTART=1 SKIP=()
HERE="$(cd "$(dirname "$0")" && pwd)"
HS_DIR="$HOME/.hammerspoon"
DEST="$HS_DIR/mouse-buttons"
INIT="$HS_DIR/init.lua"
LOG="$HOME/Library/Logs/mouse-buttons.log"
BEGIN="-- >>> claude-mouse-buttons (written by install.sh; run it again to change these lines)"
END="-- <<< claude-mouse-buttons"

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

  --claude N        button that opens a Claude Code session (default 3, the wheel click; 0 = off)
  --enter N         button that presses Return (default 4, the rear thumb button; 0 = off)
  --talk-key KEY    turn on the talk button: it holds KEY while you hold it (for example f18)
  --talk N          which button is the talk button (default 5, the front thumb button)
  --folder DIR      folder the Claude Code session opens in (default ~)
  --remote          start sessions with Remote Control on (claude --remote-control)
  --skip BUNDLE_ID  an app that keeps its mouse buttons, such as a game (can be repeated)
  --no-restart      don't restart Hammerspoon at the end

Buttons are counted from 1: 1 left, 2 right, 3 wheel click, 4 and 5 the thumb buttons.
EOF
}

die() { echo "install.sh: $*" >&2; exit 1; }
need() { [ $# -ge 2 ] || die "$1 needs a value"; }
button() { # name value
  case "$2" in ''|*[!0-9]*) die "$1 must be a button number (0 = off)";; esac
  [ "$2" -eq 0 ] || { [ "$2" -ge 3 ] && [ "$2" -le 32 ]; } || die "$1 must be 0 or 3 to 32 (1 and 2 are left and right click)"
}

while [ $# -gt 0 ]; do
  case "$1" in
    --claude) need "$@"; CLAUDE="$2"; shift 2;;
    --enter) need "$@"; ENTER="$2"; shift 2;;
    --talk) need "$@"; TALK="$2"; shift 2;;
    --talk-key) need "$@"; TALK_KEY="$(printf '%s' "$2" | tr '[:upper:]' '[:lower:]')"; shift 2;;
    --folder) need "$@"; FOLDER="$2"; shift 2;;
    --remote) REMOTE=true; shift;;
    --skip) need "$@"; SKIP+=("$2"); shift 2;;
    --no-restart) RESTART=0; shift;;
    -h|--help) usage; exit 0;;
    *) usage >&2; die "unknown option: $1";;
  esac
done

button --claude "$CLAUDE"; button --enter "$ENTER"; button --talk "$TALK"
case "$TALK_KEY" in
  *[!a-z0-9]*) die "--talk-key must be a key name such as f18";;
  cmd|rightcmd|alt|rightalt|ctrl|rightctrl|shift|rightshift|fn|capslock)
    die "--talk-key can't be a modifier key ($TALK_KEY); use a spare key such as f18";;
esac
case "$FOLDER" in *'"'*|*'\'*|*$'\n'*) die "--folder can't contain quotes, backslashes or line breaks";; esac
for id in ${SKIP[@]+"${SKIP[@]}"}; do
  case "$id" in ''|*[!A-Za-z0-9.-]*) die "--skip takes a bundle id such as com.example.game";; esac
done
if [ "$CLAUDE" -eq 0 ] && [ "$ENTER" -eq 0 ] && { [ -z "$TALK_KEY" ] || [ "$TALK" -eq 0 ]; }; then
  die "every button is off; to remove the buttons run ./uninstall.sh"
fi

[ "$(uname)" = "Darwin" ] || die "this is for macOS"
HS_APP=""
for app in "/Applications/Hammerspoon.app" "$HOME/Applications/Hammerspoon.app"; do
  [ -d "$app" ] && { HS_APP="$app"; break; }
done
if [ -z "$HS_APP" ]; then
  echo "Hammerspoon isn't installed. Get it first, then run this again:"
  echo "  brew install --cask hammerspoon      (or download it from https://www.hammerspoon.org)"
  exit 1
fi

# Lines from another copy of this module (set up by hand) would give every press two jobs.
if [ -f "$INIT" ] && awk -v b="$BEGIN" -v e="$END" '
    $0 == b { inside = 1; next } $0 == e { inside = 0; next }
    !inside && /mouse_buttons\.lua/ && !/^[[:space:]]*--/ { found = 1 }
    END { exit found ? 0 : 1 }' "$INIT"; then
  die "$INIT already loads a mouse_buttons.lua of its own. Remove those lines first, then run this again."
fi

mkdir -p "$DEST"
cp "$HERE/mouse_buttons.lua" "$DEST/mouse_buttons.lua"
cp "$HERE/tools/which-button.lua" "$DEST/which-button.lua"

if [ -f "$INIT" ]; then
  backup="$INIT.before-mouse-buttons-$(date +%Y-%m-%d)"
  [ -e "$backup" ] || cp "$INIT" "$backup"
  awk -v b="$BEGIN" -v e="$END" '$0 == b { inside = 1; next } $0 == e { inside = 0; next } !inside' "$INIT" > "$INIT.tmp"
  # Drop blank lines left at the end by earlier runs.
  awk '{ lines[NR] = $0 } END { n = NR; while (n > 0 && lines[n] == "") n--; for (i = 1; i <= n; i++) print lines[i] }' "$INIT.tmp" > "$INIT"
  rm -f "$INIT.tmp"
else
  : > "$INIT"
fi

skip_lua=""
for id in ${SKIP[@]+"${SKIP[@]}"}; do skip_lua="$skip_lua\"$id\", "; done
{
  [ -s "$INIT" ] && echo
  echo "$BEGIN"
  echo 'MouseButtons = dofile(os.getenv("HOME") .. "/.hammerspoon/mouse-buttons/mouse_buttons.lua").start({'
  [ "$CLAUDE" -eq 0 ] || echo "  claudeButton = $CLAUDE,"
  [ "$ENTER" -eq 0 ] || echo "  enterButton = $ENTER,"
  if [ -n "$TALK_KEY" ] && [ "$TALK" -ne 0 ]; then echo "  talkButton = $TALK, talkKey = \"$TALK_KEY\","; fi
  echo "  folder = \"$FOLDER\", remote = $REMOTE,"
  echo "  skip = { ${skip_lua}},"
  echo "})"
  echo "$END"
} >> "$INIT"

echo "Installed into $DEST and $INIT:"
[ "$CLAUDE" -eq 0 ] || echo "  button $CLAUDE  opens a Claude Code session in $FOLDER$([ "$REMOTE" = true ] && echo ' (Remote Control on)')"
[ "$ENTER" -eq 0 ] || echo "  button $ENTER  presses Return"
if [ -n "$TALK_KEY" ] && [ "$TALK" -ne 0 ]; then
  echo "  button $TALK  holds $TALK_KEY (set $TALK_KEY as the push-to-talk key in your dictation app)"
fi

if [ "$RESTART" -eq 0 ]; then
  echo "Restart Hammerspoon (or choose Reload Config in its menu) to switch the buttons on."
  exit 0
fi

started="$(date '+%Y-%m-%d %H:%M:%S')"
pkill -f "^$HS_APP/Contents/MacOS/Hammerspoon" 2>/dev/null && sleep 1 || true
open -g "$HS_APP"
echo "Starting Hammerspoon..."
state=""
for _ in $(seq 1 20); do
  sleep 1
  [ -f "$LOG" ] || continue
  recent="$(awk -v s="$started" '($1 " " $2) >= s' "$LOG")"
  case "$recent" in
    *"mouse button "*) state=on; break;;
    *"waiting for Accessibility"*) state=waiting;;
  esac
done
case "$state" in
  on) echo "The buttons are on. Try them.";;
  waiting)
    echo "One step left: let Hammerspoon control the computer."
    echo "  System Settings > Privacy & Security > Accessibility > switch Hammerspoon on."
    echo "The buttons start by themselves a few seconds after that."
    open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility" 2>/dev/null || true;;
  *) echo "Hammerspoon hasn't reported yet. If the buttons don't work, look at $LOG and the README's Troubleshooting.";;
esac
