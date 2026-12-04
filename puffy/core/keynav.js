.pragma library

// Keyboard navigation for Puffy's panels, the same everywhere:
//   arrows      move to the nearest control that way (move)
//   Tab         next / previous control (Qt's own focus chain: items with activeFocusOnTab)
//   Enter Space the focused control's activate(); Space its toggle() when it has one (a tile
//               that opens a menu on Enter switches on Space)
//   Escape      one level back: each panel decides (a submenu, the search text, then the panel)
// A control takes part by setting `activeFocusOnTab: true`, giving itself `function activate()`
// and a Primitives.FocusRing to show it holds the keys.

// the controls under `root` that can take the keys now: shown, enabled, not faded out
function focusables(root) {
    const out = [];
    const walk = item => {
        if (!item || !item.visible || item.opacity === 0 || item.enabled === false)
            return;
        if (item !== root && item.activeFocusOnTab)
            out.push(item);
        const kids = item.children || [];
        for (let i = 0; i < kids.length; i++)
            walk(kids[i]);
    };
    walk(root);
    return out;
}

function _box(item, root) {
    const p = item.mapToItem(root, 0, 0);
    return { x: p.x, y: p.y, w: item.width, h: item.height, cx: p.x + item.width / 2, cy: p.y + item.height / 2 };
}

function _inside(item, root) {
    for (let p = item; p; p = p.parent)
        if (p === root)
            return true;
    return false;
}

// Moves the keys to the nearest control in `dir` ("left" | "right" | "up" | "down") from the one
// holding them (the first control when none inside `root` does). Left / Right only go to a
// control level with this one (their heights overlap), so a row never jumps to a button far
// above; Up / Down prefer one in the same column and take any other only when none is. Nearest
// is the distance along the arrow plus twice the drift across it. True when something took them.
function move(root, dir, current) {
    const all = focusables(root);
    if (all.length === 0)
        return false;
    if (!current || !_inside(current, root) || current === root) {
        focus(all[0]);
        return true;
    }
    const from = _box(current, root);
    const sideways = dir === "left" || dir === "right";
    let best = null, bestScore = Infinity;
    for (const item of all) {
        if (item === current || _inside(current, item) || _inside(item, current))
            continue;
        const b = _box(item, root);
        const dx = b.cx - from.cx, dy = b.cy - from.cy;
        let along, across, overlap;
        switch (dir) {
        case "left": along = -dx; across = Math.abs(dy); break;
        case "right": along = dx; across = Math.abs(dy); break;
        case "up": along = -dy; across = Math.abs(dx); break;
        default: along = dy; across = Math.abs(dx); break;
        }
        if (along <= 1)
            continue;
        if (sideways)
            overlap = Math.min(b.y + b.h, from.y + from.h) - Math.max(b.y, from.y) > 0;
        else
            overlap = Math.min(b.x + b.w, from.x + from.w) - Math.max(b.x, from.x) > 0;
        if (sideways && !overlap)
            continue;
        const score = along + 2 * across + (overlap ? 0 : 100000);
        if (score < bestScore) {
            bestScore = score;
            best = item;
        }
    }
    if (best)
        focus(best);
    return !!best;
}

// the keys to `item` (as Tab would give them, so its FocusRing shows), scrolled into view
function focus(item) {
    item.forceActiveFocus(Qt.TabFocusReason);
    ensureVisible(item);
}

// Enter / Space on the control holding the keys: its activate(), when it has one
function activate(current) {
    for (let p = current; p; p = p.parent) {
        if (typeof p.activate === "function") {
            p.activate();
            return true;
        }
        if (p.activeFocusOnTab)
            return false;
    }
    return false;
}

// Space on a control that both opens something and switches something (a tile with a menu):
// its toggle(), when it has one; activate() otherwise
function toggle(current) {
    for (let p = current; p; p = p.parent) {
        if (typeof p.toggle === "function") {
            p.toggle();
            return true;
        }
        if (p.activeFocusOnTab)
            return false;
    }
    return false;
}

// The arrows, Enter and Space for a panel: call from its Keys.onPressed with the key event, its
// content item and the item holding the keys (Window.activeFocusItem). True when handled.
function handle(event, root, current) {
    const dirs = { [Qt.Key_Left]: "left", [Qt.Key_Right]: "right", [Qt.Key_Up]: "up", [Qt.Key_Down]: "down" };
    const dir = dirs[event.key];
    if (dir !== undefined)
        return move(root, dir, current);
    if (event.key === Qt.Key_Space && toggle(current))
        return true;
    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)
        return activate(current);
    return false;
}

// Scrolls the Flickables around `item` so all of it shows
function ensureVisible(item) {
    for (let p = item.parent; p; p = p.parent) {
        if (p.contentY === undefined || p.contentItem === undefined || !p.interactive)
            continue;
        const top = item.mapToItem(p.contentItem, 0, 0).y;
        const bottom = top + item.height;
        const margin = 12;
        if (top - margin < p.contentY)
            p.contentY = Math.max(p.originY !== undefined ? p.originY : 0, top - margin);
        else if (bottom + margin > p.contentY + p.height)
            p.contentY = Math.min(bottom + margin - p.height, (p.originY || 0) + p.contentHeight - p.height);
        return;
    }
}

// A ListView or GridView scrolled (with `anim`, a NumberAnimation on contentY) just enough to show
// its current item. The view's own geometry decides (spacing, margins, a moved origin after a
// filter), not a fixed row height.
function scrollToCurrent(view, anim) {
    if (view.currentIndex < 0)
        return;
    const from = view.contentY;
    view.positionViewAtIndex(view.currentIndex, 4 /* ItemView.Contain */);
    const to = view.contentY;
    if (Math.abs(to - from) < 0.5)
        return;
    view.contentY = from;
    if (anim) {
        anim.to = to;
        anim.restart();
    } else {
        view.contentY = to;
    }
}
