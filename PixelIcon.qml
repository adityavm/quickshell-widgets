import QtQuick

// A tiny bitmap drawn one square per "pixel": pass `bitmap` as an array of
// equal-length strings where any non-space, non-dot character is a lit cell.
// Each cell is a solid square `cell` points on a side. Used for the Corne
// and AirPods glyphs beside the battery pips; the pips themselves are 4-pt
// dots on a 12-pt row, so a 2-pt cell keeps these at the same visual weight.
Item {
    id: root

    property var bitmap: []
    property int cell: 2
    property color tint: "white"

    readonly property int cols: bitmap.length > 0 ? bitmap[0].length : 0
    readonly property int rows: bitmap.length

    implicitWidth: cols * cell
    implicitHeight: rows * cell

    Repeater {
        model: {
            const out = [];
            for (let r = 0; r < root.bitmap.length; r++) {
                const line = root.bitmap[r];
                for (let c = 0; c < line.length; c++) {
                    const ch = line[c];
                    if (ch !== " " && ch !== ".")
                        out.push({ r: r, c: c });
                }
            }
            return out;
        }

        Rectangle {
            required property var modelData
            x: modelData.c * root.cell
            y: modelData.r * root.cell
            width: root.cell
            height: root.cell
            color: root.tint
            antialiasing: false
        }
    }
}
