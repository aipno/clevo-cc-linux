import QtQuick
import "../utils.js" as Utils

Item {
    id: root

    property string keyColor: "#00aaff"
    property int brightness: 0
    property real gap: 4

    readonly property var th: backend.theme
    readonly property real unitsWide: 23.5
    readonly property real unitsHigh: 6
    readonly property real boardUnit: Math.max(6, Math.min(width / unitsWide, height / unitsHigh))
    readonly property real boardWidth: unitsWide * boardUnit
    readonly property real boardHeight: unitsHigh * boardUnit
    readonly property real level: Math.max(0, Math.min(1, brightness / 100))
    readonly property var rgb: Utils.hexToRgb(keyColor) || [0, 0, 0]
    readonly property color litColor: Qt.rgba(rgb[0] / 255, rgb[1] / 255, rgb[2] / 255,
                                               0.08 + level * 0.42)
    readonly property color litBorder: Qt.rgba(rgb[0] / 255, rgb[1] / 255, rgb[2] / 255,
                                                0.26 + level * 0.58)

    readonly property var keyDefs: [
        { label: "Esc", x: 0, r: 0, w: 1 },
        { label: "F1", x: 1, r: 0, w: 1 },
        { label: "F2", x: 2, r: 0, w: 1 },
        { label: "F3", x: 3, r: 0, w: 1 },
        { label: "F4", x: 4, r: 0, w: 1 },
        { label: "F5", x: 5, r: 0, w: 1 },
        { label: "F6", x: 6, r: 0, w: 1 },
        { label: "F7", x: 7, r: 0, w: 1 },
        { label: "F8", x: 8, r: 0, w: 1 },
        { label: "F9", x: 9, r: 0, w: 1 },
        { label: "F10", x: 10, r: 0, w: 1 },
        { label: "F11", x: 11, r: 0, w: 1 },
        { label: "F12", x: 12, r: 0, w: 1 },
        { label: "PrtSc", x: 15.75, r: 0, w: 1 },
        { label: "ScrLk", x: 16.75, r: 0, w: 1 },
        { label: "Pause", x: 17.75, r: 0, w: 1 },

        { label: "`", x: 0, r: 1, w: 1 },
        { label: "1", x: 1, r: 1, w: 1 },
        { label: "2", x: 2, r: 1, w: 1 },
        { label: "3", x: 3, r: 1, w: 1 },
        { label: "4", x: 4, r: 1, w: 1 },
        { label: "5", x: 5, r: 1, w: 1 },
        { label: "6", x: 6, r: 1, w: 1 },
        { label: "7", x: 7, r: 1, w: 1 },
        { label: "8", x: 8, r: 1, w: 1 },
        { label: "9", x: 9, r: 1, w: 1 },
        { label: "0", x: 10, r: 1, w: 1 },
        { label: "-", x: 11, r: 1, w: 1 },
        { label: "=", x: 12, r: 1, w: 1 },
        { label: "Backspace", x: 13, r: 1, w: 2 },
        { label: "Ins", x: 15.75, r: 1, w: 1 },
        { label: "Home", x: 16.75, r: 1, w: 1 },
        { label: "PgUp", x: 17.75, r: 1, w: 1 },
        { label: "NumLk", x: 19.5, r: 1, w: 1 },
        { label: "/", x: 20.5, r: 1, w: 1 },
        { label: "*", x: 21.5, r: 1, w: 1 },
        { label: "-", x: 22.5, r: 1, w: 1 },

        { label: "Tab", x: 0, r: 2, w: 1.5 },
        { label: "Q", x: 1.5, r: 2, w: 1 },
        { label: "W", x: 2.5, r: 2, w: 1 },
        { label: "E", x: 3.5, r: 2, w: 1 },
        { label: "R", x: 4.5, r: 2, w: 1 },
        { label: "T", x: 5.5, r: 2, w: 1 },
        { label: "Y", x: 6.5, r: 2, w: 1 },
        { label: "U", x: 7.5, r: 2, w: 1 },
        { label: "I", x: 8.5, r: 2, w: 1 },
        { label: "O", x: 9.5, r: 2, w: 1 },
        { label: "P", x: 10.5, r: 2, w: 1 },
        { label: "[", x: 11.5, r: 2, w: 1 },
        { label: "]", x: 12.5, r: 2, w: 1 },
        { label: "\\", x: 13.5, r: 2, w: 1.5 },
        { label: "Del", x: 15.75, r: 2, w: 1 },
        { label: "End", x: 16.75, r: 2, w: 1 },
        { label: "PgDn", x: 17.75, r: 2, w: 1 },
        { label: "7", x: 19.5, r: 2, w: 1 },
        { label: "8", x: 20.5, r: 2, w: 1 },
        { label: "9", x: 21.5, r: 2, w: 1 },
        { label: "+", x: 22.5, r: 2, w: 1, h: 2 },

        { label: "Caps", x: 0, r: 3, w: 1.75 },
        { label: "A", x: 1.75, r: 3, w: 1 },
        { label: "S", x: 2.75, r: 3, w: 1 },
        { label: "D", x: 3.75, r: 3, w: 1 },
        { label: "F", x: 4.75, r: 3, w: 1 },
        { label: "G", x: 5.75, r: 3, w: 1 },
        { label: "H", x: 6.75, r: 3, w: 1 },
        { label: "J", x: 7.75, r: 3, w: 1 },
        { label: "K", x: 8.75, r: 3, w: 1 },
        { label: "L", x: 9.75, r: 3, w: 1 },
        { label: ";", x: 10.75, r: 3, w: 1 },
        { label: "'", x: 11.75, r: 3, w: 1 },
        { label: "Enter", x: 12.75, r: 3, w: 2.25 },
        { label: "4", x: 19.5, r: 3, w: 1 },
        { label: "5", x: 20.5, r: 3, w: 1 },
        { label: "6", x: 21.5, r: 3, w: 1 },

        { label: "Shift", x: 0, r: 4, w: 2.25 },
        { label: "Z", x: 2.25, r: 4, w: 1 },
        { label: "X", x: 3.25, r: 4, w: 1 },
        { label: "C", x: 4.25, r: 4, w: 1 },
        { label: "V", x: 5.25, r: 4, w: 1 },
        { label: "B", x: 6.25, r: 4, w: 1 },
        { label: "N", x: 7.25, r: 4, w: 1 },
        { label: "M", x: 8.25, r: 4, w: 1 },
        { label: ",", x: 9.25, r: 4, w: 1 },
        { label: ".", x: 10.25, r: 4, w: 1 },
        { label: "/", x: 11.25, r: 4, w: 1 },
        { label: "Shift", x: 12.25, r: 4, w: 2.75 },
        { label: "↑", x: 16.75, r: 4, w: 1 },
        { label: "1", x: 19.5, r: 4, w: 1 },
        { label: "2", x: 20.5, r: 4, w: 1 },
        { label: "3", x: 21.5, r: 4, w: 1 },
        { label: "Enter", x: 22.5, r: 4, w: 1, h: 2 },

        { label: "Ctrl", x: 0, r: 5, w: 1.25 },
        { label: "Fn", x: 1.25, r: 5, w: 1 },
        { label: "Win", x: 2.25, r: 5, w: 1.25 },
        { label: "Alt", x: 3.5, r: 5, w: 1.25 },
        { label: "", x: 4.75, r: 5, w: 6.25 },
        { label: "Alt", x: 11, r: 5, w: 1.25 },
        { label: "Fn", x: 12.25, r: 5, w: 1 },
        { label: "Ctrl", x: 13.25, r: 5, w: 1.75 },
        { label: "←", x: 15.75, r: 5, w: 1 },
        { label: "↓", x: 16.75, r: 5, w: 1 },
        { label: "→", x: 17.75, r: 5, w: 1 },
        { label: "0", x: 19.5, r: 5, w: 2 },
        { label: ".", x: 21.5, r: 5, w: 1 }
    ]

    Item {
        width: root.boardWidth
        height: root.boardHeight
        anchors.centerIn: parent

        Repeater {
            model: root.keyDefs

            delegate: Rectangle {
                readonly property real keyHeight: (modelData.h || 1) * root.boardUnit - root.gap

                x: modelData.x * root.boardUnit + root.gap / 2
                y: modelData.r * root.boardUnit + root.gap / 2
                width: modelData.w * root.boardUnit - root.gap
                height: keyHeight
                radius: Math.max(2, root.boardUnit * 0.07)
                color: root.level > 0 ? root.litColor : root.th.hoverSoft
                border.width: 1
                border.color: root.level > 0 ? root.litBorder : root.th.border

                Text {
                    anchors.centerIn: parent
                    width: parent.width - 3
                    text: modelData.label
                    color: root.level > 0.05 ? "#E6FFFFFF" : root.th.textFaint
                    font.pixelSize: Math.max(6, Math.min(10, root.boardUnit * 0.21))
                    font.weight: Font.Medium
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                }
            }
        }
    }
}
