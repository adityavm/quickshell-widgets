#version 440

// A circular ring of square dots in a checkerboard: an outline drawn dithered.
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

void main() {
    vec2 cell = floor(qt_TexCoord0 * cells);
    vec2 p = cell + 0.5 - cells * 0.5;
    float r = length(p);
    float outer = cells.x * 0.5;
    float on = (r <= outer && r > outer - thickness) ? 1.0 : 0.0;
    float check = mod(cell.x + cell.y, 2.0) < 0.5 ? 1.0 : 0.0;
    float lit = on * check;
    fragColor = vec4(color.rgb * color.a, color.a) * lit * qt_Opacity;
}
