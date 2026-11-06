import QtQuick
import QtQuick.Layouts
import "../components"

GlassCard {
    id: root

    title: backend.strings["memoryDisk.title"]
    icon: "◔"

    readonly property var usage: backend.data.usage || ({})
    readonly property var disk: {
        var list = root.usage.disks || [];
        for (var i = 0; i < list.length; i += 1) {
            if (list[i].mount_point === "/") return list[i];
        }
        return list.length > 0 ? list[0] : null;
    }
    readonly property int memoryTotalGb: Math.round((root.usage.memory_total_mb || 0) / 1024)
    readonly property var cardStrings: backend.strings
    readonly property var cardTh: backend.theme

    function sizeText(gb) {
        if (!gb || gb <= 0) return "";
        return (gb >= 100 ? Math.round(gb) : Math.round(gb * 10) / 10) + " GB";
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 6

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 4

            Gauge {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 112
                Layout.preferredHeight: 112
                value: root.usage.memory_percent || 0
                color: root.cardTh.accent
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.cardStrings["memoryDisk.memory"]
                      + (root.memoryTotalGb > 0 ? " · " + root.memoryTotalGb + " GB" : "")
                color: root.cardTh.textSecondary
                font.pixelSize: 10
                elide: Text.ElideRight
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 4

            Gauge {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 112
                Layout.preferredHeight: 112
                value: root.disk ? root.disk.percent : 0
                color: root.cardTh.secondary
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.disk
                      ? root.cardStrings["memoryDisk.disk"]
                        + (root.sizeText(root.disk.size_gb) !== ""
                           ? " · " + root.sizeText(root.disk.size_gb) : "")
                      : root.cardStrings["memoryDisk.noDisk"]
                color: root.cardTh.textSecondary
                font.pixelSize: 10
                elide: Text.ElideRight
            }
        }
    }
}
