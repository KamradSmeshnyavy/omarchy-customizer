#version 440
// Сгенерировано scripts/build-preview-shaders.py из shaders/hex-crt.frag — не править руками.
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
// HEX CRT — экранный шейдер профилей CRT и Amber райса HEX (свой): строки развёртки, ореол вокруг светлого, лёгкое
// затемнение к углам. В цвет трубки ничего не красит (код остаётся многоцветным) и экран не гнёт (текст и указатель на
// своих местах). Без времени: кадры рисуются только при изменениях.


#define LINES 0.26
#define GLOW 0.55
#define VIGNETTE 0.22

void main() {
    vec2 px = 1.0 / max(fullSize, vec2(1.0));
    vec3 col = texture(tex, v_texcoord).rgb;

    // ореол: два кольца по четыре пробы
    vec2 a = 2.0 * px;
    vec2 b = 3.5 * px;
    vec3 halo = texture(tex, v_texcoord + vec2(a.x, 0.0)).rgb + texture(tex, v_texcoord - vec2(a.x, 0.0)).rgb
              + texture(tex, v_texcoord + vec2(0.0, a.y)).rgb + texture(tex, v_texcoord - vec2(0.0, a.y)).rgb
              + texture(tex, v_texcoord + b).rgb + texture(tex, v_texcoord - b).rgb
              + texture(tex, v_texcoord + vec2(b.x, -b.y)).rgb + texture(tex, v_texcoord + vec2(-b.x, b.y)).rgb;
    col += GLOW * 0.5 * max(halo * 0.125 - 0.08, 0.0) * (1.0 - col);

    // строка развёртки — 4 физических пикселя; на светлом полосы слабее, иначе текст рябит
    float l = dot(col, vec3(0.299, 0.587, 0.114));
    float row = abs(fract(gl_FragCoord.y * 0.25) - 0.5) * 2.0;
    col *= 1.0 + LINES * 0.35 - LINES * smoothstep(0.35, 1.0, row) * (1.0 - 0.6 * l);

    vec2 c = v_texcoord - 0.5;
    col *= 1.0 - VIGNETTE * smoothstep(0.25, 0.75, dot(c, c) * 1.5);
    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
