import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

Item {
    id: root

    readonly property var s: backend.strings
    readonly property var cpu: backend.data.cpu || ({})
    readonly property var gpu: backend.data.gpu1 || ({})
    readonly property bool customize: backend.data.fanMode === 6
    readonly property var curve: backend.data.curve
    readonly property bool controlsEnabled: Boolean(backend.data.writable) && !backend.busy

    function fanModeIndex() {
        var mode = backend.data.fanMode;
        return mode === 0 ? 0 : mode === 8 ? 1 : mode === 5 ? 2 : mode === 1 ? 3 : mode === 6 ? 4 : -1;
    }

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
                title: root.s["fanMode.title"]
                Layout.fillWidth: true

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 8

                    ComboBox {
                        id: fanModeCombo
                        Layout.fillWidth: true
                        enabled: root.controlsEnabled
                        model: [
                            root.s["fanMode.auto"],
                            root.s["fanMode.quiet"],
                            root.s["fanMode.maxq"],
                            root.s["fanMode.max"],
                            root.s["fanMode.customize"]
                        ]
                        // Keep following the daemon after the user has selected
                        // an item: a `currentIndex:` binding is destroyed by the
                        // ComboBox's own assignment, a Binding object is not.
                        Binding {
                            target: fanModeCombo
                            property: "currentIndex"
                            value: root.fanModeIndex()
                        }
                        onActivated: function(index) {
                            backend.setFanMode(["auto", "quiet", "maxq", "max", "custom"][index]);
                        }
                    }

                    Label {
                        Layout.fillWidth: true
                        text: root.s["fanMode.hint"]
                        opacity: 0.7
                        wrapMode: Text.WordWrap
                    }
                }
            }

            GroupBox {
                title: root.s["fanSpeed.title"]
                Layout.fillWidth: true

                GridLayout {
                    anchors.fill: parent
                    columns: 2
                    columnSpacing: 12
                    rowSpacing: 6

                    Label { text: root.s["fanSpeed.cpu"] }
                    Label {
                        Layout.fillWidth: true
                        text: (root.cpu.rpm || 0) + " " + root.s["telemetry.unit"]
                              + (root.cpu.tempC === null || root.cpu.tempC === undefined
                                 ? "" : " · " + root.cpu.tempC + " °C")
                    }

                    Label { text: root.s["fanSpeed.gpu"] }
                    Label {
                        Layout.fillWidth: true
                        text: (root.gpu.rpm || 0) + " " + root.s["telemetry.unit"]
                              + (root.gpu.tempC === null || root.gpu.tempC === undefined
                                 ? "" : " · " + root.gpu.tempC + " °C")
                    }
                }
            }

            GroupBox {
                title: root.s["curve.title"]
                Layout.fillWidth: true

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 8

                    Label {
                        Layout.fillWidth: true
                        visible: !root.customize
                        text: root.s["curve.hintText"] + "\n" + root.s["curve.hintDetail"]
                        opacity: 0.7
                        wrapMode: Text.WordWrap
                    }

                    FanCurve {
                        visible: root.customize && root.curve !== null && root.curve !== undefined
                        Layout.fillWidth: true
                        Layout.preferredHeight: 380
                    }

                    Label {
                        Layout.fillWidth: true
                        visible: root.customize && (root.curve === null || root.curve === undefined)
                        text: root.s["curve.unavailable"]
                        opacity: 0.7
                    }
                }
            }

            Item { Layout.fillHeight: true }
        }
    }
}
