#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float kind;   // 0 cat, 1 dog, 2 panda, 3 hamster
    float px;     // size of one pixel in units
    float t;
    vec4 pa;      // turn -1..1, baby 0..1, walk phase, walk amount
    vec4 pb;      // sleep, blink, happy, mouth
    vec4 pc;      // look x, look y, head tilt, breath
    vec4 pd;      // tail, squash, wear, cheeks
    vec4 pe;      // head dip, reach, ear flick, night
    vec4 c1;
    vec4 c2;
    vec4 c3;
    vec4 cw;      // colour of what it wears
    vec4 mk;      // stripes or patch, white parts, eye colour
};

// One soft clay picture, built from the back to the front. Every part is an oval with a round normal, so light, shade
// and the small shadow it throws on the part behind it are worked out without any loop over depth.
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
// The grain of the coat, worked out once for the pixel and used by every part.
float grain = 0.0;
float hairs = 1.0;
float fluff(vec2 p, float a) { return grain * a; }
vec3 coat(vec3 c, vec2 p) { return c * hairs; }

void soft_(float d, vec3 n, vec3 alb, float sh) {
    float s = sh * smoothstep(0.11, -0.03, d) * al;
    col *= 1.0 - s;
    float m = smoothstep(px * 1.6 + 0.003, -px * 1.6 - 0.003, d);
    col = mix(col, lit(alb, n, 0.0), m);
    al = mix(al, 1.0, m);
}
void furry(vec2 p, vec2 c, vec2 r, float rot, vec3 alb, float sh) {
    vec2 q = turn(p - c, rot);
    float d = oval(q, r) + fluff(p + c, 0.013);
    soft_(d, dome(turn(q / r, -rot)), coat(alb, p), sh);
}
void smoothe(vec2 p, vec2 c, vec2 r, float rot, vec3 alb, float gloss, float sh) {
    vec2 q = turn(p - c, rot);
    lay(oval(q, r), dome(turn(q / r, -rot)), alb, gloss, sh);
}
// Colour only, on what is already there.
void paint(float d, float soft, vec3 c, float k) {
    float m = smoothstep(soft, -soft, d) * k * al;
    float light = dot(col, vec3(0.333));
    col = mix(col, c * clamp(0.45 + light * 0.75, 0.35, 1.08), m);
}
void flat_(float d, vec3 c, float k) { float m = smoothstep(px, -px, d) * k; col = mix(col, c, m); al = max(al, m); }
float seg(vec2 p, vec2 a, vec2 b) { vec2 q = p - a, e = b - a; return length(q - e * clamp(dot(q, e) / dot(e, e), 0.0, 1.0)); }
float arc(vec2 p, vec2 c, float r, float up, float wide) {
    vec2 q = (p - c) * vec2(1.0, up);
    float a = clamp(atan(q.x, -q.y), -wide, wide);
    return length(q - r * vec2(sin(a), -cos(a)));
}

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * vec2(2.0, -2.0);
    float dir = pa.x < 0.0 ? -1.0 : 1.0;
    p.x *= dir;
    float u = smoothstep(0.0, 1.0, abs(pa.x)), baby = pa.y, z = pb.x;
    bool cat = kind < 0.5, dog = kind > 0.5 && kind < 1.5, panda = kind > 1.5 && kind < 2.5, ham = kind > 2.5;
    float ground = -0.86;
    // Squash and stretch around the feet.
    p.y = ground + (p.y - ground) / (1.0 - pd.y * 0.16);
    p.x /= 1.0 + pd.y * 0.13;

    grain = (noise(p * 58.0) - 0.5) * 0.75 + (noise(p * 21.0) - 0.5) * 0.55;
    hairs = 0.965 + 0.07 * noise(vec2(p.x * 60.0, p.y * 24.0));
    vec3 A = c1.rgb, B = c2.rgb, C = c3.rgb;
    float ph = pa.z * 6.2831853, wk = pa.w;
    float hop = abs(sin(ph)) * 0.035 * wk;
    float br = pc.w;

    // Body and head, between sitting, walking and lying down.
    vec2 bc = mix(vec2(0.0, -0.44), vec2(-0.17, -0.42), u), rb = mix(vec2(0.35, 0.37), vec2(0.45, 0.30), u);
    vec2 hc = mix(vec2(0.0, 0.10), vec2(0.20, 0.06), u), rh = vec2(0.475, 0.405);
    if (cat) { rb *= vec2(0.90, 0.98); rh = vec2(0.475, 0.395); }
    if (dog) { rb *= vec2(0.96, 1.0); rh = vec2(0.44, 0.41); }
    if (panda) { rb *= vec2(1.13, 1.04); rh = vec2(0.50, 0.415); }
    if (ham) { rb *= vec2(1.16, 1.0); bc.y -= 0.04; rh = vec2(0.47, 0.40); hc.y -= 0.10; }
    float g = 1.0 - baby * 0.16;
    rb *= mix(1.0, 0.86, baby);
    hc.y -= baby * 0.07;
    bc = mix(bc, vec2(-0.20, -0.66), z);
    rb = mix(rb, vec2(0.52, 0.235) * mix(1.0, 0.9, baby), z);
    hc = mix(hc, vec2(0.16, -0.50), z);
    rh = mix(rh, rh * vec2(0.96, 0.88), z);
    bc.y += hop; hc.y += hop * 1.25 + sin(ph * 2.0 + 0.7) * 0.008 * wk;
    rb.y *= 1.0 + br * 0.022; rb.x *= 1.0 + br * 0.010;
    hc.y += br * 0.010 * (1.0 - z);
    hc += vec2(0.05 + 0.10 * u, -0.27) * pe.x * (1.0 - z);
    float tilt = pc.z * 0.24 - pe.x * 0.16 - z * 0.10;

    // Everything on the head is drawn in its own space.
    vec2 h = turn(p - hc, tilt);
    vec2 look = vec2(u * 0.17 + pc.x * 0.045, pc.y * 0.035);
    float limb = 1.0 - z;
    vec3 L = panda ? B : A, F = panda ? B : (cat || dog) ? mix(A, B, 0.92) : C;
    vec3 paw = ham ? C * vec3(1.05, 0.92, 0.92) : F;

    // Tail
    if (!ham) {
        vec2 a = bc + mix(vec2(0.20, -0.18), vec2(-0.36, 0.04), u);
        a = mix(a, bc + vec2(-0.42, -0.08), z);
        float w = pd.x;
        float d = 9.0; float at = 0.0; vec2 cp = vec2(0.0); float cr = 0.05;
        vec2 e1, e2; float r0, r1;
        if (cat) { e1 = mix(vec2(0.32, -0.10), vec2(-0.26, 0.02), max(u, z * 0.0)); e2 = mix(vec2(0.40 + w * 0.05, 0.34 + w * 0.03), vec2(-0.30 + w * 0.10, 0.52), u); e1 = mix(e1, vec2(-0.10, -0.16), z); e2 = mix(e2, vec2(0.42 + w * 0.03, -0.13), z); r0 = 0.062; r1 = 0.052; }
        else if (dog) { e1 = mix(vec2(0.18, 0.02), vec2(-0.12, 0.10), u); e2 = mix(vec2(0.26 + w * 0.09, 0.22), vec2(-0.13 + w * 0.13, 0.33), u); e1 = mix(e1, vec2(-0.12, 0.0), z); e2 = mix(e2, vec2(-0.13 + w * 0.02, -0.08), z); r0 = 0.070; r1 = 0.055; }
        else { e1 = mix(vec2(0.10, 0.0), vec2(-0.05, 0.02), u); e2 = mix(vec2(0.15, 0.03), vec2(-0.09, 0.05 + w * 0.01), u); r0 = 0.085; r1 = 0.085; }
        vec2 last = a;
        for (int i = 1; i < 11; i++) {
            float k = float(i) / 10.0;
            vec2 c = a + 2.0 * k * (1.0 - k) * e1 + k * k * e2, e = c - last;
            float v = clamp(dot(p - last, e) / max(dot(e, e), 1e-5), 0.0, 1.0), kk = k - 0.1 + v * 0.1;
            float r = mix(r0, r1, kk) * (dog ? 1.0 + 0.55 * kk * (1.0 - kk) : 1.0), q = length(p - last - e * v) - r;
            if (q < d) { d = q; at = kk; cp = last + e * v; cr = r; }
            last = c;
        }
        vec3 tc = panda ? A : mix(A, B, cat ? 0.0 : smoothstep(0.70, 0.84, at) * mk.y);
        if (cat) tc = A * mix(1.0, 0.78, smoothstep(0.35, 0.5, abs(fract(at * 4.0) - 0.5)) * mk.x);
        if (cat) tc = mix(tc, B, smoothstep(0.80, 0.88, at) * mk.y);
        lay(d + fluff(p, 0.012), dome((p - cp) / cr), coat(tc, p), 0.0, 0.0);
    } else {
        smoothe(p, bc + mix(vec2(0.30, -0.22), vec2(-0.46, -0.06), u), vec2(0.055, 0.045) * (1.0 - z) + 0.001, 0.0, C, 0.0, 0.0);
    }

    // The two legs on the far side, only while it stands
    if (u * limb > 0.02) {
        float s1 = sin(ph) * wk, s2 = sin(ph + 3.1416) * wk;
        vec3 far = L * 0.84;
        furry(p, vec2(bc.x - 0.16 + s2 * 0.10, mix(bc.y, ground + 0.13, u) + max(0.0, cos(ph + 3.1416)) * 0.05 * wk), vec2(0.105, 0.145), 0.0, far, 0.1);
        furry(p, vec2(bc.x + 0.34 + s1 * 0.10, mix(bc.y, ground + 0.13, u) + max(0.0, cos(ph)) * 0.05 * wk), vec2(0.095, 0.145), 0.0, far, 0.1);
    }

    // Body
    vec2 q = (p - bc) / rb;
    float egg = 1.0 + 0.10 * (1.0 - u) * (1.0 - z) * q.y;
    float bd = oval((p - bc) * vec2(egg, 1.0), rb) + fluff(p, 0.014);
    vec3 bcol = A;
    vec2 bl = (p - bc - vec2(mix(0.0, 0.10, u), mix(-0.03, -0.16, u))) / (rb * mix(vec2(0.62, 0.74), vec2(0.86, 0.60), u));
    float belly = smoothstep(1.06, 0.86, length(bl) + fluff(p, 0.10)) * (1.0 - z);
    if (!panda) bcol = mix(A, B, belly * (cat ? mk.y : 1.0));
    if (panda) bcol = mix(A, B, smoothstep(0.10, 0.22, (p.y - bc.y) + mix(0.0, (p.x - bc.x) * 1.1 - 0.10, u) - 0.02 + fluff(p, 0.05)) * (1.0 - z * 0.55));
    if (cat && mk.x > 0.0) {
        float st = smoothstep(0.55, 0.78, sin((q.x * mix(0.0, 7.0, u) + q.y * mix(9.0, 1.5, u)) + 0.6)) * smoothstep(0.35, 0.75, abs(mix(q.x, q.y + 0.25, u)));
        bcol = mix(bcol, bcol * vec3(0.72, 0.66, 0.62), st * mk.x * (1.0 - belly));
    }
    soft_(bd, dome(q), coat(bcol, p), 0.22);

    // Legs on the near side, or the feet and front paws of a sitting pet
    if (limb > 0.02) {
        float s1 = sin(ph + 3.1416) * wk, s2 = sin(ph) * wk;
        float up1 = max(0.0, cos(ph + 3.1416)) * 0.06 * wk, up2 = max(0.0, cos(ph)) * 0.06 * wk;
        vec2 f1 = mix(vec2(-0.235, ground + 0.075), vec2(bc.x - 0.27 + s1 * 0.12, ground + 0.13 + up1), u);
        vec2 f2 = mix(vec2(0.235, ground + 0.075), vec2(bc.x + 0.22 + s2 * 0.12, ground + 0.13 + up2), u);
        vec2 rf = mix(vec2(0.135, 0.085), vec2(0.105, 0.145), u);
        if (ham) { rf *= vec2(0.82, 0.72); f1.y -= 0.02; f2.y -= 0.02; }
        if (panda) rf *= vec2(1.14, 1.14);
        f1 = mix(f1, bc, z); f2 = mix(f2, bc, z);
        rf = mix(rf, vec2(0.002), smoothstep(0.0, 0.6, z));
        vec3 fc = panda ? B : ham ? paw : mix(A, B, smoothstep(0.02, -0.03, p.y - (ground + 0.10)) * mk.y);
        furry(p, f1, rf, 0.0, fc, 0.30);
        furry(p, f2, rf, 0.0, fc, 0.30);
        if (u < 0.98 && !panda && !ham) {
            float k = smoothstep(0.75, 0.1, u);
            vec2 rr = vec2(0.085, 0.17) * k + 0.001;
            furry(p, vec2(-0.095, ground + 0.17), rr, 0.05, mix(A, B, smoothstep(0.0, -0.05, p.y - (ground + 0.13)) * mk.y), 0.26);
            furry(p, vec2(0.095, ground + 0.17), rr, -0.05, mix(A, B, smoothstep(0.0, -0.05, p.y - (ground + 0.13)) * mk.y), 0.26);
        }
        if ((panda || ham) && u < 0.9) {
            // Arms of the two that sit upright
            float k = smoothstep(0.8, 0.0, u) * (1.0 - smoothstep(0.0, 0.5, pe.y)), sw = sin(t * 1.3) * 0.02;
            vec2 ar = (panda ? vec2(0.092, 0.175) : vec2(0.048, 0.052)) * k + 0.001;
            vec2 ac = panda ? vec2(0.265, 0.045) : vec2(0.092, 0.075);
            furry(p, bc + vec2(-ac.x, ac.y), ar, panda ? -0.50 - sw : 0.0, panda ? B : paw, 0.26);
            furry(p, bc + vec2(ac.x, ac.y), ar, panda ? 0.50 + sw : 0.0, panda ? B : paw, 0.26);
        }
        if (panda && u < 0.98) {
            // The soles of a panda that sits with its feet out
            smoothe(p, f1 + vec2(0.0, 0.0), vec2(0.060, 0.044) * (1.0 - u) + 0.001, 0.0, mix(B, C, 0.55), 0.0, 0.0);
            smoothe(p, f2 + vec2(0.0, 0.0), vec2(0.060, 0.044) * (1.0 - u) + 0.001, 0.0, mix(B, C, 0.55), 0.0, 0.0);
        }
    }

    // Ears, behind the head
    float fl = pe.z, eu = u * 0.10;
    if (cat) {
        for (int i = 0; i < 2; i++) {
            float s = i == 0 ? -1.0 : 1.0;
            vec2 e = turn(h - vec2(s * 0.285 - eu * 0.5 + look.x * 0.25, 0.275), -s * (0.30 + fl * 0.12 * (s > 0.0 ? 1.0 : 0.0)) + z * s * 0.0);
            e.y -= 0.04;
            float w = 0.165 * clamp((0.235 - e.y) / 0.42, 0.0, 1.0);
            float d = max(max(abs(e.x) - w, -e.y - 0.20), e.y - 0.215) * 0.86 - 0.020;
            lay(d + fluff(p, 0.010), normalize(vec3(e.x * 3.2, 0.25, 0.8)), coat(A * (mk.x > 0.0 ? 0.94 : 1.0), p), 0.0, 0.0);
            float w2 = 0.098 * clamp((0.165 - e.y) / 0.34, 0.0, 1.0);
            float d2 = max(abs(e.x - s * -0.008) - w2, max(-e.y - 0.16, e.y - 0.150)) * 0.86 - 0.012;
            lay(d2, normalize(vec3(-e.x * 3.0, -0.2, 0.9)), C, 0.0, 0.0);
        }
    }
    if (panda) {
        smoothe(h, vec2(-0.350 + look.x * 0.2, 0.300), vec2(0.150, 0.142), 0.0, B, 0.0, 0.0);
        smoothe(h, vec2(0.350 - eu * 0.6 + look.x * 0.2, 0.300 + fl * 0.02), vec2(0.150, 0.142), 0.0, B, 0.0, 0.0);
        smoothe(h, vec2(-0.342 + look.x * 0.2, 0.288), vec2(0.082, 0.076), 0.0, mix(B, C, 0.30), 0.0, 0.0);
        smoothe(h, vec2(0.342 - eu * 0.6 + look.x * 0.2, 0.288 + fl * 0.02), vec2(0.082, 0.076), 0.0, mix(B, C, 0.30), 0.0, 0.0);
    }
    if (ham) {
        for (int i = 0; i < 2; i++) {
            float s = i == 0 ? -1.0 : 1.0;
            vec2 c = vec2(s * 0.300 - eu * 0.5 + look.x * 0.2, 0.315 + (i == 1 ? fl * 0.03 : 0.0));
            furry(h, c, vec2(0.118, 0.128), -s * 0.3, A * 0.97, 0.0);
            smoothe(h, c + vec2(-s * 0.012, -0.012), vec2(0.072, 0.082), -s * 0.3, C, 0.0, 0.0);
        }
    }

    // Head
    vec2 hr = rh * g + vec2(baby * 0.075);
    vec2 hq = h / hr;
    float cheek = pd.w;
    float jaw = 1.0 - (ham ? 0.10 + cheek * 0.10 : panda ? 0.09 : cat ? 0.05 : -0.03) * smoothstep(0.35, -0.65, hq.y);
    vec2 hj = h * vec2(jaw, 1.0);
    float hd = oval(hj, hr) + fluff(p, 0.015);
    vec3 hcol = A;
    vec2 f = h - look;
    float narrow = 1.0 - 0.10 * u;
    f.x /= narrow;
    if (cat) {
        hcol = mix(A, B, smoothstep(0.03, -0.03, oval(f - vec2(0.0, -0.215), vec2(0.265, 0.165)) + fluff(p, 0.03)) * mk.y);
        float m = min(min(seg(f, vec2(0.0, 0.25), vec2(0.0, 0.42)), seg(f, vec2(-0.105, 0.26), vec2(-0.135, 0.40))), seg(f, vec2(0.105, 0.26), vec2(0.135, 0.40)));
        m = min(m, min(min(seg(f, vec2(-0.37, -0.03), vec2(-0.50, 0.0)), seg(f, vec2(-0.36, -0.12), vec2(-0.49, -0.13))), min(seg(f, vec2(0.37, -0.03), vec2(0.50, 0.0)), seg(f, vec2(0.36, -0.12), vec2(0.49, -0.13)))));
        hcol = mix(hcol, hcol * vec3(0.72, 0.66, 0.62), smoothstep(0.034, 0.014, m + fluff(p, 0.012)) * mk.x);
    }
    if (dog) {
        float bz = smoothstep(0.05, -0.02, abs(f.x) - 0.050 - smoothstep(0.12, -0.05, f.y) * 0.10 - max(0.0, f.y - 0.22) * 0.25 + fluff(p, 0.03));
        hcol = mix(A, B, bz * mk.y);
        hcol = mix(hcol, A * 0.70, smoothstep(0.03, -0.03, oval(f - vec2(0.185, 0.045), vec2(0.150, 0.170)) + fluff(p, 0.03)) * mk.x);
    }
    if (ham) hcol = mix(A, B, smoothstep(0.05, -0.05, f.y + 0.055 - abs(f.x) * 0.45 + smoothstep(0.10, 0.0, abs(f.x)) * -0.16 + fluff(p, 0.04)) * mk.y);
    soft_(hd, dome(hj / hr), coat(hcol, p), 0.34);

    // Floppy ears lie on the head
    if (dog) {
        for (int i = 0; i < 2; i++) {
            float s = i == 0 ? -1.0 : 1.0;
            vec2 c = vec2(s * (0.385 + fl * 0.015) - eu * 0.8 + look.x * 0.15, 0.085 + fl * 0.02 + abs(sin(ph)) * 0.02 * wk);
            float rt = s * (0.24 + fl * 0.12 + sin(ph * 2.0) * 0.05 * wk);
            vec2 e = turn(h - c, rt);
            vec2 r = vec2(0.118 + 0.028 * smoothstep(0.1, -0.2, e.y), 0.245);
            lay(oval(e, r) + fluff(p, 0.014), dome(turn(e / r, -rt)), coat(mix(A * 0.80, C, 0.0), p), 0.0, 0.30);
        }
    }

    // Face
    float es = cat ? 0.190 : dog ? 0.170 : panda ? 0.182 : 0.215;
    float ey = cat ? -0.030 : dog ? 0.020 : panda ? -0.025 : -0.005;
    vec2 er = cat ? vec2(0.084, 0.096) : dog ? vec2(0.066, 0.076) : panda ? vec2(0.060, 0.068) : vec2(0.070, 0.079);
    er *= 1.0 + baby * 0.20;
    ey -= baby * 0.02;
    if (panda) {
        for (int i = 0; i < 2; i++) {
            float s = i == 0 ? -1.0 : 1.0;
            float d = oval(turn(f - vec2(s * (es + 0.010), ey - 0.018), s * 0.50), vec2(0.104, 0.140)) + fluff(p, 0.014);
            paint(d, 0.012, B * 1.15, 1.0);
        }
    }
    // Muzzle
    vec2 mz = cat ? vec2(0.0, -0.165) : dog ? vec2(0.0, -0.150) : panda ? vec2(0.0, -0.170) : vec2(0.0, -0.150);
    if (dog) furry(f, mz + vec2(0.0, -0.010), vec2(0.175, 0.125), 0.0, mix(B, vec3(1.0), 0.10), 0.12);
    if (panda) furry(f, mz + vec2(0.0, -0.012), vec2(0.155, 0.110), 0.0, mix(A, vec3(1.0), 0.35), 0.10);
    if (cat) { furry(f, mz + vec2(-0.052, -0.022), vec2(0.075, 0.058), 0.0, mix(A, mix(B, vec3(1.0), 0.15), max(mk.y, 0.35)), 0.07); furry(f, mz + vec2(0.052, -0.022), vec2(0.075, 0.058), 0.0, mix(A, mix(B, vec3(1.0), 0.15), max(mk.y, 0.35)), 0.07); }
    if (ham) {
        furry(f, vec2(-0.215 - cheek * 0.03, -0.200), vec2(0.150, 0.115) * (1.0 + cheek * 0.28), 0.0, mix(B, vec3(1.0), 0.10), 0.05);
        furry(f, vec2(0.215 + cheek * 0.03, -0.200), vec2(0.150, 0.115) * (1.0 + cheek * 0.28), 0.0, mix(B, vec3(1.0), 0.10), 0.05);
        furry(f, mz + vec2(0.0, -0.012), vec2(0.100, 0.072), 0.0, mix(B, vec3(1.0), 0.22), 0.05);
    }

    // Blush
    paint(oval(f - vec2(-es - 0.105, ey - 0.128), vec2(0.070, 0.040)), 0.045, vec3(1.0, 0.45, 0.50), 0.42 + pb.z * 0.25);
    paint(oval(f - vec2(es + 0.105, ey - 0.128), vec2(0.070, 0.040)), 0.045, vec3(1.0, 0.45, 0.50), 0.42 + pb.z * 0.25);

    // Eyes
    float shutd = clamp(pb.y, 0.0, 1.0), joy = pb.z * (1.0 - shutd * z);
    vec3 ink = vec3(0.075, 0.055, 0.065);
    vec3 line = panda ? vec3(0.93, 0.90, 0.92) : (dot(A, vec3(0.333)) < 0.26 ? vec3(0.86, 0.82, 0.84) : ink);
    for (int i = 0; i < 2; i++) {
        float s = i == 0 ? -1.0 : 1.0;
        vec2 e = f - vec2(s * es, ey);
        e.x /= (s < 0.0 ? 1.0 - 0.0 * u : 1.0);
        float open = (1.0 - shutd) * (1.0 - joy);
        if (open > 0.04) {
            vec2 r = er * vec2(1.0 + 0.06 * (1.0 - open), max(0.10, open));
            float d = oval(e, r);
            if (cat) lay(oval(e, r + vec2(0.012, 0.012 * open)), vec3(0.0, 0.0, 1.0), ink, 0.0, 0.10);
            vec3 iris = cat ? mix(vec3(0.30, 0.68, 0.42), vec3(0.98, 0.76, 0.25), step(0.5, mk.z)) : ink;
            vec3 ec = ink;
            vec2 g2 = e - vec2(pc.x, pc.y) * vec2(0.012, 0.010);
            if (cat) ec = mix(iris * mix(0.62, 1.18, smoothstep(0.08, -0.09, e.y)), ink, smoothstep(0.010, -0.010, oval(g2, vec2(0.050, 0.070))));
            else ec = mix(ink, vec3(0.36, 0.20, 0.13), smoothstep(-0.02, -0.085, e.y) * 0.75);
            float m = smoothstep(px, -px, d);
            col = mix(col, ec, m); al = max(al, m);
            float sh = smoothstep(0.35, 0.8, open);
            flat_(oval(e - vec2(-0.022, 0.030) - vec2(pc.x, pc.y) * 0.010, vec2(0.025, 0.027) * (0.8 + er.x * 3.0)), vec3(1.0), m * sh);
            flat_(length(e - vec2(0.024, -0.030)) - 0.011, vec3(1.0), 0.80 * m * sh);
        }
        float cl = max(shutd * (1.0 - joy), 0.0);
        if (cl > 0.55) flat_(arc(e, vec2(0.0, 0.034), 0.062, 1.0, 0.95) - 0.0125, line, smoothstep(0.55, 0.9, cl));
        if (joy > 0.3) flat_(arc(e, vec2(0.0, -0.045), 0.066, -1.0, 1.02) - 0.0145, line, smoothstep(0.3, 0.75, joy));
    }

    // Nose and mouth
    vec2 n = f - mz;
    vec3 nose = dog ? vec3(0.13, 0.10, 0.11) : panda ? vec3(0.12, 0.10, 0.11) : C * vec3(0.96, 0.72, 0.74);
    float mo = pb.w;
    vec2 my = vec2(0.0, dog ? -0.040 : panda ? -0.032 : -0.022);
    if (mo > 0.04) {
        vec2 r = vec2(0.050 + 0.018 * mo, 0.018 + 0.068 * mo);
        vec2 m = n - my - vec2(0.0, -0.022 - r.y * 0.72);
        float d = oval(m, r);
        flat_(d, vec3(0.36, 0.10, 0.13), smoothstep(0.04, 0.14, mo));
        flat_(max(d + 0.004, oval(m - vec2(0.0, -r.y * 0.72), vec2(r.x * 0.86, r.y * 0.72))), vec3(1.0, 0.50, 0.55), smoothstep(0.10, 0.25, mo));
        if (ham) flat_(max(max(abs(m.x) - 0.022, abs(m.y - r.y * 0.62) - r.y * 0.36), d), vec3(1.0, 0.98, 0.92), smoothstep(0.1, 0.3, mo));
    }
    float w1 = cat ? 0.036 : dog ? 0.048 : panda ? 0.036 : 0.026;
    float ml = min(arc(n, my + vec2(-w1, -0.010), w1, 1.0, 1.35), arc(n, my + vec2(w1, -0.010), w1, 1.0, 1.35));
    ml = min(ml, seg(n, vec2(0.0, 0.0), my + vec2(0.0, -0.008)));
    vec3 lip = mix(vec3(0.30, 0.17, 0.18), line, dot(B, vec3(0.333)) < 0.26 && !panda ? 1.0 : 0.0);
    flat_(ml - 0.0072, lip, 0.92);
    vec2 nr = cat ? vec2(0.030, 0.021) : dog ? vec2(0.058, 0.042) : panda ? vec2(0.050, 0.034) : vec2(0.026, 0.019);
    vec2 nq = n - vec2(0.0, dog ? 0.026 : 0.012);
    nq.x *= 1.0 - smoothstep(0.0, -nr.y, nq.y) * -0.35;
    lay(oval(nq, nr), dome(nq / nr), nose, 0.55, 0.12);
    // Whiskers
    if (cat || ham) {
        float k = cat ? 1.0 : 0.72, wh = 9.0;
        for (int i = 0; i < 2; i++) {
            float s = i == 0 ? -1.0 : 1.0;
            vec2 e = vec2(n.x * s, n.y) - vec2(0.125, -0.010);
            wh = min(wh, seg(e, vec2(0.0, 0.010), vec2(0.215, 0.040) * k));
            wh = min(wh, seg(e, vec2(0.0, -0.022), vec2(0.225, -0.030) * k));
        }
        flat_(wh - 0.0030, mix(vec3(1.0), vec3(0.55, 0.45, 0.45), smoothstep(0.35, 0.75, dot(A, vec3(0.333)))), 0.60);
    }

    // Its paws under the chin while it sleeps
    if (z > 0.35) {
        vec2 r = (ham ? vec2(0.058, 0.040) : vec2(0.105, 0.062)) * smoothstep(0.35, 0.95, z) + 0.001;
        vec3 k = panda ? B : ham ? paw : mix(A, B, mk.y);
        furry(p, vec2(hc.x - (ham ? 0.07 : 0.13), ground + 0.045), r, 0.0, k, 0.24);
        furry(p, vec2(hc.x + (ham ? 0.07 : 0.13), ground + 0.045), r, 0.0, k, 0.24);
    }

    // What it wears
    int wear = int(pd.z + 0.5);
    if (wear == 1 || wear == 2) {
        // A collar with a bell, or a bow tie, right under the chin
        vec2 c = h - vec2(look.x * 0.8, -hr.y * (ham ? 0.93 : 0.95));
        if (wear == 1) {
            lay(max(abs(c.y - c.x * c.x * 0.55) - 0.026, abs(c.x) - hr.x * 0.52), normalize(vec3(c.x * 1.4, c.y * 16.0, 1.0)), cw.rgb, 0.12, 0.2);
            smoothe(c, vec2(0.0, -0.052), vec2(0.044), 0.0, vec3(1.0, 0.78, 0.22), 0.6, 0.25);
            flat_(max(abs(c.y + 0.062) - 0.005, abs(c.x) - 0.030), vec3(0.45, 0.28, 0.05), 0.85);
        } else {
            smoothe(c, vec2(-0.085, -0.030), vec2(0.085, 0.058), -0.22, cw.rgb, 0.10, 0.25);
            smoothe(c, vec2(0.085, -0.030), vec2(0.085, 0.058), 0.22, cw.rgb, 0.10, 0.25);
            smoothe(c, vec2(0.0, -0.030), vec2(0.034, 0.036), 0.0, cw.rgb * 0.82, 0.10, 0.25);
        }
    }
    if (wear == 3) {
        // A bow at the ear
        vec2 c = turn(h - vec2(0.255, 0.345), -0.35);
        smoothe(c, vec2(-0.085, 0.0), vec2(0.090, 0.066), 0.20, cw.rgb, 0.12, 0.25);
        smoothe(c, vec2(0.085, 0.0), vec2(0.090, 0.066), -0.20, cw.rgb, 0.12, 0.25);
        smoothe(c, vec2(0.0), vec2(0.036), 0.0, cw.rgb * 0.82, 0.12, 0.25);
    }
    if (wear == 4) {
        // A flower
        vec2 c = h - vec2(-0.265, 0.330);
        for (int i = 0; i < 5; i++) { float a = float(i) * 1.2566 + 0.3; smoothe(c, vec2(cos(a), sin(a)) * 0.058, vec2(0.048), 0.0, cw.rgb, 0.0, 0.12); }
        smoothe(c, vec2(0.0), vec2(0.034), 0.0, vec3(1.0, 0.80, 0.25), 0.1, 0.2);
    }
    if (wear == 5) {
        // A party hat
        vec2 c = turn(h - vec2(0.02, hr.y * 0.90), -0.08);
        float w = 0.155 * clamp((0.33 - c.y) / 0.33, 0.0, 1.0);
        float d = max(max(abs(c.x) - w, c.y - 0.315), -c.y - 0.02 + c.x * c.x * 1.2) * 0.9 - 0.008;
        vec3 k = mix(cw.rgb, vec3(1.0), smoothstep(0.45, 0.55, abs(fract((c.x + c.y) * 7.0) - 0.5) * 2.0) * 0.85);
        lay(d, normalize(vec3(c.x * 7.0, 0.2, 0.8)), k, 0.10, 0.3);
        smoothe(c, vec2(0.0, 0.330), vec2(0.048), 0.0, vec3(1.0, 0.93, 0.75), 0.0, 0.2);
    }
    if (wear == 6) {
        // A crown
        vec2 c = h - vec2(0.0, hr.y * 0.93);
        float top = 0.080 + 0.085 * abs(fract(c.x / 0.130 + 0.5) - 0.5) * 2.0;
        float d = max(max(abs(c.x) - 0.195 - c.y * 0.12, -c.y - 0.02 + c.x * c.x * 0.8), c.y - top) * 0.8 - 0.006;
        lay(d, normalize(vec3(c.x * 4.0, 0.3, 0.75)), vec3(1.0, 0.77, 0.20), 0.45, 0.3);
        smoothe(c, vec2(0.0, 0.045), vec2(0.024), 0.0, vec3(0.95, 0.25, 0.38), 0.6, 0.0);
        smoothe(c, vec2(-0.115, 0.055), vec2(0.018), 0.0, vec3(0.25, 0.62, 0.98), 0.6, 0.0);
        smoothe(c, vec2(0.115, 0.055), vec2(0.018), 0.0, vec3(0.25, 0.62, 0.98), 0.6, 0.0);
    }

    // Paws in front of the mouth while it holds its food
    if (pe.y > 0.02 && limb > 0.5) {
        float k = pe.y;
        vec2 c = hc + turn(look + mz + vec2(0.0, -0.165), -tilt);
        vec3 pc_ = panda ? B : ham ? paw : mix(A, B, mk.y);
        vec2 r = vec2(0.085, 0.080) * (ham ? 0.72 : 1.0) * k + 0.001;
        furry(p, c + vec2(-0.110, -0.030 + sin(t * 9.0) * 0.008), r, 0.3, pc_, 0.26);
        furry(p, c + vec2(0.110, -0.030 - sin(t * 9.0) * 0.008), r, -0.3, pc_, 0.26);
    }

    fragColor = vec4(clamp(col, 0.0, 1.0) * al, al) * qt_Opacity;
}
