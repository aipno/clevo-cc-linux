import QtQuick
import QtQuick.Layouts
import "../cards"
import "../components"
import "../utils.js" as Utils

Item {
    id: root

    readonly property var pageData: backend.data
    readonly property var usage: root.pageData.usage || ({})
    readonly property var gpuNames: root.usage.gpu_names || []
    readonly property var pageStrings: backend.strings
    readonly property var pageTh: backend.theme
    readonly property bool controlsEnabled: Boolean(root.pageData.writable) && !backend.busy
    readonly property bool hasFrequency: root.usage.cpu_freq_mhz !== null
                                          && root.usage.cpu_freq_mhz !== undefined
    readonly property bool hasTemperature: root.usage.cpu_temp_c !== null
                                           && root.usage.cpu_temp_c !== undefined
    readonly property string fanModeText: root.pageData.fanMode === 8 ? root.pageStrings["fanMode.quiet"]
                                          : root.pageData.fanMode === 5 ? root.pageStrings["fanMode.maxq"]
                                          : root.pageData.fanMode === 6 ? root.pageStrings["fanMode.customize"]
                                                                        : ""

    signal navigateRequested(string page)

    function fanText() {
        if (!root.hasFrequency) return root.pageStrings["hardware.na"];
        return Utils.formatInt(root.usage.cpu_freq_mhz) + " MHz";
    }

    function temperatureText() {
        if (!root.hasTemperature) return root.pageStrings["hardware.na"];
        return root.usage.cpu_temp_c + " °C";
    }

    RowLayout {
        anchors.fill: parent
        spacing: 16

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: (root.width - 16) * 0.55
            spacing: 10

            ColumnLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                spacing: 1

                Text {
                    Layout.fillWidth: true
                    text: root.usage.cpu_model !== "" && root.usage.cpu_model !== undefined
                          ? root.usage.cpu_model : root.pageStrings["hardware.cpu"]
                    color: root.pageTh.textPrimary
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: root.gpuNames.length > 0
                          ? root.gpuNames.join(" · ")
                          : root.pageStrings["hardware.gpu"]
                    color: root.pageTh.textFaint
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 6

                ModeButton {
                    implicitWidth: 82
                    implicitHeight: 32
                    label: root.pageStrings["performance.performance"]
                    selected: root.pageData.perfMode === 2
                    enabled: root.controlsEnabled
                    onClicked: backend.setPerfMode("performance")
                }

                ModeButton {
                    implicitWidth: 82
                    implicitHeight: 32
                    label: root.pageStrings["performance.entertainment"]
                    selected: root.pageData.perfMode === 3
                    enabled: root.controlsEnabled
                    onClicked: backend.setPerfMode("entertainment")
                }

                ModeButton {
                    implicitWidth: 82
                    implicitHeight: 32
                    label: root.pageStrings["performance.pwrsaving"]
                    selected: root.pageData.perfMode === 1
                    enabled: root.controlsEnabled
                    onClicked: backend.setPerfMode("pwrsaving")
                }

                ModeButton {
                    implicitWidth: 82
                    implicitHeight: 32
                    label: root.pageStrings["performance.quiet"]
                    selected: root.pageData.perfMode === 0
                    enabled: root.controlsEnabled
                    onClicked: backend.setPerfMode("quiet")
                }
            }

            HeroDial {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 160
                utilization: root.usage.cpu_percent || 0
                frequencyText: root.fanText()
                temperatureText: root.temperatureText()
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 12
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: root.pageTh.divider
                }

                Text {
                    text: "◆"
                    color: root.pageTh.accent
                    font.pixelSize: 9
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: root.pageTh.divider
                }
            }

            Text {
                Layout.fillWidth: true
                text: root.pageStrings["system.fanControl"]
                color: root.pageTh.textSecondary
                font.pixelSize: 12
                horizontalAlignment: Text.AlignHCenter
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 8

                ModeButton {
                    implicitWidth: 86
                    implicitHeight: 32
                    label: root.pageStrings["fanMode.auto"]
                    selected: root.pageData.fanMode === 0
                    enabled: root.controlsEnabled
                    onClicked: backend.setFanMode("auto")
                }

                ModeButton {
                    implicitWidth: 86
                    implicitHeight: 32
                    label: root.pageStrings["fanMode.max"]
                    selected: root.pageData.fanMode === 1
                    enabled: root.controlsEnabled
                    onClicked: backend.setFanMode("max")
                }

                ModeButton {
                    implicitWidth: 86
                    implicitHeight: 32
                    label: root.pageStrings["fanMode.customize"]
                    selected: root.pageData.fanMode === 6
                    enabled: root.controlsEnabled
                    onClicked: {
                        backend.setFanMode("custom");
                        root.navigateRequested("fans");
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: root.fanModeText !== ""
                      ? root.pageStrings["system.currentFan"].replace("{mode}", root.fanModeText)
                      : root.pageStrings["system.fanCustomHint"]
                color: root.pageTh.textFaint
                font.pixelSize: 9
                horizontalAlignment: Text.AlignHCenter
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: (root.width - 16) * 0.45
            spacing: 16

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: 1
                spacing: 16

                MemoryDiskCard {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                }

                GpuInfoCard {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: 1
                spacing: 16

                FanSpeedCard {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                }

                GpuSwitchCard {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: 1
                spacing: 16

                PreferencesCard {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                }

                ConfigCard {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                }
            }
        }
    }
}
