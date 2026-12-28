#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float kind;
    float px;
    float eaten;   // 0 whole .. 1 gone
    float spin;
    vec4 pe;
    vec4 cw;
};

// Food, bowls and toys in the same soft clay as the pets.
vec3 col = vec3(0.0);
float al = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
vec2 turn(vec2 p, float a) { float c = cos(a), s = sin(a); return vec2(c * p.x + s * p.y, -s * p.x + c * p.y); }
float oval(vec2 p, vec2 r) { float a = length(p / r); return a < 0.02 ? -min(r.x, r.y) : a * (a - 1.0) / length(p / (r * r)); }

vec3 lit(vec3 alb, vec3 n, float gloss) {
    float d = 0.5 + 0.5 * dot(n, normalize(vec3(-0.42, 0.78, 0.62)));
    vec3 warm = mix(alb * alb * vec3(0.86, 0.72, 0.80) + alb * vec3(0.16, 0.13, 0.20), alb * 1.07, smoothstep(0.12, 0.92, d));
    float rim = pow(1.0 - clamp(n.z, 0.0, 1.0), 2.6);
    warm += (alb * 0.45 + 0.06) * rim * smoothstep(0.35, 0.95, d) * 0.55;
    warm += gloss * pow(clamp(dot(n, normalize(vec3(-0.35, 0.66, 0.9))), 0.0, 1.0), 26.0);
    return warm * mix(vec3(1.0), vec3(0.72, 0.76, 0.98), pe.w * 0.55);
}
// Lays a part on the picture. d is the distance to its edge, n its normal, sh how much it darkens what lies behind.
void lay(float d, vec3 n, vec3 alb, float gloss, float sh) {
    float s = sh * smoothstep(0.11, -0.03, d) * al;
    col *= 1.0 - s;
    float m = smoothstep(px, -px, d);
    col = mix(col, lit(alb, n, gloss), m);
    al = mix(al, 1.0, m);
}
vec3 dome(vec2 q) { float l = dot(q, q); return normalize(vec3(q, sqrt(max(0.0, 1.0 - l)) + 0.12)); }
void smoothe(vec2 p, vec2 c, vec2 r, float rot, vec3 alb, float gloss, float sh) {
    vec2 q = turn(p - c, rot);
    lay(oval(q, r), dome(turn(q / r, -rot)), alb, gloss, sh);
}
void flat_(float d, vec3 c, float k) { float m = smoothstep(px, -px, d) * k; col = mix(col, c, m); al = max(al, m); }
float seg(vec2 p, vec2 a, vec2 b) { vec2 q = p - a, e = b - a; return length(q - e * clamp(dot(q, e) / dot(e, e), 0.0, 1.0)); }
float box(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
vec3 bulge(vec2 p, vec2 b) { vec2 q = clamp(p / b, -1.0, 1.0); return normalize(vec3(q * abs(q), 0.75)); }
void bowl(vec2 p, vec3 c) {
    smoothe(p, vec2(0.0, -0.02), vec2(0.78, 0.20), 0.0, c * 0.62, 0.0, 0.0);
}
void rim(vec2 p, vec3 c) {
    float y = clamp((p.y + 0.62) / 0.60, 0.0, 1.0), w = 0.56 + 0.22 * y;
    float d = max(abs(p.x) - w, max(-p.y - 0.62, p.y + 0.02 - 0.0)) ;
    float cutt = -oval(p - vec2(0.0, -0.02), vec2(0.72, 0.155));
    d = max(min(d, oval(p - vec2(0.0, -0.02), vec2(0.78, 0.20))), cutt);
    d = max(d, oval(p - vec2(0.0, -0.05), vec2(0.80, 0.60)));
    lay(d - 0.01, normalize(vec3(p.x * 1.25, 0.25 + p.y * 0.5, 0.75)), c, 0.18, 0.0);
}

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * vec2(2.0, -2.0);
    int k = int(kind + 0.5);
    float left = 1.0 - eaten;
    // Bites are cut out from the top right.
    float bite = 9.0;
    if (eaten > 0.02 && k != 0 && k != 3 && k != 12 && k != 9) {
        float s = mix(1.55, -1.25, eaten);
        vec2 q = turn(p, -0.55);
        bite = -(q.x - s - 0.13 * abs(sin(q.y * 6.5)));
    }
    if (k == 0) {            // a bowl of dry food
        bowl(p, cw.rgb);
        if (left > 0.04) {
            for (int i = 0; i < 11; i++) {
                float f = float(i);
                vec2 c = vec2((fract(f * 0.618) - 0.5) * 1.05, 0.08 + 0.25 * (1.0 - abs(fract(f * 0.618) - 0.5) * 1.7) * hash(vec2(f, 3.0)) );
                c.y = mix(-0.14, c.y, left);
                smoothe(p, c, vec2(0.150, 0.115), f, mix(vec3(0.62, 0.38, 0.20), vec3(0.78, 0.50, 0.27), hash(vec2(f, 1.0))), 0.0, 0.22);
            }
        }
        rim(p, cw.rgb);
    } else if (k == 1) {     // a fish
        vec2 q = turn(p, 0.35);
        vec2 e = q - vec2(-0.66, 0.0);
        lay(max(abs(e.y) - 0.10 - max(0.0, -e.x + 0.10) * 0.95, abs(e.x + 0.06) - 0.20) * 0.8 - 0.03, normalize(vec3(0.0, e.y * 2.0, 0.9)), vec3(0.98, 0.52, 0.42), 0.1, 0.0);
        smoothe(q, vec2(0.10, 0.27), vec2(0.24, 0.13), 0.25, vec3(0.98, 0.52, 0.42), 0.1, 0.0);
        vec3 c = mix(vec3(1.0, 0.66, 0.52), vec3(1.0, 0.92, 0.86), smoothstep(0.02, -0.20, q.y));
        smoothe(q, vec2(0.10, 0.0), vec2(0.66, 0.34), 0.0, c, 0.35, 0.15);
        flat_(abs(length(q - vec2(0.28, 0.0)) - 0.26) - 0.012 + smoothstep(0.0, 0.1, q.x - 0.34) * 0.1, vec3(0.90, 0.42, 0.34), 0.7);
        flat_(length(q - vec2(0.50, 0.07)) - 0.062, vec3(0.10, 0.08, 0.10), 1.0); flat_(length(q - vec2(0.48, 0.10)) - 0.020, vec3(1.0), 1.0);
    } else if (k == 2) {     // a drumstick
        vec2 q = turn(p, 0.75);
        lay(seg(q, vec2(-0.78, 0.0), vec2(0.0, 0.0)) - 0.085, normalize(vec3(0.0, q.y * 8.0, 1.0)), vec3(1.0, 0.95, 0.86), 0.2, 0.0);
        smoothe(q, vec2(-0.80, 0.085), vec2(0.115), 0.0, vec3(1.0, 0.95, 0.86), 0.2, 0.0); smoothe(q, vec2(-0.80, -0.085), vec2(0.115), 0.0, vec3(1.0, 0.95, 0.86), 0.2, 0.0);
        smoothe(vec2(q.x, q.y * (1.0 - q.x * 0.28)), vec2(0.20, 0.0), vec2(0.60, 0.42), 0.0, vec3(0.86, 0.50, 0.22), 0.45, 0.25);
    } else if (k == 3 || k == 12) { // milk or water in a bowl
        bowl(p, cw.rgb);
        vec3 c = k == 3 ? vec3(1.0, 0.985, 0.95) : vec3(0.42, 0.78, 1.0);
        if (left > 0.03) { float y = mix(-0.13, -0.02, left); vec2 r = vec2(0.70, 0.145) * mix(0.72, 1.0, left); smoothe(p, vec2(0.0, y), r, 0.0, c, 0.0, 0.0); flat_(oval(p - vec2(-0.22, y + 0.045), vec2(0.20, 0.026)), vec3(1.0), k == 3 ? 0.9 : 0.55); }
        rim(p, cw.rgb);
    } else if (k == 4) {     // a biscuit
        vec2 q = turn(p, 0.2);
        float d = length(q) - 0.64 - 0.030 * cos(atan(q.y, q.x) * 14.0);
        lay(d, dome(q / 0.85), vec3(0.90, 0.63, 0.32), 0.05, 0.0);
        for (int i = 0; i < 6; i++) { float f = float(i); vec2 c = vec2(cos(f * 1.05 + 0.3), sin(f * 1.05 + 0.3)) * (0.28 + 0.12 * mod(f, 2.0)); smoothe(q, c, vec2(0.085, 0.075), f, vec3(0.40, 0.22, 0.13), 0.25, 0.15); }
    } else if (k == 5) {     // a bone
        vec2 q = turn(p, 0.6);
        vec3 c = vec3(1.0, 0.95, 0.85);
        lay(box(q, vec2(0.58, 0.155), 0.10), normalize(vec3(0.0, q.y * 5.0, 1.0)), c, 0.15, 0.0);
        for (int i = 0; i < 4; i++) { vec2 e = vec2(i < 2 ? -0.60 : 0.60, (i == 0 || i == 2) ? 0.155 : -0.155); smoothe(q, e, vec2(0.215), 0.0, c, 0.15, 0.0); }
        flat_(oval(q - vec2(0.0, 0.06), vec2(0.40, 0.030)), vec3(1.0), 0.6);
    } else if (k == 6) {     // a carrot
        vec2 q = turn(p, -0.75);
        for (int i = 0; i < 3; i++) { float a = (float(i) - 1.0) * 0.42; vec2 e = turn(q - vec2(0.0, 0.48), -a); smoothe(e, vec2(0.0, 0.20), vec2(0.085, 0.27), 0.0, vec3(0.36, 0.74, 0.32), 0.1, 0.15); }
        float w = 0.29 * sqrt(clamp((q.y + 0.86) / 1.36, 0.0, 1.0));
        lay(max(max(abs(q.x) - w, q.y - 0.46), -q.y - 0.86) * 0.85 - 0.045, normalize(vec3(q.x * 3.2, 0.2, 0.75)), vec3(1.0, 0.55, 0.18), 0.25, 0.25);
        flat_(min(min(seg(q, vec2(-0.22, 0.22), vec2(-0.06, 0.20)), seg(q, vec2(0.18, 0.02), vec2(0.03, 0.0))), seg(q, vec2(-0.13, -0.22), vec2(-0.02, -0.23))) - 0.016, vec3(0.86, 0.38, 0.08), 0.8);
    } else if (k == 7) {     // bamboo
        vec2 q = turn(p, -0.45);
        for (int i = 0; i < 3; i++) { float f = float(i); vec2 e = turn(q - vec2(0.06, 0.18 + f * 0.05), f == 0.0 ? -1.0 : f == 1.0 ? 0.95 : -0.35); smoothe(e, vec2(0.0, 0.36), vec2(0.095, 0.36), 0.0, vec3(0.36, 0.72, 0.30) * (0.9 + f * 0.08), 0.1, 0.15); }
        for (int i = 0; i < 3; i++) { float y = -0.62 + float(i) * 0.46; lay(box(q - vec2(0.0, y), vec2(0.135 + 0.02 * abs(q.y - y) / 0.23, 0.215), 0.05), normalize(vec3(q.x * 6.5, 0.15, 0.8)), vec3(0.55, 0.80, 0.34), 0.25, 0.2); }
    } else if (k == 8) {     // an apple
        lay(seg(p, vec2(0.0, 0.40), vec2(0.07, 0.74)) - 0.045, vec3(0.0, 0.2, 0.98), vec3(0.45, 0.28, 0.16), 0.0, 0.0);
        smoothe(p, vec2(0.25, 0.62), vec2(0.21, 0.095), 0.45, vec3(0.42, 0.76, 0.32), 0.1, 0.0);
        float dip = 0.10 * exp(-p.x * p.x * 16.0) * smoothstep(0.0, 0.5, p.y);
        smoothe(p + vec2(0.0, dip * 2.0), vec2(0.0, -0.10), vec2(0.62, 0.58), 0.0, mix(vec3(0.93, 0.22, 0.24), vec3(1.0, 0.55, 0.30), smoothstep(0.3, -0.6, p.y + p.x * 0.5) * 0.5), 0.55, 0.15);
    } else if (k == 9) {     // sunflower seeds
        for (int i = 0; i < 5; i++) {
            float f = float(i);
            if (left * 5.0 < f + 0.2) continue;
            vec2 c = vec2((f - 2.0) * 0.30 + (f > 2.5 ? -0.45 : 0.30) * (f > 2.5 ? 1.0 : 0.0), f > 2.5 ? 0.24 : -0.28);
            if (f < 2.5) c = vec2((f - 1.0) * 0.46, -0.28); else c = vec2((f - 3.5) * 0.50, 0.20);
            vec2 q = turn(p - c, (f - 2.0) * 0.45);
            vec2 e = q * vec2(1.0 + q.y * 0.9, 1.0);
            vec3 a = mix(vec3(0.20, 0.17, 0.17), vec3(0.95, 0.92, 0.86), smoothstep(0.40, 0.60, abs(fract(q.x * 7.5) - 0.5) * 2.0));
            lay(oval(e, vec2(0.185, 0.310)), dome(e / vec2(0.185, 0.310)), a, 0.25, 0.3);
        }
    } else if (k == 10) {    // broccoli
        lay(box(p - vec2(0.0, -0.42), vec2(0.155 + max(0.0, p.y + 0.30) * 0.5, 0.34), 0.08), normalize(vec3(p.x * 4.0, 0.1, 0.8)), vec3(0.62, 0.82, 0.42), 0.0, 0.0);
        for (int i = 0; i < 6; i++) { float f = float(i); vec2 c = f < 3.0 ? vec2((f - 1.0) * 0.36, 0.30 + 0.13 * (1.0 - abs(f - 1.0))) : vec2((f - 4.0) * 0.36, 0.06); smoothe(p, c, vec2(0.265) * (1.0 + 0.05 * sin(atan(p.y - c.y, p.x - c.x) * 9.0)), 0.0, vec3(0.28, 0.62, 0.26) * (0.92 + 0.05 * mod(f, 3.0)), 0.0, 0.25); }
    } else if (k == 11) {    // a hazelnut
        smoothe(p * vec2(1.0 + p.y * 0.16, 1.0), vec2(0.0, -0.06), vec2(0.55, 0.62), 0.0, vec3(0.78, 0.50, 0.26), 0.4, 0.0);
        lay(max(oval(p - vec2(0.0, 0.20), vec2(0.56, 0.42)), 0.16 - p.y + 0.05 * abs(sin(p.x * 11.0))), normalize(vec3(p.x, 0.7, 0.6)), vec3(0.55, 0.36, 0.20), 0.0, 0.25);
        smoothe(p, vec2(0.0, 0.64), vec2(0.055, 0.105), 0.0, vec3(0.45, 0.28, 0.15), 0.0, 0.0);
    } else if (k == 13) {    // a ball that rolls
        smoothe(p, vec2(0.0), vec2(0.80), 0.0, cw.rgb, 0.7, 0.0);
        vec2 q = turn(p, spin);
        float d = abs(q.x + 0.42 * (0.64 - q.y * q.y)) - 0.075, e = abs(q.x - 0.42 * (0.64 - q.y * q.y)) - 0.075;
        float m = smoothstep(px, -px, max(min(d, e), length(p) - 0.80));
        col = mix(col, lit(vec3(1.0, 0.97, 0.92), dome(p / 0.8), 0.7), m);
    } else if (k == 14) {    // a steamed bun
        smoothe(p, vec2(0.0, -0.10), vec2(0.72, 0.56), 0.0, vec3(1.0, 0.95, 0.88), 0.05, 0.0);
        for (int i = 0; i < 5; i++) { float a = (float(i) - 2.0) * 0.55; flat_(seg(p, vec2(sin(a) * 0.05, 0.40), vec2(sin(a) * 0.42, 0.40 - 0.26 * cos(a * 0.8))) - 0.014, vec3(0.86, 0.76, 0.66), 0.8); }
        smoothe(p, vec2(0.0, 0.42), vec2(0.085, 0.060), 0.0, vec3(1.0, 0.70, 0.72), 0.0, 0.1);
    } else {                 // a feather on a string, for the cat
        vec2 q = turn(p, 0.5);
        float w = 0.26 * sqrt(clamp((q.y + 0.75) / 0.5, 0.0, 1.0)) * sqrt(clamp((0.80 - q.y) / 0.9, 0.0, 1.0));
        lay(max(abs(q.x) - w * (1.0 + 0.10 * sin(q.y * 38.0 + abs(q.x) * 20.0)), abs(q.y) - 0.80) * 0.8, normalize(vec3(q.x * 2.5, 0.1, 0.8)), mix(cw.rgb, vec3(1.0), smoothstep(0.1, 0.8, q.y) * 0.5), 0.1, 0.0);
        flat_(seg(q, vec2(0.0, -0.92), vec2(0.0, 0.66)) - 0.016, vec3(1.0, 0.95, 0.88), 0.95);
    }
    float cutm = smoothstep(-px, px, bite);
    al *= cutm;
    fragColor = vec4(clamp(col, 0.0, 1.0) * al, al) * qt_Opacity;
}
