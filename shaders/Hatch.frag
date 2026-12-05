#version 440
// Rebuild after editing: qsb --glsl 150 --msl 12 -o Hatch.frag.qsb Hatch.frag
// Diagonal hatching, anchored to the screen (origin) so the lines stay put
// while the rect they fill grows over them.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    vec2 origin;
    float spacing;
    float thickness;
    vec4 ink;
    // The focused window, in this item's points, with its corner radius;
    // over it the hatch is scaled by holeGain (0 cuts it out).
    vec4 hole;
    float holeRadius;
    float holeGain;
    // The + marks centred on the rect's corners: skipped, so they do not add up.
    float arm;
    float stroke;
    // The corner (0 top left, clockwise to 3) whose mark is turned to an x, or -1.
    float crossCorner;
};

void main() {
    vec2 p = origin + qt_TexCoord0 * size;
    float v = mod(p.x + p.y, spacing);
    // Distance across the line, in points (the diagonal step is spacing / sqrt 2).
    float d = min(v, spacing - v) * 0.70710678;
    float aa = max(fwidth(d), 0.001);
    float line = 1.0 - smoothstep(thickness * 0.5 - aa, thickness * 0.5 + aa, d);
    vec2 q = abs(qt_TexCoord0 * size - (hole.xy + hole.zw * 0.5)) - hole.zw * 0.5 + holeRadius;
    float edge = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - holeRadius;
    float over = 1.0 - smoothstep(-0.5, 0.5, edge);
    vec2 p0 = qt_TexCoord0 * size;
    bool right = p0.x > size.x * 0.5, below = p0.y > size.y * 0.5;
    float corner = below ? (right ? 2.0 : 3.0) : (right ? 1.0 : 0.0);
    vec2 s = p0 - vec2(right ? size.x : 0.0, below ? size.y : 0.0);
    // An x is the + turned 45 degrees.
    if (abs(corner - crossCorner) < 0.5)
        s = vec2(s.x + s.y, s.x - s.y) * 0.70710678;
    vec2 pd = abs(s);
    float h = stroke * 0.5;
    bool plus = (pd.x < h && pd.y < arm) || (pd.y < h && pd.x < arm);
    fragColor = plus ? vec4(0.0) : ink * (line * qt_Opacity * mix(1.0, holeGain, over));
}
