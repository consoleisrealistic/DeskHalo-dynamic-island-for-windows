#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float w;
    float run;
    float t;
    vec4 c;
    vec2 size;
};

// Five round bars, 2 px apart. Each has its own speed.
void main() {
    vec2 p = qt_TexCoord0 * size;
    float i = clamp(floor(p.x / (w + 2.0)), 0.0, 4.0);
    float s = i < 0.5 ? 5.1 : i < 1.5 ? 3.7 : i < 2.5 ? 6.3 : i < 3.5 ? 4.4 : 5.6;
    float o = i < 0.5 ? 0.0 : i < 1.5 ? 1.7 : i < 2.5 ? 3.1 : i < 3.5 ? 0.6 : 2.3;
    float k = run > 0.5 ? 0.28 + 0.72 * abs(sin(t * s + o)) : 0.22;
    float half_h = max(w, size.y * k) * 0.5;
    vec2 q = abs(p - vec2(i * (w + 2.0) + w * 0.5, size.y * 0.5));
    float d = length(vec2(q.x, max(0.0, q.y - (half_h - w * 0.5)))) - w * 0.5;
    float px = max(fwidth(p.y), 0.0001);
    fragColor = c * clamp(0.5 - d / px, 0.0, 1.0) * qt_Opacity;
}
