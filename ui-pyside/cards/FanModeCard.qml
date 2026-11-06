import QtQuick
import QtQuick.Layouts
import "../components"

GlassCard {
    id: root
    title: backend.strings["fanMode.title"]
    icon: "✇"

    readonly property var fanStrings: backend.strings
    readonly property var fanTh: backend.theme
    readonly property bool enabled: backend.data.writable && !backend.busy

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 10

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 8
            rowSpacing: 8

            ModeButton {
                Layout.fillWidth: true
                label: root.fanStrings["fanMode.auto"]
                selected: backend.data.fanMode === 0
                enabled: root.enabled
                onClicked: backend.setFanMode("auto")
            }

            ModeButton {
                Layout.fillWidth: true
                label: root.fanStrings["fanMode.quiet"]
                selected: backend.data.fanMode === 8
                enabled: root.enabled
                onClicked: backend.setFanMode("quiet")
            }

            ModeButton {
                Layout.fillWidth: true
                label: root.fanStrings["fanMode.maxq"]
                selected: backend.data.fanMode === 5
                enabled: root.enabled
                onClicked: backend.setFanMode("maxq")
            }

            ModeButton {
                Layout.fillWidth: true
                label: root.fanStrings["fanMode.max"]
                selected: backend.data.fanMode === 1
                enabled: root.enabled
                onClicked: backend.setFanMode("max")
            }

            ModeButton {
                Layout.fillWidth: true
                Layout.columnSpan: 2
                label: root.fanStrings["fanMode.customize"]
                selected: backend.data.fanMode === 6
                enabled: root.enabled
                onClicked: backend.setFanMode("custom")
            }
        }

        Text {
            Layout.fillWidth: true
            text: root.fanStrings["fanMode.hint"]
            color: root.fanTh.textFaint
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }
    }
}
