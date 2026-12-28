#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float side;
    float core;
    float phase;
    float lvl;
    float live;
    float spin;
    float part;
    vec4 c1;
    vec4 c2;
};

const float TAU = 6.2831853;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

// Three soft skins around the button. Every wave goes round a whole number of times, so the start over cannot be seen.
void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * side;
    float d = length(p);
    float a = atan(p.x, -p.y);
    float t = phase * TAU;
    vec3 col = vec3(0.0);
    float al = 0.0;
    for (int i = 0; i < 3; i++) {
        float k = float(i);
        float wob = sin(a * (3.0 + k) + t * (3.0 + k * 2.0)) * 0.5 + sin(a * (5.0 - k) - t * (4.0 + k)) * 0.3 + sin(a * 2.0 + t * (2.0 + k)) * 0.2;
        float breath = 0.5 + 0.5 * sin(t * 2.0 + k * 2.1);
        float reach = core * (0.05 + k * 0.05 + live * (0.05 + lvl * (0.16 + k * 0.13)) + (1.0 - live) * 0.015 * breath);
        float r = core + reach * (1.0 + wob * (0.25 + 0.75 * live));
        float s = smoothstep(r + 1.6, r - 1.6, d) * (0.34 - k * 0.09) * (0.45 + 0.55 * live);
        vec3 c = mix(c1.rgb, c2.rgb, clamp(0.5 + 0.5 * sin(a + t * (1.0 + k) + k * 1.7), 0.0, 1.0));
        col = col * (1.0 - s) + c * s;
        al = al * (1.0 - s) + s;
    }
    // Looking for the name: a comet runs round the button.
    float ring = 1.0 - smoothstep(0.9, 2.1, abs(d - core - 7.0));
    float u = fract(a / TAU + 1.0);
    float tail = fract(phase * 24.0 - u);
    float comet = pow(1.0 - tail, 2.6) * ring * spin;
    vec3 cc = mix(c2.rgb, vec3(1.0), pow(1.0 - tail, 14.0));
    col = col * (1.0 - comet) + cc * comet;
    al = al * (1.0 - comet) + comet;
    // How much has been heard so far.
    float seen = ring * (1.0 - spin) * live;
    float fill = seen * (u < part ? 0.95 : 0.14);
    col = col * (1.0 - fill) + vec3(1.0) * fill;
    al = al * (1.0 - fill) + fill;
    float n = (hash(gl_FragCoord.xy) - 0.5) / 255.0;
    fragColor = vec4(max(col + n * al, 0.0), al) * qt_Opacity;
}
