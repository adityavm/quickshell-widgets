#version 440

// A dotted ellipse filling the item: one-dot-wide ring, thinned to stipple.
// Static.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 cells;     // the item's size, in dots
    vec4 color;
    float seed;
};

float hash(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

void main() {
    vec2 cell = floor(qt_TexCoord0 * cells);
    vec2 p = ((cell + 0.5) / cells) * 2.0 - 1.0;
    vec2 radii = cells * 0.5;          // in dots
    vec2 q = p;                        // unit ellipse coordinates
    float len = length(q);
    vec2 grad = q * vec2(1.0 / radii.x, 1.0 / radii.y) / max(len, 1e-4);
    float dist = (len - 1.0) / max(length(grad), 1e-6);   // in dots
    if (abs(dist) > 0.5) {
        fragColor = vec4(0.0);
        return;
    }
    float lit = step(0.3, hash(cell + seed));
    fragColor = vec4(color.rgb * color.a, color.a) * lit * qt_Opacity;
}
