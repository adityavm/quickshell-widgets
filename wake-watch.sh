#!/bin/bash
# Prints a line each time the Mac wakes from sleep (NSWorkspaceDidWakeNotification),
# and nothing otherwise. Blocks on the run loop, so it costs nothing while idle.
exec /usr/bin/osascript -l JavaScript -e '
ObjC.import("AppKit");
ObjC.import("Foundation");
const out = $.NSFileHandle.fileHandleWithStandardOutput;
ObjC.registerSubclass({
    name: "WakeObserver",
    methods: {
        "wake:": {
            types: ["void", ["id"]],
            implementation: function (n) {
                out.writeData($("wake\n").dataUsingEncoding($.NSUTF8StringEncoding));
            }
        }
    }
});
const o = $.WakeObserver.alloc.init;
$.NSWorkspace.sharedWorkspace.notificationCenter.addObserverSelectorNameObject(o, "wake:", "NSWorkspaceDidWakeNotification", $());
$.NSRunLoop.currentRunLoop.run;'
