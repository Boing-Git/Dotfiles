//! The infinite canvas: floating windows on a workspace you pan around as one, instead of
//! tiling them onto the screen. Hyprland's "Infinite" layout (hypr/modules/layouts/infinite.lua)
//! binds its keys to these commands.
//!
//! A Rust port of hyprland-infinite-desktop-v2 by Sarods2D (https://github.com/sarodscommits/
//! hyprland-infinitie-desktop-v2), under the MIT License below. What changed in the port:
//! Hyprland is spoken to over its socket instead of by running hyprctl, and the pan follows
//! the cursor while Super + Alt + left button is held (a Hyprland bind) instead of reading the
//! keyboard and mouse from /dev/input, so it needs no `input` group.
//!
//! MIT License
//!
//! Copyright (c) 2026 Sarods2D
//!
//! Permission is hereby granted, free of charge, to any person obtaining a copy of this
//! software and associated documentation files (the "Software"), to deal in the Software
//! without restriction, including without limitation the rights to use, copy, modify, merge,
//! publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons
//! to whom the Software is furnished to do so, subject to the following conditions:
//!
//! The above copyright notice and this permission notice shall be included in all copies or
//! substantial portions of the Software.
//!
//! THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED,
//! INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR
//! PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE
//! FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR
//! OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER
//! DEALINGS IN THE SOFTWARE.

use crate::utils::die;
use serde_json::{json, Map, Value};
use std::io::{Read, Write};
use std::os::unix::net::UnixStream;
use std::path::PathBuf;
use std::thread::sleep;
use std::time::{Duration, Instant};

pub const CREDIT: &str = "The infinite canvas is a port of hyprland-infinite-desktop-v2 by Sarods2D \
(https://github.com/sarodscommits/hyprland-infinitie-desktop-v2), MIT License.";

/// How far a key press moves or resizes a floating window (px)
const STEP: i64 = 90;
const MIN_SIZE: i64 = 100;

#[derive(Clone, Copy, PartialEq, Debug)]
pub enum Dir {
    Left,
    Right,
    Up,
    Down,
}

impl Dir {
    pub fn parse(s: &str) -> Dir {
        match s {
            "left" | "l" => Dir::Left,
            "right" | "r" => Dir::Right,
            "up" | "u" => Dir::Up,
            "down" | "d" => Dir::Down,
            _ => die(&format!("'{}' is not a direction (left, right, up, down)", s)),
        }
    }
    fn short(self) -> &'static str {
        match self {
            Dir::Left => "l",
            Dir::Right => "r",
            Dir::Up => "u",
            Dir::Down => "d",
        }
    }
    fn delta(self, step: i64) -> (i64, i64) {
        match self {
            Dir::Left => (-step, 0),
            Dir::Right => (step, 0),
            Dir::Up => (0, -step),
            Dir::Down => (0, step),
        }
    }
    fn opposite(self) -> Dir {
        match self {
            Dir::Left => Dir::Right,
            Dir::Right => Dir::Left,
            Dir::Up => Dir::Down,
            Dir::Down => Dir::Up,
        }
    }
}

// ── Hyprland, over its socket ──

fn socket() -> PathBuf {
    let run = std::env::var("XDG_RUNTIME_DIR").unwrap_or_else(|_| "/tmp".into());
    let sig = std::env::var("HYPRLAND_INSTANCE_SIGNATURE").unwrap_or_else(|_| die("Hyprland isn't running"));
    PathBuf::from(run).join("hypr").join(sig).join(".socket.sock")
}

fn hypr(cmd: &str) -> String {
    let mut s = UnixStream::connect(socket()).unwrap_or_else(|e| die(&format!("can't reach Hyprland: {}", e)));
    s.write_all(cmd.as_bytes()).unwrap_or_else(|e| die(&e.to_string()));
    let mut out = String::new();
    let _ = s.read_to_string(&mut out);
    out
}

fn query(what: &str) -> Value {
    serde_json::from_str(&hypr(&format!("j/{}", what))).unwrap_or(Value::Null)
}

fn batch(exprs: &[String]) {
    if !exprs.is_empty() {
        let cmds: Vec<String> = exprs.iter().map(|e| format!("dispatch {}", e)).collect();
        hypr(&format!("[[BATCH]]{}", cmds.join(";")));
    }
}

fn move_to(addr: &str, x: i64, y: i64) -> String {
    format!("hl.dsp.window.move({{ window = \"address:{}\", x = {}, y = {}, relative = false }})", addr, x, y)
}
fn resize_to(addr: &str, w: i64, h: i64) -> String {
    format!("hl.dsp.window.resize({{ window = \"address:{}\", x = {}, y = {}, relative = false }})", addr, w, h)
}
fn toggle_float(addr: &str) -> String {
    format!("hl.dsp.window.float({{ action = \"toggle\", window = \"address:{}\" }})", addr)
}

// ── what's on screen ──

#[derive(Clone, Debug)]
struct Win {
    addr: String,
    x: i64,
    y: i64,
    w: i64,
    h: i64,
    floating: bool,
}

impl Win {
    fn from(v: &Value) -> Option<Win> {
        let n = |k: &str, i: usize| v[k][i].as_i64();
        Some(Win {
            addr: v["address"].as_str()?.to_string(),
            x: n("at", 0)?,
            y: n("at", 1)?,
            w: n("size", 0)?,
            h: n("size", 1)?,
            floating: v["floating"].as_bool().unwrap_or(false),
        })
    }
    fn center(&self) -> (i64, i64) {
        (self.x + self.w / 2, self.y + self.h / 2)
    }
}

/// The focused monitor in layout coordinates: (x, y, width, height)
#[derive(Clone, Copy)]
struct Screen {
    x: i64,
    y: i64,
    w: i64,
    h: i64,
}

impl Screen {
    fn focused() -> Screen {
        let mons = query("monitors");
        let list = mons.as_array().cloned().unwrap_or_default();
        let m = list.iter().find(|m| m["focused"].as_bool() == Some(true)).or(list.first());
        let Some(m) = m else { return Screen { x: 0, y: 0, w: 1920, h: 1080 } };
        let scale = m["scale"].as_f64().filter(|s| *s > 0.0).unwrap_or(1.0);
        let i = |k: &str| m[k].as_i64().unwrap_or(0);
        // a rotated monitor (transform 1, 3, 5, 7) swaps width and height
        let (w, h) = if i("transform") % 2 == 1 { (i("height"), i("width")) } else { (i("width"), i("height")) };
        Screen { x: i("x"), y: i("y"), w: (w as f64 / scale) as i64, h: (h as f64 / scale) as i64 }
    }
    fn center(&self) -> (i64, i64) {
        (self.x + self.w / 2, self.y + self.h / 2)
    }
}

fn workspace_id() -> Option<i64> {
    query("activeworkspace")["id"].as_i64()
}

/// The windows on the active workspace
fn windows(ws: i64) -> Vec<Win> {
    query("clients")
        .as_array()
        .map(|a| {
            a.iter()
                .filter(|c| c["workspace"]["id"].as_i64() == Some(ws) && c["mapped"].as_bool() != Some(false) && c["hidden"].as_bool() != Some(true))
                .filter_map(Win::from)
                .collect()
        })
        .unwrap_or_default()
}

fn active() -> Option<Win> {
    Win::from(&query("activewindow"))
}

fn shift_all(wins: &[Win], dx: i64, dy: i64) -> Vec<String> {
    wins.iter().map(|w| move_to(&w.addr, w.x + dx, w.y + dy)).collect()
}

// ── focus: centre the next window that way (the canvas pans to it) ──

/// The window to go to from `from` (the centre being looked at), as the original picks it:
/// the nearest one that way that lines up with `cur`, else the nearest one that way at all,
/// else (wrapping round) the nearest one the other way
fn pick(wins: &[Win], cur: &Win, from: (i64, i64), dir: Dir) -> Option<Win> {
    let overlap = |a: (i64, i64), b: (i64, i64)| !(a.1 <= b.0 || a.0 >= b.1);
    let ahead = |w: &Win, d: Dir| {
        let (wx, wy) = w.center();
        match d {
            Dir::Left => (wx < from.0).then(|| from.0 - wx),
            Dir::Right => (wx > from.0).then(|| wx - from.0),
            Dir::Up => (wy < from.1).then(|| from.1 - wy),
            Dir::Down => (wy > from.1).then(|| wy - from.1),
        }
    };
    let lined_up = |w: &Win| match dir {
        Dir::Left | Dir::Right => overlap((cur.y, cur.y + cur.h), (w.y, w.y + w.h)),
        Dir::Up | Dir::Down => overlap((cur.x, cur.x + cur.w), (w.x, w.x + w.w)),
    };
    let nearest = |it: Vec<(&Win, i64)>| it.into_iter().min_by_key(|p| p.1).map(|p| p.0.clone());
    let others = || wins.iter().filter(|w| w.addr != cur.addr);
    nearest(others().filter(|w| lined_up(w)).filter_map(|w| ahead(w, dir).map(|d| (w, d))).collect())
        .or_else(|| nearest(others().filter_map(|w| ahead(w, dir).map(|d| (w, d))).collect()))
        .or_else(|| nearest(others().filter_map(|w| ahead(w, dir.opposite()).map(|d| (w, d))).collect()))
}

pub fn focus(dir: Dir) {
    let Some(ws) = workspace_id() else { return };
    let floating: Vec<Win> = windows(ws).into_iter().filter(|w| w.floating).collect();
    if floating.is_empty() {
        hypr(&format!("dispatch hl.dsp.focus({{ direction = \"{}\" }})", dir.short()));
        return;
    }
    let mid = Screen::focused().center();
    let dist = |w: &Win| {
        let (x, y) = w.center();
        (((x - mid.0).pow(2) + (y - mid.1).pow(2)) as f64).sqrt()
    };
    // nothing centred yet, or nothing focused: centre the window nearest the middle first
    let centred = floating.iter().any(|w| dist(w) < 100.0);
    let cur = active().filter(|a| a.floating && floating.iter().any(|w| w.addr == a.addr));
    let target = match cur {
        Some(c) if centred => pick(&floating, &c, mid, dir),
        _ => floating.iter().min_by(|a, b| dist(a).total_cmp(&dist(b))).cloned(),
    };
    if let Some(t) = target {
        centre_on(&floating, &t, mid);
    }
}

/// Pan the canvas so `t` is in the middle, and focus it
fn centre_on(floating: &[Win], t: &Win, mid: (i64, i64)) {
    let (tx, ty) = t.center();
    let mut exprs = if t.floating { shift_all(floating, mid.0 - tx, mid.1 - ty) } else { Vec::new() };
    exprs.push(format!("hl.dsp.focus({{ window = \"address:{}\" }})", t.addr));
    batch(&exprs);
}

/// The window at `address` (as Hyprland lists it, 0x...) centred and focused: the overview's click
pub fn show(address: &str) {
    let Some(ws) = workspace_id() else { return };
    let wins = windows(ws);
    let Some(t) = wins.iter().find(|w| w.addr == address).cloned() else { die(&format!("no window {} on this workspace", address)) };
    let floating: Vec<Win> = wins.into_iter().filter(|w| w.floating).collect();
    centre_on(&floating, &t, Screen::focused().center());
}

// ── move: the focused window a step; at the screen's edge the canvas moves instead ──

/// How far the window really moves, and whether it ran into the edge
fn step_within(w: &Win, s: &Screen, dir: Dir) -> ((i64, i64), bool) {
    let room = match dir {
        Dir::Left => w.x - s.x,
        Dir::Right => s.x + s.w - (w.x + w.w),
        Dir::Up => w.y - s.y,
        Dir::Down => s.y + s.h - (w.y + w.h),
    };
    let go = STEP.min(room.max(0));
    (dir.delta(go), go < STEP)
}

pub fn move_window(dir: Dir) {
    let Some(win) = active() else { return };
    if !win.floating {
        hypr(&format!("dispatch hl.dsp.window.move({{ direction = \"{}\" }})", dir.short()));
        return;
    }
    let Some(ws) = workspace_id() else { return };
    let ((dx, dy), at_edge) = step_within(&win, &Screen::focused(), dir);
    let mut exprs = vec![move_to(&win.addr, win.x + dx, win.y + dy)];
    if at_edge {
        // the rest of the canvas comes the other way, a whole step
        let (sx, sy) = dir.delta(STEP);
        let others: Vec<Win> = windows(ws).into_iter().filter(|w| w.floating && w.addr != win.addr).collect();
        exprs.extend(shift_all(&others, -sx, -sy));
    }
    batch(&exprs);
}

// ── resize: the focused floating window, from its right / bottom edge ──

pub fn resize(dir: Dir) {
    let Some(win) = active().filter(|w| w.floating) else { return };
    let (w, h) = match dir {
        Dir::Right => (win.w + STEP, win.h),
        Dir::Left => ((win.w - STEP).max(MIN_SIZE), win.h),
        Dir::Down => (win.w, win.h + STEP),
        Dir::Up => (win.w, (win.h - STEP).max(MIN_SIZE)),
    };
    batch(&[resize_to(&win.addr, w, h)]);
}

// ── fill: the focused window as big as the screen, still floating on the canvas ──

/// The screen less what bars reserve and gaps_out: where a filled window goes
fn fill_area() -> Screen {
    let s = Screen::focused();
    let mons = query("monitors");
    let list = mons.as_array().cloned().unwrap_or_default();
    let m = list.iter().find(|m| m["focused"].as_bool() == Some(true)).or(list.first()).cloned().unwrap_or(Value::Null);
    let r = |i: usize| m["reserved"][i].as_i64().unwrap_or(0); // left, top, right, bottom
    let gap = query("getoption general:gaps_out")["css"]
        .as_str()
        .and_then(|c| c.split_whitespace().next()?.parse::<i64>().ok())
        .unwrap_or(0);
    let border = query("getoption general:border_size")["int"].as_i64().unwrap_or(0);
    let pad = gap + border;
    Screen { x: s.x + r(0) + pad, y: s.y + r(1) + pad, w: s.w - r(0) - r(2) - 2 * pad, h: s.h - r(1) - r(3) - 2 * pad }
}

fn fill_file() -> PathBuf {
    state_file().with_file_name("omniformis-canvas-fill.json")
}

/// Unlike Hyprland's fullscreen, the window stays an ordinary floating one: the canvas keys
/// still move it and the other floating windows still come over it when focused.
/// A second press puts it back where it was and at its old size.
pub fn fill() {
    let Some(win) = active() else { return };
    let mut saved: Map<String, Value> =
        std::fs::read_to_string(fill_file()).ok().and_then(|s| serde_json::from_str(&s).ok()).unwrap_or_default();
    let mut exprs = Vec::new();
    if !win.floating {
        exprs.push(toggle_float(&win.addr));
    }
    match saved.remove(&win.addr) {
        Some(p) => {
            let n = |k: &str| p[k].as_i64().unwrap_or(0);
            exprs.push(resize_to(&win.addr, n("w"), n("h")));
            exprs.push(move_to(&win.addr, n("x"), n("y")));
        }
        None => {
            saved.insert(win.addr.clone(), json!({ "x": win.x, "y": win.y, "w": win.w, "h": win.h }));
            let a = fill_area();
            exprs.push(resize_to(&win.addr, a.w, a.h));
            exprs.push(move_to(&win.addr, a.x, a.y));
        }
    }
    // shortcut: a filled window that's closed leaves its entry here; harmless, addresses aren't reused soon
    let _ = std::fs::write(fill_file(), serde_json::to_string(&saved).unwrap_or_default());
    batch(&exprs);
}

// ── toggle: the workspace between the canvas and tiles, keeping where each window was ──

fn state_file() -> PathBuf {
    PathBuf::from(std::env::var("XDG_RUNTIME_DIR").unwrap_or_else(|_| "/tmp".into())).join("omniformis-canvas.json")
}
fn load_state() -> Map<String, Value> {
    std::fs::read_to_string(state_file()).ok().and_then(|s| serde_json::from_str(&s).ok()).unwrap_or_default()
}
fn save_state(s: &Map<String, Value>) {
    let _ = std::fs::write(state_file(), serde_json::to_string(s).unwrap_or_default());
}

pub fn toggle() {
    let Some(ws) = workspace_id() else { return };
    let key = ws.to_string();
    let wins = windows(ws);
    let mut state = load_state();
    if let Some(saved) = state.remove(&key) {
        // back onto the canvas, each where it was
        let saved = saved.as_object().cloned().unwrap_or_default();
        let mut exprs = Vec::new();
        for w in wins.iter().filter(|w| saved.contains_key(&w.addr)) {
            let p = &saved[&w.addr];
            let n = |k: &str| p[k].as_i64().unwrap_or(0);
            if !w.floating {
                exprs.push(toggle_float(&w.addr));
            }
            exprs.push(move_to(&w.addr, n("x"), n("y")));
            exprs.push(resize_to(&w.addr, n("w"), n("h")));
        }
        batch(&exprs);
    } else if wins.iter().any(|w| w.floating) {
        // into tiles, remembering the canvas
        let floating: Vec<&Win> = wins.iter().filter(|w| w.floating).collect();
        let saved: Map<String, Value> =
            floating.iter().map(|w| (w.addr.clone(), json!({ "x": w.x, "y": w.y, "w": w.w, "h": w.h }))).collect();
        state.insert(key, Value::Object(saved));
        batch(&floating.iter().map(|w| toggle_float(&w.addr)).collect::<Vec<_>>());
    } else {
        // tiles with no canvas saved: they all float where they are
        batch(&wins.iter().map(|w| toggle_float(&w.addr)).collect::<Vec<_>>());
    }
    save_state(&state);
}

// ── a change of layout: the windows already open come along ──

/// The class and title patterns of the windows that float in every layout (winrules.lua's): they aren't tiled.
/// shortcut: read as text, a rule or list at a time; a rule made any other way isn't seen
fn always_float(rules: &str) -> (Vec<regex::Regex>, Vec<regex::Regex>) {
    let quoted = regex::Regex::new(r#""([^"]+)""#).unwrap();
    let unescape = |s: &str| regex::Regex::new(&format!("^(?:{})$", s.replace("\\\\", "\\"))).ok();
    let list = |name: &str| -> Vec<regex::Regex> {
        let from = rules.split_once(&format!("local {} = {{", name)).and_then(|(_, r)| r.split_once("\n}")).map_or("", |(l, _)| l);
        quoted.captures_iter(from).filter_map(|c| unescape(&c[1])).collect()
    };
    let (mut classes, mut titles) = (list("float_classes"), list("float_titles"));
    let field = |rule: &str, name: &str| regex::Regex::new(&format!(r#"\b{} = "([^"]+)""#, name)).unwrap().captures(rule).and_then(|c| unescape(&c[1]));
    for rule in rules.split("hl.window_rule({").skip(1).map(|r| r.split("\n})").next().unwrap_or("")) {
        if rule.contains("float = true") && !rule.contains("match = { float") {
            match (field(rule, "class"), field(rule, "title")) {
                // (a rule on both: its title, or every window of the app would count)
                (_, Some(t)) => titles.push(t),
                (Some(c), None) => classes.push(c),
                _ => {}
            }
        }
    }
    (classes, titles)
}

/// The layout went to (`infinite`) or from the canvas: every open window floats, or is tiled again
pub fn layout_changed(infinite: bool) {
    if std::env::var("HYPRLAND_INSTANCE_SIGNATURE").is_err() {
        return;
    }
    let rules = std::fs::read_to_string(crate::utils::dotfiles_dir().join("hypr/modules/winrules.lua")).unwrap_or_default();
    let (classes, titles) = always_float(&rules);
    let clients = query("clients");
    let exprs: Vec<String> = clients
        .as_array()
        .into_iter()
        .flatten()
        .filter(|c| c["mapped"].as_bool() != Some(false) && c["pinned"].as_bool() != Some(true) && c["floating"].as_bool() == Some(!infinite))
        .filter(|c| {
            let is = |k: &str, l: &[regex::Regex]| c[k].as_str().is_some_and(|v| l.iter().any(|r| r.is_match(v)));
            infinite || !(is("class", &classes) || is("title", &titles))
        })
        .filter_map(|c| c["address"].as_str().map(toggle_float))
        .collect();
    batch(&exprs);
    // (the places `toggle` kept were for the canvas as it was)
    let _ = std::fs::remove_file(state_file());
}

// ── pan: the whole canvas follows the cursor while the pan bind is held ──

fn pan_file() -> PathBuf {
    state_file().with_file_name("omniformis-canvas-pan")
}

/// `start`: until `pan --stop` (the bind's release), the floating windows move with the
/// cursor. Two windows of it can't run at once: a new start takes over from the old one
pub fn pan(stop: bool) {
    let me = std::process::id().to_string();
    if stop {
        let _ = std::fs::remove_file(pan_file());
        return;
    }
    let _ = std::fs::write(pan_file(), &me);
    let Some(ws) = workspace_id() else { return };
    let cursor = || {
        let c = query("cursorpos");
        Some((c["x"].as_i64()?, c["y"].as_i64()?))
    };
    let Some(mut last) = cursor() else { return };
    // shortcut: a release Hyprland never delivers ends the pan after a minute, not at once
    let began = Instant::now();
    while began.elapsed() < Duration::from_secs(60) && std::fs::read_to_string(pan_file()).ok().as_deref() == Some(me.as_str()) {
        sleep(Duration::from_millis(16));
        let Some(now) = cursor() else { break };
        let (dx, dy) = (now.0 - last.0, now.1 - last.1);
        last = now;
        if dx != 0 || dy != 0 {
            let floating: Vec<Win> = windows(ws).into_iter().filter(|w| w.floating).collect();
            batch(&shift_all(&floating, dx, dy));
        }
    }
    if std::fs::read_to_string(pan_file()).ok().as_deref() == Some(me.as_str()) {
        let _ = std::fs::remove_file(pan_file());
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn w(addr: &str, x: i64, y: i64) -> Win {
        Win { addr: addr.into(), x, y, w: 100, h: 100, floating: true }
    }

    #[test]
    fn picks_the_lined_up_window_first() {
        let cur = w("a", 450, 450);
        // b is nearer but off to the side; c lines up
        let wins = vec![cur.clone(), w("b", 600, 100), w("c", 900, 450)];
        assert_eq!(pick(&wins, &cur, (500, 500), Dir::Right).unwrap().addr, "c");
    }

    #[test]
    fn wraps_round_to_the_far_side() {
        let cur = w("a", 450, 450);
        let wins = vec![cur.clone(), w("b", 0, 450), w("c", 200, 450)];
        // nothing to the right: round to the left, the nearest there (as the original does)
        assert_eq!(pick(&wins, &cur, (500, 500), Dir::Right).unwrap().addr, "c");
    }

    #[test]
    fn knows_what_always_floats() {
        let rules = std::fs::read_to_string("../../hypr/modules/winrules.lua").unwrap();
        let (classes, titles) = always_float(&rules);
        let is = |l: &[regex::Regex], s: &str| l.iter().any(|r| r.is_match(s));
        assert!(is(&classes, "dotfiles.settings") && is(&classes, "nwg-look") && is(&titles, "Save As"));
        assert!(!is(&classes, "org.wezfurlong.wezterm") && !is(&classes, "steam") && !is(&classes, "foot"));
    }

    #[test]
    fn a_step_stops_at_the_edge() {
        let s = Screen { x: 0, y: 0, w: 1000, h: 1000 };
        assert_eq!(step_within(&w("a", 500, 500), &s, Dir::Right), ((90, 0), false));
        assert_eq!(step_within(&w("a", 850, 500), &s, Dir::Right), ((50, 0), true));
        assert_eq!(step_within(&w("a", 0, 500), &s, Dir::Left), ((0, 0), true));
    }
}
