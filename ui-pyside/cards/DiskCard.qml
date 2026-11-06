import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../components"

GlassCard {
    id: root
    title: backend.strings["disk.title"]
    icon: "▥"

    readonly property var disks: backend.data.usage ? backend.data.usage.disks : null
    readonly property var diskTh: backend.theme
    readonly property var diskStrings: backend.strings

    Flickable {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        contentHeight: grid.implicitHeight
        boundsBehavior: Flickable.StopAtBounds

        GridLayout {
            id: grid
            width: parent.width
            columns: root.disks && root.disks.length > 6 ? 2 : 1
            columnSpacing: 16
            rowSpacing: 8

            Repeater {
                model: root.disks || []

                delegate: ProgressLine {
                    Layout.fillWidth: true
                    label: modelData.mount_point
                    value: modelData.percent
                    color: root.diskTh.secondary
                }
            }
        }

        Text {
            visible: root.disks !== null && root.disks.length === 0
            text: root.diskStrings["disk.none"]
            color: root.diskTh.textFaint
            font.pixelSize: 11
        }

        Text {
            visible: root.disks === null
            text: root.diskStrings["disk.reading"]
            color: root.diskTh.textFaint
            font.pixelSize: 11
        }
    }
}
