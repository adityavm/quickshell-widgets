#!/bin/bash
# Keeps this checkout up to date with GitHub. Run by a LaunchAgent every 6
# hours (and at login); `./update.sh --install` sets that up, `--uninstall`
# takes it down. QML hot-reloads, so a pull is enough, except for a changed
# compiled shader (.qsb), which needs the shell restarted (README, "Shaders").
#
# It only fast-forwards `main`, and leaves the checkout alone while it is on
# another branch, has uncommitted changes, or has commits not yet pushed.
# Uncommitted changes in the way of an update raise a sticky notification in
# the shell (Notify), so the checkout does not silently fall behind.
# Fetches over HTTPS (the repo is public), so it needs no SSH key.
set -u

repo="$(cd "$(dirname "$0")" && pwd)"
url="https://github.com/adityavm/quickshell-widgets.git"
label="com.user.quickshell-widgets-update"
plist="$HOME/Library/LaunchAgents/$label.plist"
shell_label="com.user.quickshell-desk"
every=21600 # seconds: 6 hours

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*"; }

# A sticky card in the shell's notification stack. A login agent's PATH has
# no qs, so look in the usual places too.
notify() {
    local qs
    qs="$(command -v qs || true)"
    [ -z "$qs" ] && [ -x "$HOME/.local/bin/qs" ] && qs="$HOME/.local/bin/qs"
    [ -z "$qs" ] && [ -x "$HOME/dev/quickshell-macos/bin/qs" ] && qs="$HOME/dev/quickshell-macos/bin/qs"
    if [ -z "$qs" ]; then
        log "no qs to notify with"
        return
    fi
    "$qs" ipc -c desk call notify sticky "$1" "$2" >/dev/null 2>&1 || log "notify failed (shell not running?)"
}

case "${1:-}" in
--install)
    mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
    cat >"$plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>$label</string>
	<!-- Written by $repo/update.sh --install. -->
	<key>ProgramArguments</key>
	<array>
		<string>$repo/update.sh</string>
	</array>
	<key>RunAtLoad</key>
	<true/>
	<key>StartInterval</key>
	<integer>$every</integer>
	<key>ProcessType</key>
	<string>Background</string>
	<key>LimitLoadToSessionType</key>
	<string>Aqua</string>
	<key>StandardOutPath</key>
	<string>$HOME/Library/Logs/quickshell-widgets-update.log</string>
	<key>StandardErrorPath</key>
	<string>$HOME/Library/Logs/quickshell-widgets-update.log</string>
</dict>
</plist>
EOF
    launchctl bootout "gui/$(id -u)/$label" 2>/dev/null
    launchctl bootstrap "gui/$(id -u)" "$plist" && echo "installed $plist"
    exit
    ;;
--uninstall)
    launchctl bootout "gui/$(id -u)/$label" 2>/dev/null
    rm -f "$plist" && echo "removed $plist"
    exit
    ;;
esac

cd "$repo" || exit 1

branch="$(git symbolic-ref --short -q HEAD)"
if [ "$branch" != "main" ]; then
    log "skip: on ${branch:-a detached HEAD}, not main"
    exit 0
fi
if ! git fetch -q "$url" "+refs/heads/main:refs/remotes/origin/main"; then
    log "fetch failed"
    exit 1
fi

ahead="$(git rev-list --count origin/main..HEAD)"
behind="$(git rev-list --count HEAD..origin/main)"
if [ "$ahead" -gt 0 ]; then
    log "skip: $ahead local commit(s) not pushed"
    exit 0
fi
if [ "$behind" -eq 0 ]; then
    log "up to date"
    exit 0
fi
# Checked only once there is something to pull, so editing away does not
# raise a card every 6 hours.
if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
    log "skip: uncommitted changes, $behind commit(s) waiting"
    notify "Widgets not updated" "$behind new commit(s) on GitHub, but $repo has uncommitted changes. Commit or stash them; it retries every 6 hours."
    exit 0
fi

old="$(git rev-parse HEAD)"
if ! git merge -q --ff-only origin/main; then
    log "fast-forward failed"
    exit 1
fi
log "updated $(git rev-parse --short "$old")..$(git rev-parse --short HEAD) ($behind commit(s))"

if git diff --name-only "$old" HEAD | grep -q '\.qsb$'; then
    log "shaders changed: restarting the shell"
    launchctl kickstart -k "gui/$(id -u)/$shell_label"
fi
