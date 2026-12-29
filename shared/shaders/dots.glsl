// what the visualizer's dot shaders get from DesktopAudioVisualizer.qml, by name
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float side;     // the item's side, px
    float cells;    // dots along each side of the sheet
    float bead;     // a dot's size, px
    float tiles;    // the picture of shapes is this many wide and high,
    float kinds;    // and has this many of them
    float loose;    // how far a dot lies from its cell's middle, 0..1 (sand; 0 is a clean grid)
    float flow;     // time, faster the louder it is
    float bass;     // 0..1
    float mid;
    float treble;
    float blend;    // sand: from the last figure to this one, 0..1
    float settle;   // sand: scattered .. gathered on the lines, 0..1
    vec4 inner;     // colours: calm, towards the rim, and where the music moves it most
    vec4 outer;
    vec4 hot;
    vec4 figure;    // sand: the plate's two wave numbers and their sign
    vec4 lastFigure;
    mat4 outlineA;  // ball: its shape, 64 distances from the middle, clockwise from the top
    mat4 outlineB;
    mat4 outlineC;
    mat4 outlineD;
};
