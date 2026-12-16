# M3E in QML (Quickshell, Qt 6.12)

Read the project's QML traps first (dotfiles memory: quickshell-qml-traps, qt612-effect-crashes). Reuse the project's parts before writing new ones (ux-expert law 7).

## Springs

- A real spring: `shared/SpringValue.qml` (`to`, `value`, `stiffness`, `dampingRatio`, keeps velocity on retarget). Bind the property to `spring.value`, set `spring.to`.
  ```qml
  SpringValue { id: sx; stiffness: 800; dampingRatio: 0.6; to: open ? 1 : 0.6 }   // expressive fast spatial
  transform: Scale { xScale: sx.value; yScale: sx.value }
  ```
- Qt's `SpringAnimation` (spring / damping / mass) is not M3E's parameterisation; don't eyeball it into one.
- Bezier fallback where a project uses Behaviors (Puffy's Vars): `easing.type: Easing.BezierSpline; easing.bezierCurve: [x1, y1, x2, y2, 1, 1]` with the curves in tokens.md. Entering: emphasized decelerate; exiting: emphasized accelerate; on screen: standard / emphasized.
- Colour: `ColorAnimation` 150–200 ms on standard; never a spring with overshoot.
- Reduced motion: a project flag (Puffy `Vars.reduceMotion`) turns spatial springs into a short fade.

## Slider with the handle gap (no masks)

Draw the track as two bands, not one bar under a handle:

```qml
readonly property real at: value * width          // the handle's middle
readonly property real cut: 6 + 2                 // gap + half the 4 px handle
Rectangle { x: 0; width: at - cut; height: track; color: Theme.primary
            topLeftRadius: corner; bottomLeftRadius: corner; topRightRadius: 2; bottomRightRadius: 2 }
Rectangle { x: at + cut; width: parent.width - x; height: track; color: Theme.secondary_container
            topLeftRadius: 2; bottomLeftRadius: 2; topRightRadius: corner; bottomRightRadius: corner }
Rectangle { x: at - 2; width: 4; height: track + 12; y: -6; radius: 2; color: Theme.primary }   // handle
Rectangle { width: 4; height: 4; radius: 2; color: Theme.primary; x: parent.width - inset - 4 }  // stop dot
```

Puffy has this as `puffy/core/primitives/SlimBar.qml` (`value`, `fill`); Droplet's curved one is `droplet/Slider.qml` (also the thin seekbar mode).

## The wavy line

`Shape` + `ShapePath { strokeWidth: 4; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; fillColor: "transparent"; PathPolyline { path: points } }`, points every 2–3 px with `y = mid + amp * sin(2π·x / 40 − phase)`; animate `phase` 0 → 2π over 1000 ms, `amp` 0 ↔ 3 over 500 ms. Bent round a circle: the same with the radius waving (see `puffy/popups/MediaIsland.qml` `wavy()`). `preferredRendererType: Shape.CurveRenderer` for clean 4 px edges.

## Shapes with an image (album art, avatars)

`Shape` with a `ShapePath` whose `fillItem` is a hidden `Image` and `fillTransform` fits it; path from `m3shapes.js` scaled `Qt.size(w / 100, h / 100)` (see `puffy/core/primitives/ClockPill.qml` miniArt). Don't use `MultiEffect` masks or layered `fillItem` on Qt 6.12: they segfault the shell.

## Shape-morph button

```qml
Rectangle {
    radius: area.pressed ? 8 : height / 2                      // S button: 20 → 8
    Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
    color: Theme.primary
    Rectangle { anchors.fill: parent; radius: parent.radius; color: Theme.on_primary
                opacity: area.pressed ? 0.10 : area.containsMouse ? 0.08 : 0 }   // state layer
}
```

## Grouped (segmented) list

Puffy: `Primitives.GroupedListItem` (isFirst / isLast give 16 outer, 4 inner corners) in a `ColumnLayout { spacing: 2 }`; a row with icon, title, status and trailing buttons: `puffy/panels/ControlCenter/DetailRow.qml`; the page frame (header by the pill's edge, empty state, grows from its tile): `DetailPage.qml`.

## Sticky search bar

Put the bar outside the scrolling view (not in a ListView/GridView `header`, which scrolls away), on a band of surface_container; give the view a `topMargin` of the bar's height; show a 1 px outline_variant hairline when `contentY > -topMargin` (something is under it). See `puffy/windows/WallpaperSwitcher.qml`.

## Checking

Screenshot at 1:1 in the project's test rig (never the live shell), crop, and compare each number with components.md: track, handle, gaps, corners, stop dot, colours by role.
