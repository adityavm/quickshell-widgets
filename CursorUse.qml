pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Cocoa

// Who needs the pointer followed. Cursor.active is one switch, and several
// widgets want it at different times (the workspace square in move mode, the
// sand while a desk is empty): each says so with want(), and the pointer is
// followed while any of them does. Nobody: the NSEvent monitors come off and
// pointer movement stops reaching the shell at all.
Singleton {
    id: root

    property var holders: []

    function want(holder: QtObject, wanted: bool): void {
        const has = holders.indexOf(holder) >= 0;
        if (wanted && !has)
            holders = holders.concat([holder]);
        else if (!wanted && has)
            holders = holders.filter(h => h !== holder);
    }

    Binding {
        target: Cursor
        property: "active"
        value: root.holders.length > 0
    }
}
