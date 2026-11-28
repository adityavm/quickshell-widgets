# quickshell-widgets

Desktop widgets for macOS, written for
[quickshell-macos](https://github.com/adityavm/quickshell-macos) — a macOS port
of [Quickshell](https://quickshell.outfoxxed.me). They started as ports of a set
of [Übersicht](https://github.com/felixhageloh/uebersicht) widgets and are laid
out the same way: against the screen's full frame, at desktop level, click-through.

| Widget | What it shows |
|---|---|
| `DateTime` | Local day, date and time, plus a second time zone's time |
| `Battery` | A five-pip battery meter that glows while charging; hidden on a machine without a battery |
| `WorkspaceCursor` | A small square beside the pointer naming the [OmniWM](https://github.com/OmniNull/OmniWM) workspace in focus, shown only in chosen [skhd](https://github.com/asmvik/skhd) modes |
| `EmptyDesk` | On a workspace with no windows: its number, large and dithered, with a caption, over dunes of dots that scatter like sand under the pointer |

`DateTime` and `Battery` sit in a `RightStack` along the top right: laid out
right to left, closing up when a widget hides. Everything appears on every
display.

## Requirements

- [quickshell-macos](https://github.com/adityavm/quickshell-macos) built from
  its `master`. The widgets use its `Quickshell.Cocoa` module, including
  `Cursor`, which upstream Quickshell does not have.
- [OmniWM](https://github.com/OmniNull/OmniWM) with `omniwmctl` at
  `/opt/homebrew/bin/omniwmctl`, for `WorkspaceCursor` and `EmptyDesk`.
- skhd writing its mode to `~/.skhd_mode`, for `WorkspaceCursor` (see below).
- Fonts: CommitMono and DankMono Nerd Font (the clock and captions), and
  Baskerville (the numeral, shipped with macOS). All can be changed.

## Install

```sh
git clone git@github.com:adityavm/quickshell-widgets.git ~/dev/quickshell-widgets
mkdir -p ~/.config/quickshell
ln -s ~/dev/quickshell-widgets ~/.config/quickshell/desk
qs -c desk
```

The config's name is the link's name (`desk`). QML edits hot-reload while it
runs. To start it at login, see the LaunchAgent in quickshell-macos's README
(step 5, with `QS_CONFIG=desk`).

## Configuration

Everything is set in `shell.qml`:

- `RightStack { spacing }` — the gap between widgets; a widget can widen its own
  with `Layout.leftMargin` / `Layout.rightMargin`.
- `DateTime { offset }` — the second zone, as `[hours, minutes]` from local
  time, both with the same sign.
- `WorkspaceCursor { offsetX; offsetY; hideAfter; modes }` — where the square
  sits relative to the pointer, how long it stays after the pointer stops, and
  the skhd modes it shows in.
- `EmptyDesk { fontFamily; scale; sand; sandHeight; … }` — the numeral's font
  and size, and the sand's extent, pitch, dot size and reach.

The theme (Rosé Pine, or Gruvbox) follows the macOS appearance and is chosen
in `~/.config/widgets/theme.conf`:

```yaml
theme: rosepine   # or gruvbox
```

### skhd modes

`WorkspaceCursor` reads the active mode from `~/.skhd_mode` and the mode names
from `~/.skhdrc`. Each mode declaration should write its own code to the file:

```
:: default : echo "•" > ~/.skhd_mode
:: move    : echo "m" > ~/.skhd_mode
```

The file is watched with kqueue, so a mode change shows within a few
milliseconds.

## Shaders

The dithered numeral and the sand are fragment shaders in `shaders/`. The
`.qsb` files are compiled from the `.frag` sources with Qt's `qsb`; after
editing one, rebuild it and restart the shell (hot reload does not pick up a
changed `.qsb` reliably):

```sh
qsb --glsl 150 --msl 12 -o shaders/Sand.frag.qsb shaders/Sand.frag
launchctl kickstart -k gui/$(id -u)/com.user.quickshell-desk
```

## Resource use

Nothing polls. OmniWM and skhd changes are pushed (`omniwmctl subscribe`, a
kqueue file watch), the battery comes from IOKit notifications, the clock ticks
on the minute, and the pointer is only followed while a widget needs it. Idle,
the shell sits at well under 1% CPU.
