pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// The player Puffy shows: the one playing, else the first. The clock pill, the media island and
// the control centre's card (when no player has been picked there) all read it.
Singleton {
    readonly property var player: {
        const all = Mpris.players.values;
        for (let i = 0; i < all.length; i++)
            if (all[i].isPlaying)
                return all[i];
        return all.length > 0 ? all[0] : null;
    }
    readonly property bool playing: player ? player.isPlaying : false
}
