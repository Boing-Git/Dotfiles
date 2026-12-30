.pragma library

// Keyboard navigation for Puffy's panels, the desktop clock's dialog and the apps, the same everywhere:
//   arrows      move to the nearest control that way (move)
//   Tab         next / previous control (Qt's own focus chain: items with activeFocusOnTab)
//   Enter Space the focused control's activate(); Space its toggle() when it has one (a tile
//               that opens a menu on Enter switches on Space)
//   Escape      one level back: each panel decides (a submenu, the search text, then the panel)
// A control takes part by setting `activeFocusOnTab: true`, giving itself `function activate()`
// and a Primitives.FocusRing to show it holds the keys. The apps' own controls (shared/settings) work
// Enter and Space themselves: their window passes the rest to keys() and follow().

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
// `crossing`: with nothing level, Left / Right cross over to another list (an app's rail and its page).
function move(root, dir, current, crossing) {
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
        // (a button inside a row is beside the row: right goes to it, left comes back)
        if (item === current || !sideways && (_inside(current, item) || _inside(item, current)))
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
        if (sideways && !overlap && !(crossing && _listOf(item) && _listOf(item) !== _listOf(current)))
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

// ── an app's window ── on what holds all of it:
//   focus: true
//   Keys.onPressed: e => e.accepted = Nav.keys(e, id, Window.activeFocusItem)
//   Window.onActiveFocusItemChanged: Nav.follow(id, Window)
// The arrows move as in a panel, but up and down first stay in the list they are in, and scroll it where it has nothing
// more to go to; Page Up, Page Down, Home and End scroll. True when it did something.
function keys(event, root, current) {
    if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier | Qt.ShiftModifier))
        return false;
    const dir = { [Qt.Key_Left]: "left", [Qt.Key_Right]: "right", [Qt.Key_Up]: "up", [Qt.Key_Down]: "down" }[event.key];
    const view = _viewOf(root, current);
    const page = view ? view.height * 0.9 : 0;
    const by = { [Qt.Key_Up]: -80, [Qt.Key_Down]: 80, [Qt.Key_PageUp]: -page, [Qt.Key_PageDown]: page, [Qt.Key_Home]: -1e9, [Qt.Key_End]: 1e9 }[event.key];
    if (dir === undefined)
        return by !== undefined && _scroll(view, by);
    if (by !== undefined && view && _inside(current, view) && (move(view.contentItem, dir, current) || _scroll(view, by)))
        return true;
    return move(root, dir, current, true) || by !== undefined && _scroll(view, by);
}

// what holds the keys now is in sight; when it went away with its page, the window has them again (not when you only
// went to another window: Qt gives them back to it when you return)
// (nothing scrolls when the window itself gets the keys back: that took the page away from where you were reading)
let _was = null;
function follow(root, win) {
    const held = () => win.activeFocusItem && win.activeFocusItem.parent;
    if (held()) {
        if (win.activeFocusItem !== _was)
            ensureVisible(win.activeFocusItem);
        _was = win.activeFocusItem;
    } else
        Qt.callLater(() => { if (win.active && !held()) root.forceActiveFocus(); });
}

// the list an item is in
function _listOf(item) {
    for (let p = item.parent; p; p = p.parent)
        if (p.contentY !== undefined)
            return p;
    return null;
}

function _scrolls(p) { return p.contentY !== undefined && p.contentItem !== undefined && p.interactive && p.contentHeight > p.height + 1; }

// what the scrolling keys scroll: the list round `item`, or else the biggest one that shows
function _viewOf(root, item) {
    for (let p = item; p && p !== root; p = p.parent)
        if (_scrolls(p))
            return p;
    let best = null;
    const walk = it => {
        if (!it || !it.visible || it.opacity === 0)
            return;
        if (_scrolls(it) && (!best || it.width * it.height > best.width * best.height))
            best = it;
        for (const kid of Array.from(it.children || []))
            walk(kid);
    };
    walk(root);
    return best;
}

function _scroll(view, by) {
    if (!view)
        return false;
    const top = view.originY || 0;
    const to = Math.max(top, Math.min(top + view.contentHeight - view.height, view.contentY + by));
    if (Math.abs(to - view.contentY) < 1)
        return false;
    view.contentY = to;
    return true;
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
