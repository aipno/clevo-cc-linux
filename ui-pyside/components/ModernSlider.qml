import QtQuick
import QtQuick.Controls

Slider {
    id: control

    implicitHeight: 24
    topPadding: 8
    bottomPadding: 8
    leftPadding: 7
    rightPadding: 7

    readonly property var controlTh: backend.theme

    background: Rectangle {
        x: control.leftPadding
        y: control.topPadding + (control.availableHeight - height) / 2
        width: control.availableWidth
        height: 4
        radius: 2
        color: control.controlTh.hover

        Rectangle {
            width: control.visualPosition * parent.width
            height: parent.height
            radius: 2
            color: control.controlTh.accent
        }
    }

    handle: Rectangle {
        x: control.leftPadding + control.visualPosition * (control.availableWidth - width)
        y: control.topPadding + (control.availableHeight - height) / 2
        width: 14
        height: 14
        radius: 4
        color: control.controlTh.accent
        border.width: 2
        border.color: "#CCFFFFFF"
    }
}
