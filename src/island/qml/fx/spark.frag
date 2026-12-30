#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    vec2 size;
};

float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }

// Fireworks: a spark climbs, opens into a ring of falling sparks, and fades. Everything comes from the time alone.
void main() {
    vec2 p = qt_TexCoord0 * size;
    vec3 sum = vec3(0.0);
    for (int b = 0; b < 7; b++) {
        float f = float(b);
        float at = f * 0.85 + hash(f + 1.0) * 0.4;
        float u = t - at;
        if (u < 0.0 || u > 2.6)
            continue;
        vec2 top = vec2(size.x * (0.1 + 0.8 * hash(f * 3.7 + 2.0)), size.y * (0.18 + 0.3 * hash(f * 5.1 + 4.0)));
        float h = hash(f * 9.3 + 5.0);
        vec3 c = h < 0.34 ? vec3(1.0, 0.78, 0.36) : h < 0.67 ? vec3(1.0, 0.45, 0.42) : vec3(0.5, 0.75, 1.0);
        if (u < 0.5) {
            float k = u / 0.5;
            vec2 q = vec2(top.x, mix(size.y + 6.0, top.y, 1.0 - (1.0 - k) * (1.0 - k)));
            vec2 d = p - q;
            d.y = d.y > 0.0 ? d.y * 0.16 : d.y;
            sum += c * exp(-dot(d, d) * 0.3);
            continue;
        }
        float v = u - 0.5;
        float fade = 1.0 - smoothstep(0.9, 2.1, v);
        float grow = 1.0 - exp(-v * 2.6);
        float reach = size.y * (0.42 + 0.2 * h);
        if (length(p - top) > reach + 30.0)
            continue;
        for (int i = 0; i < 20; i++) {
            float g = float(i);
            float a = 6.28318 * (g + hash(g + f * 31.0) * 0.6) / 20.0;
            float r = reach * grow * (0.55 + 0.45 * hash(g * 2.3 + f * 17.0));
            vec2 q = top + vec2(cos(a), sin(a)) * r + vec2(0.0, 16.0 * v * v);
            vec2 d = p - q;
            float tw = 0.65 + 0.35 * sin(v * 22.0 + g * 5.0);
            sum += mix(vec3(1.0), c, min(1.0, v * 3.0)) * (exp(-dot(d, d) * 0.3) + 0.22 * exp(-dot(d, d) * 0.03)) * fade * tw;
        }
    }
    float a = clamp(max(sum.r, max(sum.g, sum.b)), 0.0, 1.0);
    fragColor = vec4(min(sum, vec3(1.0)), a) * qt_Opacity;
}
