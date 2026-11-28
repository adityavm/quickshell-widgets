#version 440

// A strip of square dots in a checkerboard: a line drawn dithered.
//
// `dot` points per dot; the strip's height sets how many rows. The pattern is
// anchored to the strip's own corner, so it moves with the strip rather than
// crawling across it.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;      // the strip, in points
    vec4 color;
    float dot;      // side of a dot, in points
};

void main() {
    vec2 cell = floor(qt_TexCoord0 * size / dot);
    float lit = mod(cell.x + cell.y, 2.0) < 0.5 ? 1.0 : 0.0;
    fragColor = vec4(color.rgb * color.a, color.a) * lit * qt_Opacity;
}
