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
    float thick;
    float power;
    float rad;
    vec4 c1;
    vec4 c2;
    vec4 c3;
    vec4 c4;
    float shape;
    float rainbow;
    float flash;
    float spin;
};

vec3 hsv(float h) {
    vec3 k = clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
    return k * k * (3.0 - 2.0 * k);
}

vec3 pal(float x) {
    if (rainbow > 0.5) return hsv(x);
    x = fract(x) * 4.0;
    if (x < 1.0) return mix(c1.rgb, c2.rgb, smoothstep(0.0, 1.0, x));
    if (x < 2.0) return mix(c2.rgb, c4.rgb, smoothstep(0.0, 1.0, x - 1.0));
    if (x < 3.0) return mix(c4.rgb, c3.rgb, smoothstep(0.0, 1.0, x - 2.0));
    return mix(c3.rgb, c1.rgb, smoothstep(0.0, 1.0, x - 3.0));
}

float box(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    vec2 c = size * 0.5;
    float r = min(rad, min(size.x, size.y) * 0.45);
    float d = max(0.0, -box(p - c, c, r));
    float q = atan(p.y - c.y, p.x - c.x) / 6.2831853 + 0.5;
    float w1 = 0.5 + 0.5 * sin((q * 2.0 - t * 0.05) * 6.2831853);
    float w2 = 0.5 + 0.5 * sin((q * 3.0 + t * 0.075) * 6.2831853 + 1.3);
    float w3 = 0.5 + 0.5 * sin((q * 7.0 - t * 0.12) * 6.2831853 + 4.1);
    float flow = 0.22 + 0.78 * (w1 * 0.55 + w2 * 0.3 + w3 * 0.15);
    float th = thick * (0.7 + flow * 0.8 + beat * 0.85 + level * 0.3);
    float core = exp(-d / max(1.0, th * 0.22));
    float mid = exp(-d / max(1.0, th * 1.1)) * 0.46;
    float wide = exp(-d / max(1.0, th * 3.6)) * 0.2;
    float amp = (0.4 + level * 0.4 + beat * 0.55) * flow * power;
    float m = 1.0;
    vec2 u = p / size;
    if (shape > 0.5 && shape < 1.5) {
        float nx = (u.x - 0.5) / 0.16;
        m = exp(-nx * nx * nx * nx) * smoothstep(0.32, 0.0, u.y);
    } else if (shape > 1.5 && shape < 2.5) {
        vec2 e = min(u, 1.0 - u);
        m = smoothstep(0.32, 0.0, max(e.x * size.x / size.y, e.y));
    } else if (shape > 2.5 && shape < 3.5) {
        m = smoothstep(0.34, 0.0, min(u.y, 1.0 - u.y));
    } else if (shape > 3.5 && shape < 4.5) {
        m = smoothstep(0.24, 0.0, min(u.x, 1.0 - u.x));
    } else if (shape > 4.5) {
        m = smoothstep(0.3, 0.0, 1.0 - u.y);
    }
    vec3 col = pal(q + spin + t * 0.02 + w2 * 0.06);
    col = mix(col, vec3(1.0), clamp(core * (0.4 + w1 * w2 * 0.4 + beat * 0.2) + flash * core, 0.0, 0.95));
    float a = clamp((core + mid + wide) * amp * m * (1.0 + flash * 0.8), 0.0, 1.0);
    fragColor = vec4(col * a, a) * qt_Opacity;
}
