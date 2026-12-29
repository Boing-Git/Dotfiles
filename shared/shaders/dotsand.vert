#version 440
#extension GL_GOOGLE_include_directive : enable
// The visualizer's Sand layout, vertex side: Chladni's figures. A metal plate made to sing throws the sand off
// where it swings and gathers it along the lines that stay still. The sheet of grains (dots.frag draws them)
// slides downhill to those lines, so a new figure moves every grain to its new place.
// Build it with quickshell/scripts/build-shaders.sh.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 cell;
layout(location = 1) out vec2 look;    // (unused here), how hard the plate swings under it: 0..1
layout(location = 2) out vec2 place;   // on the item, px
out gl_PerVertex { vec4 gl_Position; };
#include "dots.glsl"

const float PI = 3.14159265;

// how far the plate swings at p (x) and which way that grows (yz), for one figure
vec3 swing(vec2 p, vec4 f) {
    vec2 a = f.xy * PI * p.x, b = f.yx * PI * p.y;
    return vec3(cos(a.x) * cos(b.x) + f.z * cos(a.y) * cos(b.y),
                -PI * (f.x * sin(a.x) * cos(b.x) + f.z * f.y * sin(a.y) * cos(b.y)),
                -PI * (f.y * cos(a.x) * sin(b.x) + f.z * f.x * cos(a.y) * sin(b.y)));
}

void main() {
    vec2 p = qt_MultiTexCoord0;
    float t = smoothstep(0.0, 1.0, blend), most = max(figure.x, figure.y);
    vec3 s = vec3(0.0);
    for (int i = 0; i < 4; i++) {
        s = mix(swing(p, lastFigure), swing(p, figure), t);
        vec2 way = s.x * s.yz / (dot(s.yz, s.yz) + 2.0 * most);   // (Newton's step to the line; gentle on the tops)
        p -= 0.45 * settle * way;
    }
    cell = qt_MultiTexCoord0 * cells;
    look = vec2(0.0, clamp(abs(s.x) * (bass + mid + treble), 0.0, 1.0));
    place = side * p;
    gl_Position = qt_Matrix * vec4(place, 0.0, 1.0);
}
