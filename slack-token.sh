#!/bin/sh
# The Glance widget's Slack token, kept in the login Keychain. It is typed at
# a hidden prompt (never on the command line, so not in shell history or ps),
# and never printed or written to a file.
#
#   slack-token.sh set     store or replace the token (prompts twice, hidden)
#   slack-token.sh check   test it against Slack and list its scopes
#   slack-token.sh clear   remove it
#
# The Keychain service name is `slack-keychain` in ~/.config/widgets/glance.conf
# (slack-glance by default).
set -eu

dir=$(cd "$(dirname "$0")" && pwd)
service=$(sed -n 's/^[[:space:]]*slack-keychain:[[:space:]]*\([^#[:space:]]*\).*/\1/p' \
    "$HOME/.config/widgets/glance.conf" 2>/dev/null | head -1)
service=${service:-slack-glance}

case "${1:-}" in
set)
    # -w last, with no value: security prompts for it.
    security add-generic-password -U -s "$service" -a "$USER" \
        -l "Slack user token (quickshell glance)" -w
    echo "Stored under Keychain service '$service'."
    /usr/bin/python3 "$dir/slack-unreads.py" --check
    ;;
check)
    /usr/bin/python3 "$dir/slack-unreads.py" --check
    ;;
clear)
    security delete-generic-password -s "$service" -a "$USER" >/dev/null
    rm -f "$HOME/.cache/quickshell-glance-slack.json"
    echo "Removed."
    ;;
*)
    sed -n '2,13s/^# \{0,1\}//p' "$0"
    exit 1
    ;;
esac
