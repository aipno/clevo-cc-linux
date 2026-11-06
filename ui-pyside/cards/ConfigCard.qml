import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../components"

GlassCard {
    id: root

    title: backend.strings["config.title"]
    icon: "◐"

    readonly property var usage: backend.data.usage || ({})
    readonly property var backlight: root.usage.backlight || ({})
    readonly property var volume: root.usage.volume || ({})
    readonly property bool brightnessWritable: Boolean(root.backlight.available && root.backlight.writable)
    readonly property bool volumeWritable: Boolean(root.volume.available && root.volume.writable)
    readonly property var cardStrings: backend.strings
    readonly property var cardTh: backend.theme

    property int brightnessValue: 0
    property int volumeValue: 0
    property bool brightnessHeld: false
    property bool volumeHeld: false

    function syncValues() {
        if (!root.brightnessHeld) root.brightnessValue = root.backlight.percent || 0;
        if (!root.volumeHeld) root.volumeValue = root.volume.percent || 0;
    }

    Component.onCompleted: root.syncValues()

    Connections {
        target: backend
        function onDataChanged() {
            root.syncValues();
            if (!brightnessSlider.pressed) brightnessSlider.value = root.brightnessValue;
            if (!volumeSlider.pressed) volumeSlider.value = root.volumeValue;
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 2

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    Layout.fillWidth: true
                    text: root.cardStrings["config.blueLight"]
                    color: root.cardTh.textSecondary
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }

                Text {
                    text: "—"
                    color: root.cardTh.textFaint
                    font.pixelSize: 10
                }
            }

            ModernSlider {
                Layout.fillWidth: true
                from: 0
                to: 10
                value: 0
                enabled: false
                opacity: 0.42

                ToolTip.visible: hovered
                ToolTip.delay: 300
                ToolTip.text: root.cardStrings["config.desktop"]
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    Layout.fillWidth: true
                    text: root.cardStrings["config.brightness"]
                    color: root.cardTh.textSecondary
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }

                Text {
                    text: root.backlight.available
                          ? root.brightnessValue + "%"
                            + (root.brightnessWritable ? "" : " · " + root.cardStrings["config.readOnly"])
                          : "—"
                    color: root.cardTh.textFaint
                    font.pixelSize: 10
                }
            }

            ModernSlider {
                id: brightnessSlider
                Layout.fillWidth: true
                from: 0
                to: 100
                stepSize: 1
                value: root.brightnessValue
                enabled: root.brightnessWritable
                opacity: enabled ? 1 : 0.42

                onMoved: {
                    root.brightnessHeld = true;
                    root.brightnessValue = Math.round(value);
                }
                onPressedChanged: {
                    if (pressed) return;
                    if (root.brightnessHeld && root.brightnessWritable) {
                        backend.setScreenBrightness(root.brightnessValue);
                    }
                    root.brightnessHeld = false;
                }

                ToolTip.visible: hovered && !enabled
                ToolTip.delay: 300
                ToolTip.text: root.cardStrings["config.noBacklight"]
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    Layout.fillWidth: true
                    text: root.cardStrings["config.volume"]
                    color: root.cardTh.textSecondary
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }

                Text {
                    text: root.volume.available
                          ? root.volumeValue + "%"
                            + (root.volume.muted ? " · " + root.cardStrings["config.muted"] : "")
                            + (root.volumeWritable ? "" : " · " + root.cardStrings["config.readOnly"])
                          : "—"
                    color: root.cardTh.textFaint
                    font.pixelSize: 10
                }
            }

            ModernSlider {
                id: volumeSlider
                Layout.fillWidth: true
                from: 0
                to: 100
                stepSize: 1
                value: root.volumeValue
                enabled: root.volumeWritable
                opacity: enabled ? 1 : 0.42

                onMoved: {
                    root.volumeHeld = true;
                    root.volumeValue = Math.round(value);
                }
                onPressedChanged: {
                    if (pressed) return;
                    if (root.volumeHeld && root.volumeWritable) {
                        backend.setOutputVolume(root.volumeValue);
                    }
                    root.volumeHeld = false;
                }

                ToolTip.visible: hovered && !enabled
                ToolTip.delay: 300
                ToolTip.text: root.cardStrings["config.noVolume"]
            }
        }
    }
}
