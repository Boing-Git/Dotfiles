import QtQuick
import "../../theme"

// ContentFade for what a panel out of the pill holds: `after` is when the panel has reached its size.
ContentFade {
    after: Vars.panelLands
    enabled: !Vars.gameMode
}
