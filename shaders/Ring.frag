#version 440

// A circular ring of square dots, randomly thinned: an outline drawn dithered.
// Fills the item; `thickness` is the ring's width in dots. Static.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 cells;     // the item's size, in dots
    vec4 color;
    float thickness;
};

float hash(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

void main() {
    vec2 cell = floor(qt_TexCoord0 * cells);
    vec2 p = cell + 0.5 - cells * 0.5;
    float r = length(p);
    float outer = cells.x * 0.5;
    float on = (r <= outer && r > outer - thickness) ? 1.0 : 0.0;
    // About two dots in three, scattered.
    float lit = on * step(hash(cell), 0.65);
    fragColor = vec4(color.rgb * color.a, color.a) * lit * qt_Opacity;
}
