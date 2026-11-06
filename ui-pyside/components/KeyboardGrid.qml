import QtQuick
import "../utils.js" as Utils

Item {
    id: root

    property var keys: []
    property int cellSize: 18
    property int gap: 3
    readonly property var gridTh: backend.theme

    implicitWidth: 20 * cellSize + 19 * gap
    implicitHeight: 6 * cellSize + 5 * gap

    Grid {
        columns: 20
        rows: 6
        spacing: root.gap

        Repeater {
            model: 120

            delegate: Rectangle {
                width: root.cellSize
                height: root.cellSize
                radius: 2
                color: Utils.keyboardColor(root.keys, Math.floor(index / 20), index % 20)
                border.width: 1
                border.color: root.gridTh.border
            }
        }
    }
}
