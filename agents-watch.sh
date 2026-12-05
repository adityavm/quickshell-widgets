#!/bin/bash
# Rex's side of AgentState.qml. Agents (pi, claude, ...) report what they are
# doing to Rex with the Program Status protocol (OSC 7501); Rex keeps the last
# report per pane and announces changes in each session's event stream.
#
#   agents-watch.sh            the sessions there are now, one per line as
#                              {"k":"session","s":SESSION}, then the server's
#                              events (sessions coming and going)
#   agents-watch.sh SESSION    that session's panes as they are now, as
#                              {"k":"status",...} and {"k":"fg",...} lines
#                              (see AgentState.handle), then its events
#
# Either way the script ends by becoming `rex events` itself (exec), so the
# process the shell starts and stops is the stream: no pipeline, subshell or
# child to outlive it. Events are passed on as Rex sends them, one JSON object
# a line; AgentState picks out the few it needs. Nothing is polled.

REX="${REX:-$HOME/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex}"
# Homebrew's jq if there is one, else the one macOS ships.
JQ=$(command -v /opt/homebrew/bin/jq /usr/bin/jq | head -1)
[ -x "$REX" ] && [ -x "$JQ" ] || exit 1
# quickshell points XDG_RUNTIME_DIR at its own directory, where Rex would then
# look for its socket; without it Rex finds its usual one.
unset XDG_RUNTIME_DIR
# Never start a Rex server just to watch it.
rex() { "$REX" --autostart=false "$@"; }

if [ -z "$1" ]; then
    # A shell that was SIGKILLed (or crashed) could not stop its streams;
    # they live on under launchd, until their next write fails. They are the
    # only `rex --autostart=false events` there.
    pkill -P 1 -f -- '--autostart=false events' 2>/dev/null
    rex api call session.list | "$JQ" -c '.sessions[]? | {k: "session", s: .session_id}' || exit 1
    exec "$REX" --autostart=false events --json
fi

sid=$1
for b in $(rex api call -s "$sid" session.list_blocks | "$JQ" -r '.blocks[]? | select(.creator_name == "com.superlogical.terminal") | .block_id'); do
    status=$(rex api call -s "$sid" block.method "$("$JQ" -nc --arg b "$b" '{block_id: $b, method: "program_status"}')" 2>/dev/null) || continue
    process=$(rex api call -s "$sid" block.method "$("$JQ" -nc --arg b "$b" '{block_id: $b, method: "process"}')" 2>/dev/null)
    "$JQ" -nc --arg s "$sid" --arg b "$b" --argjson st "$status" --argjson pr "${process:-null}" '
        ($st.records // [] | map(select((.id // "") == "")) | first) as $r
        | if $r then {k: "status", s: $s, b: $b, state: $r.state, app: ($r.effective_app // $r.app // ""), owner: ($r.owner.pid // 0)} else empty end,
          {k: "fg", b: $b, pid: ($pr.foreground.pid // 0)}'
done
exec "$REX" --autostart=false events -s "$sid" --json
