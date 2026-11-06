import QtQuick
import QtQuick.Layouts
import "../components"
import "../utils.js" as Utils

GlassCard {
    id: root
    title: backend.strings["hardware.title"]
    icon: "▣"

    readonly property var usage: backend.data.usage || ({})
    readonly property var cpu: backend.data.cpu || ({})
    readonly property var gpu: backend.data.gpu1 || ({})
    readonly property var hardwareStrings: backend.strings
    readonly property var hardwareTh: backend.theme

    function tempText(value) {
        return value === null || value === undefined ? root.hardwareStrings["hardware.na"] : value + " °C"
    }

    function freqText(value) {
        return value === null || value === undefined ? root.hardwareStrings["hardware.na"]
                                                     : Utils.formatInt(value) + " MHz"
    }

    function fanText(value) {
        return Utils.formatInt(value || 0) + " RPM"
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.alignment: Qt.AlignHCenter
        spacing: 32

        RowLayout {
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: 264
            spacing: 14

            Gauge {
                value: root.usage.cpu_percent || 0
                color: root.hardwareTh.accent
            }

            ColumnLayout {
                Layout.alignment: Qt.AlignVCenter
                spacing: 5

                Text {
                    text: root.hardwareStrings["hardware.cpu"]
                    color: root.hardwareTh.textSecondary
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }
                Text {
                    text: root.hardwareStrings["hardware.temp"] + " "
                          + root.tempText(root.usage.cpu_temp_c !== undefined
                                          && root.usage.cpu_temp_c !== null
                                          ? root.usage.cpu_temp_c : root.cpu.tempC)
                    color: root.hardwareTh.textSecondary
                    font.pixelSize: 12
                }
                Text {
                    text: root.hardwareStrings["hardware.freq"] + " " + root.freqText(root.usage.cpu_freq_mhz)
                    color: root.hardwareTh.textSecondary
                    font.pixelSize: 12
                }
                Text {
                    text: root.hardwareStrings["hardware.fan"] + " " + root.fanText(root.cpu.rpm)
                    color: root.hardwareTh.textSecondary
                    font.pixelSize: 12
                }
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: 264
            spacing: 14

            Gauge {
                visible: root.usage.gpu_percent !== null && root.usage.gpu_percent !== undefined
                value: root.usage.gpu_percent || 0
                color: root.hardwareTh.secondary
            }

            Item {
                visible: !(root.usage.gpu_percent !== null && root.usage.gpu_percent !== undefined)
                width: 132
                height: 132

                Text {
                    anchors.centerIn: parent
                    width: 110
                    text: root.hardwareStrings["hardware.gpuUnavailable"]
                    color: root.hardwareTh.textFaint
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                }
            }

            ColumnLayout {
                Layout.alignment: Qt.AlignVCenter
                spacing: 5

                Text {
                    text: root.hardwareStrings["hardware.gpu"]
                    color: root.hardwareTh.textSecondary
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }
                Text {
                    text: root.hardwareStrings["hardware.temp"] + " "
                          + root.tempText(root.usage.gpu_temp_c !== undefined
                                          && root.usage.gpu_temp_c !== null
                                          ? root.usage.gpu_temp_c : root.gpu.tempC)
                    color: root.hardwareTh.textSecondary
                    font.pixelSize: 12
                }
                Text {
                    text: root.hardwareStrings["hardware.freq"] + " " + root.freqText(root.usage.gpu_freq_mhz)
                    color: root.hardwareTh.textSecondary
                    font.pixelSize: 12
                }
                Text {
                    text: root.hardwareStrings["hardware.fan"] + " " + root.fanText(root.gpu.rpm)
                    color: root.hardwareTh.textSecondary
                    font.pixelSize: 12
                }
            }
        }
    }
}
