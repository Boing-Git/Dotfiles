.pragma library

// What a launcher's search box can do besides finding apps, in every shell: "=12*4" is a sum, "/web cats" searches the
// web, "./notes" finds a file. Finder.qml has the files; scripts/tests/finder.test.js checks this.

// a sum's answer as text, "" for anything that isn't a whole sum (2x3 and 2^3 get no answer rather than a wrong one)
function sum(text) {
    if (!/^[0-9+\-*/().%\s]+$/.test(text)) return ""
    // (JavaScript has comments, and reads 010 as 8)
    if (/\/[/*]/.test(text)) return ""
    let n
    try { n = eval(text.replace(/(^|[^\d.])0+(?=\d)/g, "$1")) } catch (e) { return "" }
    // (0.1+0.2 is 0.3 here, not 0.30000000000000004)
    return typeof n === "number" && isFinite(n) ? String(parseFloat(n.toPrecision(12))) : ""
}

// the rows for what's typed: [{ key, label, note, icon, command }] (no command: nothing to do yet), or null when it is a
// plain search. `files`: [{ name, path, folder }], null while they are being read; `home` is shown as ~
function rows(typed, files, home) {
    const text = typed.trim()
    if (text.startsWith("=")) {
        const words = text.substring(1).trim(), answer = sum(words)
        if (answer !== "") return [{ key: "sum", label: answer, note: "Enter copies it", icon: "calculate", command: ["wl-copy", "--", answer] }]
        return [{ key: "sum", label: words || "Type a sum", note: words ? "Not a whole sum yet: numbers and + − * / ( )" : "12*4, (3+4)/2, 100/7", icon: "calculate" }]
    }
    if (/^\/web(\s|$)/i.test(text)) {
        const words = text.substring(4).trim()
        if (words === "") return [{ key: "web", label: "Search the web", note: "Type what to look for", icon: "travel_explore" }]
        return [{ key: "web", label: words, note: "Enter asks Google, in your browser", icon: "travel_explore",
                  command: ["xdg-open", "https://www.google.com/search?q=" + encodeURIComponent(words)] }]
    }
    if (text.startsWith("./")) {
        const words = text.substring(2).trim().toLowerCase()
        if (words === "") return [{ key: "file", label: "Find a file", note: "Type part of its name", icon: "folder_open" }]
        if (!files) return [{ key: "file", label: "Looking through your files…", note: "", icon: "hourglass_top" }]
        const starts = [], has = []
        for (const f of files) {
            const name = f.name.toLowerCase()
            if (name.startsWith(words)) starts.push(f)
            else if (name.includes(words)) has.push(f)
        }
        const found = starts.concat(has).slice(0, 12)
        if (found.length === 0) return [{ key: "file", label: "No file called that", note: "In your home folder, three folders deep", icon: "search_off" }]
        return found.map(f => ({ key: f.path, label: f.name, note: f.path.replace(home, "~"), icon: f.folder ? "folder" : "description", command: ["xdg-open", f.path] }))
    }
    return null
}
