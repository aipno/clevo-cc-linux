import QtQuick
import QtQuick.Layouts
import "../components"
import "../utils.js" as Utils

GlassCard {
    id: root

    title: backend.strings["rgb.preview"]
    icon: "◉"

    property string mode: "off"
    property string colorHex: "#00aaff"
    property int brightness: 0

    readonly property var previewTh: backend.theme
    readonly property var rgb: root.mode === "off" ? [0, 0, 0]
                                                   : (Utils.hexToRgb(root.colorHex) || [0, 0, 0])
    readonly property real level: root.mode === "off" ? 0 : Utils.clamp(root.brightness / 100, 0, 1)

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 92
        radius: 6
        color: root.previewTh.hoverSoft
        border.width: 1
        border.color: root.previewTh.border
        clip: true

        Rectangle {
            anchors.fill: parent
            anchors.margins: 10
            radius: 5
            color: Qt.rgba(root.rgb[0] / 255, root.rgb[1] / 255, root.rgb[2] / 255, 0.10 + root.level * 0.25)
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 26
            radius: 4
            color: Qt.rgba(root.rgb[0] / 255, root.rgb[1] / 255, root.rgb[2] / 255,
                           0.15 + root.level * 0.85)
            border.width: 1
            border.color: Qt.rgba(root.rgb[0] / 255, root.rgb[1] / 255, root.rgb[2] / 255,
                                  0.25 + root.level * 0.55)
        }

        Text {
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            anchors.margins: 10
            text: root.brightness + "%"
            color: root.previewTh.textFaint
            font.pixelSize: 10
        }
    }
}
