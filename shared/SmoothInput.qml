import QtQuick

// A field to type in, its letters drawn as SmoothText draws them, so what is typed matches the
// labels around it. Still a plain TextInput. Every shell's and app's (shared/, linked into each).
TextInput {
    // (as SmoothText: always pass a colour in)
    required color

    renderType: TextInput.QtRendering
    font.hintingPreference: Font.PreferNoHinting
    font.family: Shared.textFont
}
