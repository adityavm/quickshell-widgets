#!/bin/sh
# Moveworkspace mode, a number pressed: send the focused workspace to that
# display (see DisplayNumbers.qml, which writes ~/.cache/quickshell-display-numbers
# with the adjacent-monitor steps to get there), then leave the mode. A number
# no display holds does nothing and stays in the mode.
line=$(awk -F'\t' -v n="$1" '$1 == n { print; exit }' "$HOME/.cache/quickshell-display-numbers" 2>/dev/null)
[ -n "$line" ] || exit 0
workspace=$(printf '%s\n' "$line" | cut -f2)
steps=$(printf '%s\n' "$line" | cut -f3)
for dir in $steps; do
  if ! out=$(/opt/homebrew/bin/omniwmctl workspace move-to-monitor "$workspace" "$dir" --force 2>&1); then
    $HOME/.local/bin/qs ipc -c desk call notify error "Move workspace" "$out" >/dev/null 2>&1
    break
  fi
done
/opt/homebrew/bin/skhd -k escape
