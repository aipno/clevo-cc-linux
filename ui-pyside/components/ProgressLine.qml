import QtQuick
import QtQuick.Layouts

Item {
    id: root

    property string label: ""
    property int value: -1
    property color color: "#6ea8ff"
    property bool showValue: true
    property real maximum: 100
    property string suffix: "%"
    property string displayText: ""

    readonly property var lineTh: backend.theme

    implicitHeight: 34

    ColumnLayout {
        anchors.fill: parent
        spacing: 5

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                Layout.fillWidth: true
                text: root.label
                color: root.lineTh.textSecondary
                font.pixelSize: 12
                elide: Text.ElideRight
            }

            Text {
                visible: root.showValue
                text: root.displayText !== "" ? root.displayText
                                              : (root.value < 0 ? root.lineTh.textFaint
                                                                : root.value + root.suffix)
                color: root.value < 0 ? root.lineTh.textFaint : root.lineTh.textPrimary
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 7
            radius: 4
            color: root.lineTh.hover

            Rectangle {
                width: root.value < 0 || root.maximum <= 0
                       ? 0
                       : Math.min(1, Math.max(0, root.value / root.maximum)) * parent.width
                height: parent.height
                radius: 4
                color: root.color
            }
        }
    }
}
