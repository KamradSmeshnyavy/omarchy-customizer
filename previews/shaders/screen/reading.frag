#version 440
// Сгенерировано scripts/build-preview-shaders.py из shaders/reading.frag — не править руками.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 fullSize;
    float time;
};
layout(binding = 1) uniform sampler2D tex;
#define v_texcoord qt_TexCoord0

// Reading: the screen as a printed page — monochrome ink on paper (scripts/reading-mode.sh).
// Brightness goes through an e-ink response curve (gamma + S-curve + a small mid-tone lift), the
// result is mapped between INK and PAPER, then paper texture is laid only on the paper: multi-scale
// grain, directional fibres, a 4×4 ordered dither and a slight warm colour drift. A faint vignette
// darkens the edges like a sheet. Everything is locked to the pixel grid and there is no `time`
// uniform: the cheapest damage tracking works and an idle page costs nothing.
//
// TONE    0 = light page (dark ink on warm paper), 1 = dark page (warm light ink on graphite paper).
// INVERT  0 = never: the source brightness is kept, only the palette changes;
//         1 = always: the whole screen is flipped (photos look like negatives);
//         2 = by area: the mean brightness around each pixel tells whether that part of the screen is
//             light or dark, and only areas of the opposite tone are flipped — a light PDF stays a light
//             page, a dark terminal next to it becomes one too (and the other way round on a dark page).
// reading-mode.sh writes a copy with the chosen TONE / INVERT / TEXTURE to
// ~/.local/state/hypr/reading-page.frag — keep these three lines exactly as is.


const float TONE    = 0.0;
const float INVERT  = 2.0;
const float TEXTURE = 1.0;

const vec3  INK_LIGHT   = vec3(0.10, 0.10, 0.12);
const vec3  PAPER_LIGHT = vec3(0.94, 0.92, 0.86);
const vec3  INK_DARK    = vec3(0.86, 0.84, 0.78);
const vec3  PAPER_DARK  = vec3(0.11, 0.11, 0.12);
const float GAMMA    = 1.2;    // e-ink: ink clumps, mid tones go a bit darker
const float MIDBOOST = 0.08;   // ...and the mid tones get a small lift back so UI greys stay apart
const float GRAIN    = 0.035;
const float FIBRE    = 0.025;
const float DITHER   = 0.025;
const float WARMTH   = 0.02;
const float VIGNETTE = 0.12;
// radius of the neighbourhood that decides a light / dark area, in screen fractions (≈ 40 px on a 16:9
// 1440p screen); no textureSize — the Customizer preview build targets ESSL 100 too
const vec2  AREA     = vec2(0.016, 0.028);

// Dave Hoskins' hash12 — sin-free, stable on every GPU.
float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

float valueNoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
               mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

// 4×4 Bayer matrix, 0..15 → -0.5..0.5
float bayer4(vec2 p) {
    ivec2 q = ivec2(mod(p, 4.0));
    int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
    return float(m[q.x + q.y * 4]) / 16.0 - 0.5;
}

float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

// Mean brightness around the pixel: the centre plus three rings of eight samples (24 lookups).
float areaLuma(vec2 uv) {
    float sum = luma(texture(tex, uv).rgb);
    for (int r = 1; r <= 3; r++) {
        vec2 rad = AREA * float(r) / 3.0;
        for (int k = 0; k < 8; k++) {
            float a = (float(k) + 0.5 * float(r)) * 0.785398;   // rings turned against each other
            sum += luma(texture(tex, uv + vec2(cos(a), sin(a)) * rad).rgb);
        }
    }
    return sum / 25.0;
}

void main() {
    vec3 c = texture(tex, v_texcoord).rgb;
    vec2 px = floor(gl_FragCoord.xy);

    // Brightness of the source in page terms: 1 = light, 0 = dark.
    float lum = luma(c);
    float flip = INVERT > 1.5
        // by area: flip where the area's tone is the opposite of the page's
        ? abs(TONE - (1.0 - smoothstep(0.42, 0.58, areaLuma(v_texcoord))))
        : INVERT;
    float b = mix(lum, 1.0 - lum, flip);

    // "Paperness": how much of the sheet shows here (1 = bare paper, 0 = solid ink).
    float l = mix(b, 1.0 - b, TONE);
    l = pow(l, GAMMA);
    l = smoothstep(0.06, 0.94, l);
    l += MIDBOOST * smoothstep(0.3, 0.5, l) * (1.0 - smoothstep(0.5, 0.7, l));

    // Texture lives on the paper, not on the ink: text edges stay clean.
    float paper = smoothstep(0.5, 0.95, l) * TEXTURE;
    float grain = valueNoise(px / 3.0) * 0.5 + hash12(px) * 0.5 - 0.5;
    // Fibres: noise stretched along one direction, so the sheet has a "grain direction".
    float fibre = valueNoise(vec2(px.x * 0.35 + px.y * 0.15, px.y * 0.05 - px.x * 0.02)) - 0.5;
    l += paper * (GRAIN * grain + FIBRE * fibre + DITHER * bayer4(px)) * mix(1.0, 0.6, TONE);

    // The sheet is darker at the edges (light page); a dark page fades towards its ink-free paper.
    vec2 d = v_texcoord - 0.5;
    float vig = VIGNETTE * smoothstep(0.25, 0.75, dot(d, d) * 2.0);
    l = mix(l * (1.0 - vig), l + (1.0 - l) * vig * 0.5, TONE);
    l = clamp(l, 0.0, 1.0);

    // Slightly uneven warmth of the sheet, ~25 px blotches.
    float w = (valueNoise(px / 25.0) - 0.5) * WARMTH * TEXTURE;
    vec3 ink = mix(INK_LIGHT, INK_DARK, TONE);
    vec3 sheet = mix(PAPER_LIGHT, PAPER_DARK, TONE) + vec3(w, 0.5 * w, -0.2 * w) * mix(1.0, 0.5, TONE);

    fragColor = vec4(mix(ink, sheet, l), 1.0);
}
