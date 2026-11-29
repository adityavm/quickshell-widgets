#!/bin/sh
# Named mode, a number pressed: switch to the app that number was given (see
# NamedNumbers.qml, which writes ~/.cache/quickshell-named-numbers), then leave
# named mode. A number nobody holds does nothing and stays in the mode.
file="$HOME/.cache/quickshell-named-numbers"
app=$(awk -F'\t' -v n="$1" '$1 == n { print $2; exit }' "$file" 2>/dev/null)
[ -n "$app" ] || exit 0
open -a "$app"
/opt/homebrew/bin/skhd -k escape
