import QtQuick
import QtQuick.Controls

Button {
    id: control

    property bool selected: false

    implicitHeight: 42
    padding: 0
    font.pixelSize: 12
    font.weight: Font.Medium
    opacity: enabled ? 1.0 : 0.35

    background: Rectangle {
        radius: 9
        color: control.selected
               ? "#23405e"
               : (control.hovered ? "#242a35" : "#1a1e27")
        border.width: 1
        border.color: control.selected ? "#4f8fce" : "#2a303c"
    }

    contentItem: Text {
        text: control.text
        color: control.selected ? "#dcecff" : "#aeb7c7"
        font.pixelSize: control.font.pixelSize
        font.weight: control.font.weight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
}
