#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    vec2 body;
    float rad;
    float phase;
    float mode;
    float bands;
    float glow;
    float thick;
    float level;
    float shape;
    float lvl;
    float beat;
    float below;
    vec2 ear;
    vec4 c1;
    vec4 c2;
    vec4 c3;
};

const float PI = 3.14159265;

float box(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

vec3 hue(float h) {
    return clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }

float noise(float x) {
    float i = floor(x), f = fract(x);
    return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

vec3 pal(float t) {
    t = fract(t) * 3.0;
    if (t < 1.0) return mix(c1.rgb, c2.rgb, smoothstep(0.0, 1.0, t));
    if (t < 2.0) return mix(c2.rgb, c3.rgb, smoothstep(0.0, 1.0, t - 1.0));
    return mix(c3.rgb, c1.rgb, smoothstep(0.0, 1.0, t - 2.0));
}

float arc(vec2 p, vec2 b, float r) {
    vec2 i = max(b - r, vec2(0.0));
    vec2 q = clamp(p, -i, i);
    vec2 e = p - q;
    float A = i.x, C = PI * r * 0.5, Sx = 2.0 * i.x, Sy = 2.0 * i.y;
    float P = 2.0 * Sx + 2.0 * Sy + 4.0 * C;
    if (dot(e, e) < 1e-6) {
        float dx = b.x - abs(p.x), dy = b.y - abs(p.y);
        if (dx < dy) e = vec2(sign(p.x + 1e-4), 0.0);
        else e = vec2(0.0, sign(p.y + 1e-4));
        q = p;
    }
    float s;
    bool ex = abs(e.x) > 1e-4, ey = abs(e.y) > 1e-4;
    if (!ex && e.y < 0.0) s = q.x >= 0.0 ? q.x : P + q.x;
    else if (ex && ey && e.x > 0.0 && e.y < 0.0) s = A + r * atan(e.x, -e.y);
    else if (!ey && e.x > 0.0) s = A + C + (q.y + i.y);
    else if (ex && ey && e.x > 0.0 && e.y > 0.0) s = A + C + Sy + r * atan(e.y, e.x);
    else if (!ex && e.y > 0.0) s = A + 2.0 * C + Sy + (i.x - q.x);
    else if (ex && ey && e.x < 0.0 && e.y > 0.0) s = A + 2.0 * C + Sy + Sx + r * atan(-e.x, e.y);
    else if (!ey && e.x < 0.0) s = A + 3.0 * C + Sy + Sx + (i.y - q.y);
    else s = A + 3.0 * C + 2.0 * Sy + Sx + r * atan(-e.y, -e.x);
    return s / P;
}

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * size;
    float r = min(rad, min(body.x, body.y) * 0.5);
    bool open = shape > 0.5;
    if (shape > 1.5) p.y = -p.y;
    float d, u, L;
    vec2 b = body * 0.5;
    if (open) {
        vec2 c = vec2(0.0, -b.y);
        vec2 he = vec2(b.x, body.y);
        r = min(rad, min(b.x, body.y));
        d = box(p - c, he, r);
        // Flared: the edge follows the round sweep into the edge of the screen.
        float ex = abs(p.x) - b.x, ey = p.y + b.y;
        if (ear.x > 0.5 && ey < ear.y && ex > -ear.x) {
            vec2 v = vec2((ear.x - ex) / ear.x, max(ear.y - ey, 0.0) / ear.y);
            float f = max(length(v), 1e-3);
            d = (1.0 - f) * f / max(length(v / ear), 1e-4);
        }
        float iy = he.y - r;
        float Pfull = 4.0 * max(he.x - r, 0.0) + 4.0 * iy + 2.0 * PI * r;
        float s0 = (max(he.x - r, 0.0) + PI * r * 0.5 + iy) / Pfull;
        L = 2.0 * (body.y - r) + PI * r + 2.0 * max(b.x - r, 0.0);
        u = (arc(p - c, he, r) - s0) * Pfull / L;
        if (p.y < -b.y + 0.5) u = p.x > 0.0 ? 0.0 : 1.0;
        u = clamp(u, 0.0, 1.0);
    } else {
        d = box(p, b, r);
        u = arc(p, b, r);
        L = 4.0 * max(b.x - r, 0.0) + 4.0 * max(b.y - r, 0.0) + 2.0 * PI * r;
    }
    vec3 col;
    float amp = 1.0;
    float spread = glow;
    if (mode < 0.5) {
        float w = 0.5 + 0.5 * sin((u * bands - phase) * 6.2831853);
        col = pal(u - phase * 0.35);
        amp = 0.12 + 0.88 * pow(w, 1.6);
    } else if (mode < 1.5) {
        col = pal(u * max(1.0, bands * 0.5) - phase);
    } else if (mode < 2.5) {
        col = hue(u - phase);
    } else if (mode < 3.5) {
        col = pal(phase);
    } else if (mode < 4.5) {
        col = pal(u);
        amp = 0.3 + 0.7 * (0.5 + 0.5 * sin(phase * 6.2831853));
    } else if (mode < 5.5) {
        col = pal(u);
    } else if (mode < 6.5) {
        float h, k;
        if (open) {
            h = fract(phase * 0.8) * 1.4 - 0.2;
            k = (h - u) * L;
        } else {
            h = fract(phase);
            k = fract(h - u) * L;
        }
        float tail = k >= 0.0 ? exp(-k / max(18.0, L * 0.2)) : exp(k / 7.0);
        col = mix(pal(u), vec3(1.0), pow(tail, 6.0) * 0.6);
        amp = 0.05 + 0.95 * tail;
    } else if (mode < 7.5) {
        float k = 0.5 * (0.5 - 0.5 * cos(phase * 6.2831853));
        float da = abs(u - k) * L, db = abs(u - (1.0 - k)) * L;
        float w = max(L * 0.07, 10.0);
        float g = exp(-da * da / (w * w)) + exp(-db * db / (w * w));
        col = mix(pal(u), vec3(1.0), clamp(g - 0.6, 0.0, 0.4));
        amp = 0.05 + 0.95 * clamp(g, 0.0, 1.0);
    } else if (mode > 8.5 && mode < 9.5) {
        float n = max(12.0, floor(L / 9.0));
        float id = floor(u * n);
        float tw = pow(0.5 + 0.5 * sin(phase * 31.0 * (0.6 + hash(id)) + hash(id + 7.0) * 6.2831853), 10.0);
        float c = 1.0 - abs(fract(u * n) - 0.5) * 2.0;
        col = mix(pal(u + phase * 0.1), vec3(1.0), tw * 0.7);
        amp = 0.1 + 0.9 * tw * smoothstep(0.0, 0.8, c);
    } else if (mode > 9.5 && mode < 10.5) {
        float f = fract(phase * 2.0);
        float pulse = exp(-pow(f - 0.08, 2.0) / 0.0016) + 0.75 * exp(-pow(f - 0.26, 2.0) / 0.0022);
        col = pal(u);
        amp = 0.12 + 0.88 * clamp(pulse, 0.0, 1.0);
    } else if (mode > 10.5 && mode < 11.5) {
        float k = 0.5 - 0.5 * cos(phase * 6.2831853);
        float x = (k * 2.0 - 1.0) * b.x;
        float w = max(b.x * 0.22, 14.0);
        float g = exp(-pow((p.x - x) / w, 2.0));
        col = mix(pal(k), vec3(1.0), g * 0.35);
        amp = 0.06 + 0.94 * g;
    } else if (mode > 11.5 && mode < 12.5) {
        float fl = noise(u * 14.0 + phase * 9.0) * 0.6 + noise(u * 33.0 - phase * 15.0) * 0.4;
        col = mix(pal(fl * 0.6), vec3(1.0, 0.95, 0.8), pow(fl, 4.0) * 0.5);
        amp = 0.25 + 0.75 * fl;
    } else if (mode > 12.5 && mode < 13.5) {
        float fz = step(0.985, hash(floor(phase * 40.0))) * 0.5;
        col = mix(pal(u * 0.5 + phase * 0.05), vec3(1.0), 0.15);
        amp = 1.0 - fz;
        spread = glow * 1.35;
    } else if (mode > 13.5 && mode < 14.5) {
        float s = smoothstep(-b.x * 0.25, b.x * 0.25, p.x * cos(phase * 6.2831853) + p.y * 0.4 * sin(phase * 6.2831853));
        col = mix(c1.rgb, c3.rgb, s);
        amp = 0.55 + 0.45 * (0.5 + 0.5 * sin(phase * 12.566));
    } else {
        float below = smoothstep(-b.y * 0.3, b.y * 0.9, p.y);
        float bars = 0.55 + 0.45 * sin(p.x * 0.09 + phase * 7.0) * sin(p.x * 0.031 - phase * 3.0);
        float dots = d > thick ? mix(1.0, step(0.45, fract(p.x / 5.0)), 0.7) : 1.0;
        col = pal(p.x / body.x * 0.5 + 0.5 + phase * 0.1);
        amp = (0.3 + clamp(lvl, 0.0, 1.0) * 1.7) * (0.08 + 0.92 * below) * mix(1.0, bars, below) * dots;
        spread = glow * (1.0 + below * 1.4);
    }
    float line = 1.0 - smoothstep(thick * 0.5 - 0.8, thick * 0.5 + 0.8, abs(d - thick * 0.5 + 0.5));
    float halo = d > 0.0 ? exp(-d / max(1.0, spread * 0.38)) * 0.75 : 0.0;
    float inner = d <= 0.0 ? exp(d / 3.0) * 0.5 : 0.0;
    amp *= 1.0 + beat * clamp(lvl, 0.0, 1.0) * 1.4;
    if (below > 0.5) amp *= smoothstep(-b.y * 0.2, b.y * 0.8, p.y);
    float a = clamp(max(line, max(halo, inner)) * amp, 0.0, 1.0) * level * qt_Opacity;
    // A little noise below one step of brightness. Without it the soft edge falls into rings that crawl while the light moves.
    float n = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715)))) - 0.5;
    fragColor = clamp(vec4(col * a + n / 255.0 * step(0.002, a), a), 0.0, 1.0);
}
