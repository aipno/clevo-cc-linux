import QtQuick

Rectangle {
    id: control

    property string feature: ""
    readonly property var controlTh: backend.theme
    readonly property var strings: backend.strings

    implicitWidth: 150
    implicitHeight: 36
    radius: 6
    color: mouse.containsMouse ? controlTh.warningSoft : controlTh.hoverSoft
    border.width: 1
    border.color: controlTh.border

    Row {
        anchors.centerIn: parent
        spacing: 6

        Text {
            text: "⚠"
            color: control.controlTh.warning
            font.pixelSize: 13
        }

        Text {
            text: control.strings["common.notImplemented"]
            color: control.controlTh.textSecondary
            font.pixelSize: 12
            font.weight: Font.Medium
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: backend.notImplemented(control.feature)
    }
}
