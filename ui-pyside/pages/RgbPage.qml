import QtQuick
import QtQuick.Layouts
import "../components"
import "../cards"
import "../utils.js" as Utils

Item {
    id: root

    readonly property var keyboard: backend.data.keyboard || ({})
    readonly property bool writable: Boolean(root.keyboard.available && root.keyboard.writable)
    readonly property bool singleZone: root.keyboard.backend === "acpi-dchu"
    readonly property var pageStrings: backend.strings
    readonly property var pageTh: backend.theme
    readonly property var swatches: {
        var list = backend.palette.swatches || [];
        var result = [];
        for (var i = 0; i < list.length; i += 1) result.push(list[i]);
        result.push([255, 255, 255]);
        result.push([255, 214, 170]);
        return result;
    }

    property string editColor: "#00aaff"
    property int editBrightness: 0
    property bool colorSeeded: false
    property bool brightnessHeld: false
    property string zone: "all"
    property var pending: null

    onKeyboardChanged: root.seedFromKeyboard()
    Component.onCompleted: root.seedFromKeyboard()

    function firstColor() {
        var keys = root.keyboard.keys || [];
        for (var row = 0; row < keys.length; row += 1) {
            for (var col = 0; col < keys[row].length; col += 1) {
                var color = keys[row][col];
                if (color && (color[0] || color[1] || color[2])) return Utils.rgbToHex(color);
            }
        }
        var primary = backend.palette.primary;
        return primary && primary.length >= 3 ? Utils.rgbToHex(primary) : "#00aaff";
    }

    function syncHue() {
        if (!ring) return;
        var rgb = Utils.hexToRgb(root.editColor);
        if (!rgb) return;
        var hsv = Utils.rgbToHsv(rgb);
        if (hsv.s > 0.05) ring.hue = hsv.h;
    }

    function seedFromKeyboard() {
        if (!root.keyboard.available) return;
        if (!root.colorSeeded) {
            root.editColor = root.firstColor();
            root.syncHue();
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
            return root.pageStrings["rgb.unavailableFirmware"].replace("{type}", type);
        }
        return root.pageStrings["rgb.unavailable"];
    }

    function applyColor(hex) {
        if (!root.writable || backend.busy) return;
        var rgb = Utils.hexToRgb(hex);
        if (!rgb) return;
        if (root.keyboard.mode === "off") {
            root.pending = { kind: "color", rgb: rgb };
            backend.setKeyboardMode("static");
        } else {
            backend.setKeyboardZone(root.zone, rgb);
        }
    }

    function applyBrightness(value) {
        if (!root.writable || backend.busy) return;
        if (root.keyboard.mode === "off") {
            root.pending = { kind: "brightness", value: value };
            backend.setKeyboardMode("static");
        } else {
            backend.setKeyboardBrightness(value);
        }
    }

    function chooseSwatch(rgb) {
        var hex = Utils.rgbToHex(rgb);
        root.editColor = hex;
        var hsv = Utils.rgbToHsv(rgb);
        if (hsv.s > 0.05) ring.hue = hsv.h;
        root.applyColor(hex);
    }

    Connections {
        target: backend
        function onDataChanged() {
            if (root.brightnessHeld || brightnessSlider.pressed) return;
            var value = root.keyboard.mode === "off"
                        ? 0
                        : (root.keyboard.brightness !== undefined
                           && root.keyboard.brightness !== null
                           ? root.keyboard.brightness : 0);
            root.editBrightness = value;
            brightnessSlider.value = value;
        }
        function onOperationFinished(action, ok, detail) {
            if (action !== "keyboard") return;
            if (!ok) {
                root.pending = null;
                root.brightnessHeld = false;
                return;
            }
            if (root.pending && root.pending.kind === "color") {
                var color = root.pending;
                root.pending = null;
                backend.setKeyboardZone(root.zone, color.rgb);
            } else if (root.pending && root.pending.kind === "brightness") {
                var brightness = root.pending;
                root.pending = null;
                backend.setKeyboardBrightness(brightness.value);
            } else {
                root.brightnessHeld = false;
            }
        }
    }

    GlassCard {
        anchors.fill: parent
        visible: !root.writable
        title: root.pageStrings["rgb.effects"]
        icon: "⌨"

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10

            Item { Layout.fillHeight: true }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "⌨"
                color: root.pageTh.textFaint
                font.pixelSize: 42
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

            Item { Layout.fillHeight: true }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        visible: root.writable
        spacing: 16

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: 1
            spacing: 16

            ColumnLayout {
                Layout.preferredWidth: 250
                Layout.fillHeight: true
                spacing: 8

                Item { Layout.fillHeight: true }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 186
                    radius: 8
                    color: root.pageTh.hoverSoft
                    border.width: 1
                    border.color: root.pageTh.border

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: "◷"
                                color: root.pageTh.textSecondary
                                font.pixelSize: 16
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.pageStrings["led.timer"]
                                color: root.pageTh.textPrimary
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }
                        }

                        RowLayout {
                            spacing: 6

                            ModeButton {
                                implicitWidth: 56
                                implicitHeight: 28
                                label: root.pageStrings["led.timerDisable"]
                                selected: true
                                enabled: false
                            }

                            ModeButton {
                                implicitWidth: 56
                                implicitHeight: 28
                                label: root.pageStrings["led.timerEnable"]
                                enabled: false
                            }

                            Item { Layout.fillWidth: true }
                        }

                        RowLayout {
                            spacing: 4

                            Repeater {
                                model: [
                                    { label: root.pageStrings["led.hours"], value: "0" },
                                    { label: root.pageStrings["led.minutes"], value: "0" },
                                    { label: root.pageStrings["led.seconds"], value: "30" }
                                ]

                                delegate: ColumnLayout {
                                    spacing: 2

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: modelData.label
                                        color: root.pageTh.textFaint
                                        font.pixelSize: 9
                                    }

                                    Rectangle {
                                        implicitWidth: 38
                                        implicitHeight: 26
                                        radius: 4
                                        color: root.pageTh.hoverSoft
                                        border.width: 1
                                        border.color: root.pageTh.border

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.value
                                            color: root.pageTh.textFaint
                                            font.pixelSize: 11
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.pageStrings["led.timerUnsupported"]
                            color: root.pageTh.textFaint
                            font.pixelSize: 9
                            wrapMode: Text.WordWrap
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        text: root.pageStrings["led.backend"] + " · "
                              + (root.pageStrings["rgb.backend." + root.keyboard.backend] !== undefined
                                 ? root.pageStrings["rgb.backend." + root.keyboard.backend]
                                 : root.keyboard.backend)
                        color: root.pageTh.textFaint
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: root.keyboard.firmware_kb_type !== null
                                 && root.keyboard.firmware_kb_type !== undefined
                        text: root.pageStrings["led.firmware"].replace("{type}", root.keyboard.firmware_kb_type)
                        color: root.pageTh.textFaint
                        font.pixelSize: 9
                    }
                }

                Item { Layout.fillHeight: true }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 6

                Item { Layout.fillHeight: true }

                ColorRing {
                    id: ring
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 320
                    Layout.preferredHeight: 320
                    enabled: root.writable && !backend.busy

                    onPicked: function(hue) {
                        root.editColor = Utils.rgbToHex(Utils.hsvToRgb({ h: hue, s: 1, v: 1 }));
                    }
                    onCommitted: function(hue) {
                        root.editColor = Utils.rgbToHex(Utils.hsvToRgb({ h: hue, s: 1, v: 1 }));
                        root.applyColor(root.editColor);
                    }
                }

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 7

                    Repeater {
                        model: root.swatches

                        delegate: Rectangle {
                            width: 20
                            height: 20
                            radius: 10
                            color: Utils.rgbToHex(modelData)
                            border.width: 1
                            border.color: root.pageTh.border
                            opacity: root.writable && !backend.busy ? 1 : 0.45

                            MouseArea {
                                anchors.fill: parent
                                enabled: root.writable && !backend.busy
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.chooseSwatch(modelData)
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: root.pageStrings["led.applyHint"]
                    color: root.pageTh.textFaint
                    font.pixelSize: 9
                    horizontalAlignment: Text.AlignHCenter
                }

                Item { Layout.fillHeight: true }
            }

            ColumnLayout {
                Layout.preferredWidth: 280
                Layout.fillHeight: true
                spacing: 8

                Item { Layout.fillHeight: true }

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        Layout.fillWidth: true
                        text: root.pageStrings["rgb.brightness"]
                        color: root.pageTh.textSecondary
                        font.pixelSize: 12
                    }

                    Text {
                        text: root.editBrightness + "%"
                        color: root.pageTh.textFaint
                        font.pixelSize: 11
                    }
                }

                ModernSlider {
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
                            root.applyBrightness(root.editBrightness);
                        } else {
                            root.brightnessHeld = false;
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: root.pageStrings["rgb.mode.off"]
                        color: root.pageTh.textFaint
                        font.pixelSize: 9
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "100"
                        color: root.pageTh.textFaint
                        font.pixelSize: 9
                    }
                }

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 4
                    visible: !root.singleZone

                    ModeButton {
                        implicitWidth: 52
                        implicitHeight: 28
                        label: root.pageStrings["rgb.zone.all"]
                        selected: root.zone === "all"
                        enabled: root.writable && !backend.busy
                        onClicked: root.zone = "all"
                    }

                    ModeButton {
                        implicitWidth: 52
                        implicitHeight: 28
                        label: root.pageStrings["rgb.zone.left"]
                        selected: root.zone === "left"
                        enabled: root.writable && !backend.busy
                        onClicked: root.zone = "left"
                    }

                    ModeButton {
                        implicitWidth: 52
                        implicitHeight: 28
                        label: root.pageStrings["rgb.zone.middle"]
                        selected: root.zone === "middle"
                        enabled: root.writable && !backend.busy
                        onClicked: root.zone = "middle"
                    }

                    ModeButton {
                        implicitWidth: 52
                        implicitHeight: 28
                        label: root.pageStrings["rgb.zone.right"]
                        selected: root.zone === "right"
                        enabled: root.writable && !backend.busy
                        onClicked: root.zone = "right"
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: root.singleZone ? root.pageStrings["rgb.singleZoneHint"]
                                          : root.pageStrings["rgb.keysHint"]
                    color: root.pageTh.textFaint
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                }

                Item { Layout.fillHeight: true }
            }
        }

        GlassCard {
            Layout.fillWidth: true
            Layout.preferredHeight: 330
            Layout.minimumHeight: 260
            title: root.pageStrings["led.preview"]
            icon: "⌨"

            KeyboardLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                keyColor: root.editColor
                brightness: root.editBrightness
            }
        }
    }
}
