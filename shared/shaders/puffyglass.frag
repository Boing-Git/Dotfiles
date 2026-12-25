#version 440
#extension GL_GOOGLE_include_directive : enable
// Puffy's liquid glass (puffy/core/primitives/GlassBody.qml): a panel as a pane of glass that bends,
// fringes and frosts what is behind it, with a bevelled rim, highlights and a soft shadow. The optics are
// Dial-E's (quickshell/primitive/shaders/liquidglass.frag, from the liquid glass library), so the same
// settings give the same glass in both. What differs: the outline is the panel's squircle, its contours
// go rounder the deeper they lie, and what's seen through it is kept dark or light enough to read on.
// Build it with quickshell/scripts/build-shaders.sh.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 1) in vec2 place;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D sharp;   // what's behind the window
layout(binding = 2) uniform sampler2D soft;    // and that blurred
#include "puffyglass.glsl"
#include "squircle.glsl"
#include "tinted.glsl"

// How far in from the outline `p` is, px, for a bevel `z` deep. Near the edge it's the outline's own
// distance; further in a corner's contour grows rounder by up to 1 px a px (as far as the box has room),
// where a parallel one would end in a crease the glass shows as a mitre
float deep(vec2 p, float z) {
    float d = -outline(p);
    if (d <= 0.0 || hollow > 0.5) return d;
    vec3 n = nearest(p);
    float t = min(n.x, n.y);

    // the circle that cuts the corner as far as the squircle does, and how fast it grows
    float r = n.z * (1.0 - pow(0.5, 1.0 / power)) / (1.0 - sqrt(0.5));
    vec2 h = (size + abs(edge) * 4096.0) * 0.5;
    float g = clamp((min(h.x, h.y) - r) / z - 1.0, -1.0, 1.0);
    if (max(n.x, n.y) < r + (1.0 + g) * t) {
        // the contour through p: |r + (1 + g) t - n| = r + g t, solved for t
        vec2 a = r - n.xy;
        float b = (1.0 + g) * (a.x + a.y) - g * r, c = dot(a, a) - r * r, k = 2.0 * (1.0 + g) * (1.0 + g) - g * g;
        t = -c / (b + sqrt(max(b * b - k * c, 0.0)));
    }
    // (down by the screen's edge the flares round it already)
    float away = flare > 0.5 ? smoothstep(flare, 2.0 * flare, fromEdge(p)) : 1.0;
    return mix(d, t, smoothstep(0.0, 6.0, d) * away);
}

// the glass's surface over a point `d` in: a half circle's profile, steep at the edge, flat at `z`
float height(float d, float z) { return d <= 0.0 ? 0.0 : d >= z ? z : sqrt(d * (2.0 * z - d)); }

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void main() {
    vec2 p = qt_TexCoord0 * (size + 2.0 * reach) - reach;
    float d = outline(p);
    float px = max(length(vec2(dFdx(d), dFdy(d))), 1e-4);
    float body = clamp(0.5 - d / px, 0.0, 1.0);   // 1 inside, smooth over the edge's one pixel

    // ── the shadow round it ──
    float s = max(outline(p - vec2(0.0, drop)) - 1.0, 0.0);
    float under = shade * (exp(-s * s / (spread * spread)) * 0.65 + exp(-s * 2.0 / spread) * 0.35);
    if (body <= 0.0) {
        fragColor = vec4(0.0, 0.0, 0.0, under * present) * qt_Opacity;
        return;
    }

    // ── the surface ── (a bevel deeper than half the box would meet itself in a ridge)
    vec2 h = (size + abs(edge) * 4096.0) * 0.5;
    float most = min(h.x, h.y), z = max(min(bevel, most), 1.0);
    float in0 = max(deep(p, z), 0.0);
    vec2 slope = vec2(0.0);
    if (in0 < z + 2.0) {
        const vec2 e = vec2(2.0, 0.0);
        slope = vec2(height(deep(p + e.xy, z), z) - height(deep(p - e.xy, z), z),
                     height(deep(p + e.yx, z), z) - height(deep(p - e.yx, z), z)) / 4.0;
    }
    vec3 N = normalize(vec3(-slope, 1.0));
    float flat_ = smoothstep(0.0, z, in0);                                       // 0 at the rim, 1 on the flat
    float band = 1.0 - smoothstep(0.0, min(most * 0.35, z * 1.5), in0);          // 1 at the rim, 0 inside

    // ── what it bends ── the rim looks further in (both faces curve), or the whole of it magnifies (dome)
    vec2 v = p - size * 0.5;
    vec2 off;
    if (dome < 0.5) off = slope * (2.0 + height(in0, z) / z * 0.5) / 3.0 * bend * 30.0 - v / max(most, 1.0) * bend * 4.0 * flat_ * (1.0 - hollow);
    else off = -v * bend * flat_ * 0.35 * (1.0 - hollow);
    off += (vec2(hash(p * 0.08), hash(p * 0.08 + 37.0)) - 0.5) * grain * 4.0;
    vec2 part = N.xy * fringe * 36.0 * (band * 0.7 + 0.3);
    vec2 r = place + (off + part) / window, g = place + off / window, b = place + (off - part) / window;
    // (the rim leans to the sharp picture, so its bend stays crisp)
    vec3 c = mix(vec3(texture(sharp, r).r, texture(sharp, g).g, texture(sharp, b).b),
                 vec3(texture(soft, r).r, texture(soft, g).g, texture(soft, b).b), 1.0 - band * 0.15);

    // ── its colour ── the panel's own fills the flat and clears across the bevel, so the rim stays liquid
    c = max(mix(vec3(dot(c, vec3(0.299, 0.587, 0.114))), c, 1.0 + vivid), 0.0);
    c = mix(c, c * vec3(0.92, 0.95, 1.05), cool);
    c = mix(c, tinted(c, tint, readable), flat_);
    c *= (1.0 + bright) * (1.0 + 0.06 * flat_);

    // ── the light on it ── four lights on the curve, the rim's glow, a thin line just inside the edge
    // (brightest where the rim faces up), and the whitening where it turns away
    const vec3 V = vec3(0.0, 0.0, 1.0);
    float shine = pow(max(dot(N, normalize(normalize(vec3(0.4, 0.7, 1.0)) + V)), 0.0), 90.0)
                + pow(max(dot(N, normalize(normalize(vec3(-0.3, -0.5, 1.0)) + V)), 0.0), 50.0) * 0.3
                + pow(max(dot(N, normalize(vec3(0.1, 0.3, 1.0))), 0.0), 6.0) * 0.1
                + pow(max(dot(N, normalize(normalize(vec3(0.0, 0.9, 0.4)) + V)), 0.0), 120.0) * 0.6;
    float away = pow(1.0 - N.z, 4.0) * fresnel;
    float line = smoothstep(-2.5, -1.5, d) * (1.0 - smoothstep(-1.0, 0.0, d)) * (0.7 + 0.3 * normalize(slope + 1e-6).y);
    c += shine * specular + rim * (band * 0.22 + (1.0 - smoothstep(0.0, 5.0, in0)) * 0.15 + line * 0.55) + (N.y * 0.5 + 0.5) * away * 0.08;
    c = clamp(mix(c, vec3(1.0), away * 0.2), 0.0, 1.0);

    float all = body * cover;
    fragColor = vec4(c * all, all + under * (1.0 - body)) * present * qt_Opacity;
}
