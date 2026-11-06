import QtQuick

Rectangle {
    id: button

    property string glyph: ""
    property string label: ""
    property bool selected: false
    property bool danger: false
    signal clicked()

    implicitHeight: 40
    implicitWidth: label === "" ? 40 : 164
    radius: 8
    color: selected ? controlTh.accentSoft
                    : (mouse.containsMouse ? (danger ? controlTh.dangerSoft : controlTh.hover)
                                           : "transparent")
    border.width: selected ? 1 : 0
    border.color: controlTh.accentBorder

    readonly property var controlTh: backend.theme

    Row {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 10

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: button.glyph
            color: button.danger && mouse.containsMouse ? button.controlTh.danger
                                                        : (button.selected ? button.controlTh.textPrimary : button.controlTh.textSecondary)
            font.pixelSize: 17
            width: 20
            horizontalAlignment: Text.AlignHCenter
        }

        Text {
            visible: button.label !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: button.label
            color: button.selected ? button.controlTh.textPrimary : button.controlTh.textSecondary
            font.pixelSize: 13
            font.weight: button.selected ? Font.DemiBold : Font.Medium
            elide: Text.ElideRight
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
