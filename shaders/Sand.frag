#version 440

// Dunes of dots that scatter like sand under the pointer, in one pass.
//
// There is no list of dots. The field is a lattice of cells `spacing` apart;
// a cell holds a grain when its hash falls under the dune density at that
// spot (dense at the bottom, rising towards the corners), at a jittered point
// in the cell: rest positions are a pure function of the cell, so any pixel
// can work out which grains are near it.
//
// The pointer's recent path arrives as up to TRAIL samples (p0..p11: x, y,
// time stamped, alive flag). Each grain is shoved away from the live ones
// near it -- quickly, then easing back over `settle` seconds -- with its own
// slight angle and strength, so the field breaks up like sand rather than
// moving as a sheet.
//
// Cost is kept to where the pointer has been. A pixel first picks out the
// samples close enough to matter (usually none, and then it only checks its
// own cell); only then does it look through the cells a shoved grain could
// have come from, shoving each against just those samples.
//
// One pass on purpose. Splitting the shove into a per-cell texture made each
// pixel cheaper, but Qt renders an extra frame whenever a texture another
// effect samples changes (measured ~100 fps from a 60 fps tick), and every
// frame costs CPU; one pass holds the tick rate exactly.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;        // the field, in points
    vec4 color;
    float spacing;    // lattice pitch, in points
    float dotSize;    // side of a dot, in points
    float seed;
    float radius;     // reach of the pointer, in points
    float push;       // how far a grain is shoved, in points
    float settle;     // seconds for a grain to come back to rest
    float time;       // seconds, on the same clock as the samples
    vec4 p0;
    vec4 p1;
    vec4 p2;
    vec4 p3;
    vec4 p4;
    vec4 p5;
    vec4 p6;
    vec4 p7;
    vec4 p8;
    vec4 p9;
    vec4 p10;
    vec4 p11;
};

const int TRAIL = 12;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 hash2(vec2 p) {
    return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

float noise1(float x) {
    float i = floor(x);
    float f = fract(x);
    f = f * f * (3.0 - 2.0 * f);
    return mix(hash(vec2(i, 0.0)), hash(vec2(i + 1.0, 0.0)), f);
}

// Chance of a grain at a rest position: high at the bottom edge, falling to
// nothing at the dune's crest, plus a sprinkle of strays above it.
float density(vec2 rest) {
    float x = rest.x / size.x;
    float up = (size.y - rest.y) / size.y;
    // Low in the middle, rising into dunes at both corners.
    float corners = smoothstep(0.45, 0.0, x) * (0.75 + 0.25 * noise1(x * 9.0 + seed))
                  + smoothstep(0.6, 1.0, x) * (0.85 + 0.15 * noise1(x * 7.0 + seed * 3.0));
    float crest = 0.08 + 0.12 * noise1(x * 4.0 + seed) + 0.9 * corners;
    float d = clamp(1.0 - up / crest, 0.0, 1.0);
    return 0.75 * pow(d, 1.6) + 0.004;
}

// Furthest, in cells, a shoved grain can be from its own cell.
const int MAX_REACH = 6;

bool grainIn(vec2 cell, out vec2 rest) {
    vec2 jitter = hash2(cell + seed) - 0.5;
    rest = (cell + 0.5 + jitter * 0.18) * spacing;
    return hash(cell * 1.31 + seed * 2.7) < density(rest);
}

// Only the samples in `near` (a bit each) are considered.
vec2 shove(vec2 rest, vec2 cell, vec4 trail[TRAIL], int near) {
    float grain = hash(cell + 17.0);
    float turn = (grain - 0.5) * 1.3;
    mat2 spin = mat2(cos(turn), sin(turn), -sin(turn), cos(turn));

    vec2 moved = vec2(0.0);
    for (int i = 0; i < TRAIL; i++) {
        if ((near & (1 << i)) == 0)
            continue;
        vec4 p = trail[i];
        float age = time - p.z;
        vec2 away = rest - p.xy;
        float dist = length(away);
        if (dist > 1.8 * radius)
            continue;

        float reach = exp(-(dist * dist) / (radius * radius));
        // A quick shove, then a slow settle back.
        float t = age / settle;
        float envelope = (1.0 - exp(-age * 18.0)) * (1.0 - t) * (1.0 - t);
        vec2 dir = dist > 0.001 ? away / dist : vec2(0.0, -1.0);
        moved += spin * dir * push * reach * envelope * (0.55 + 0.9 * grain);
    }

    float len = length(moved);
    float most = push * 1.5;
    return len > most ? moved * (most / len) : moved;
}

void main() {
    vec4 trail[TRAIL] = vec4[TRAIL](p0, p1, p2, p3, p4, p5, p6, p7, p8, p9, p10, p11);
    vec2 p = qt_TexCoord0 * size;

    // The live samples close enough to have shoved a grain onto this pixel.
    int near = 0;
    float most = push * 1.5;
    for (int i = 0; i < TRAIL; i++) {
        vec4 s = trail[i];
        float age = time - s.z;
        if (s.w > 0.0 && age >= 0.0 && age <= settle && length(p - s.xy) < 1.8 * radius + most)
            near |= 1 << i;
    }
    // At rest a grain never leaves its cell, but its dot can straddle the edge.
    int reach = near != 0 ? min(MAX_REACH, int(ceil(most / spacing)) + 1) : 1;

    vec2 home = floor(p / spacing);
    float half_ = dotSize * 0.5;
    float lit = 0.0;

    for (int dy = -MAX_REACH; dy <= MAX_REACH && lit == 0.0; dy++) {
        if (abs(dy) > reach)
            continue;
        for (int dx = -MAX_REACH; dx <= MAX_REACH; dx++) {
            if (abs(dx) > reach)
                continue;
            vec2 cell = home + vec2(float(dx), float(dy));
            vec2 rest;
            if (!grainIn(cell, rest))
                continue;
            // A grain that could not be shoved this far cannot be here.
            if (near != 0 && length(rest - p) > most + half_)
                continue;
            vec2 at = near != 0 ? rest + shove(rest, cell, trail, near) : rest;
            vec2 off = abs(p - at);
            if (max(off.x, off.y) <= half_) {
                lit = 1.0;
                break;
            }
        }
    }

    fragColor = vec4(color.rgb * color.a, color.a) * lit * qt_Opacity;
}
