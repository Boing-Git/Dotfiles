#version 440
#extension GL_GOOGLE_include_directive : enable
// Whatever an item draws, cut to squircle corners (puffy/core/primitives/SquircleCut.qml). Build it with
// quickshell/scripts/build-shaders.sh.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float power;
    vec2 size;
    vec4 radii;
    vec2 edge;
    float flare;
    float hollow;
};
layout(binding = 1) uniform sampler2D source;
#include "squircle.glsl"

void main() {
    float d = outline(qt_TexCoord0 * size);
    float px = max(length(vec2(dFdx(d), dFdy(d))), 1e-4);
    fragColor = texture(source, qt_TexCoord0) * clamp(0.5 - d / px, 0.0, 1.0) * qt_Opacity;
}
