import QtQuick
import QtQuick.Layouts
import "../components"

GlassCard {
    id: root

    title: backend.strings["fanSpeed.title"]
    icon: "✇"

    readonly property var cpu: backend.data.cpu || ({})
    readonly property var gpu: backend.data.gpu1 || ({})
    readonly property var cardStrings: backend.strings
    readonly property var cardTh: backend.theme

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
                value: root.cpu.rpm || 0
                scaleMax: 8000
                suffix: "RPM"
                valuePixelSize: 20
                color: root.cardTh.accent
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.cardStrings["fanSpeed.cpu"]
                color: root.cardTh.textSecondary
                font.pixelSize: 10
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
                value: root.gpu.rpm || 0
                scaleMax: 8000
                suffix: "RPM"
                valuePixelSize: 20
                color: root.cardTh.secondary
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.cardStrings["fanSpeed.gpu"]
                color: root.cardTh.textSecondary
                font.pixelSize: 10
            }
        }
    }
}
