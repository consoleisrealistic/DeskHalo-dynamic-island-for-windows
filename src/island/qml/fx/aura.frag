#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    float t;
    float level;
    float beat;
    float deep;
    float cloud;
    vec4 c1;
    vec4 c2;
    vec4 c3;
    vec4 c4;
};

float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 5; i++) {
        v += a * noise(p);
        p = p * 2.02 + vec2(17.3, 9.1);
        a *= 0.5;
    }
    return v;
}

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * vec2(size.x / size.y, 1.0);
    float tt = t * 0.045;
    float k = 1.25 + cloud * 1.1;
    vec2 q = vec2(fbm(p * k + vec2(tt, -tt * 0.7)), fbm(p * k + vec2(5.2 - tt * 0.8, 1.3 + tt)));
    vec2 r = vec2(fbm(p * k * 0.9 + q * (2.2 + beat * 0.3) + vec2(1.7, 9.2) + tt * 1.3), fbm(p * k * 0.9 + q * 2.2 + vec2(8.3, 2.8) - tt));
    float f = fbm(p * k * 1.3 + r * 2.4);
    vec3 col = mix(c1.rgb, c2.rgb, smoothstep(0.25, 0.75, r.x));
    col = mix(col, c3.rgb, smoothstep(0.3, 0.8, r.y) * 0.85);
    col = mix(col, c4.rgb, smoothstep(0.5, 0.9, q.x * f * 2.2) * 0.55);
    float lum = smoothstep(0.26, 0.82, f + 0.34 * r.x - 0.1);
    lum = pow(lum, 1.0 + cloud * 1.4) * (1.0 + cloud * 0.9);
    float amp = (0.62 + level * 0.3 + beat * 0.2) * (1.0 - deep * 0.88);
    float g = dot(col, vec3(0.299, 0.587, 0.114));
    col = max(mix(vec3(g), col, 1.35), 0.0);
    float vig = 1.0 - smoothstep(0.3, 1.1, length(p * vec2(0.8, 1.15)));
    col *= lum * amp * (0.3 + 0.7 * vig);
    fragColor = vec4(max(col, 0.0), 1.0) * qt_Opacity;
}
