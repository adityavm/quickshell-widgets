#version 440

// Ordered dithering of a coverage mask onto a grid of square dots.
//
// `mask` holds one texel per dot (the shape rendered small, its antialiased
// edges giving partial coverage). Each dot's tone is that coverage, eased
// down towards the bottom (`fade`) and broken up by coarse value noise
// (`grain`), then compared against an 8x8 Bayer threshold: a dot is either
// fully lit or not, so solid areas read as solid and thin ones as stipple.
//
// Static: nothing here depends on time, so the scene graph draws it once and
// not again until the shape, size or colour changes.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 cells;     // the mask's size, in dots
    vec4 color;
    float fade;     // how much tone is lost by the bottom edge, 0..1
    float grain;    // strength of the noise, 0..1
    float seed;     // moves the noise, so each shape gets its own
};

layout(binding = 1) uniform sampler2D mask;

// 0..1 Bayer thresholds, built up from the 2x2 matrix.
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
    vec2 uv = (cell + 0.5) / cells;

    float cover = texture(mask, uv).a;
    if (cover <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    // Two octaves: broad blotches and a finer mottle inside them.
    float n = 0.65 * valueNoise(cell * 0.045 + seed) + 0.35 * valueNoise(cell * 0.13 + seed * 1.7);
    float tone = cover;
    tone *= 1.0 - fade * smoothstep(0.25, 1.0, uv.y);
    tone *= 1.0 - grain + grain * 1.6 * n;

    float lit = step(bayer8(cell) + 0.001, tone);
    fragColor = vec4(color.rgb * color.a, color.a) * lit * qt_Opacity;
}
