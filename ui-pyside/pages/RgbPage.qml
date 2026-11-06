import QtQuick
import QtQuick.Layouts
import "../cards"
import "../components"

Item {
    id: root

    readonly property var keyboard: backend.data.keyboard || ({})
    readonly property bool writable: Boolean(root.keyboard.available && root.keyboard.writable)
    readonly property bool singleZone: root.keyboard.backend === "acpi-dchu"
    readonly property var pageStrings: backend.strings
    readonly property var pageTh: backend.theme

    property string editColor: "#00aaff"
    property int editBrightness: 75
    property bool colorSeeded: false
    property bool brightnessTouching: false

    onKeyboardChanged: {
        if (!root.keyboard.available) return;
        if (!root.colorSeeded) {
            root.editColor = root.firstColor();
            root.colorSeeded = true;
        }
        if (!root.brightnessTouching) {
            root.editBrightness = root.keyboard.brightness !== undefined ? root.keyboard.brightness : 75;
        }
    }

    function firstColor() {
        var keys = root.keyboard.keys || [];
        for (var row = 0; row < keys.length; row += 1) {
            for (var col = 0; col < keys[row].length; col += 1) {
                var color = keys[row][col];
                if (color && (color[0] || color[1] || color[2])) {
                    return "#" + [color[0], color[1], color[2]].map(function(value) {
                        var text = Math.max(0, Math.min(255, value)).toString(16);
                        return text.length < 2 ? "0" + text : text;
                    }).join("");
                }
            }
        }
        return "#00aaff";
    }

    function unavailableMessage() {
        var type = root.keyboard.firmware_kb_type;
        if (type === 6 || type === 22 || type === 38) {
            return root.pageStrings["rgb.unavailableFirmware"].replace("{type}", type);
        }
        if (type !== null && type !== undefined) {
            return root.pageStrings["rgb.unavailableFirmware"].replace("{type}", type);
        }
        return root.pageStrings["rgb.unavailable"];
    }

    RowLayout {
        anchors.fill: parent
        spacing: 16

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: (root.width - 16) / 2
            spacing: 16

            KeyboardModeCard {
                visible: root.writable
                Layout.fillWidth: true
                state: root.keyboard
            }

            GlassCard {
                visible: !root.writable
                Layout.fillWidth: true
                title: root.pageStrings["rgb.effects"]
                icon: "⌨"

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: "⌨"
                        color: root.pageTh.textFaint
                        font.pixelSize: 34
                        Layout.alignment: Qt.AlignHCenter
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.unavailableMessage()
                        color: root.pageTh.textPrimary
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.pageStrings["rgb.unavailableDetail"]
                        color: root.pageTh.textFaint
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }

            Item { Layout.fillHeight: true }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: (root.width - 16) / 2
            spacing: 16

            KeyboardPreviewCard {
                visible: root.writable
                Layout.fillWidth: true
                mode: root.keyboard.mode || "off"
                colorHex: root.editColor
                brightness: root.editBrightness
            }

            KeyboardAppearanceCard {
                visible: root.writable && root.keyboard.mode !== "off"
                Layout.fillWidth: true
                state: root.keyboard
                colorHex: root.editColor
                brightness: root.editBrightness
                swatches: backend.palette.swatches
                onColorEdited: function(hex) { root.editColor = hex; }
                onBrightnessEdited: function(value) {
                    root.brightnessTouching = true;
                    root.editBrightness = value;
                }
                onBrightnessCommitted: function(value) {
                    if (root.writable && !backend.busy) {
                        root.brightnessTouching = true;
                        backend.setKeyboardBrightness(value);
                    } else {
                        root.brightnessTouching = false;
                    }
                }
                onApplyRequested: function(zone, rgb) {
                    backend.setKeyboardZone(zone, rgb);
                }
            }

            KeyboardKeyEditorCard {
                visible: root.writable && !root.singleZone
                Layout.fillWidth: true
                state: root.keyboard
                swatches: backend.palette.swatches
                onApplyRequested: function(zone, rgb) {
                    backend.setKeyboardZone(zone, rgb);
                }
            }

            Item { Layout.fillHeight: true }
        }
    }

    Connections {
        target: backend
        function onOperationFinished(action, ok, detail) {
            if (action === "keyboard") root.brightnessTouching = false;
        }
    }
}
