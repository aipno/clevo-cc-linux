import QtQuick
import QtQuick.Layouts
import "../cards"

Item {
    id: root

    RowLayout {
        anchors.fill: parent
        spacing: 16

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: (root.width - 16) / 2
            spacing: 16

            HardwareCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: 300
                Layout.minimumHeight: 240
            }

            ResourceCard {
                Layout.fillWidth: true
                Layout.preferredHeight: 150
            }

            DiskCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: 290
                Layout.minimumHeight: 150
                Layout.maximumHeight: 320
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: (root.width - 16) / 2
            spacing: 16

            PerformanceCard {
                Layout.fillWidth: true
            }

            Item { Layout.fillHeight: true }
        }
    }
}
