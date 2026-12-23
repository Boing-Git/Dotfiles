import QtQuick
import "recipes.js" as Recipes

// A recipe (recipes.js), drawn. `pixels`: what it's drawn in, when that isn't its size on screen
// (a picture being saved).
ShaderEffect {
    id: hillsItem
    property var recipe: Recipes.DEFAULTS
    property size pixels: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
    property real corner: 0

    readonly property real seed: recipe.seed % 977 / 7
    readonly property size size: pixels
    readonly property real hills: recipe.hills
    readonly property real level: recipe.level / 100
    readonly property real rough: recipe.rough / 100
    readonly property real detail: recipe.detail / 100
    readonly property real kind: Recipes.KINDS.indexOf(recipe.kind)
    readonly property real mist: recipe.mist / 100
    readonly property real grain: recipe.grain / 100
    readonly property real stars: recipe.stars / 100
    readonly property real disc: Recipes.DISCS.indexOf(recipe.disc)
    readonly property point discAt: Qt.point(recipe.x / 100, recipe.y / 100)
    readonly property real discSize: recipe.discSize / 100
    readonly property real glow: recipe.glow / 100
    readonly property color sky0: recipe.skyTop
    readonly property color sky1: recipe.horizon
    readonly property color far: recipe.farHill
    readonly property color near: recipe.nearHill
    readonly property color light: recipe.light
    fragmentShader: Qt.resolvedUrl("shaders/hills.frag.qsb")
    onStatusChanged: if (status === ShaderEffect.Error) console.warn("Hills:", log)
}
