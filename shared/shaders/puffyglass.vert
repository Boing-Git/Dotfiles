#version 440
#extension GL_GOOGLE_include_directive : enable
// Puffy's liquid glass, vertex side (see puffyglass.frag): where each corner of the item lands on the
// window, worked out from qt_Matrix itself, so the glass always sees the part of the picture that is
// behind it, wherever it is and however it moves. Build it with quickshell/scripts/build-shaders.sh.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 qt_TexCoord0;
layout(location = 1) out vec2 place;   // on the window, 0..1, y down
out gl_PerVertex { vec4 gl_Position; };
#include "puffyglass.glsl"

void main() {
    qt_TexCoord0 = qt_MultiTexCoord0;
    gl_Position = qt_Matrix * qt_Vertex;
    vec2 ndc = gl_Position.xy / gl_Position.w;
    place = vec2(ndc.x * 0.5 + 0.5, 0.5 - ndc.y * 0.5 * up);
}
