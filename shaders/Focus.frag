#version 440
// Rebuild after editing: qsb --glsl 150 --msl 12 -o Focus.frag.qsb Focus.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float cell;
    float nowGain;
    float wasGain;
    float corner;
    float glow;
    vec2 size;
    vec4 now;
    vec4 was;
    vec4 ink;
    vec4 inkLight;
    vec4 inkDark;
    float adapt;
    float lightBelow;
};
layout(binding = 1) uniform sampler2D behind;

float outside(vec2 p, vec2 halfSize, float r) {
    vec2 q = abs(p) - halfSize + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// How far round the edge of a rect the nearest point is, clockwise from its top left.
float along(vec2 q, vec2 extent) {
    float l = q.x, r = extent.x - q.x, u = q.y, d = extent.y - q.y;
    float m = min(min(l, r), min(u, d));
    vec2 c = clamp(q, vec2(0.0), extent);
    if (m == u) return c.x;
    if (m == r) return extent.x + c.y;
    if (m == d) return extent.x + extent.y + extent.x - c.x;
    return 2.0 * extent.x + extent.y + extent.y - c.y;
}

// A band of light around a rect that flows along its edge and thins out away from it.
// x is the ring itself; y the glow round it: a sparse, fainter scatter of dots
// past the ring's edge that breathes slowly.
vec2 shimmer(vec2 c, vec4 rect) {
    if (rect.z <= 0.0) return vec2(0.0);
    float d = outside(c - rect.xy - rect.zw * 0.5, rect.zw * 0.5, corner);
    // d is the distance from a dot's centre to the rect's edge. The shader
    // paints the whole cell x cell square around that centre, so a dot with
    // d in [0, cell/2) spills half-a-cell inside the window. Require the
    // whole cell to sit outside.
    if (d < cell * 0.5 || d > 10.0 - cell * 0.5) return vec2(0.0);
    float s = along(c - rect.xy, rect.zw);
    float flow = 0.42 + 0.34 * sin(s * 0.021 - time * 1.9) + 0.2 * sin(s * 0.057 + time * 1.1);
    // The ring is 3 to 4 dots thick, whatever the dot's size; d is measured at
    // a dot's centre, so allow for the dot's own half width.
    float ring = d > 3.0 * cell ? 0.0 : flow * exp(-d / (2.0 * cell));
    float halo = glow * 0.5 * flow * (0.8 + 0.2 * sin(time * 1.3)) * exp(-d / 5.0);
    return vec2(ring, halo);
}

void main() {
    vec2 dot_ = floor(qt_TexCoord0 * size / cell);
    vec2 c = (dot_ + 0.5) * cell;
    // `ink` is the colour asked for; with `adapt` it is the opposite of the wallpaper there.
    vec4 color = ink;
    if (adapt > 0.5)
        color = texture(behind, c / size).r < lightBelow ? inkLight : inkDark;
    vec2 tone = shimmer(c, now) * nowGain + shimmer(c, was) * wasGain;
    // Base ordered dither per dot, plus a slow per-dot temporal jitter so
    // the on/off pattern breathes a little instead of locking to the flow.
    float h1 = fract(dot(dot_, vec2(0.7548776662, 0.5698402910)));
    float h2 = fract(sin(dot(dot_, vec2(12.9898, 78.233))) * 43758.5453);
    float twinkle = 0.5 + 0.5 * sin(time * 0.9 + h2 * 6.2831853);
    float order = (mix(h1, twinkle, 0.25)) * 0.94 + 0.03;
    // Ring dots are full ink; glow dots are fainter.
    fragColor = tone.x > order ? color * qt_Opacity : (tone.y > order ? color * (0.4 * qt_Opacity) : vec4(0.0));
}
