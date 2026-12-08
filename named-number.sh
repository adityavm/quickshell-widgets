#!/bin/sh
# Named mode, a number pressed: focus the window holding that number (see
# WindowNumbers.qml, which writes ~/.cache/quickshell-window-numbers), else
# switch to the app given it (NamedNumbers.qml, ~/.cache/quickshell-named-numbers),
# then leave named mode. A number nobody holds does nothing and stays in the mode.
cache="$HOME/.cache"
window=$(awk -F'\t' -v n="$1" '$1 == n { print $2; exit }' "$cache/quickshell-window-numbers" 2>/dev/null)
if [ -n "$window" ]; then
  /opt/homebrew/bin/omniwmctl window focus "$window"
else
  app=$(awk -F'\t' -v n="$1" '$1 == n { print $2; exit }' "$cache/quickshell-named-numbers" 2>/dev/null)
  [ -n "$app" ] || exit 0
  open -a "$app"
fi
/opt/homebrew/bin/skhd -k escape
