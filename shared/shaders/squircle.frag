#version 440
#extension GL_GOOGLE_include_directive : enable
// A box with squircle corners, filled and edged with a colour (puffy/core/primitives/Squircle.qml).
// Build it with quickshell/scripts/build-shaders.sh.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float power;       // the corners' curve: 2 round .. 10 nearly square
    vec2 size;         // the box, px
    vec4 radii;        // top left, top right, bottom right, bottom left
    vec2 edge;         // towards the screen's edge it sits on; 0, 0: none
    float flare;       // how far its sides curve out into that edge
    float hollow;      // 1: everything round the box instead
    float reach;       // how far the item reaches past the box on every side
    float line;        // the border's width, inside the box
    vec4 fill;
    vec4 stroke;
};
#include "squircle.glsl"

void main() {
    float d = outline(qt_TexCoord0 * (size + 2.0 * reach) - reach);
    float px = max(length(vec2(dFdx(d), dFdy(d))), 1e-4);   // one screen pixel, however it's scaled
    vec4 c = mix(stroke, fill, clamp(0.5 - (d + line) / px, 0.0, 1.0));
    fragColor = c * clamp(0.5 - d / px, 0.0, 1.0) * qt_Opacity;
}
