import QtQuick
import Quickshell.Io

// The wallpaper on the screen, softened, for behind a lock screen: `picture` is its file's URL, "" until
// there is one. It's blurred once with ImageMagick into a small file per wallpaper (no live blur: Qt
// 6.12's effects crash), when this is made and again on refresh() (the lock coming up).
Process {
    id: root
    property string picture: ""
    property int blur: 16
    function refresh() { if (!running) running = true }
    onBlurChanged: refresh()

    running: true
    command: ["sh", "-c",
        'img=$(awww query 2>/dev/null | sed -n "s/.*image: //p" | head -n1); [ -f "$img" ] || exit 1; ' +
        'out=${XDG_CACHE_HOME:-$HOME/.cache}/lock-picture/$(printf %s "$img" | md5sum | cut -c1-16)-$1.jpg; ' +
        'test -s "$out" || { mkdir -p "${out%/*}" && magick "$img" -resize "1280x720^" -blur "0x$1" -quality 92 "$out.part.jpg" && mv -f "$out.part.jpg" "$out"; } && printf %s "$out"',
        "sh", String(blur)]
    stdout: StdioCollector { onStreamFinished: if (text !== "") root.picture = "file://" + text.split("/").map(encodeURIComponent).join("/") }
}
