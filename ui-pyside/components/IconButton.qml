import QtQuick
import QtQuick.Controls

Rectangle {
    id: button

    property string glyph: ""
    property string tooltip: ""
    property bool danger: false
    property bool fullscreen: false
    signal clicked()

    width: 32
    height: 32
    radius: 4
    color: mouse.containsMouse ? (danger ? controlTh.dangerSoft : controlTh.selected) : controlTh.hoverSoft
    border.width: 1
    border.color: controlTh.border

    readonly property var controlTh: backend.theme

    Text {
        anchors.centerIn: parent
        text: button.glyph
        color: button.danger && mouse.containsMouse ? button.controlTh.danger : button.controlTh.textSecondary
        font.pixelSize: button.fullscreen ? 15 : 16
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }

    ToolTip.visible: mouse.containsMouse && button.tooltip !== ""
    ToolTip.text: button.tooltip
    ToolTip.delay: 400
}
