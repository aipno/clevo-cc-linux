import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import "../utils.js" as Utils

Item {
    id: root

    readonly property var s: backend.strings
    readonly property var keyboard: backend.data.keyboard || ({})
    readonly property bool writable: Boolean(root.keyboard.available && root.keyboard.writable)
    readonly property bool singleZone: root.keyboard.backend === "acpi-dchu"
    property var modeList: ["off", "static"]
    readonly property string modeSignature: (root.keyboard.modes && root.keyboard.modes.length
                                              ? root.keyboard.modes : ["off", "static"]).join(",")
    readonly property var zones: ["all", "left", "middle", "right"]

    property string editColor: "#00aaff"
    property bool colorSeeded: false
    property int editBrightness: 0
    property bool brightnessHeld: false
    property string zone: "all"

    function modeLabel(mode) {
        return root.s["rgb.mode." + mode] !== undefined ? root.s["rgb.mode." + mode] : mode;
    }

    function refreshModes() {
        var available = root.keyboard.modes && root.keyboard.modes.length
                        ? root.keyboard.modes : ["off", "static"];
        var order = ["off", "static"];
        root.modeList = available.slice().sort(function(left, right) {
            var a = order.indexOf(left);
            var b = order.indexOf(right);
            if (a < 0) a = order.length;
            if (b < 0) b = order.length;
            return a - b;
        });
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

    function seedFromKeyboard() {
        if (!root.keyboard.available) return;
        if (!root.colorSeeded) {
            root.editColor = root.firstColor();
            root.colorSeeded = true;
        }
        if (!root.brightnessHeld) {
            root.editBrightness = root.keyboard.mode === "off"
                                  ? 0
                                  : (root.keyboard.brightness !== undefined
                                     && root.keyboard.brightness !== null
                                     ? root.keyboard.brightness : 0);
        }
    }

    function unavailableMessage() {
        var type = root.keyboard.firmware_kb_type;
        if (type !== null && type !== undefined) {
            return root.s["rgb.unavailableFirmware"].replace("{type}", type);
        }
        return root.s["rgb.unavailable"];
    }

    function applyColor() {
        if (!root.writable || backend.busy) return;
        var rgb = Utils.hexToRgb(root.editColor);
        if (rgb) backend.setKeyboardZone(root.zone, rgb);
    }

    onKeyboardChanged: root.seedFromKeyboard()
    onModeSignatureChanged: root.refreshModes()
    Component.onCompleted: {
        root.seedFromKeyboard();
        root.refreshModes();
    }

    Connections {
        target: backend

        function onDataChanged() {
            root.seedFromKeyboard();
            if (!brightnessSlider.pressed) brightnessSlider.value = root.editBrightness;
            var modeIndex = root.modeList.indexOf(root.keyboard.mode);
            if (modeCombo.currentIndex !== modeIndex) modeCombo.currentIndex = modeIndex;
        }
    }

    SystemPalette { id: sys }

    ScrollView {
        id: scroll
        anchors.fill: parent
        contentWidth: availableWidth
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

        ColumnLayout {
            width: scroll.availableWidth
            spacing: 12

            Item { Layout.preferredHeight: 6 }

            GroupBox {
                title: root.s["rgb.effects"]
                visible: root.writable
                Layout.fillWidth: true

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 10

                    RowLayout {
                        Label { text: root.s["rgb.mode"] }
                        ComboBox {
                            id: modeCombo
                            Layout.preferredWidth: 200
                            enabled: root.writable && !backend.busy
                            model: root.modeList.map(function(mode) { return root.modeLabel(mode); })
                            currentIndex: root.modeList.indexOf(root.keyboard.mode)
                            onActivated: function(index) {
                                if (index >= 0 && index < root.modeList.length) {
                                    backend.setKeyboardMode(root.modeList[index]);
                                }
                            }
                        }
                        Item { Layout.fillWidth: true }
                    }

                    RowLayout {
                        Label { text: root.s["rgb.brightness"] }
                        Slider {
                            id: brightnessSlider
                            Layout.fillWidth: true
                            from: 0
                            to: 100
                            stepSize: 1
                            value: root.editBrightness
                            enabled: root.writable && !backend.busy
                            onMoved: {
                                root.brightnessHeld = true;
                                root.editBrightness = Math.round(value);
                            }
                            onPressedChanged: {
                                if (pressed) return;
                                if (root.brightnessHeld && root.writable && !backend.busy) {
                                    backend.setKeyboardBrightness(root.editBrightness);
                                }
                                root.brightnessHeld = false;
                            }
                        }
                        Label {
                            Layout.preferredWidth: 48
                            text: root.editBrightness + " %"
                        }
                    }

                    RowLayout {
                        Label { text: root.s["rgb.color"] }

                        Rectangle {
                            width: 24
                            height: 24
                            color: root.editColor
                            border.width: 1
                            border.color: sys.mid
                        }

                        Label {
                            Layout.preferredWidth: 80
                            text: root.editColor
                        }

                        Button {
                            text: root.s["rgb.chooseColor"]
                            enabled: root.writable && !backend.busy
                            onClicked: {
                                colorDialog.selectedColor = root.editColor;
                                colorDialog.open();
                            }
                        }

                        Button {
                            text: root.s["rgb.applyColor"]
                            enabled: root.writable && !backend.busy
                            onClicked: root.applyColor()
                        }

                        Item { Layout.fillWidth: true }
                    }

                    RowLayout {
                        visible: !root.singleZone
                        Label { text: root.s["rgb.zoneColor"] }
                        ComboBox {
                            Layout.preferredWidth: 160
                            enabled: root.writable && !backend.busy
                            model: [
                                root.s["rgb.zone.all"],
                                root.s["rgb.zone.left"],
                                root.s["rgb.zone.middle"],
                                root.s["rgb.zone.right"]
                            ]
                            currentIndex: root.zones.indexOf(root.zone)
                            onActivated: function(index) {
                                if (index >= 0 && index < root.zones.length) root.zone = root.zones[index];
                            }
                        }
                        Item { Layout.fillWidth: true }
                    }

                    Label {
                        Layout.fillWidth: true
                        visible: root.singleZone
                        text: root.s["rgb.singleZoneHint"]
                        opacity: 0.7
                        wrapMode: Text.WordWrap
                    }

                    Label {
                        Layout.fillWidth: true
                        text: root.s["led.backend"] + " · "
                              + (root.s["rgb.backend." + root.keyboard.backend] !== undefined
                                 ? root.s["rgb.backend." + root.keyboard.backend]
                                 : root.keyboard.backend)
                        opacity: 0.7
                        elide: Text.ElideRight
                    }

                    Label {
                        Layout.fillWidth: true
                        visible: root.keyboard.firmware_kb_type !== null
                                 && root.keyboard.firmware_kb_type !== undefined
                        text: root.s["led.firmware"].replace("{type}", root.keyboard.firmware_kb_type)
                        opacity: 0.7
                    }
                }
            }

            GroupBox {
                visible: !root.writable
                title: root.s["rgb.effects"]
                Layout.fillWidth: true

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 8

                    Label {
                        Layout.fillWidth: true
                        text: root.unavailableMessage()
                        font.bold: true
                        wrapMode: Text.WordWrap
                    }

                    Label {
                        Layout.fillWidth: true
                        text: root.s["rgb.unavailableDetail"]
                        opacity: 0.7
                        wrapMode: Text.WordWrap
                    }
                }
            }

            Item { Layout.fillHeight: true }
        }
    }

    ColorDialog {
        id: colorDialog
        objectName: "colorDialog"
        title: root.s["rgb.color"]
        onAccepted: root.editColor = selectedColor
    }
}
