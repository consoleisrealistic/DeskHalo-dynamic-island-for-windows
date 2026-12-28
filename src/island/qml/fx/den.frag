#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float kind;
    float px;
    float t;
    float night;   // 0 day .. 1 night
    float dusk;    // 0 .. 1 around sunrise and sunset
    float wheel;   // angle of the running wheel
    float wide;    // width divided by height
    vec4 pe;
};

// Where the pets live. One picture per animal, lit by the time of day.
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
float fluff(vec2 p, float a) { return (noise(p * 58.0) - 0.5) * a * 0.75 + (noise(p * 21.0) - 0.5) * a * 0.55; }
void smoothe(vec2 p, vec2 c, vec2 r, float rot, vec3 alb, float gloss, float sh) {
    vec2 q = turn(p - c, rot);
    lay(oval(q, r), dome(turn(q / r, -rot)), alb, gloss, sh);
}
void flat_(float d, vec3 c, float k) { float m = smoothstep(px, -px, d) * k; col = mix(col, c, m); al = max(al, m); }
float seg(vec2 p, vec2 a, vec2 b) { vec2 q = p - a, e = b - a; return length(q - e * clamp(dot(q, e) / dot(e, e), 0.0, 1.0)); }
float box(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
void fill(vec3 c, float m) { col = mix(col, c, clamp(m, 0.0, 1.0)); }

vec3 sky(vec2 p) {
    vec3 day = mix(vec3(0.80, 0.93, 1.0), vec3(0.42, 0.70, 0.98), clamp(p.y * 0.6 + 0.35, 0.0, 1.0));
    vec3 eve = mix(vec3(1.0, 0.72, 0.52), vec3(0.50, 0.42, 0.78), clamp(p.y * 0.7 + 0.35, 0.0, 1.0));
    vec3 drk = mix(vec3(0.17, 0.18, 0.36), vec3(0.055, 0.055, 0.15), clamp(p.y * 0.7 + 0.35, 0.0, 1.0));
    vec3 c = mix(mix(day, eve, dusk), drk, night);
    // Stars, the moon and the sun
    vec2 g = floor(p * 11.0), f = fract(p * 11.0) - 0.5;
    float h = hash(g);
    vec2 o = vec2(hash(g + 3.1), hash(g + 7.7)) * 0.6 - 0.3;
    c += vec3(0.95, 0.95, 1.0) * step(0.80, h) * smoothstep(0.075, 0.0, length(f - o)) * night * (0.55 + 0.45 * sin(t * (0.8 + h * 1.5) + h * 40.0));
    return c;
}
void lamp(vec2 p, vec2 c, float r) {
    float d = length(p - c);
    col += mix(vec3(1.0, 0.90, 0.60) * 0.35, vec3(0.60, 0.65, 1.0) * 0.16, night) * exp(-d * d / (r * r * 7.0));
    float m = smoothstep(px, -px, d - r);
    float cut_ = smoothstep(-px, px, length(p - c - vec2(r * 0.52, r * 0.34)) - r * 0.92);
    fill(mix(vec3(1.0, 0.95, 0.72), vec3(1.0, 0.93, 0.72), night), m * mix(1.0, cut_, night));
}
void cloud(vec2 p, vec2 c, float s, float k) {
    vec2 q = (p - c) / s;
    float d = min(min(length(q) - 0.5, length(q - vec2(0.48, -0.10)) - 0.38), min(length(q + vec2(0.50, 0.12)) - 0.34, length(q - vec2(0.12, 0.22)) - 0.40));
    d = max(d, -q.y - 0.30);
    fill(mix(vec3(1.0), vec3(1.0, 0.80, 0.74), dusk), smoothstep(0.05, -0.05, d) * k * (1.0 - night * 0.86));
}

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * vec2(2.0 * wide, -2.0);
    int k = int(kind + 0.5);
    al = 1.0;
    float dim = mix(1.0, 0.72, night), g = -0.30;
    col = sky(p);
    if (k == 2) {            // a bamboo grove
        lamp(p, vec2(wide * 0.62, 0.66), 0.105);
        cloud(p, vec2(mod(t * 0.012 + 0.3, 3.4) - 1.7, 0.62), 0.20, 0.9); cloud(p, vec2(mod(t * 0.008 + 2.0, 3.4) - 1.7, 0.36), 0.14, 0.6);
        vec3 mist = mix(mix(vec3(0.66, 0.86, 0.82), vec3(0.86, 0.66, 0.66), dusk), vec3(0.15, 0.18, 0.33), night);
        fill(mist, smoothstep(px * 2.0, -px * 2.0, p.y - 0.10 - 0.18 * sin(p.x * 2.1 + 0.6)));
        fill(mist * mix(vec3(0.80, 0.92, 0.84), vec3(0.8), night), smoothstep(px * 2.0, -px * 2.0, p.y + 0.06 - 0.12 * sin(p.x * 3.0 + 2.6)));
        for (int i = 0; i < 9; i++) {
            float f = float(i), far = f < 4.0 ? 1.0 : 0.0;
            float x = far > 0.5 ? -wide + 0.22 + f * wide * 0.56 : (f < 7.0 ? -wide + 0.09 + (f - 4.0) * 0.165 : wide - 0.10 - (f - 7.0) * 0.17);
            float w = mix(0.046, 0.026, far) * (0.85 + 0.3 * hash(vec2(f, 2.0)));
            float bend = sin(t * 0.5 + f) * 0.012 * (p.y + 0.4);
            float X = p.x - x - bend - (hash(vec2(f, 9.0)) - 0.5) * 0.05 * p.y;
            float seg_ = 0.30 + 0.08 * hash(vec2(f, 5.0)), n = fract((p.y + f * 0.37) / seg_) - 0.5;
            float d = abs(X) - w * (1.0 + 0.16 * smoothstep(0.40, 0.5, abs(n)));
            vec3 c = mix(vec3(0.50, 0.78, 0.36), vec3(0.42, 0.68, 0.34), hash(vec2(f, 4.0)));
            c = mix(c, mist * vec3(0.80, 1.02, 0.80), far * 0.62);
            c *= 1.0 - 0.30 * smoothstep(0.465, 0.49, abs(n));
            float m = smoothstep(px, -px, d) * step(g - 0.04, p.y);
            fill(lit(c, normalize(vec3(X / w, 0.15, 0.7)), 0.08) * dim, m);
            // Leaves
            for (int j = 0; j < 2; j++) {
                float s = j == 0 ? 1.0 : -1.0, yy = (floor((0.2 + 0.36 * float(j) + hash(vec2(f, 6.0)) * 0.3 + f * 0.37) / seg_) + 1.0) * seg_ - f * 0.37;
                vec2 q = turn(p - vec2(x + bend, yy), s * (-0.95 - 0.10 * sin(t * 0.9 + f + float(j))));
                float l = mix(0.17, 0.09, far);
                float e = oval(q - vec2(0.0, l), vec2(l * 0.24, l));
                fill(mix(vec3(0.32, 0.66, 0.30), mist * vec3(0.7, 1.0, 0.7), far * 0.55) * (0.86 + 0.28 * smoothstep(0.0, 0.02, q.x)) * dim, smoothstep(px, -px, e));
            }
        }
        float y = g + 0.025 * sin(p.x * 5.0);
        vec3 gr = mix(vec3(0.50, 0.76, 0.40), vec3(0.34, 0.60, 0.32), smoothstep(y, -1.0, p.y));
        gr = mix(gr, vec3(0.86, 0.78, 0.55) * 0.95, smoothstep(0.16, -0.16, oval(p - vec2(0.05, -0.72), vec2(wide * 0.86, 0.20))) * 0.55);
        fill(gr * mix(vec3(1.0), vec3(1.0, 0.82, 0.74), dusk) * dim * mix(vec3(1.0), vec3(0.62, 0.74, 1.0), night), smoothstep(px, -px, p.y - y - 0.022 * abs(sin(p.x * 42.0 + sin(p.x * 13.0) * 2.0)) * step(-0.4, p.y)));
        smoothe(p, vec2(-wide * 0.60, g - 0.02), vec2(0.26, 0.17), 0.0, vec3(0.66, 0.68, 0.72) * dim, 0.05, 0.0);
        smoothe(p, vec2(-wide * 0.60 + 0.21, g - 0.075), vec2(0.13, 0.085), 0.0, vec3(0.60, 0.62, 0.67) * dim, 0.05, 0.12);
        smoothe(p, vec2(wide * 0.56, -0.60), vec2(0.40, 0.115), 0.0, vec3(0.42, 0.70, 0.34) * dim, 0.0, 0.10);
        for (int i = 0; i < 7; i++) { float f = float(i); smoothe(p, vec2(wide * 0.56 + (f - 3.0) * 0.115, -0.60 + 0.03 * sin(f * 2.4)), vec2(0.105, 0.034), (f - 3.0) * 0.28 + 0.1, mix(vec3(0.44, 0.74, 0.36), vec3(0.58, 0.82, 0.42), hash(vec2(f, 1.0))) * dim, 0.0, 0.08); }
    } else if (k == 1) {     // a garden with a dog house
        lamp(p, vec2(wide * 0.60, 0.66), 0.115);
        cloud(p, vec2(mod(t * 0.014 + 0.9, 3.4) - 1.7, 0.60), 0.24, 0.95); cloud(p, vec2(mod(t * 0.009 + 2.6, 3.4) - 1.7, 0.34), 0.16, 0.7);
        vec3 tint = mix(vec3(1.0), vec3(1.0, 0.80, 0.72), dusk) * mix(vec3(1.0), vec3(0.36, 0.45, 0.72), night);
        fill(vec3(0.60, 0.84, 0.52) * tint, smoothstep(px * 2.0, -px * 2.0, p.y - 0.00 - 0.13 * sin(p.x * 2.3 + 1.2)));
        fill(vec3(0.50, 0.78, 0.44) * tint, smoothstep(px * 2.0, -px * 2.0, p.y + 0.12 - 0.09 * sin(p.x * 2.7 + 3.6)));
        // Fence
        float fx = mod(p.x + 0.09, 0.18) - 0.09;
        float fd = min(max(abs(fx) - 0.055, max(p.y - (g + 0.30 - abs(fx) * 0.55), g - 0.04 - p.y)), max(min(abs(p.y - g - 0.08), abs(p.y - g - 0.20)) - 0.020, 0.0));
        fill(vec3(1.0, 0.985, 0.95) * mix(1.0, 0.90, smoothstep(-0.05, 0.05, fx)) * mix(vec3(1.0), tint, 0.9), smoothstep(px, -px, fd));
        // House
        vec2 q = p - vec2(-wide * 0.56, g + 0.10);
        lay(box(q - vec2(0.0, 0.03), vec2(0.265, 0.235), 0.03), normalize(vec3(q.x * 0.9, 0.2, 0.9)), vec3(0.98, 0.86, 0.68) * dim, 0.0, 0.18);
        lay(max(box(q - vec2(0.0, -0.08), vec2(0.135, 0.18), 0.13), -0.206 - q.y), vec3(0.0, 0.0, 1.0), vec3(0.36, 0.23, 0.18) * dim, 0.0, 0.0);
        float rf = max(abs(q.x) * 0.72 + q.y - 0.52, -(abs(q.x) * 0.72 + q.y - 0.36));
        rf = max(max(rf, abs(q.x) - 0.40), -q.y + 0.08) * 0.82 - 0.02;
        lay(rf, normalize(vec3(sign(q.x) * 0.45, 0.6, 0.6)), vec3(0.95, 0.36, 0.34) * dim, 0.12, 0.2);
        smoothe(q, vec2(0.0, 0.235), vec2(0.050), 0.0, vec3(1.0, 0.82, 0.35) * dim, 0.3, 0.1);
        float y = g + 0.012 * sin(p.x * 7.0);
        vec3 gr = mix(vec3(0.56, 0.82, 0.42), vec3(0.38, 0.68, 0.34), smoothstep(y, -1.0, p.y));
        gr *= 0.97 + 0.06 * step(0.5, fract(p.x * 1.6 + p.y * 1.2));
        fill(gr * tint * 1.02, smoothstep(px, -px, p.y - y - 0.024 * abs(sin(p.x * 46.0 + sin(p.x * 11.0) * 2.0)) * step(-0.4, p.y)));
        for (int i = 0; i < 9; i++) {
            float f = float(i); vec2 c = vec2((hash(vec2(f, 1.0)) * 2.0 - 1.0) * wide * 0.94, -0.40 - 0.52 * hash(vec2(f, 2.0)));
            if (abs(c.y + 0.70) < 0.12) c.y = -0.92;
            float d = length(p - c) - 0.030 * (0.72 + 0.28 * cos(atan(p.y - c.y, p.x - c.x) * 5.0 + f));
            fill((hash(vec2(f, 3.0)) > 0.5 ? vec3(1.0, 0.72, 0.82) : vec3(1.0)) * tint, smoothstep(px, -px, d)); fill(vec3(1.0, 0.82, 0.30) * tint, smoothstep(px, -px, length(p - c) - 0.010));
        }
        smoothe(p, vec2(wide * 0.56, -0.62), vec2(0.40, 0.125), 0.0, vec3(0.36, 0.55, 0.86) * dim, 0.0, 0.14);
        smoothe(p, vec2(wide * 0.56, -0.595), vec2(0.31, 0.080), 0.0, vec3(0.98, 0.95, 0.90) * dim, 0.0, 0.10);
    } else if (k == 0) {     // a living room
        vec3 wall = mix(vec3(0.97, 0.87, 0.80), vec3(0.93, 0.80, 0.76), smoothstep(0.9, -0.3, p.y));
        wall *= 0.985 + 0.03 * step(0.5, fract(p.x * 4.2));
        wall *= mix(vec3(1.0), vec3(0.44, 0.40, 0.60), night) * mix(vec3(1.0), vec3(1.02, 0.90, 0.82), dusk);
        vec2 q = p - vec2(-wide * 0.16, 0.42);
        vec3 out_ = col;
        col = sky(q * 1.5);
        lamp(q, vec2(0.20, 0.14), 0.085);
        cloud(q, vec2(mod(t * 0.010, 1.6) - 0.8, -0.02), 0.13, 0.9);
        fill(mix(vec3(0.55, 0.78, 0.55), vec3(0.16, 0.20, 0.34), night), smoothstep(px, -px, q.y + 0.22 - 0.06 * sin(q.x * 7.0)));
        float win = box(q, vec2(0.40, 0.33), 0.05);
        fill(wall, smoothstep(-px, px, win));
        float fr = min(abs(win) - 0.022, max(min(abs(q.x), abs(q.y)) - 0.011, win));
        fill(vec3(1.0, 0.98, 0.95) * mix(vec3(1.0), vec3(0.50, 0.48, 0.66), night), smoothstep(px, -px, fr));
        for (int i = 0; i < 2; i++) { float s = i == 0 ? -1.0 : 1.0; float e = q.x * s - 0.44; float d = max(abs(e) - 0.085 - 0.035 * smoothstep(0.1, 0.4, q.y) , abs(q.y - 0.0) - 0.42); lay(d - 0.01, normalize(vec3(sin(e * 70.0) * 0.55, 0.1, 0.8)), vec3(0.95, 0.55, 0.52) * dim, 0.0, 0.10); }
        lay(box(q - vec2(0.0, 0.415), vec2(0.60, 0.018), 0.018), normalize(vec3(0.0, 0.6, 0.6)), vec3(0.72, 0.48, 0.32) * dim, 0.2, 0.1);
        // Moon or sun light on the wall and the floor
        vec3 wood = mix(vec3(0.80, 0.57, 0.40), vec3(0.72, 0.49, 0.34), noise(vec2(p.x * 3.0, p.y * 26.0)));
        wood *= 1.0 - 0.16 * smoothstep(0.03, 0.0, abs(fract((p.x / (0.55 - p.y) + 4.0) * 1.7) - 0.5) - 0.0) * 1.0;
        wood *= mix(vec3(1.0), vec3(0.52, 0.47, 0.66), night);
        fill(wood, smoothstep(px, -px, p.y - g));
        fill(vec3(1.0, 0.97, 0.93) * mix(vec3(1.0), vec3(0.46, 0.43, 0.60), night), smoothstep(px, -px, abs(p.y - g - 0.025) - 0.025));
        // Cat tree
        vec2 c = p - vec2(wide * 0.68, g - 0.10);
        lay(box(c, vec2(0.20, 0.035), 0.03), normalize(vec3(0.0, 0.5, 0.7)), vec3(0.80, 0.66, 0.54) * dim, 0.0, 0.14);
        lay(box(c - vec2(0.03, 0.36), vec2(0.045, 0.34), 0.02), normalize(vec3((c.x - 0.03) * 16.0, 0.1, 0.8)), vec3(0.90, 0.78, 0.60) * (0.88 + 0.12 * step(0.4, fract(c.y * 22.0 + c.x * 3.0))) * dim, 0.0, 0.1);
        lay(box(c - vec2(-0.02, 0.36), vec2(0.17, 0.030), 0.03), normalize(vec3(0.0, 0.5, 0.7)), vec3(0.95, 0.60, 0.56) * dim, 0.0, 0.2);
        smoothe(c, vec2(0.03, 0.73), vec2(0.205, 0.060), 0.0, vec3(0.95, 0.60, 0.56) * dim, 0.0, 0.2);
        float sw = sin(t * 1.1) * 0.03;
        flat_(seg(c, vec2(-0.14, 0.33), vec2(-0.14 + sw, 0.17)) - 0.004, vec3(0.9) * dim, 1.0); smoothe(c, vec2(-0.14 + sw, 0.145), vec2(0.036), 0.0, vec3(1.0, 0.80, 0.32) * dim, 0.2, 0.1);
        // Rug and cushion
        smoothe(p, vec2(-0.12, -0.74), vec2(wide * 0.72, 0.17), 0.0, vec3(0.99, 0.94, 0.88) * dim, 0.0, 0.08);
        float rg = oval(p - vec2(-0.12, -0.74), vec2(wide * 0.72, 0.17));
        fill(vec3(0.95, 0.62, 0.58) * dim, smoothstep(px, -px, abs(rg + 0.045) - 0.012) * 0.85);
        smoothe(p, vec2(wide * 0.52, -0.66), vec2(0.38, 0.120), 0.0, vec3(0.56, 0.50, 0.82) * dim, 0.0, 0.14); smoothe(p, vec2(wide * 0.52, -0.635), vec2(0.29, 0.075), 0.0, vec3(0.72, 0.66, 0.94) * dim, 0.0, 0.10);
    } else {                 // a cosy hamster home
        vec3 wall = mix(vec3(1.0, 0.91, 0.72), vec3(0.98, 0.82, 0.60), smoothstep(0.9, -0.3, p.y)) * mix(vec3(1.0), vec3(0.46, 0.42, 0.62), night) * mix(vec3(1.0), vec3(1.0, 0.88, 0.80), dusk);
        vec3 s = col;
        vec2 q = p - vec2(wide * 0.50, 0.50);
        lamp(q, vec2(0.07, 0.05), 0.075);
        cloud(q, vec2(mod(t * 0.010, 0.9) - 0.45, -0.08), 0.10, 0.9);
        float w = length(q) - 0.265;
        fill(wall, smoothstep(-px, px, w));
        lay(abs(w - 0.02) - 0.026, normalize(vec3(q * 2.0, 0.8)), vec3(0.86, 0.60, 0.36) * dim, 0.2, 0.12);
        fill(vec3(0.86, 0.60, 0.36) * dim, smoothstep(px, -px, max(min(abs(q.x), abs(q.y)) - 0.010, w)));
        // Garland
        for (int i = 0; i < 8; i++) { float f = float(i); vec2 c = vec2(-wide + 0.10 + f * 0.155, 0.93 - 0.10 * sin(3.1416 * f / 7.0)); vec2 e = p - c; fill((mod(f, 3.0) < 0.5 ? vec3(1.0, 0.52, 0.50) : mod(f, 3.0) < 1.5 ? vec3(0.50, 0.80, 0.92) : vec3(1.0, 0.86, 0.46)) * dim, smoothstep(px, -px, max(abs(e.x) - 0.058 * clamp((e.y + 0.10) / 0.10, 0.0, 1.0), max(e.y, -e.y - 0.095)))); }
        // Wheel
        vec2 c = p - vec2(-wide * 0.50, 0.10);
        float R = 0.40, l = length(c);
        flat_(min(seg(c, vec2(0.0), vec2(-0.24, -0.50)), seg(c, vec2(0.0), vec2(0.24, -0.50))) - 0.022, vec3(0.70, 0.52, 0.86) * dim, 1.0);
        fill(vec3(0.90, 0.80, 0.98) * dim, smoothstep(px, -px, l - R) * 0.42);
        vec2 e = turn(c, wheel);
        float a = atan(e.y, e.x);
        float sp = abs(fract(a / 6.2831853 * 8.0) - 0.5) / 8.0 * 6.2831853 * l;
        flat_(max(sp - 0.009, l - R), vec3(0.78, 0.62, 0.92) * dim, 0.9);
        lay(abs(l - R) - 0.030, normalize(vec3(c * 1.6, 0.8)), vec3(0.76, 0.58, 0.92) * dim, 0.25, 0.08);
        smoothe(c, vec2(0.0), vec2(0.050), 0.0, vec3(1.0, 0.82, 0.40) * dim, 0.4, 0.1);
        // Shavings
        float y = g + 0.030 * sin(p.x * 4.0 + 1.0) + 0.012 * sin(p.x * 17.0);
        vec3 gr = mix(vec3(0.98, 0.86, 0.62), vec3(0.90, 0.72, 0.46), smoothstep(y, -1.0, p.y));
        gr *= 0.92 + 0.16 * noise(turn(p, 0.6) * vec2(16.0, 46.0)) ;
        fill(gr * mix(vec3(1.0), vec3(0.56, 0.50, 0.70), night), smoothstep(px, -px, p.y - y));
        // Little house
        vec2 h = p - vec2(wide * 0.66, g + 0.10);
        lay(max(box(h - vec2(0.0, 0.0), vec2(0.23, 0.21), 0.10), -h.y - 0.17), normalize(vec3(h.x * 1.6, 0.2, 0.9)), vec3(1.0, 0.95, 0.86) * dim, 0.0, 0.14);
        lay(max(length(h - vec2(0.0, -0.06)) - 0.105, -h.y - 0.17), vec3(0.0, 0.0, 1.0), vec3(0.42, 0.27, 0.20) * dim, 0.0, 0.0);
        lay(max(oval(h - vec2(0.0, 0.12), vec2(0.33, 0.25)), 0.10 - h.y + h.x * h.x * 0.4), normalize(vec3(h.x * 2.0, h.y * 1.6, 0.8)), vec3(0.95, 0.38, 0.36) * dim, 0.25, 0.2);
        smoothe(h, vec2(-0.13, 0.22), vec2(0.046, 0.038), 0.4, vec3(1.0, 0.96, 0.92) * dim, 0.0, 0.0); smoothe(h, vec2(0.06, 0.29), vec2(0.052, 0.038), 0.0, vec3(1.0, 0.96, 0.92) * dim, 0.0, 0.0); smoothe(h, vec2(0.19, 0.18), vec2(0.036, 0.034), 0.0, vec3(1.0, 0.96, 0.92) * dim, 0.0, 0.0);
        smoothe(p, vec2(wide * 0.50, -0.66), vec2(0.36, 0.110), 0.0, vec3(0.94, 0.70, 0.74) * dim, 0.0, 0.12); smoothe(p, vec2(wide * 0.50, -0.64), vec2(0.27, 0.068), 0.0, vec3(1.0, 0.88, 0.88) * dim, 0.0, 0.08);
    }
    // A soft shade at the edges keeps the eye on the pet.
    col *= 1.0 - 0.20 * smoothstep(0.75, 1.55, length(p / vec2(wide, 1.0)));
    float nz = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715)))) - 0.5;
    float edge = smoothstep(px, -px, box(p, vec2(wide, 1.0), pe.x));
    fragColor = vec4(clamp(col + nz / 255.0, 0.0, 1.0), 1.0) * edge * qt_Opacity;
}
