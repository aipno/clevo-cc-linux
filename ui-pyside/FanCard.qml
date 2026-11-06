import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: card

    property string title: ""
    property int rpm: 0
    property int tempC: 0
    property color accentColor: "#6ea8ff"

    Layout.fillWidth: true
    implicitHeight: 142
    radius: 16
    color: "#171a21"
    border.width: 1
    border.color: "#262b36"

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: card.title
                color: "#8e98aa"
                font.pixelSize: 11
                font.bold: true
                font.letterSpacing: 1.4
            }

            Item { Layout.fillWidth: true }

            Text {
                text: card.tempC + " °C"
                color: "#c4ccda"
                font.pixelSize: 13
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: card.rpm
                color: "#f0f4fb"
                font.pixelSize: 34
                font.weight: Font.DemiBold
            }

            Text {
                text: "RPM"
                color: "#7f899a"
                font.pixelSize: 12
                Layout.alignment: Qt.AlignBottom
                Layout.bottomMargin: 7
            }

            Item { Layout.fillWidth: true }
        }

        ProgressBar {
            id: bar
            Layout.fillWidth: true
            Layout.preferredHeight: 8
            value: Math.max(0, Math.min(1, card.rpm / 8000))

            background: Rectangle {
                color: "#232936"
                radius: 4
            }

            contentItem: Item {
                Rectangle {
                    width: bar.visualPosition * parent.width
                    height: parent.height
                    radius: 4
                    color: card.accentColor
                }
            }
        }
    }
}
