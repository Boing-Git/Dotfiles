#version 440
// Layered hills under a sky (the Wallpaper Maker, shared/wallmaker). Everything is measured by the
// picture's height, so one recipe is the same picture at any size; a wider one shows more of it.
// Build it with quickshell/scripts/build-shaders.sh.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float seed;
    vec2 size;        // the pixels it's drawn in
    float corner;     // rounded corners, px (the preview's)
    float hills;      // how many, 1..12
    float level;      // where the furthest one stands, 0 (top) .. 1
    float rough;      // how high they swing
    float detail;     // how much small shape is on the big one, 0..1
    float kind;       // 0 rolling, 1 peaks, 2 dunes
    float mist;
    float grain;
    float stars;
    float disc;       // 0 none, 1 sun, 2 crescent moon
    vec2 discAt;      // 0..1 across and down
    float discSize;   // its radius, by the height
    float glow;
    vec4 sky0;        // the sky's top and its horizon
    vec4 sky1;
    vec4 far;         // the furthest hill and the nearest
    vec4 near;
    vec4 light;       // the sun's or moon's
};

float hash(float n) { return fract(sin(n * 127.1 + 11.7) * 43758.5453); }
float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

// a line through random heights, one a step
float zig(float x, float s) {
    float i = floor(x);
    return mix(hash(i + s), hash(i + 1.0 + s), fract(x)) * 2.0 - 1.0;
}

// hill i's line at x: how far down it is, 0..1
float ridge(float x, float i) {
    float t = i / max(hills - 1.0, 1.0);
    float s = seed * 17.0 + i * 7.3;
    float swing = rough * (1.0 - 0.4 * t);
    float up = 0.0;
    if (kind < 0.5) {
        for (int k = 0; k < 5; k++) {
            float f = k == 0 ? 1.0 : k == 1 ? 2.0 : k == 2 ? 3.3 : k == 3 ? 5.1 : 11.0;
            float big = k < 2 ? 1.0 : detail * (k == 4 ? 0.8 : 2.0);
            up += big / f * sin(6.2831853 * (x * f * 0.62 + hash(s + float(k) * 3.1)));
        }
    } else if (kind < 1.5) {
        // summits and passes, one lifted or lowered at a time, then rougher and rougher rock
        float f = 2.6, a = 1.7;
        for (int k = 0; k < 7; k++) {
            up += a * zig(x * f + hash(s + float(k)) * 50.0, s + float(k) * 31.0);
            f *= 2.07;
            a *= k == 0 ? 0.42 : 0.3 + 0.28 * detail;
        }
    } else {
        // a dune leans: a long climb and a short fall
        for (int k = 0; k < 3; k++) {
            float f = k == 0 ? 0.55 : k == 1 ? 1.25 : 2.9;
            float a = k == 0 ? 0.9 : k == 1 ? 0.5 : 0.35 * detail;
            float p = 6.2831853 * (x * f + hash(s + float(k) * 5.7));
            up += a * sin(p + 0.75 * sin(p + 0.6));
        }
    }
    return level + (1.04 - level) * pow(t, 1.1) * 0.92 + swing * up;
}

void main() {
    float px = 1.0 / size.y;
    vec2 p = vec2(qt_TexCoord0.x * size.x * px, qt_TexCoord0.y);
    vec3 c = mix(sky0.rgb, sky1.rgb, clamp(p.y / max(level + 0.25, 0.3), 0.0, 1.0));

    vec2 at = vec2(discAt.x * size.x * px, discAt.y);
    float away = length(p - at);

    // ── stars: one in some squares of a grid, thinning out towards the horizon and the light ──
    if (stars > 0.0) {
        for (int k = 0; k < 2; k++) {
            float cells = k == 0 ? 26.0 : 55.0;
            vec2 g = p * cells + float(k) * 9.0;
            vec2 id = floor(g);
            float r = hash2(id + seed);
            if (r < stars * 0.5) {
                vec2 q = vec2(hash2(id + 3.3 + seed), hash2(id + 7.7 + seed)) * 0.7 + 0.15;
                float big = (k == 0 ? 0.0017 : 0.0009) * (0.6 + 0.8 * hash2(id + 1.9));
                float d = length(fract(g) - q) / cells;
                float s = 1.0 - smoothstep(big - 0.5 * px, big + max(px, 0.0006), d);
                s *= 0.45 + 0.55 * hash2(id + 5.1);
                s *= 1.0 - smoothstep(0.25, max(level + 0.1, 0.35), p.y);
                if (disc > 0.5) s *= smoothstep(discSize, discSize + 0.12, away);
                c = mix(c, vec3(1.0, 0.98, 0.94), s);
            }
        }
    }

    // ── the sun, or the moon ──
    if (disc > 0.5) {
        c = mix(c, light.rgb, glow * 0.9 * exp(-away * mix(9.0, 3.4, glow)));
        float m = clamp((discSize - away) * size.y + 0.5, 0.0, 1.0);
        if (disc > 1.5)
            m *= clamp((length(p - at - discSize * vec2(0.42, -0.2)) - discSize * 0.86) * size.y + 0.5, 0.0, 1.0);
        c = mix(c, light.rgb, m);
    }

    // ── the hills, back to front ──
    vec3 haze = mix(sky1.rgb, far.rgb, 0.25);
    for (int n = 0; n < 12; n++) {
        float i = float(n);
        if (i >= hills) break;
        float t = i / max(hills - 1.0, 1.0);
        float y = ridge(p.x, i);
        if (p.y < y - 0.02) continue;
        // (as soft on a steep side as on a flat one)
        float slope = (ridge(p.x + px, i) - ridge(p.x - px, i)) / (2.0 * px);
        float m = clamp((p.y - y) / px / sqrt(1.0 + slope * slope) + 0.5, 0.0, 1.0);
        vec3 h = mix(far.rgb, near.rgb, t);
        // (how deep below the hill's line, the line smoothed: a jagged one would hang streaks under it)
        float deep = 0.0;
        for (int k = 0; k < 7; k++) deep += p.y - ridge(p.x + (float(k) - 3.0) * 0.035, i);
        deep = max(deep / 7.0, 0.0);
        h *= 1.0 - 0.10 * clamp(deep * 4.0, 0.0, 1.0);
        // mist lies in the valleys, less of it the nearer they are
        h = mix(h, haze, mist * (1.0 - t * 0.85) * smoothstep(0.0, 0.2, deep));
        c = mix(c, h, m);
    }

    // a little noise always: it keeps a smooth sky from showing bands
    vec2 cell = floor(qt_TexCoord0 * size);
    float n = hash2(cell + seed) + hash2(cell + 41.3 + seed) - 1.0;
    c += n * (0.006 + 0.09 * grain);

    float a = 1.0;
    if (corner > 0.0) {
        vec2 q = abs(qt_TexCoord0 * size - size * 0.5) - size * 0.5 + corner;
        a = clamp(0.5 - (length(max(q, 0.0)) - corner), 0.0, 1.0);
    }
    fragColor = vec4(clamp(c, 0.0, 1.0) * a, a) * qt_Opacity;
}
