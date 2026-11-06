import QtQuick

Column {
    id: root

    property var options: []
    property int currentIndex: -1
    property int fieldWidth: 180
    property bool expanded: false
    signal selected(int index)

    readonly property var fieldTh: backend.theme
    readonly property string currentText: root.currentIndex >= 0
                                             && root.currentIndex < root.options.length
                                         ? String(root.options[root.currentIndex])
                                         : "—"

    width: fieldWidth
    spacing: 4
    opacity: enabled ? 1 : 0.45

    onEnabledChanged: if (!enabled) expanded = false

    Rectangle {
        id: trigger
        width: root.fieldWidth
        height: 36
        radius: 6
        color: mouse.containsMouse ? root.fieldTh.hover : root.fieldTh.hoverSoft
        border.width: 1
        border.color: root.fieldTh.border

        Text {
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.right: indicator.left
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            text: root.currentText
            color: root.fieldTh.textPrimary
            font.pixelSize: 12
            elide: Text.ElideRight
        }

        Text {
            id: indicator
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: root.expanded ? "▴" : "▾"
            color: root.fieldTh.textFaint
            font.pixelSize: 11
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            enabled: root.enabled
            onClicked: root.expanded = !root.expanded
        }
    }

    Rectangle {
        visible: root.expanded
        width: root.fieldWidth
        height: Math.min(240, Math.max(32, root.options.length * 30 + 8))
        radius: 6
        color: root.fieldTh.modal
        border.width: 1
        border.color: root.fieldTh.border
        clip: true

        ListView {
            anchors.fill: parent
            anchors.margins: 4
            model: root.options
            boundsBehavior: Flickable.StopAtBounds

            delegate: Item {
                width: ListView.view.width
                height: 30

                Rectangle {
                    anchors.fill: parent
                    radius: 4
                    color: optionsMouse.containsMouse ? root.fieldTh.hover : "transparent"

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: String(modelData)
                        color: index === root.currentIndex ? root.fieldTh.accent : root.fieldTh.textSecondary
                        font.pixelSize: 12
                        font.weight: index === root.currentIndex ? Font.DemiBold : Font.Normal
                        elide: Text.ElideRight
                    }

                    MouseArea {
                        id: optionsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        enabled: root.enabled
                        onClicked: {
                            root.expanded = false;
                            root.selected(index);
                        }
                    }
                }
            }
        }
    }
}
