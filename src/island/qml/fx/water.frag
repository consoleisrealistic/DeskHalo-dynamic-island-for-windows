#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    float t;
    float level;
    float slosh;
    vec4 c1;
    vec4 c2;
};

float hash(float n) {
    return fract(sin(n * 12.9898) * 43758.5453);
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 p = uv * 2.0 - 1.0;
    float r = length(p);
    float aa = 2.5 / size.x;
    float y = 1.0 - uv.y;
    float lv = level <= 0.001 ? -0.2 : mix(0.1, 0.9, level);
    float amp = 1.0 + slosh * 3.2;
    float tilt = slosh * 0.07 * sin(t * 8.0) * p.x;
    float w1 = (sin(p.x * 4.2 + t * 2.1) * 0.02 + sin(p.x * 7.5 - t * 1.5) * 0.011) * amp + tilt;
    float w2 = (sin(p.x * 3.4 - t * 1.7 + 2.0) * 0.024 + sin(p.x * 6.1 + t * 1.2) * 0.01) * amp - tilt;
    float front = smoothstep(0.0, aa, lv + w1 - y);
    float back = smoothstep(0.0, aa, lv + 0.022 + w2 - y);
    float depth = clamp((lv - y) / max(lv, 0.001), 0.0, 1.0);
    vec3 col = vec3(0.075, 0.085, 0.1) + 0.03 * (1.0 - r);
    col = mix(col, c1.rgb * 0.5, back * 0.85);
    vec3 body = mix(c1.rgb, c2.rgb, pow(depth, 0.8));
    body += 0.07 * sin(p.x * 9.0 + t * 1.3 + sin(y * 14.0 - t * 0.9) * 1.6) * (1.0 - depth);
    col = mix(col, body, front);
    col += vec3(1.0) * exp(-abs(lv + w1 - y) * 120.0) * 0.4 * step(0.0, lv);
    for (int i = 0; i < 7; i++) {
        float f = float(i);
        float sp = 0.07 + 0.08 * hash(f + 3.0);
        float yy = fract(hash(f + 7.0) + t * sp);
        vec2 b = vec2((hash(f) * 1.3 - 0.65) + sin(t * 1.7 + f * 2.1) * 0.03, yy * max(lv, 0.0));
        float rad = 0.014 + 0.02 * hash(f + 11.0);
        float d = length(vec2(p.x, y) - vec2(b.x, b.y)) ;
        float ring = smoothstep(rad, rad - aa, d) * (0.35 + 0.65 * smoothstep(rad * 0.3, rad, d));
        col += vec3(1.0) * ring * 0.22 * front * (1.0 - yy * 0.6);
    }
    col *= 1.0 - smoothstep(0.55, 0.95, r) * 0.38;
    float spec = smoothstep(0.2, 0.0, length(p - vec2(-0.42, -0.5))) * 0.2 + smoothstep(0.09, 0.0, length(p - vec2(-0.6, -0.22))) * 0.16;
    col += vec3(1.0) * spec;
    float inside = 1.0 - smoothstep(0.93 - aa, 0.93, r);
    float rim = smoothstep(0.93 - aa, 0.93, r) * (1.0 - smoothstep(1.0 - aa, 1.0, r));
    vec3 rc = mix(vec3(1.0), c1.rgb, 0.5) * (0.16 + 0.26 * smoothstep(0.4, -0.9, p.y + p.x * 0.4));
    vec4 o = vec4(col, 1.0) * inside + vec4(rc, 1.0) * rim * 0.9;
    fragColor = o * qt_Opacity;
}
