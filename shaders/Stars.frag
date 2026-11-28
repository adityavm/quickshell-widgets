#version 440

// A sparse scatter of single dots. Static.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 cells;
    vec4 color;
    float density;  // share of cells that hold a star
    float seed;
};

float hash(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

void main() {
    vec2 cell = floor(qt_TexCoord0 * cells);
    float h = hash(cell + seed);
    float lit = step(h, density);
    // Some stars dimmer than others.
    float a = 0.35 + 0.65 * hash(cell + seed + 9.1);
    fragColor = vec4(color.rgb * color.a, color.a) * lit * a * qt_Opacity;
}
