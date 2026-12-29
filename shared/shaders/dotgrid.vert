#version 440
#extension GL_GOOGLE_include_directive : enable
// The visualizer's Grid layout, vertex side: a square sheet wrapped over the front of a ball, the way NCS's
// videos have it. Bass swells the ball and rolls slow waves over it, mids and treble add finer ripples.
// dots.frag draws the dots. Build them with quickshell/scripts/build-shaders.sh.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 cell;
layout(location = 1) out vec2 look;   // how near the rim, how far pushed out: 0..1
out gl_PerVertex { vec4 gl_Position; };
layout(location = 2) out vec2 place;  // on the item, px
#include "dots.glsl"

// smooth, uneven waves, -1..1
float wave(vec3 p) {
    return sin(p.x + 1.7 * sin(p.y * 0.9 + p.z)) * cos(p.y * 1.1 + 1.3 * sin(p.z * 0.8 - p.x));
}

float distanceAt(float k) {
    int i = int(mod(k, 64.0)), m = i / 16, j = i - m * 16, row = j / 4;
    vec4 col = m == 0 ? vec4(outlineA[0][row], outlineA[1][row], outlineA[2][row], outlineA[3][row])
             : m == 1 ? vec4(outlineB[0][row], outlineB[1][row], outlineB[2][row], outlineB[3][row])
             : m == 2 ? vec4(outlineC[0][row], outlineC[1][row], outlineC[2][row], outlineC[3][row])
             :          vec4(outlineD[0][row], outlineD[1][row], outlineD[2][row], outlineD[3][row]);
    return col[j - row * 4];
}

void main() {
    vec2 p = qt_MultiTexCoord0 * 2.0 - 1.0;
    vec2 disc = p * sqrt(1.0 - 0.5 * p.yx * p.yx);   // the square, rounded
    float r = length(disc);
    vec3 n = vec3(r > 0.0 ? disc / r * sin(r * 1.5708) : vec2(0.0), cos(r * 1.5708));

    float push = 0.16 * bass
               + (0.03 + 0.22 * bass) * wave(n * 2.2 + flow)
               + 0.15 * mid * wave(n * 4.5 - flow * 1.4)
               + 0.08 * treble * wave(n * 11.0 + flow * 2.0);
    push = min(push, 0.4);   // (as far as the item has room for)
    vec2 at = n.xy * (1.0 + push) * (1.0 + 0.12 * n.z);   // (the near side a little bigger)

    // moulded to the shape picked for it, more towards its rim
    float k = r > 0.0 ? mod(atan(disc.x, -disc.y) / 6.28319 * 64.0 + 64.0, 64.0) : 0.0;
    at *= mix(1.0, mix(distanceAt(floor(k)), distanceAt(floor(k) + 1.0), fract(k)), r);

    cell = qt_MultiTexCoord0 * cells;
    look = vec2(1.0 - n.z, clamp(push * 2.5, 0.0, 1.0));
    place = side * (0.5 + at * 0.5 / 1.4);
    gl_Position = qt_Matrix * vec4(place, 0.0, 1.0);
}
