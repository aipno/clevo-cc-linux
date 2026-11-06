import QtQuick
import QtQuick.Layouts
import "../components"
import "../utils.js" as Utils

ColumnLayout {
    id: root
    spacing: 0

    readonly property var keyboard: backend.data.keyboard || ({})
    readonly property bool writable: Boolean(root.keyboard.available && root.keyboard.writable)
    readonly property bool singleZone: root.keyboard.backend === "acpi-dchu"
    readonly property var kTh: backend.theme
    readonly property var s: backend.strings

    property int brightness: 0
    property bool brightnessTouching: false
    property string colorHex: "#00aaff"
    property bool colorSeeded: false
    property string zone: "all"
    property var modeList: ["off", "static"]
    readonly property string modeSignature: (root.keyboard.modes && root.keyboard.modes.length
                                              ? root.keyboard.modes : ["off", "static"]).join(",")

    onKeyboardChanged: root.syncFromKeyboard()
    onModeSignatureChanged: root.refreshModes()
    Component.onCompleted: {
        root.syncFromKeyboard();
        root.refreshModes();
    }

    function refreshModes() {
        var available = root.keyboard.modes && root.keyboard.modes.length ? root.keyboard.modes : ["off", "static"];
        var order = ["off", "static"];
        root.modeList = available.slice().sort(function(left, right) {
            var a = order.indexOf(left);
            var b = order.indexOf(right);
            if (a < 0) a = order.length;
            if (b < 0) b = order.length;
            return a - b;
        });
    }

    function supportedModes() {
        return root.modeList;
    }

    function modeLabel(mode) {
        return root.s["rgb.mode." + mode] !== undefined ? root.s["rgb.mode." + mode] : mode;
    }

    function firstColor() {
        var keys = root.keyboard.keys || [];
        for (var row = 0; row < keys.length; row += 1) {
            for (var col = 0; col < keys[row].length; col += 1) {
                var color = keys[row][col];
                if (color && (color[0] || color[1] || color[2])) return Utils.rgbToHex(color);
            }
        }
        return "#00aaff";
    }

    function syncFromKeyboard() {
        if (!root.keyboard.available) return;
        if (!root.colorSeeded) {
            root.colorHex = root.firstColor();
            root.colorSeeded = true;
        }
        if (!root.brightnessTouching) {
            root.brightness = root.keyboard.brightness !== undefined ? root.keyboard.brightness : 0;
        }
    }

    function unavailableMessage() {
        var type = root.keyboard.firmware_kb_type;
        if (type !== null && type !== undefined) {
            return root.s["rgb.unavailableFirmware"].replace("{type}", type);
        }
        return root.s["rgb.unavailable"];
    }

    SettingsRow {
        Layout.fillWidth: true
        title: root.s["rgb.effects"]
        description: root.singleZone ? root.s["rgb.singleZone"] : root.s["rgb.multiZone"]

        SelectField {
            fieldWidth: 160
            enabled: root.writable && !backend.busy
            options: root.supportedModes().map(function(mode) { return root.modeLabel(mode); })
            currentIndex: root.supportedModes().indexOf(root.keyboard.mode)
            onSelected: function(index) {
                var modes = root.supportedModes();
                if (index >= 0 && index < modes.length) backend.setKeyboardMode(modes[index]);
            }
        }
    }

    SettingsRow {
        Layout.fillWidth: true
        title: root.s["rgb.brightness"]
        description: root.s["rgb.brightnessDesc"]

        RowLayout {
            spacing: 8

            ModernSlider {
                id: brightnessSlider
                Layout.preferredWidth: 170
                from: 0
                to: 100
                stepSize: 1
                value: root.brightness
                enabled: root.writable && !backend.busy
                onMoved: {
                    root.brightnessTouching = true;
                    root.brightness = Math.round(value);
                }
                onPressedChanged: {
                    if (pressed) return;
                    if (root.writable && !backend.busy) {
                        root.brightnessTouching = true;
                        backend.setKeyboardBrightness(root.brightness);
                    } else {
                        root.brightnessTouching = false;
                    }
                }
            }

            Text {
                width: 38
                text: root.brightness + "%"
                color: root.kTh.textSecondary
                font.pixelSize: 12
            }
        }
    }

    SettingsRow {
        Layout.fillWidth: true
        visible: root.keyboard.available
        title: root.singleZone ? root.s["rgb.color"] : root.s["rgb.zoneColor"]
        description: root.singleZone ? root.s["rgb.singleZoneHint"] : root.s["rgb.keysHint"]

        RowLayout {
            spacing: 8

            ColorPicker {
                value: root.colorHex
                swatches: backend.palette.swatches
                onPicked: function(hex) { root.colorHex = hex; }
            }

            RowLayout {
                spacing: 4
                visible: !root.singleZone

                ModeButton {
                    implicitWidth: 52
                    implicitHeight: 30
                    label: root.s["rgb.zone.all"]
                    selected: root.zone === "all"
                    enabled: root.writable && !backend.busy
                    onClicked: root.zone = "all"
                }
                ModeButton {
                    implicitWidth: 52
                    implicitHeight: 30
                    label: root.s["rgb.zone.left"]
                    selected: root.zone === "left"
                    enabled: root.writable && !backend.busy
                    onClicked: root.zone = "left"
                }
                ModeButton {
                    implicitWidth: 52
                    implicitHeight: 30
                    label: root.s["rgb.zone.middle"]
                    selected: root.zone === "middle"
                    enabled: root.writable && !backend.busy
                    onClicked: root.zone = "middle"
                }
                ModeButton {
                    implicitWidth: 52
                    implicitHeight: 30
                    label: root.s["rgb.zone.right"]
                    selected: root.zone === "right"
                    enabled: root.writable && !backend.busy
                    onClicked: root.zone = "right"
                }
            }

            ModeButton {
                implicitWidth: 96
                implicitHeight: 30
                label: root.s["rgb.applyColor"]
                enabled: root.writable && !backend.busy
                onClicked: backend.setKeyboardZone(root.zone, Utils.hexToRgb(root.colorHex) || [0, 0, 0])
            }
        }
    }

    SettingsRow {
        Layout.fillWidth: true
        visible: root.keyboard.available && !root.singleZone
        title: root.s["rgb.perKey"]
        description: root.s["rgb.keysHint"]

        KeyboardGrid {
            keys: root.keyboard.keys || []
            cellSize: 18
            gap: 3
        }
    }

    SettingsRow {
        Layout.fillWidth: true
        visible: !root.keyboard.available || !root.keyboard.writable
        title: root.s["rgb.effects"]
        description: root.unavailableMessage()

        Text {
            text: "⌨"
            color: root.kTh.textFaint
            font.pixelSize: 26
        }
    }

    Text {
        Layout.fillWidth: true
        Layout.topMargin: 10
        visible: root.keyboard.available && root.singleZone
        text: root.s["rgb.singleZoneHint"]
        color: root.kTh.textFaint
        font.pixelSize: 11
        wrapMode: Text.WordWrap
    }

    Connections {
        target: backend
        function onDataChanged() {
            if (!brightnessSlider.pressed) {
                brightnessSlider.value = root.keyboard.brightness !== undefined ? root.keyboard.brightness : 0;
            }
        }
        function onOperationFinished(action, ok, detail) {
            if (action === "keyboard") root.brightnessTouching = false;
        }
    }
}
