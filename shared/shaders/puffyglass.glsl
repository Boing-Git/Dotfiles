// What puffyglass.vert and puffyglass.frag are given: each member is a property of
// puffy/core/primitives/GlassBody.qml. Lengths in px, colours straight (not premultiplied).
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float up;          // which way is up in the window's clip space: 1, or -1 on Vulkan
    vec2 window;       // the window's size
    // the outline (squircle.glsl)
    vec2 size;
    vec4 radii;
    vec2 edge;
    float power;
    float flare;
    float hollow;
    float reach;       // how far the item reaches past the box on every side
    float present;     // how much of the panel is there, 0..1 (one that closes fades)
    vec4 tint;         // the panel's own colour, and how much of it is in the glass
    vec2 readable;     // the least and the most light its words can be read on (tinted.glsl)
    // the glass
    float bend;
    float fringe;
    float rim;
    float specular;
    float fresnel;
    float grain;
    float bevel;
    float dome;
    float cover;
    float vivid;
    float cool;
    float bright;
    float shade;
    float spread;
    float drop;
};
