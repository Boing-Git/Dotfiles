#version 440
// The AI's light (AiGlow.qml): a line round a rounded box and the light it throws outwards. Google's
// rule for Gemini's gradients, on a rim: a sharp, almost opaque front edge that spreads out and
// fades towards its tail. Build it with quickshell/scripts/build-shaders.sh.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float head;      // where the front edge is, 0..1 along the rim (from the top left, clockwise)
    float lit;       // how lit the whole rim is, 0 (only the light and its tail) to 1
    float radius;
    float line;      // the line's width, px
    float reach;     // how far the light gets, px
    vec2 size;       // this item, px: the box and `pad` on each side
    float pad;
    vec4 c0;
    vec4 c1;
    vec4 c2;
    vec4 c3;
};

// how far round the rim p is, 0..1, clockwise from the top left corner's end
float along(vec2 p, vec2 h, float r) {
    vec2 s = h - r;
    float q = 1.5707963 * r;
    float all = 4.0 * (s.x + s.y + q);
    vec2 a = abs(p) - s;
    float at;
    if (a.x > 0.0 && a.y > 0.0) {
        // in a corner: by the angle
        float t = atan(a.y, a.x) / 1.5707963 * q;
        if (p.x > 0.0 && p.y < 0.0) at = 2.0 * s.x + (q - t);
        else if (p.x > 0.0) at = 2.0 * s.x + q + 2.0 * s.y + t;
        else if (p.y > 0.0) at = 4.0 * s.x + 2.0 * q + 2.0 * s.y + (q - t);
        else at = 4.0 * s.x + 3.0 * q + 4.0 * s.y + t;
    } else if (a.y - r > a.x - r) {
        at = p.y < 0.0 ? p.x + s.x : 2.0 * s.x + 2.0 * q + 2.0 * s.y + (s.x - p.x);
    } else {
        at = p.x > 0.0 ? 2.0 * s.x + q + (p.y + s.y) : 4.0 * s.x + 3.0 * q + 2.0 * s.y + (s.y - p.y);
    }
    return at / all;
}

vec3 hue(float t) {
    t = fract(t) * 4.0;
    vec3 a = t < 1.0 ? c0.rgb : t < 2.0 ? c1.rgb : t < 3.0 ? c2.rgb : c3.rgb;
    vec3 b = t < 1.0 ? c1.rgb : t < 2.0 ? c2.rgb : t < 3.0 ? c3.rgb : c0.rgb;
    return mix(a, b, smoothstep(0.0, 1.0, fract(t)));
}

void main() {
    vec2 p = qt_TexCoord0 * size - size * 0.5;
    vec2 h = size * 0.5 - pad;
    float r = min(radius, min(h.x, h.y) - 0.01);
    vec2 q = abs(p) - h + r;
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
    float s = along(p, h, r);

    // behind the front edge: 0 at it, 1 a whole turn later
    float back = fract(head - s);
    float front = smoothstep(0.0, 0.006, back);
    float tail = front * pow(1.0 - back, 1.8);
    float light = max(tail, lit);

    // tight at the front, wide at the tail
    float wide = reach * mix(0.35 + 0.65 * smoothstep(0.0, 0.4, back), 0.7, lit);
    float halo = exp(-max(d, 0.0) / (wide * 0.45)) * 0.75;
    // (gone before the item's edge, or a straight cut shows)
    halo *= 1.0 - smoothstep(pad * 0.6, pad, d);
    float edge = 1.0 - smoothstep(line - 0.5, line + 0.5, d);
    float a = clamp(max(halo, edge), 0.0, 1.0) * light;
    // nothing under the box itself, so a see-through one isn't tinted
    a *= smoothstep(-1.5, -0.5, d);
    fragColor = vec4(hue(s - head * 0.5) * a, a) * qt_Opacity;
}
