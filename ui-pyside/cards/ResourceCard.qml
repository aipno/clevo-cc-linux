import QtQuick
import QtQuick.Layouts
import "../components"

GlassCard {
    id: root
    title: backend.strings["resource.title"]
    icon: "▤"

    readonly property var usage: backend.data.usage || ({})
    readonly property var resourceStrings: backend.strings
    readonly property var resourceTh: backend.theme

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 12

        ProgressLine {
            Layout.fillWidth: true
            label: root.resourceStrings["resource.memory"]
            value: root.usage.memory_percent !== undefined ? root.usage.memory_percent : -1
            color: root.resourceTh.accent
        }

        ProgressLine {
            Layout.fillWidth: true
            label: root.resourceStrings["resource.swap"]
            value: root.usage.swap_percent !== undefined ? root.usage.swap_percent : -1
            color: root.resourceTh.secondary
        }
    }
}
