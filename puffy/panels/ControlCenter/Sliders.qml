import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Io
import "../../theme"
import "../.."
import "../../core/primitives" as Primitives

ColumnLayout {
    id: sliders
    Layout.fillWidth: true
    spacing: 8

    property var audioNode: Pipewire.defaultAudioSink
    property real currentVolume: audioNode && audioNode.audio ? audioNode.audio.volume : 0.0

    Primitives.Slider {
        id: volumeSlider
        Layout.fillWidth: true
        icon: audioNode && audioNode.audio.muted ? "" : ""
        value: currentVolume
        onMoved: {
            if (audioNode)
                audioNode.audio.volume = value;
        }
    }

    Primitives.Slider {
        id: brightnessSlider
        Layout.fillWidth: true
        icon: {
            const b = Brightness.value;
            if (b <= 0.0) return "brightness_1";
            if (b <= 0.16) return "brightness_2";
            if (b <= 0.33) return "brightness_3";
            if (b <= 0.50) return "brightness_4";
            if (b <= 0.66) return "brightness_5";
            if (b <= 0.83) return "brightness_6";
            return "brightness_7";
        }
        value: Brightness.value
        onMoved: Brightness.set(value)
    }
}
