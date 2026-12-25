#version 440
// Droplet's liquid glass (droplet/Glass.qml): every drop, neck and thread of a window as one body of
// glass over the picture behind it. The body is whatever was drawn into `shapes`, so any shape
// works. How deep a point lies in it is read from the same picture blurred: that is what makes a
// neck and its drop one rounded surface, with no seam. Build it with
// quickshell/scripts/build-shaders.sh.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;       // the window, px
    float sigma;     // how far `soft` is blurred, px
    float bevel;     // how far in from the edge the glass is rounded, px
    float bend;      // how far the rim bends what is behind it, px
    float fringe;    // how far the rim parts the colours (a share of the bend)
    float frost;     // how much of what's seen is `behindSoft` (0: all of it sharp)
    float seen;      // 0 until there is a picture of what is behind it
    float shade;     // how dark the shadow under it is
    vec4 veil;       // the dimmed screen behind it: a colour, and how much of it (straight)
    // the glass's own colours (straight; alpha: how much of the colour is in the glass) and the
    // least and the most light (linear) that lets the words on each be read
    vec4 quiet;
    vec4 quiet2;
    vec4 neutral;
    vec4 joined;
    vec4 joined2;
    vec2 quietLight;
    vec2 quiet2Light;
    vec2 neutralLight;
    vec2 joinedLight;
    vec2 joined2Light;
};
layout(binding = 1) uniform sampler2D shapes;       // red: active, green: the second tone, blue: neutral
layout(binding = 2) uniform sampler2D soft;
layout(binding = 3) uniform sampler2D behind;
layout(binding = 4) uniform sampler2D behindSoft;

float light(vec3 c) { return dot(pow(c, vec3(2.2)), vec3(0.2126, 0.7152, 0.0722)); }

// what is seen through the glass, in one of its colours, kept light or dark enough for its words
vec3 tinted(vec3 c, vec4 tint, vec2 range) {
    c = mix(c, tint.rgb, tint.a);
    float l = light(c);
    if (l > range.y) c *= pow(range.y / l, 1.0 / 2.2);
    float g = pow(l, 1.0 / 2.2), least = pow(range.x, 1.0 / 2.2);
    if (g < least) c = mix(c, vec3(1.0), (least - g) / (1.0 - g));
    return c;
}

vec3 look(vec2 uv, float blur) {
    uv = clamp(uv, vec2(0.0), vec2(1.0));
    return mix(texture(behind, uv).rgb, texture(behindSoft, uv).rgb, blur);
}

void main() {
    vec2 uv = qt_TexCoord0, px = 1.0 / size;
    vec4 here = texture(shapes, uv);

    // the shadow, a little below it
    float under = shade * smoothstep(0.02, 0.85, texture(soft, uv - vec2(0.0, 5.0) * px).a);
    if (here.a < 0.004) {
        fragColor = vec4(0.0, 0.0, 0.0, under) * qt_Opacity;
        return;
    }

    // how deep, and which way is further in. Across a straight edge the blurred cover is the
    // normal curve, so its inverse is the depth
    vec4 s = texture(soft, uv);
    float cover = clamp(s.a, 0.02, 0.98);
    float deep = max(0.0, sigma * (0.5513 * log(cover / (1.0 - cover)) + 0.25));
    const float e = 2.0;
    vec2 g = vec2(texture(soft, uv + vec2(e, 0.0) * px).a - texture(soft, uv - vec2(e, 0.0) * px).a,
                  texture(soft, uv + vec2(0.0, e) * px).a - texture(soft, uv - vec2(0.0, e) * px).a) / (2.0 * e);
    float steep = length(g);
    vec2 inward = g / max(steep, 1e-5);

    // the surface: a quarter circle from the edge to `bevel` in, then flat. Along the middle of
    // a thread both sides meet and it is flat there too
    float x = 1.0 - clamp(deep / bevel, 0.0, 1.0);
    float slope = min(x / sqrt(max(1.0 - x * x, 0.03)), 2.2) * clamp(steep * sigma / 0.22, 0.0, 1.0);
    vec3 N = normalize(vec3(-inward * slope, 1.0));
    float rim = clamp(slope / 2.2, 0.0, 1.0);

    // what it bends: the rim looks further in, each colour a little differently
    vec2 off = inward * slope * bend * px;
    float blur = frost * (1.0 - 0.7 * rim);
    vec3 c = vec3(look(uv + off * (1.0 + fringe), blur).r, look(uv + off, blur).g, look(uv + off * (1.0 - fringe), blur).b);
    c = mix(c, veil.rgb, veil.a);
    c = clamp(mix(vec3(dot(c, vec3(0.299, 0.587, 0.114))), c, 1.2), 0.0, 1.0);

    // its colour. Mostly from the blurred picture, so a joined drop's colour runs into the neck
    vec3 kind = clamp(mix(here.rgb / here.a, s.rgb / max(s.a, 0.02), 0.7), 0.0, 1.0);
    float full = 1.0 - seen;
    vec4 q = quiet, q2 = quiet2, n = neutral, a = joined, a2 = joined2;
    q.a = max(q.a, full); q2.a = max(q2.a, full); n.a = max(n.a, full); a.a = max(a.a, full); a2.a = max(a2.a, full);
    // (the rim is clearer than the body, as a lens is)
    float body = 1.0 - 0.35 * rim * seen;
    q.a *= body; q2.a *= body; n.a *= body; a.a *= body; a2.a *= body;
    vec3 rest = mix(mix(tinted(c, q, quietLight), tinted(c, q2, quiet2Light), kind.g), tinted(c, n, neutralLight), kind.b);
    vec3 lit = mix(tinted(c, a, joinedLight), tinted(c, a2, joined2Light), kind.g);
    c = mix(rest, lit, kind.r);

    // the light: from the top left, and through the glass onto the far side
    float facing = dot(-inward, normalize(vec2(-0.55, -0.83)));
    float glow = pow(max(facing, 0.0), 2.0) + 0.55 * pow(max(-facing, 0.0), 3.0);
    float line = here.a * (1.0 - texture(shapes, uv - inward * 1.5 * px).a);
    vec3 H = normalize(vec3(-0.33, -0.5, 1.6));
    float spot = pow(max(dot(N, H), 0.0), 70.0) * rim;
    // (a sheen from above through the whole of it, brightest just inside the rim)
    float sheen = rim * rim * (0.05 + 0.26 * glow);
    c += line * (0.14 + 0.66 * glow) + sheen + 0.25 * spot;
    c = clamp(c, 0.0, 1.0);

    float all = here.a;
    fragColor = vec4(c * all, all + under * (1.0 - all)) * qt_Opacity;
}
