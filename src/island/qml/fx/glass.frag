#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float level;   // 0 empty .. 1 full
    float t;
    float slosh;
    vec2 size;
    float hot;
};
// A glass that tapers to the bottom, with moving water in it.
float shape(vec2 p, vec2 s, float in_) {
    float y = clamp(p.y / s.y, 0.0, 1.0);
    float w = s.x * 0.5 * (1.0 - 0.17 * y) - in_;
    vec2 q = vec2(abs(p.x - s.x * 0.5) - w, max(-p.y - 6.0, p.y - s.y + in_));
    float r = 4.0 - in_ * 0.5;
    q += r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
void main() {
    vec2 p = qt_TexCoord0 * size, s = size;
    float o = shape(p, s, 0.8), i = shape(p, s, 2.6);
    float aa = 0.75;
    float top = step(0.6, p.y);
    float wall = (smoothstep(aa, -aa, o) - smoothstep(aa, -aa, i)) * top;
    float body = smoothstep(aa, -aa, i) * top;
    float y = mix(s.y + 2.0, s.y * 0.13, level);
    float amp = 0.55 + slosh * 2.4;
    float w1 = y + sin(p.x * 0.34 + t * 2.6) * amp + sin(p.x * 0.19 - t * 1.7) * amp * 0.6;
    float w2 = y - 0.9 + sin(p.x * 0.30 - t * 2.1 + 1.7) * amp;
    float on = step(0.004, level);
    float back = smoothstep(-aa, aa, p.y - w2) * body * on, front = smoothstep(-aa, aa, p.y - w1) * body * on;
    vec3 deep = mix(vec3(0.42, 0.80, 1.0), vec3(0.11, 0.46, 0.98), clamp((p.y - y) / max(1.0, s.y - y), 0.0, 1.0));
    vec4 c = vec4(vec3(1.0), 1.0) * body * (0.045 + 0.05 * hot);
    c = mix(c, vec4(0.40, 0.74, 1.0, 1.0) * 0.85, back * 0.55);
    c = mix(c, vec4(deep, 1.0), front);
    c = mix(c, vec4(0.82, 0.95, 1.0, 1.0), front * smoothstep(1.5, 0.2, abs(p.y - w1 - 0.7)) * 0.75);
    // Bubbles and a stripe of light
    for (int k = 0; k < 3; k++) {
        float f = float(k);
        float h = fract(t * (0.13 + f * 0.05) + f * 0.37);
        vec2 b = vec2(s.x * (0.32 + 0.18 * f) + sin(t * 2.0 + f) * 0.8, mix(s.y - 3.0, y + 2.0, h));
        c = mix(c, vec4(1.0), front * smoothstep(1.5, 0.7, length(p - b)) * 0.45 * (1.0 - h));
    }
    c = mix(c, vec4(1.0), body * smoothstep(1.2, 0.2, abs(p.x - s.x * 0.24 - p.y * 0.05)) * step(s.y * 0.2, p.y) * step(p.y, s.y * 0.72) * 0.26);
    vec4 e = vec4(mix(vec3(0.62, 0.64, 0.70), vec3(0.62, 0.84, 1.0), level), 1.0) * mix(0.52, 0.95, max(level, hot));
    c = mix(c, e, wall * e.a);
    fragColor = c * qt_Opacity;
}
