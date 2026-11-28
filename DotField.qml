import QtQuick

// Dunes of dots that scatter like sand under the pointer (shaders/Sand.frag).
//
// The GPU does the work: the dots, their dunes and every grain's shove are
// computed per pixel in the shader. All that happens here is keeping the pointer's last
// few positions and the clock they are timed on, and running frames only while
// a shove is still settling. A still pointer costs nothing.
//
// At most `fps` frames a second. Most of a frame's cost is Qt redrawing the
// window at all (measured: a plain redraw of this window at mouse rate was 22%
// CPU, the sand on top only 6% more), so pointer moves are only noted as they
// arrive and handed to the shaders on the next tick, not redrawn one by one.
//
// Feed it the pointer with poke(x, y), in this item's coordinates.
Item {
    id: field

    property color color: "white"
    // Lattice pitch and dot size, in points.
    property real spacing: 7
    property real dotSize: 2
    property real seed: 0
    // Reach of the pointer, how far a grain is shoved (points), and how long
    // it takes to come back to rest (seconds).
    property real radius: 50
    property real push: 24
    property real settle: 2.2
    property int fps: 60

    readonly property int trailLength: 12
    // The pointer's recent path: {x, y, t}, oldest first. What the shaders see.
    property var trail: []
    // Samples since the last frame. A plain JS array, so noting one binds nothing.
    property var pending: []
    readonly property double epoch: Date.now()
    property real time: 0

    function clock(): real {
        return (Date.now() - epoch) / 1000;
    }

    function poke(x: real, y: real): void {
        // Too far off the field to move anything.
        const margin = 2 * radius + push;
        if (x < -margin || x > width + margin || y < -margin || y > height + margin)
            return;

        const t = clock();
        const last = pending.length > 0 ? pending[pending.length - 1] : (trail.length > 0 ? trail[trail.length - 1] : null);
        // A sample every frame's worth of time or few points is plenty.
        if (last && t - last.t < 1 / fps && Math.hypot(x - last.x, y - last.y) < 4)
            return;

        pending.push({
            x: x,
            y: y,
            t: t
        });
        frames.running = true;
    }

    function sample(i: int): vector4d {
        const s = trail[i];
        return s ? Qt.vector4d(s.x, s.y, s.t, 1) : Qt.vector4d(0, 0, -1000, 0);
    }

    // Frames, at most `fps` a second, only while the newest shove has not
    // settled; each hands the shaders whatever the pointer did since the last.
    Timer {
        id: frames
        interval: Math.round(1000 / field.fps)
        repeat: true
        onTriggered: {
            if (field.pending.length > 0) {
                field.trail = field.trail.concat(field.pending).slice(-field.trailLength);
                field.pending = [];
            }
            field.time = field.clock();
            const newest = field.trail.length > 0 ? field.trail[field.trail.length - 1].t : -Infinity;
            if (field.time - newest > field.settle) {
                running = false;
                field.trail = [];
            }
        }
    }

    ShaderEffect {
        anchors.fill: parent

        property size size: Qt.size(field.width, field.height)
        property color color: field.color
        property real spacing: field.spacing
        property real dotSize: field.dotSize
        property real seed: field.seed
        property real radius: field.radius
        property real push: field.push
        property real settle: field.settle
        property real time: field.time
        property vector4d p0: field.sample(0)
        property vector4d p1: field.sample(1)
        property vector4d p2: field.sample(2)
        property vector4d p3: field.sample(3)
        property vector4d p4: field.sample(4)
        property vector4d p5: field.sample(5)
        property vector4d p6: field.sample(6)
        property vector4d p7: field.sample(7)
        property vector4d p8: field.sample(8)
        property vector4d p9: field.sample(9)
        property vector4d p10: field.sample(10)
        property vector4d p11: field.sample(11)

        fragmentShader: Qt.resolvedUrl("shaders/Sand.frag.qsb")
    }
}
