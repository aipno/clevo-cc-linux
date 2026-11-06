import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../components"
import "../utils.js" as Utils

GlassCard {
    id: root

    title: backend.strings["rgb.zoneColor"]
    icon: "⌨"
    hint: "6 × 20"

    property var state: backend.data.keyboard || ({})
    property string colorHex: "#00aaff"
    property var swatches: backend.palette.swatches
    signal applyRequested(string zone, var rgb)

    readonly property bool writable: Boolean(root.state.available && root.state.writable)
    readonly property bool busy: backend.busy
    readonly property var keyStrings: backend.strings
    readonly property var keyTh: backend.theme
    property string zone: "all"

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            ColorPicker {
                value: root.colorHex
                swatches: root.swatches
                onPicked: function(hex) { root.colorHex = hex; }
            }

            Item { Layout.fillWidth: true }

            RowLayout {
                Layout.alignment: Qt.AlignTop
                spacing: 4

                ModeButton {
                    implicitWidth: 54
                    implicitHeight: 30
                    label: root.keyStrings["rgb.zone.all"]
                    selected: root.zone === "all"
                    enabled: root.writable && !root.busy
                    onClicked: root.zone = "all"
                }
                ModeButton {
                    implicitWidth: 54
                    implicitHeight: 30
                    label: root.keyStrings["rgb.zone.left"]
                    selected: root.zone === "left"
                    enabled: root.writable && !root.busy
                    onClicked: root.zone = "left"
                }
                ModeButton {
                    implicitWidth: 54
                    implicitHeight: 30
                    label: root.keyStrings["rgb.zone.middle"]
                    selected: root.zone === "middle"
                    enabled: root.writable && !root.busy
                    onClicked: root.zone = "middle"
                }
                ModeButton {
                    implicitWidth: 54
                    implicitHeight: 30
                    label: root.keyStrings["rgb.zone.right"]
                    selected: root.zone === "right"
                    enabled: root.writable && !root.busy
                    onClicked: root.zone = "right"
                }

                ModeButton {
                    implicitWidth: 104
                    implicitHeight: 30
                    label: root.keyStrings["rgb.applyTo"].replace("{zone}", root.zone === "all"
                                                                          ? root.keyStrings["rgb.zone.all"]
                                                                          : root.keyStrings["rgb.zone." + root.zone])
                    enabled: root.writable && !root.busy
                    onClicked: root.applyRequested(root.zone, Utils.hexToRgb(root.colorHex) || [0, 0, 0])
                }
            }
        }

        Flickable {
            Layout.fillWidth: true
            Layout.preferredHeight: grid.implicitHeight + 4
            clip: true
            contentWidth: Math.max(width, grid.implicitWidth)
            contentHeight: grid.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            KeyboardGrid {
                id: grid
                x: 0
                keys: root.state.keys || []
                cellSize: 20
                gap: 3
            }
        }
    }
}
