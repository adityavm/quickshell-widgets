# Agent notes

Desktop widgets for quickshell-macos (see README.md). QML hot-reloads; a changed
`.qsb` shader needs a rebuild and a restart (README, "Shaders").

## Every widget gets a performance check

The shell runs all day on a laptop, so a widget that costs a little all the
time costs a lot. Whenever a widget is added or changed in a way that could move
its cost (more dots, a shorter timer, a new poll, a bigger or extra window, a
shader change), check it before calling the work done:

1. Measure the shell's CPU and memory with the widget on and off, in the same
   state (same desk, same mode, same windows), long enough to average out:

   ```sh
   pid=$(qs list --all | awk '/Process ID/{print $3}')
   top -l 2 -s 12 -pid $pid -stats cpu,mem | tail -1   # the second sample is the 12 s average
   ```

   To take a widget out, remove it from `shell.qml` (hot reload picks it up),
   measure, and put it back. Measure each state that behaves differently: idle,
   animating, and any mode it reacts to. Measure again after the shell has been
   up a while if it holds caches.
2. Add or update the widget's row in the "Performance" table in README.md:
   the numbers, what state they were taken in, and the date.
3. Say in the reply what it costs, and name anything running all the time
   (timers, polling, full-screen surfaces, animations that never stop) so it
   can be traded off.

Prefer, in this order: events over polling, polling only while there is
something to show, a lower rate over a higher one, a coarser grid over a finer
one, and releasing a window (`visible: false`) when nothing is drawn.
