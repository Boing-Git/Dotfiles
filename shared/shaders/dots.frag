#version 440
#extension GL_GOOGLE_include_directive : enable
// The visualizer's Grid and Sand layouts, pixel side (dotgrid.vert, dotsand.vert): one dot, a shape out of the
// `shapes` picture, in each cell of the sheet. The sheet is stretched and folded, so the way to the dot is
// turned back into pixels to keep it undistorted.
layout(location = 0) in vec2 cell;
layout(location = 1) in vec2 look;
layout(location = 2) in vec2 place;
layout(location = 0) out vec4 fragColor;
#include "dots.glsl"
layout(binding = 1) uniform sampler2D shapes;
layout(binding = 2) uniform sampler2D plate;

vec2 hash(vec2 p) {
    return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5);
}

void main() {
    vec2 id = floor(cell), any = hash(id);
    // loose dots lie anywhere in their cell, and hop about while the plate shakes under them
    vec2 hop = hash(id + floor(flow * 24.0)) - 0.5;
    vec2 c = cell - id - 0.5 - loose * ((any - 0.5) * 0.8 + hop * look.y);

    vec2 dx = dFdx(cell), dy = dFdy(cell);
    float det = dx.x * dy.y - dx.y * dy.x;
    det = abs(det) < 1e-5 ? 1e-5 : det;
    vec2 px = dFdx(place) * ((c.x * dy.y - c.y * dy.x) / det) + dFdy(place) * ((c.y * dx.x - c.x * dx.y) / det);

    float size = bead * (0.85 + 0.65 * look.y) * (1.0 - 0.4 * loose * any.x);
    vec2 at = px / size + 0.5;
    float kind = mod(id.x + id.y * 7.0, kinds);
    vec2 tile = vec2(mod(kind, tiles), floor(kind / tiles));
    float a = texture(shapes, (tile + clamp(at, 0.0, 1.0)) / tiles).a;
    a *= step(abs(at.x - 0.5), 0.5) * step(abs(at.y - 0.5), 0.5);
    a *= mix(1.0, texture(plate, place / side).a, step(0.001, loose));   // (sand past the edge has fallen off)
    a *= (0.7 + 0.3 * max(look.x, look.y)) * qt_Opacity;

    vec3 colour = mix(mix(inner.rgb, outer.rgb, look.x), hot.rgb, 0.65 * look.y);
    fragColor = vec4(colour * a, a);
}
