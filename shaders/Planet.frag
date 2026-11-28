#version 440

// A sphere as a grid of square dots: lit from the upper left, its shading
// ordered-dithered (Bayer) and broken up by noise, so it reads as stipple.
//
// Static: nothing depends on time. Drawn once, and again only on a change.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 cells;     // the item's size, in dots
    vec4 color;
    float seed;     // moves the noise, so each planet gets its own
};

float bayer2(vec2 a) {
    a = floor(a);
    return fract(dot(a, vec2(0.5, a.y * 0.75)));
}
float bayer4(vec2 a) { return bayer2(0.5 * a) * 0.25 + bayer2(a); }
float bayer8(vec2 a) { return bayer4(0.5 * a) * 0.25 + bayer2(a); }

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float valueNoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void main() {
    vec2 cell = floor(qt_TexCoord0 * cells);
    vec2 p = ((cell + 0.5) / cells) * 2.0 - 1.0;
    float r2 = dot(p, p);
    if (r2 > 1.0) {
        fragColor = vec4(0.0);
        return;
    }
    vec3 n = vec3(p, sqrt(1.0 - r2));
    float light = dot(n, normalize(vec3(-0.45, -0.55, 0.7)));
    float noise = valueNoise(cell * 0.35 + seed);
    float tone = 0.12 + 0.95 * max(light, 0.0);
    tone *= 0.8 + 0.4 * noise;
    float lit = step(bayer8(cell) + 0.001, tone);
    fragColor = vec4(color.rgb * color.a, color.a) * lit * qt_Opacity;
}
