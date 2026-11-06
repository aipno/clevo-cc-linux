import QtQuick
import QtQuick.Layouts

Item {
    id: root

    property real utilization: 0
    property string frequencyText: ""
    property string temperatureText: ""

    readonly property var th: backend.theme
    readonly property var s: backend.strings

    implicitWidth: 460
    implicitHeight: 260

    Rectangle {
        anchors.fill: parent
        radius: 4
        color: root.th.surface
        border.width: 1
        border.color: root.th.border

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 10

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Math.round(root.utilization) + "%"
                color: root.th.textPrimary
                font.pixelSize: 64
                font.weight: Font.DemiBold
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.s["system.utilization"]
                color: root.th.textFaint
                font.pixelSize: 12
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 6
                radius: 3
                color: root.th.hover

                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, root.utilization / 100))
                    height: parent.height
                    radius: 3
                    color: root.th.accent
                }
            }

            Item { Layout.fillHeight: true }

            RowLayout {
                Layout.fillWidth: true
                spacing: 16

                ColumnLayout {
                    spacing: 0

                    Text {
                        text: root.frequencyText
                        color: root.th.textPrimary
                        font.pixelSize: 20
                        font.weight: Font.DemiBold
                    }

                    Text {
                        text: "↺ " + root.s["system.clock"]
                        color: root.th.textFaint
                        font.pixelSize: 10
                    }
                }

                Item { Layout.fillWidth: true }

                ColumnLayout {
                    spacing: 0

                    Text {
                        Layout.alignment: Qt.AlignRight
                        text: root.temperatureText
                        color: root.th.textPrimary
                        font.pixelSize: 20
                        font.weight: Font.DemiBold
                    }

                    Text {
                        Layout.alignment: Qt.AlignRight
                        text: root.s["system.temperature"]
                        color: root.th.textFaint
                        font.pixelSize: 10
                    }
                }
            }
        }
    }
}
