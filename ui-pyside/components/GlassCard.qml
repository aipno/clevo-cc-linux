import QtQuick
import QtQuick.Layouts

Rectangle {
    id: card

    property string title: ""
    property string icon: ""
    property string hint: ""
    readonly property var th: backend.theme
    default property alias content: body.data

    implicitWidth: 100
    implicitHeight: layout.implicitHeight + 40
    radius: 8
    color: th.surface
    border.width: 1
    border.color: th.border

    ColumnLayout {
        id: layout
        anchors.fill: parent
        anchors.margins: 20
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            visible: card.title !== ""
            spacing: 10

            Rectangle {
                width: 28
                height: 28
                radius: 6
                color: card.th.hover
                border.width: 1
                border.color: card.th.border

                Text {
                    anchors.centerIn: parent
                    text: card.icon
                    color: card.th.textSecondary
                    font.pixelSize: 14
                }
            }

            Text {
                text: card.title
                color: card.th.textPrimary
                font.pixelSize: 14
                font.weight: Font.DemiBold
                font.letterSpacing: 0.2
            }

            Item { Layout.fillWidth: true }

            Text {
                visible: card.hint !== ""
                text: card.hint
                color: card.th.textFaint
                font.pixelSize: 11
                font.weight: Font.Medium
                font.letterSpacing: 0.8
                font.capitalization: Font.AllUppercase
            }
        }

        ColumnLayout {
            id: body
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10
        }
    }
}
