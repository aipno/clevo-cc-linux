import QtQuick
import QtQuick.Layouts
import "../components"
import "../utils.js" as Utils

GlassCard {
    id: root
    title: backend.strings["telemetry.title"]
    icon: "∿"

    readonly property var cpuHistory: backend.data.cpuHistory || []
    readonly property var gpuHistory: backend.data.gpuHistory || []
    readonly property var telemetryStrings: backend.strings
    readonly property var telemetryTh: backend.theme

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 16

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            RowLayout {
                Layout.fillWidth: true

                Text {
                    Layout.fillWidth: true
                    text: root.telemetryStrings["telemetry.cpu"]
                    color: root.telemetryTh.textSecondary
                    font.pixelSize: 12
                }

                Text {
                    text: Utils.formatInt(root.cpuHistory.length ? root.cpuHistory[root.cpuHistory.length - 1] : 0)
                    color: root.telemetryTh.textPrimary
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }

                Text {
                    text: root.telemetryStrings["telemetry.unit"]
                    color: root.telemetryTh.textFaint
                    font.pixelSize: 10
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: 74
                radius: 6
                color: root.telemetryTh.hoverSoft
                border.width: 1
                border.color: root.telemetryTh.border
                clip: true

                Sparkline {
                    anchors.fill: parent
                    anchors.margins: 1
                    values: root.cpuHistory
                    color: root.telemetryTh.accent
                }

                Text {
                    anchors.centerIn: parent
                    visible: root.cpuHistory.length < 2
                    text: root.telemetryStrings["telemetry.collecting"]
                    color: root.telemetryTh.textFaint
                    font.pixelSize: 10
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            RowLayout {
                Layout.fillWidth: true

                Text {
                    Layout.fillWidth: true
                    text: root.telemetryStrings["telemetry.gpu"]
                    color: root.telemetryTh.textSecondary
                    font.pixelSize: 12
                }

                Text {
                    text: Utils.formatInt(root.gpuHistory.length ? root.gpuHistory[root.gpuHistory.length - 1] : 0)
                    color: root.telemetryTh.textPrimary
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }

                Text {
                    text: root.telemetryStrings["telemetry.unit"]
                    color: root.telemetryTh.textFaint
                    font.pixelSize: 10
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: 74
                radius: 6
                color: root.telemetryTh.hoverSoft
                border.width: 1
                border.color: root.telemetryTh.border
                clip: true

                Sparkline {
                    anchors.fill: parent
                    anchors.margins: 1
                    values: root.gpuHistory
                    color: root.telemetryTh.secondary
                }

                Text {
                    anchors.centerIn: parent
                    visible: root.gpuHistory.length < 2
                    text: root.telemetryStrings["telemetry.collecting"]
                    color: root.telemetryTh.textFaint
                    font.pixelSize: 10
                }
            }
        }
    }
}
