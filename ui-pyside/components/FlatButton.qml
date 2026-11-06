import QtQuick

Rectangle {
    id: button

    property string label: ""
    signal clicked()

    implicitWidth: 96
    implicitHeight: 32
    radius: 4
    color: mouse.containsMouse && enabled ? flatTh.hover : "transparent"
    opacity: enabled ? 1 : 0.4

    readonly property var flatTh: backend.theme

    Text {
        anchors.centerIn: parent
        text: button.label
        color: button.flatTh.textSecondary
        font.pixelSize: 12
        font.weight: Font.Medium
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: button.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
