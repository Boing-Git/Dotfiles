pragma Singleton
import QtQuick
import Quickshell

// The shells' sounds: one per thing that can happen, a file each in sounds/ (sounds/make.py made
// them). How loud: Settings app → All shells → Action sounds, 0 for none.
//   Sounds.play("drop")   open, close   something comes out, goes back in
//                         tap           picked               on, off   a switch; unlocked, locked
//                         drop          landed somewhere     away      thrown off, taken out
//                         notify        a notification       shot      a screenshot
//                         wrong         that didn't work
//   Sounds.tick()         one step along (a list, a slider)
Singleton {
    id: root

    // one sound per action: what it sets off right behind it stays silent (the launcher closing on
    // an app you started), unless it says more: a close says least, then a tap (the camera button's
    // shot is still heard)
    property real played: 0
    property int said: 0
    function play(name) {
        const now = Date.now(), says = name === "close" ? 0 : name === "tap" ? 1 : 2
        if (now - played < 120 && says <= said) return
        played = now
        said = says
        file(name, Shared.sounds)
    }

    // `volume(ms since the last tick)`: a dial's ticks have their own (Prefs.tickGain); at most
    // ~40 a second
    property real ticked: 0
    function tick(volume = () => Shared.sounds) {
        const now = Date.now(), gap = now - ticked
        if (gap < 25) return
        ticked = now
        file("tick", volume(gap))
    }

    // (detached: it plays on when a window closes as you pick)
    function file(name, volume) {
        if (volume > 0) Quickshell.execDetached(["pw-play", "--volume", volume.toFixed(3),
            Qt.resolvedUrl("sounds/" + name + ".wav").toString().replace(/^file:\/\//, "")])
    }
}
