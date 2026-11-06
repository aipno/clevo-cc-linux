import QtQuick
import QtQuick.Layouts
import "../components"

GlassCard {
    id: root

    title: backend.strings["gpuSwitch.title"]
    icon: "⇄"

    readonly property var usage: backend.data.usage || ({})
    readonly property var gpuNames: root.usage.gpu_names || []
    readonly property var cardStrings: backend.strings
    readonly property var cardTh: backend.theme

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 7

        Text {
            Layout.fillWidth: true
            text: root.cardStrings["gpuSwitch.detected"]
            color: root.cardTh.textFaint
            font.pixelSize: 10
            font.letterSpacing: 0.8
        }

        Text {
            Layout.fillWidth: true
            text: root.gpuNames.length > 0
                  ? root.gpuNames.join(" + ")
                  : root.cardStrings["gpuSwitch.none"]
            color: root.cardTh.textSecondary
            font.pixelSize: 10
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }

        Item { Layout.fillHeight: true }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 32
            radius: 5
            color: root.cardTh.hoverSoft
            border.width: 1
            border.color: root.cardTh.border
            opacity: 0.55

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                spacing: 8

                Rectangle {
                    width: 11
                    height: 11
                    radius: 6
                    color: "transparent"
                    border.width: 1
                    border.color: root.cardTh.textFaint
                }

                Text {
                    text: root.cardStrings["gpuSwitch.discrete"]
                    color: root.cardTh.textSecondary
                    font.pixelSize: 11
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 32
            radius: 5
            color: root.cardTh.hoverSoft
            border.width: 1
            border.color: root.cardTh.border
            opacity: 0.55

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                spacing: 8

                Rectangle {
                    width: 11
                    height: 11
                    radius: 6
                    color: "transparent"
                    border.width: 1
                    border.color: root.cardTh.textFaint
                }

                Text {
                    text: root.cardStrings["gpuSwitch.hybrid"]
                    color: root.cardTh.textSecondary
                    font.pixelSize: 11
                }
            }
        }

        Text {
            Layout.fillWidth: true
            text: root.cardStrings["gpuSwitch.readonly"]
            color: root.cardTh.textFaint
            font.pixelSize: 9
            wrapMode: Text.WordWrap
        }
    }
}
