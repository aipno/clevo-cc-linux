import QtQuick
import QtQuick.Layouts
import "../cards"
import "../components"

Item {
    id: root

    readonly property bool customize: backend.data.fanMode === 6
    readonly property var curve: backend.data.curve

    RowLayout {
        anchors.fill: parent
        spacing: 16

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: (root.width - 16) / 2
            spacing: 16

            FanModeCard {
                Layout.fillWidth: true
            }

            TelemetryCard {
                Layout.fillWidth: true
                Layout.preferredHeight: 210
                Layout.maximumHeight: 240
            }

            Item { Layout.fillHeight: true }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: (root.width - 16) / 2
            spacing: 16

            CurveCard {
                visible: root.customize && root.curve !== null && root.curve !== undefined
                Layout.fillWidth: true
                Layout.fillHeight: true
            }

            CurveHintCard {
                visible: !root.customize
                Layout.fillWidth: true
                Layout.preferredHeight: 380
                Layout.maximumHeight: 420
            }

            GlassCard {
                visible: root.customize && (root.curve === null || root.curve === undefined)
                Layout.fillWidth: true
                Layout.fillHeight: true
                title: backend.strings["curve.title"]
                icon: "∿"

                Text {
                    Layout.fillWidth: true
                    text: backend.strings["curve.unavailable"]
                    color: backend.theme.textFaint
                    font.pixelSize: 12
                }
            }

            Item {
                visible: !root.customize
                Layout.fillHeight: true
            }
        }
    }
}
