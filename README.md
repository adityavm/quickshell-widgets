# quickshell-widgets

Desktop widgets for macOS, written for
[quickshell-macos](https://github.com/adityavm/quickshell-macos) — a macOS port
of [Quickshell](https://quickshell.outfoxxed.me). They started as ports of a set
of [Übersicht](https://github.com/felixhageloh/uebersicht) widgets and are laid
out the same way: against the screen's full frame, at desktop level, click-through.

| Widget | What it shows |
|---|---|
| `Workspaces` | The OmniWM workspaces on this display, as serif numbers: the one showing underlined in rose with brighter text, the rest muted, each with a dot per app on it. Click a number to switch to it |
| `DateTime` | Local day, date and time, plus a second time zone's time |
| `Battery` | A five-pip battery meter that glows while charging, its head pip red below 10%; hidden on a machine without a battery |
| `Mode` | The [skhd](https://github.com/asmvik/skhd) mode's icon in a small tile left of the notch, in any mode but the default |
| `WorkspaceOverlay` | In move mode, each display's workspaces in its middle: the active one large and bright, the rest small and muted, above every window and widget. Fades out on leaving the mode |
| `DisplayOverlay` | In moveworkspace mode, each display's number (left to right, then top to bottom) in its middle, on the move overlay's reversed panel; the focused display's muted. The focused workspace lights up in rose in that display's `Workspaces`. Press a number to send the workspace there (see below) |
| `Planets` | In named mode, on an empty desk: every app with windows open, as dithered planets (bigger with more windows) on slowly drifting dotted orbits. Key and window count beside each; hover outlines one in a dithered rose ring, click switches to it. Apps with no key of their own get a temporary number, 1 to 9, to press (see below) |
| `LockScreen` | While the Mac is locked, below the lock screen's clock, on the primary display only (the one with the menu bar and the clock): two small dark circles side by side, each with a pixel icon on its outline at the top-left and a large figure in the middle. One is the agents, a count per group in the group's colour as in the menu bar. The other is the minutes to the next meeting, or left in this one (rose when it's soon or now), and a muted 0 when no meetings are left. Dark with light figures in both appearances, with no names or subjects. Notifications hide while locked and show after unlocking. `preview: true` shows it unlocked, for layout; `topFraction` moves it |
| `WindowBadges` | In named mode: a number, 1 to 9, in a small badge (in the other appearance's colours: dark in light mode, light in dark) straddling the top edge at the top right of every window showing on any display (at the top left when the window runs off the right of every display, as a Niri column scrolled past the edge does) (displays left to right, then windows left to right, top to bottom). Press the number to focus that window |
| `Glance` | On `touch ~/.cache/quickshell-glance/toggle` (skhd: hyper - space; again to close) or `qs ipc -c desk call glance toggle`: a black panel grows out of the notch, with a small bounce as it lands, on the focused display (out of the top edge where there is none) with a big clock, the next meeting and the time to it (and the one in progress, with time left), unread Slack conversations (DMs first, see below), and every running `tt` block with its note and elapsed time. Click it to close; it closes on locking |
| `EmptyDesk` | On a workspace with no windows: its number, large and dithered, with a caption, over dunes of dots that scatter like sand under the pointer |
| `NotchMeeting` | On a notched display, while a meeting starts within 15 minutes (and you're not in one): a black wing grown out of the notch's left side with an orange calendar glyph and the minutes to it. The `Meetings` badge leaves the menu bar meanwhile, and the left stack moves out to make room. Other displays keep the badge. `preview: true` shows it at any time, for layout |

Widgets sit in two stacks near the top-centre of the screen, growing outwards
from the middle: `Workspaces` in a `LeftStack` (right-aligned, growing
leftwards; `clickable`, so the numbers take clicks), `DateTime` and `Battery`
in a `RightStack` (left-aligned, growing rightwards). On the built-in display
the stacks sit either side of the notch; on other displays they meet at the
centre line. The first widget listed in each stack sits innermost. A stack
closes up when one of its widgets hides. Everything appears on every display.

## Requirements

- [quickshell-macos](https://github.com/adityavm/quickshell-macos) built from
  its `master`. The widgets use its `Quickshell.Cocoa` module, including
  `Cursor`, which upstream Quickshell does not have.
- [OmniWM](https://github.com/OmniNull/OmniWM) with `omniwmctl` at
  `/opt/homebrew/bin/omniwmctl`, for `Workspaces`, `WorkspaceOverlay` and
  `EmptyDesk`.
- skhd writing its mode to `~/.skhd_mode`, for `Mode` and `WorkspaceOverlay`
  (see below).
- Fonts, set in `Theme.qml`: Baskerville (serif: the numbers, the workspaces,
  times and the empty desk's numeral), Commit Mono Nerd Font (mono, falling
  back to CommitMono Nerd Font, Commit Mono, CommitMono: the captions and the
  planets' labels) and the system font (sans: the rest).

## Install

```sh
git clone git@github.com:adityavm/quickshell-widgets.git ~/dev/quickshell-widgets
mkdir -p ~/.config/quickshell
ln -s ~/dev/quickshell-widgets ~/.config/quickshell/desk
~/dev/quickshell-widgets/update.sh --install
qs -c desk
```

The config's name is the link's name (`desk`). QML edits hot-reload while it
runs. To start it at login, see the LaunchAgent in quickshell-macos's README
(step 5, with `QS_CONFIG=desk`).

`update.sh --install` adds a LaunchAgent (`com.user.quickshell-widgets-update`)
that keeps the checkout up to date: at login and every 6 hours it
fast-forwards `main` from GitHub (over HTTPS, no SSH key needed), and the
shell hot-reloads the QML. A changed shader restarts the shell. It leaves the
checkout alone while it is on another branch or has commits not yet pushed;
if uncommitted changes are in the way of an update it says so in a sticky
notification. It logs to `~/Library/Logs/quickshell-widgets-update.log`;
`update.sh --uninstall` removes it.

## Configuration

Everything is set in `shell.qml`:

- `LeftStack` / `RightStack { top; lift; spacing; notchHalfGap; plainHalfGap;
  notchInsetThreshold }` — distance from the top of the full frame, how far
  the widgets sit above the strip's centre line (`lift`, in points), the gap
  between widgets (a widget can widen its own with `Layout.leftMargin` /
  `Layout.rightMargin`), and how far off the horizontal centre the inner edge
  sits on a notched display (`notchHalfGap`, default 120pt, clears the notch
  strip) versus a plain display (`plainHalfGap`, default 40pt, a visual gap
  between the two stacks). `notchInsetThreshold` (default 30pt) picks which
  of the two a given display gets. Both are `TopStack` with `side` set.
- `focusStyle` — the focus ring: `"techno"` (`TechnoRing`: + marks at the
  focused window's corners over a hatched quad, stacked directly under the
  focused window so anything above it covers it; needs quickshell-macos's
  `PanelWindow.belowWindow`) or `"dots"` (`FocusRing`: the dithered ring of
  light). Only the chosen one is loaded.
- `Workspaces { fontSize; spacing; fontFamily }` — the numbers' size, gap and
  font (the theme's serif by default).
- `Battery { lowBelow }` — the percentage below which the head pip turns red.
- `WorkspaceOverlay { modes; selectedSize; otherSize; spacing; backdrop;
  backdropOpacity; fadeIn; fadeOut }` — the skhd modes it shows in, the
  numbers' sizes, and its panel.
- `DateTime { offset }` — the second zone, as `[hours, minutes]` from local
  time, both with the same sign.
- `Agents { fontSize }` — the coding agents running in Rex (`AgentState.apps`,
  pi and claude by default), as a pixel robot and a count per group: love
  for waiting on you (blocked or errored), gold for working, green for a
  turn that just ended (held 2 s, then faded to muted over 3 s), muted for
  running but idle. Hidden while none run. Agents report their state to Rex
  themselves (OSC 7501); `AgentState` follows Rex's event streams, running
  `rex` itself, as device-level allowlisting can stop it when a script
  starts it.
- `EmptyDesk { fontFamily; scale; sand; sandHeight; … }` — the numeral's font
  and size, and the sand's extent, pitch, dot size and reach.

### Slack in the glance

`Glance` lists unread Slack DMs and group DMs (people and apps; channels are
left to the Slack app) through the Web API, with a user token (`xoxp-…`) from
a Slack app with the user scopes `im:read`, `mpim:read`, `users:read` (and
`im:history`, `mpim:history`, used where `conversations.info` gives no unread
count). The token lives
in the login Keychain, never in a file. Without one, or with everything read,
the glance has no Slack section:

```sh
~/.config/quickshell/desk/slack-token.sh set     # hidden prompt; then checks it and lists its scopes
~/.config/quickshell/desk/slack-token.sh check
~/.config/quickshell/desk/slack-token.sh clear
```

`slack-unreads.py` reads it with `/usr/bin/security` and uses it only in its
own process (not in arguments, logs or the cache). Options are in
`~/.config/widgets/glance.conf`:

```yaml
slack-keychain: slack-glance   # the Keychain service the token is under
slack-max: 6                   # conversations to list
slack-ignore: random, social   # left out, without the #
slack-badge: on                # go by the Slack app's Dock badge (off: sweep on a timer)
```

Slack has no single "what is unread" call for a user token, so each DM is
asked for on its own. To keep that rare, each run (on opening the glance, then
every minute while it shows) first reads the Slack app's Dock badge (DMs and
mentions) with `lsappinfo`, which is local and free:

- no badge: everything counts as read, no API calls;
- the same badge as last run: nothing new, no API calls;
- a lower badge: the DMs shown as unread are re-checked, so a read one clears;
- a higher badge: those, then the other DMs, most recently active first, up to
  40 calls a run, until the unreads found add up to the badge ("checked n/m"
  shows meanwhile). A mention in a channel also raises the badge, and then the
  sweep runs through every DM once (about 180 calls over 5 runs) finding nothing.

With Slack not running, or `slack-badge: off`, it sweeps the least recently
checked DMs, 40 a run. Results are cached in
`~/.cache/quickshell-glance-slack.json`. Closed DMs
(which keep a stale count), your own messages, joins, leaves and huddle
notices aren't counted. Unread thread replies are not shown: Slack's public API has no
call for them (they don't count towards a conversation's unreads). A bot token
(`xoxb-…`) is refused, since it sees only the bot's own conversations.

The theme (Rosé Pine, or Gruvbox) follows the macOS appearance and is chosen
in `~/.config/widgets/theme.conf`:

```yaml
theme: rosepine   # or gruvbox
```

### skhd modes

`Mode` and `WorkspaceOverlay` read the active mode from `~/.skhd_mode` and the mode names
from `~/.skhdrc`. Each mode declaration should write its own code to the file:

```
:: default : echo "•" > ~/.skhd_mode
:: move    : echo "m" > ~/.skhd_mode
```

The file is watched with kqueue, so a mode change shows within a few
milliseconds.

`Glance` opens and closes the same way, from a file skhd touches; it starts
drawing about 20 to 40 ms after the key, where `qs ipc` takes 150 to 200 ms
just to start and connect:

```
default < hyper - space : touch ~/.cache/quickshell-glance/toggle
```

### Numbers in named mode

Every window showing on any display gets a number first (`WindowNumbers.qml`,
drawn by `WindowBadges`), written to `~/.cache/quickshell-window-numbers`.
Open apps with no `named < <key> : open …` binding get the numbers after those, up to 9, while
named mode lasts (`NamedNumbers.qml`): taken when the mode is entered, or when
the app opens during it, and given up when the mode is left, which switching to
an app (by key, number or click) does. The numbers are written to
`~/.cache/quickshell-named-numbers`, and skhd runs `named-number.sh` for the
digit, which focuses the window holding it, else switches to the app:

```
named < 1 : ~/.config/quickshell/desk/named-number.sh 1
…
named < 9 : ~/.config/quickshell/desk/named-number.sh 9
```

### Moving a workspace to a display

In moveworkspace mode (skhd: hyper - w) every display gets a number, 1 to 9,
left to right then top to bottom (`DisplayNumbers.qml`, drawn by
`DisplayOverlay`). OmniWM only moves a workspace to an adjacent monitor, so
each number is written to `~/.cache/quickshell-display-numbers` with the
focused workspace's name and the steps (`left`, `right`, `up`, `down`) from the
focused display to it: on OmniWM's custom routing grid (`[routing]` in
`~/.config/omniwm/settings.toml`) when one matches the connected displays,
since OmniWM finds neighbours there rather than on macOS's layout; else on the
displays' frames. Each digit's skhd binding reads
its line and runs `omniwmctl workspace move-to-monitor <workspace> <step> --force`
for each step, then leaves the mode. The binding is inline in `~/.skhdrc`, not a
script, so it survives any device-level allowlisting that blocks `omniwmctl`
launched from a script.

### Asking OmniWM from elsewhere

Device-level allowlisting can also stop `omniwmctl` started by other
programs, such as pi's `qs-notify` extension
(`~/.pi/agent/extensions/qs-notify.ts`), while letting the shell run it. So
`OmniWM.qml` runs window queries for them:

```sh
qs -c desk ipc call omniwm windows focused|window:<id>|bundle:<bundle id> /abs/out.json
```

runs `omniwmctl query windows … --fields id,pid,app,title --format json` and
writes its output to the file in one go; the caller waits for the file to
appear and deletes it. An unknown selector writes nothing.

## Shaders

The dithered numeral (`Dither.frag`), the sand (`Sand.frag`) and the
workspaces' dotted underline (`Dots.frag`) are fragment shaders in `shaders/`. The
`.qsb` files are compiled from the `.frag` sources with Qt's `qsb`; after
editing one, rebuild it and restart the shell (hot reload does not pick up a
changed `.qsb` reliably):

```sh
for s in Dither Sand Dots Focus; do qsb --glsl 150 --msl 12 -o shaders/$s.frag.qsb shaders/$s.frag; done
launchctl kickstart -k gui/$(id -u)/com.user.quickshell-desk
```

## Performance

Every widget is performance checked when it is added or changed (see
`AGENTS.md`), and its row here updated. Numbers are the shell's own process,
from `top -l 2 -s 12 -pid <pid> -stats cpu,mem` (the second sample, a 12 s
average), on one 1512 × 982 display, with the widget in `shell.qml` and then
taken out. "Cost" is the difference.

| Widget | State measured | CPU cost | Memory cost | Runs all the time | Measured |
|---|---|---|---|---|---|
| `FocusRing` | A window focused, default mode, nothing moving | ≈ +1.0 to +1.4% (3.1% without, 4.1 to 4.5% with) | ≈ +100 to +130 MB (68 MB without, 167 to 199 MB with); not reduced, it is mostly the full-screen windows | A 120 ms shimmer tick, a 400 ms `omniwmctl query` of the focused window, a full-screen window per display | 2026-11-29 |
| `FocusRing` | After raising the static ring surface from `Background` to `Top` so the ring sits under the focused window but above other windows it overlaps; a window focused, default mode, nothing moving | within noise (4.6% without, 4.4 to 4.5% with) | +≈ 86 MB (366 MB without, 452 MB with); same structure as the Background row, one display here | no change: same shader, same surface, same 120 ms tick | 2026-12-01 |
| `FocusRing` | Fixed 1.68 pt dots on every display (the SAMSUNG, 3008 pt wide, got 3.3 pt dots before), ring 3 to 4 dots (about 5 pt); two displays (built-in and 3008 × 1692), a window focused, nothing moving | shell 5.5% with, 5.3% before (+0.2%) | shell 623 MB with, 582 MB before (+≈40 MB: the wider display has about 1800 columns, not 900) | as the first row | 2026-11-29 |
| `FocusRing` | Focus moved every second, so the dots are always in flight | ≈ 38% total (63% before halving the dots and capping repaints at 30 per second), ≈ 340 MB | | Only while the dots fly (about 1 s per move) | 2026-11-29 |
| `FocusRing` | Backdrop sampling (`wallpaper-luma.sh`) | 0.6 s, once an hour and after a light/dark switch | | No | 2026-11-29 |
| `TechnoRing` (experiment, `FocusRing` off) | A window focused, default mode, at rest (random blinks on); the surfaces stacked under the focused window | within noise (4.1 to 4.8% with, 5.1% without) | ≈ +35 to +45 MB (88 MB without, 120 to 132 MB with): the full-screen surface | A blink timer at a random 0.4 to 2.4 s while a window is focused; a full-screen window per display (released when nothing is focused), restacked under the focused window on each focus change and app activation (one window-server lookup, no polling); a 220 ms grow (hatch fading out) then a 240 ms 1.2% bounce once cut out (hatch up to full, then back) and 180 ms hatch fade-in per focus change | 2026-12-17 |
| `Planets` | Named mode on an empty desk, 3 planets (2 named apps and 1 numbered) | not separable from the shell's 4.4% (4.5% with 2 planets); the default mode, same windows, was 4.0% | ≈ 146 MB (178 MB in the default mode) | A 100 ms clock tick while the planets show | 2026-11-29 |
| `Notifications` | Empty stack, default mode, nothing shown (click-through `PanelWindow` only) | within noise (5.1–6.7% with vs 6.4–8.6% without, over 2 × 30 s samples each) | within noise (≈ 540 MB with vs ≈ 600 MB without) | Nothing: no timers, no polling; one-shot `pgrep` + `cat` on startup for the started/updated banner | 2026-11-30 |
| `Notifications` | Firing 1 banner/sec for 30 s, cards animating in and dismissing | ≈ 11% total (+4–5% over idle baseline, per-banner animation + ListModel churn) | ≈ 625 MB while active, drops back once the stack empties | Only while banners are on screen | 2026-11-30 |
| `WindowBadges` | 3 displays, 3 windows showing; with vs without, default mode and named mode | default: none (nothing runs outside named mode); named: within noise (5.3% with, 4.5% without) | named: ≈ +155 MB (329 MB with, 174 MB without): a full-screen surface per display with a badge; none in the default mode | Nothing outside named mode. In it: one `omniwmctl query windows` on entering, and a few more (150 ms apart, at most 7) after each window, focus or workspace change | 2026-12-09 |
| `Workspaces`, `DateTime`, `Battery`, `Mode`, `WorkspaceOverlay`, `EmptyDesk` | | not measured yet | | | |
| `DisplayOverlay` (+ `DisplayNumbers`, the lit `Workspaces` number) | 2 displays; default mode with vs without, and in moveworkspace mode | within noise (default 8.4% with, 6.3% without; 5.8% in the mode) | within noise (188 MB with, 189 MB without; 193 MB in the mode) | Nothing: no timers or polling, windows hidden outside the mode. In it: the cache file is rewritten when focus or the displays change | 2026-12-30 |
| `Bluetooth` | Default mode, Corne keyboard and AirPods both connected, no animation | within noise (6.1% with vs 5.9% without) | within noise (540 MB with vs 542 MB without) | A 15 s poll of `system_profiler SPBluetoothDataType -json` (~200 ms per run) | 2026-12-01 |
| `Agents` | Default mode, 1 Rex session, 2 pi agents (one working, one idle); re-checked after running `rex` straight from the shell instead of `agents-watch.sh` | within noise (5.7% with; 6.5–6.8% without on 2026-12-05) | within noise in the shell (197 MB with, 194 MB on 2026-12-05); the `rex events` streams are ≈ 37 MB RSS each | Nothing in the shell: no timers or polling. One `rex events` stream for the server and one per Rex session, each blocked until Rex sends an event; a snapshot of every pane when a stream starts (one `rex` call for its blocks, then two per block) | 2026-12-30 |
| `LockScreen` | Locked, the circles showing (1 agent working, no meetings left), vs taken out of `shell.qml` | within noise (0.3–0.6% with, 0.3–0.4% without) | within noise (143–145 MB with, 141 MB without) | Nothing: no window while unlocked, and nothing of its own while locked (no timers, polling or animation). It reads `AgentState` and `MeetingsBackend`, whose 1-minute tick and polls run anyway for the menu-bar widgets | 2026-12-08 |
| `NotchMeeting` | The wing showing (`preview: true`), not showing, and taken out of `shell.qml` | within noise (5.3% showing, 6.1% not showing, 6.3% without) | within noise (129–130 MB with; reloads during the test pushed the without figure up) | Nothing: a 1x1 window unless a meeting is up next, and nothing of its own while it shows (no timers, polling or animation once grown). It reads `MeetingsBackend`'s 1-minute tick | 2026-12-10 |
| `Glance` | Closed, then open (clock ticking each second, 2 tt blocks, 1 meeting), vs taken out of `shell.qml`; built-in display | closed: within noise (4.2 to 4.7% with, 6.8% without, a post-reload sample); open: ≈ +0.5% (4.9% open vs 4.4% closed) | closed: within noise (218 to 237 MB with, 223 MB without); open: ≈ +10 MB | Nothing while closed: no window, the seconds clock off, no polling; a kqueue watch on `~/.cache/quickshell-glance/toggle` (no cost until it is touched). While open: a 1 s clock tick, `tt status` on opening and every 30 s, `slack-unreads.py` on opening and every 60 s (a separate process; with the Dock badge unchanged or gone ≈ 0.15 s, 0.08 s CPU, 18 MB and no Slack API calls per run, measured 2026-12-10; only when the badge goes up up to 40 calls, ≈ 2.7 s, 0.6 s CPU and 29 MB; the shell itself was 1.3% open vs 1.2% closed with it on), and a window about 540 × 380 pt | 2026-12-09 |
| `WakeReload` | Awake, idle (one `osascript` child blocked on the wake notification) | none in the shell | none in the shell; the child is a few MB | Nothing in the shell: no timers or polling; the child waits on `NSWorkspaceDidWakeNotification`. Each wake costs one full reload, 3 s after waking | 2026-12-04 |

The shell as a whole, in named mode on an empty desk, was 4.5% CPU and 166 MB.
To fill in a row: measure with the widget in, then out, in each state it
behaves differently in.

## Resource use

Mostly events rather than polling. OmniWM and skhd changes are pushed
(`omniwmctl subscribe`, a kqueue file watch), the battery comes from IOKit
notifications, the clock ticks on the minute, and the pointer is only followed
while a widget needs it. The exception is `FocusRing`: OmniWM sends no event
when a window is resized, so while a window is focused the focused window's
frame is asked for every 400 ms. See the table above for what that costs.
