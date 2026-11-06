import QtQuick

Rectangle {
    id: control

    property bool checked: false
    signal toggled(bool checked)

    width: 44
    height: 24
    radius: 12
    color: control.checked ? controlTh.accent : controlTh.hover
    border.width: 1
    border.color: control.checked ? controlTh.accent : controlTh.border
    opacity: enabled ? 1 : 0.4

    readonly property var controlTh: backend.theme

    Rectangle {
        width: 20
        height: 20
        radius: 10
        y: 2
        x: control.checked ? parent.width - width - 2 : 2
        color: control.checked ? "#ffffff" : control.controlTh.textSecondary

        Behavior on x {
            NumberAnimation {
                duration: control.controlTh.motionDuration
                easing.type: Easing.OutCubic
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        enabled: control.enabled
        onClicked: {
            control.checked = !control.checked;
            control.toggled(control.checked);
        }
    }
}
