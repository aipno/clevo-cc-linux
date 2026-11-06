import QtQuick

Rectangle {
    id: control

    property string label: ""
    property bool selected: false
    property bool danger: false
    signal clicked()

    implicitHeight: 42
    radius: 4
    color: !enabled
           ? controlTh.hoverSoft
           : (control.danger ? (mouse.containsMouse ? controlTh.dangerSoft : controlTh.hoverSoft)
                             : (control.selected ? controlTh.accentStrong
                                                 : (mouse.containsMouse ? controlTh.hover : controlTh.hoverSoft)))
    border.width: control.selected || control.danger ? 2 : 1
    border.color: control.danger ? controlTh.danger
                                 : (control.selected ? controlTh.accent : controlTh.border)
    opacity: enabled ? 1 : 0.38

    readonly property var controlTh: backend.theme

    Row {
        anchors.centerIn: parent
        spacing: 5

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: control.selected
            text: "✓"
            color: control.controlTh.textPrimary
            font.pixelSize: 13
            font.bold: true
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: control.label
            color: control.danger ? control.controlTh.danger
                                  : (control.selected ? control.controlTh.textPrimary : control.controlTh.textSecondary)
            font.pixelSize: 12
            font.weight: control.selected ? Font.DemiBold : Font.Medium
            elide: Text.ElideRight
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: control.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: control.clicked()
    }
}
