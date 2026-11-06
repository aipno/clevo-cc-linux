import QtQuick
import QtQuick.Layouts

Item {
    id: row

    property string title: ""
    property string description: ""
    readonly property var rowTh: backend.theme
    default property alias content: rightColumn.data

    implicitHeight: Math.max(leftColumn.implicitHeight, rightColumn.implicitHeight) + 28

    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: 12
        spacing: 24

        ColumnLayout {
            id: leftColumn
            Layout.alignment: Qt.AlignTop
            Layout.fillWidth: true
            spacing: 3

            Text {
                Layout.fillWidth: true
                text: row.title
                color: row.rowTh.textPrimary
                font.pixelSize: 13
                font.weight: Font.DemiBold
                wrapMode: Text.WordWrap
            }

            Text {
                Layout.fillWidth: true
                visible: row.description !== ""
                text: row.description
                color: row.rowTh.textFaint
                font.pixelSize: 12
                wrapMode: Text.WordWrap
                lineHeight: 1.3
            }
        }

        ColumnLayout {
            id: rightColumn
            Layout.alignment: Qt.AlignTop | Qt.AlignRight
            spacing: 6
        }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: row.rowTh.border
    }
}
