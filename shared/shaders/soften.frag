#version 440
// One pass of a Gaussian blur along `along` (droplet/Glass.qml runs two: across, then down). Build it
// with quickshell/scripts/build-shaders.sh.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 along;      // half the blur's sigma, as a share of the picture
};
layout(binding = 1) uniform sampler2D source;

void main() {
    // 13 taps, half a sigma apart: out to three sigmas
    vec4 sum = texture(source, qt_TexCoord0);
    float all = 1.0;
    for (int i = 1; i <= 6; i++) {
        float x = float(i) * 0.5;
        float w = exp(-0.5 * x * x);
        sum += w * (texture(source, qt_TexCoord0 + along * float(i)) + texture(source, qt_TexCoord0 - along * float(i)));
        all += 2.0 * w;
    }
    fragColor = sum / all * qt_Opacity;
}
