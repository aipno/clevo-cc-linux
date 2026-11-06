import QtQuick
import QtQuick.Layouts
import "../components"
import "../utils.js" as Utils

GlassCard {
    id: root

    title: backend.strings["rgb.brightnessColor"]
    icon: "◐"

    property var state: backend.data.keyboard || ({})
    property string colorHex: "#00aaff"
    property int brightness: 0
    property var swatches: backend.palette.swatches
    signal colorEdited(string hex)
    signal brightnessEdited(int value)
    signal brightnessCommitted(int value)
    signal applyRequested(string zone, var rgb)

    readonly property bool writable: Boolean(root.state.available && root.state.writable)
    readonly property bool busy: backend.busy
    readonly property bool singleZone: root.state.backend === "acpi-dchu"
    readonly property var appearanceStrings: backend.strings
    readonly property var appearanceTh: backend.theme
    property string zone: "all"

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 12

        RowLayout {
            Layout.fillWidth: true

            Text {
                Layout.fillWidth: true
                text: root.appearanceStrings["rgb.brightness"]
                color: root.appearanceTh.textSecondary
                font.pixelSize: 12
            }

            Text {
                text: root.brightness + "%"
                color: root.appearanceTh.textFaint
                font.pixelSize: 12
            }
        }

        ModernSlider {
            id: brightnessSlider
            Layout.fillWidth: true
            from: 0
            to: 100
            stepSize: 1
            value: root.brightness
            enabled: root.writable && !root.busy
            onMoved: root.brightnessEdited(Math.round(value))
            onPressedChanged: {
                if (!pressed && root.writable && !root.busy) root.brightnessCommitted(Math.round(value));
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            visible: root.state.mode === "static"

            ColorPicker {
                value: root.colorHex
                swatches: root.swatches
                onPicked: function(hex) { root.colorEdited(hex); }
            }

            Item { Layout.fillWidth: true }

            RowLayout {
                Layout.alignment: Qt.AlignTop
                spacing: 4
                visible: !root.singleZone

                ModeButton {
                    implicitWidth: 54
                    implicitHeight: 30
                    label: root.appearanceStrings["rgb.zone.all"]
                    selected: root.zone === "all"
                    enabled: root.writable && !root.busy
                    onClicked: root.zone = "all"
                }
                ModeButton {
                    implicitWidth: 54
                    implicitHeight: 30
                    label: root.appearanceStrings["rgb.zone.left"]
                    selected: root.zone === "left"
                    enabled: root.writable && !root.busy
                    onClicked: root.zone = "left"
                }
                ModeButton {
                    implicitWidth: 54
                    implicitHeight: 30
                    label: root.appearanceStrings["rgb.zone.middle"]
                    selected: root.zone === "middle"
                    enabled: root.writable && !root.busy
                    onClicked: root.zone = "middle"
                }
                ModeButton {
                    implicitWidth: 54
                    implicitHeight: 30
                    label: root.appearanceStrings["rgb.zone.right"]
                    selected: root.zone === "right"
                    enabled: root.writable && !root.busy
                    onClicked: root.zone = "right"
                }
            }

            ModeButton {
                Layout.alignment: Qt.AlignTop
                implicitWidth: 100
                implicitHeight: 30
                label: root.appearanceStrings["rgb.applyColor"]
                enabled: root.writable && !root.busy
                onClicked: root.applyRequested(root.zone, Utils.hexToRgb(root.colorHex) || [0, 0, 0])
            }
        }

        Text {
            Layout.fillWidth: true
            text: root.singleZone ? root.appearanceStrings["rgb.singleZoneHint"]
                                  : root.appearanceStrings["rgb.keysHint"]
            color: root.appearanceTh.textFaint
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }
    }

    Connections {
        target: backend
        function onDataChanged() {
            if (!brightnessSlider.pressed) brightnessSlider.value = root.brightness;
        }
    }
}
