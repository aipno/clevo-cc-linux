import QtQuick
import QtQuick.Layouts
import "../components"

GlassCard {
    id: root
    title: backend.strings["performance.title"]
    icon: "◈"

    readonly property var performanceStrings: backend.strings
    readonly property bool enabled: backend.data.writable && !backend.busy

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 8

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 8
            rowSpacing: 8

            ModeButton {
                Layout.fillWidth: true
                label: root.performanceStrings["performance.quiet"]
                selected: backend.data.perfMode === 0
                enabled: root.enabled
                onClicked: backend.setPerfMode("quiet")
            }

            ModeButton {
                Layout.fillWidth: true
                label: root.performanceStrings["performance.pwrsaving"]
                selected: backend.data.perfMode === 1
                enabled: root.enabled
                onClicked: backend.setPerfMode("pwrsaving")
            }

            ModeButton {
                Layout.fillWidth: true
                label: root.performanceStrings["performance.performance"]
                selected: backend.data.perfMode === 2
                enabled: root.enabled
                onClicked: backend.setPerfMode("performance")
            }

            ModeButton {
                Layout.fillWidth: true
                label: root.performanceStrings["performance.entertainment"]
                selected: backend.data.perfMode === 3
                enabled: root.enabled
                onClicked: backend.setPerfMode("entertainment")
            }
        }
    }
}
