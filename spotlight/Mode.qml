import QtQuick

// One of the things the search field can be: it grows in as the last one fades.
Item {
    property bool shown: false
    // the field itself is always there, only unseen: it holds the keys, and a hidden item can't
    property bool stays: false
    anchors.fill: parent
    enabled: shown || stays
    opacity: shown ? 1 : 0
    visible: opacity > 0 || stays
    scale: shown || Ease.calm ? 1 : 0.9
    Behavior on opacity { NumberAnimation { duration: Ease.fade } }
    Behavior on scale { Move { ease: Ease.control } }
}
