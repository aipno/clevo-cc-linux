import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../utils.js" as Utils

Item {
    id: root

    readonly property var s: backend.strings
    readonly property var usage: backend.data.usage || ({})
    readonly property var cpu: backend.data.cpu || ({})
    readonly property var gpu: backend.data.gpu1 || ({})
    readonly property var backlight: root.usage.backlight || ({})
    readonly property var volume: root.usage.volume || ({})
    readonly property var disk: {
        var list = root.usage.disks || [];
        for (var i = 0; i < list.length; i += 1) {
            if (list[i].mount_point === "/") return list[i];
        }
        return list.length > 0 ? list[0] : null;
    }
    readonly property var gpuNames: root.usage.gpu_names || []
    readonly property var gpuInfo: root.usage.gpu || ({})
    readonly property bool gpuInfoAvailable: Boolean(root.gpuInfo.available)
    readonly property var integratedGpu: root.usage.integrated_gpu || ({})
    readonly property bool integratedGpuAvailable: Boolean(root.integratedGpu.available)
    readonly property string gpuInfoName: {
        if (root.gpuInfo.name && root.gpuInfo.name !== "") return root.gpuInfo.name;
        if (root.gpuNames.length > 0) return root.gpuNames[root.gpuNames.length - 1];
        return root.s["hardware.gpu"];
    }
    readonly property bool controlsEnabled: Boolean(backend.data.writable) && !backend.busy
    readonly property bool brightnessWritable: Boolean(root.backlight.available && root.backlight.writable)
    readonly property bool volumeWritable: Boolean(root.volume.available && root.volume.writable)

    property int brightnessValue: 0
    property int volumeValue: 0
    property bool brightnessHeld: false
    property bool volumeHeld: false

    signal navigateRequested(string page)

    function fanModeIndex() {
        var mode = backend.data.fanMode;
        return mode === 0 ? 0 : mode === 8 ? 1 : mode === 5 ? 2 : mode === 1 ? 3 : mode === 6 ? 4 : -1;
    }

    function sizeText(gb) {
        if (!gb || gb <= 0) return "";
        return (gb >= 100 ? Math.round(gb) : Math.round(gb * 10) / 10) + " GB";
    }

    function gpuInfoMeta() {
        var parts = [];
        if (root.gpuInfo.driver && root.gpuInfo.driver !== "")
            parts.push(root.s["gpuInfo.driver"] + " " + root.gpuInfo.driver);
        if (root.gpuInfo.pstate && root.gpuInfo.pstate !== "")
            parts.push(root.gpuInfo.pstate);
        return parts.join(" · ");
    }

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
                title: root.s["performance.title"]
                Layout.fillWidth: true

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 8

                    Label {
                        Layout.fillWidth: true
                        text: root.usage.cpu_model !== "" && root.usage.cpu_model !== undefined
                              ? root.usage.cpu_model : root.s["hardware.cpu"]
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    Label {
                        Layout.fillWidth: true
                        text: root.gpuNames.length > 0 ? root.gpuNames.join(" · ") : root.s["hardware.gpu"]
                        opacity: 0.7
                        elide: Text.ElideRight
                    }

                    RowLayout {
                        Label { text: root.s["system.utilization"] }
                        ProgressBar {
                            Layout.fillWidth: true
                            from: 0
                            to: 100
                            value: root.usage.cpu_percent || 0
                        }
                        Label { text: Math.round(root.usage.cpu_percent || 0) + " %" }
                    }

                    RowLayout {
                        Layout.fillWidth: true

                        Label {
                            text: root.s["system.clock"] + ": "
                                  + (root.usage.cpu_freq_mhz === null || root.usage.cpu_freq_mhz === undefined
                                     ? root.s["hardware.na"]
                                     : Utils.formatInt(root.usage.cpu_freq_mhz) + " MHz")
                        }

                        Item { Layout.fillWidth: true }

                        Label {
                            text: root.s["system.temperature"] + ": "
                                  + (root.usage.cpu_temp_c === null || root.usage.cpu_temp_c === undefined
                                     ? root.s["hardware.na"]
                                     : root.usage.cpu_temp_c + " °C")
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 12
                        rowSpacing: 8

                        Label { text: root.s["performance.title"] }
                        ComboBox {
                            id: perfCombo
                            Layout.fillWidth: true
                            enabled: root.controlsEnabled
                            model: [
                                root.s["performance.quiet"],
                                root.s["performance.pwrsaving"],
                                root.s["performance.performance"],
                                root.s["performance.entertainment"]
                            ]
                            // A Binding object survives the internal assignment a
                            // ComboBox makes on selection; a `currentIndex:`
                            // binding would be destroyed there and the control
                            // would stop following the daemon's value.
                            Binding {
                                target: perfCombo
                                property: "currentIndex"
                                value: backend.data.perfMode >= 0 && backend.data.perfMode < 4
                                       ? backend.data.perfMode : -1
                            }
                            onActivated: function(index) {
                                backend.setPerfMode(["quiet", "pwrsaving", "performance", "entertainment"][index]);
                            }
                        }

                        Label { text: root.s["fanMode.title"] }
                        ComboBox {
                            id: fanCombo
                            Layout.fillWidth: true
                            enabled: root.controlsEnabled
                            model: [
                                root.s["fanMode.auto"],
                                root.s["fanMode.quiet"],
                                root.s["fanMode.maxq"],
                                root.s["fanMode.max"],
                                root.s["fanMode.customize"]
                            ]
                            Binding {
                                target: fanCombo
                                property: "currentIndex"
                                value: root.fanModeIndex()
                            }
                            onActivated: function(index) {
                                backend.setFanMode(["auto", "quiet", "maxq", "max", "custom"][index]);
                            }
                        }
                    }
                }
            }

            GroupBox {
                title: root.s["memoryDisk.title"]
                Layout.fillWidth: true

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 8

                    RowLayout {
                        Label {
                            Layout.fillWidth: true
                            text: root.s["memoryDisk.memory"]
                                  + (root.usage.memory_total_mb > 0
                                     ? " · " + Math.round(root.usage.memory_total_mb / 1024) + " GB" : "")
                        }
                        Label { text: Math.round(root.usage.memory_percent || 0) + " %" }
                    }

                    ProgressBar {
                        Layout.fillWidth: true
                        from: 0
                        to: 100
                        value: root.usage.memory_percent || 0
                    }

                    RowLayout {
                        Label {
                            Layout.fillWidth: true
                            text: root.disk
                                  ? root.s["memoryDisk.disk"]
                                    + (root.sizeText(root.disk.size_gb) !== ""
                                       ? " · " + root.sizeText(root.disk.size_gb) : "")
                                  : root.s["memoryDisk.noDisk"]
                        }
                        Label { text: root.disk ? Math.round(root.disk.percent) + " %" : "—" }
                    }

                    ProgressBar {
                        Layout.fillWidth: true
                        from: 0
                        to: 100
                        value: root.disk ? root.disk.percent : 0
                    }
                }
            }

            GroupBox {
                title: root.s["gpuInfo.title"]
                Layout.fillWidth: true

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true

                        Label {
                            Layout.fillWidth: true
                            text: root.gpuInfoName
                            font.bold: true
                            elide: Text.ElideRight
                        }

                        Label {
                            visible: text !== ""
                            text: root.gpuInfoMeta()
                            opacity: 0.6
                        }
                    }

                    Label {
                        Layout.fillWidth: true
                        visible: !root.gpuInfoAvailable
                        text: root.s["gpuInfo.unavailable"]
                        opacity: 0.7
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        visible: root.gpuInfoAvailable
                                 && root.gpuInfo.percent !== null
                                 && root.gpuInfo.percent !== undefined

                        Label {
                            Layout.preferredWidth: 80
                            text: root.s["gpuInfo.util"]
                        }
                        ProgressBar {
                            Layout.fillWidth: true
                            from: 0
                            to: 100
                            value: root.gpuInfo.percent || 0
                        }
                        Label {
                            Layout.preferredWidth: 56
                            horizontalAlignment: Text.AlignRight
                            text: Math.round(root.gpuInfo.percent || 0) + " %"
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        visible: root.gpuInfoAvailable && root.gpuInfo.memory_total_mb > 0

                        Label {
                            Layout.preferredWidth: 80
                            text: root.s["gpuInfo.memory"]
                        }
                        ProgressBar {
                            Layout.fillWidth: true
                            from: 0
                            to: 100
                            value: root.gpuInfo.memory_percent || 0
                        }
                        Label {
                            Layout.preferredWidth: 160
                            horizontalAlignment: Text.AlignRight
                            text: Utils.formatInt(root.gpuInfo.memory_used_mb || 0) + " / "
                                  + Utils.formatInt(root.gpuInfo.memory_total_mb || 0) + " MiB"
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        visible: root.gpuInfoAvailable

                        Label {
                            Layout.fillWidth: true
                            text: root.s["gpuInfo.clock"] + ": "
                                  + (root.gpuInfo.clock_mhz === null
                                     || root.gpuInfo.clock_mhz === undefined
                                     ? root.s["hardware.na"]
                                     : Utils.formatInt(root.gpuInfo.clock_mhz) + " MHz"
                                       + (root.gpuInfo.max_clock_mhz !== null
                                          && root.gpuInfo.max_clock_mhz !== undefined
                                          ? " / " + Utils.formatInt(root.gpuInfo.max_clock_mhz) + " MHz"
                                          : ""))
                        }

                        Label {
                            text: root.s["gpuInfo.temp"] + ": "
                                  + (root.gpuInfo.temp_c === null
                                     || root.gpuInfo.temp_c === undefined
                                     ? root.s["hardware.na"] : root.gpuInfo.temp_c + " °C")
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        visible: root.gpuInfoAvailable

                        Label {
                            Layout.fillWidth: true
                            text: root.s["gpuInfo.memoryClock"] + ": "
                                  + (root.gpuInfo.memory_clock_mhz === null
                                     || root.gpuInfo.memory_clock_mhz === undefined
                                     ? root.s["hardware.na"]
                                     : Utils.formatInt(root.gpuInfo.memory_clock_mhz) + " MHz")
                        }

                        Label {
                            text: root.s["gpuInfo.power"] + ": "
                                  + (root.gpuInfo.power_w === null
                                     || root.gpuInfo.power_w === undefined
                                     ? root.s["hardware.na"]
                                     : Number(root.gpuInfo.power_w).toFixed(1) + " W"
                                       + (root.gpuInfo.power_limit_w !== null
                                          && root.gpuInfo.power_limit_w !== undefined
                                          ? " / " + Math.round(root.gpuInfo.power_limit_w) + " W"
                                          : ""))
                        }
                    }

                    Label {
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        visible: root.integratedGpuAvailable
                        text: root.s["gpuInfo.integrated"]
                              + (root.integratedGpu.name && root.integratedGpu.name !== ""
                                 ? " · " + root.integratedGpu.name : "")
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        visible: root.integratedGpuAvailable
                                 && root.integratedGpu.percent !== null
                                 && root.integratedGpu.percent !== undefined

                        Label {
                            Layout.preferredWidth: 80
                            text: root.s["gpuInfo.util"]
                        }
                        ProgressBar {
                            Layout.fillWidth: true
                            from: 0
                            to: 100
                            value: root.integratedGpu.percent || 0
                        }
                        Label {
                            Layout.preferredWidth: 56
                            horizontalAlignment: Text.AlignRight
                            text: Math.round(root.integratedGpu.percent || 0) + " %"
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        visible: root.integratedGpuAvailable
                                 && root.integratedGpu.clock_mhz !== null
                                 && root.integratedGpu.clock_mhz !== undefined

                        Label {
                            Layout.fillWidth: true
                            text: root.s["gpuInfo.clock"] + ": "
                                  + Utils.formatInt(root.integratedGpu.clock_mhz) + " MHz"
                                  + (root.integratedGpu.max_clock_mhz !== null
                                     && root.integratedGpu.max_clock_mhz !== undefined
                                     ? " / " + Utils.formatInt(root.integratedGpu.max_clock_mhz) + " MHz"
                                     : "")
                        }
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
                title: root.s["config.title"]
                Layout.fillWidth: true

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 8

                    RowLayout {
                        Label { text: root.s["config.brightness"] }
                        Slider {
                            id: brightnessSlider
                            Layout.fillWidth: true
                            from: 0
                            to: 100
                            stepSize: 1
                            value: root.brightnessValue
                            enabled: root.brightnessWritable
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
                        }
                        Label {
                            Layout.preferredWidth: 80
                            text: root.backlight.available
                                  ? root.brightnessValue + " %"
                                    + (root.brightnessWritable ? "" : " · " + root.s["config.readOnly"])
                                  : "—"
                            elide: Text.ElideRight
                        }
                    }

                    RowLayout {
                        Label { text: root.s["config.volume"] }
                        Slider {
                            id: volumeSlider
                            Layout.fillWidth: true
                            from: 0
                            to: 100
                            stepSize: 1
                            value: root.volumeValue
                            enabled: root.volumeWritable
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
                        }
                        Label {
                            Layout.preferredWidth: 80
                            text: root.volume.available
                                  ? root.volumeValue + " %"
                                    + (root.volume.muted ? " · " + root.s["config.muted"] : "")
                                    + (root.volumeWritable ? "" : " · " + root.s["config.readOnly"])
                                  : "—"
                            elide: Text.ElideRight
                        }
                    }
                }
            }

            Item { Layout.fillHeight: true }
        }
    }
}
