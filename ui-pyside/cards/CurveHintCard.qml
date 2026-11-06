import QtQuick
import QtQuick.Layouts
import "../components"

GlassCard {
    id: root
    title: backend.strings["curve.title"]
    icon: "∿"

    readonly property var hintStrings: backend.strings
    readonly property var hintTh: backend.theme

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 280
        radius: 6
        color: root.hintTh.hoverSoft
        border.width: 1
        border.color: root.hintTh.border

        Column {
            anchors.centerIn: parent
            width: Math.min(parent.width - 60, 420)
            spacing: 8

            Text {
                width: parent.width
                text: root.hintStrings["curve.hintText"]
                color: root.hintTh.textSecondary
                font.pixelSize: 12
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
            }

            Text {
                width: parent.width
                text: root.hintStrings["curve.hintDetail"]
                color: root.hintTh.textFaint
                font.pixelSize: 11
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }
}
