import QtQuick
import QtQuick.Layouts
import "../components"
import "../utils.js" as Utils

GlassCard {
    id: root

    title: backend.strings["gpuInfo.title"]
    icon: "◈"

    readonly property var usage: backend.data.usage || ({})
    readonly property var freq: (root.usage.gpu_freq_mhz === null
                                 || root.usage.gpu_freq_mhz === undefined)
                                ? null : root.usage.gpu_freq_mhz
    readonly property var temp: (root.usage.gpu_temp_c === null
                                 || root.usage.gpu_temp_c === undefined)
                                ? null : root.usage.gpu_temp_c
    readonly property var percent: (root.usage.gpu_percent === null
                                    || root.usage.gpu_percent === undefined)
                                   ? null : root.usage.gpu_percent
    readonly property bool hasData: root.freq !== null || root.temp !== null || root.percent !== null
    readonly property var cardStrings: backend.strings
    readonly property var cardTh: backend.theme

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 8

        ProgressLine {
            Layout.fillWidth: true
            label: root.cardStrings["gpuInfo.clock"]
            value: root.freq === null ? -1 : Math.min(100, Math.round(root.freq / 3000 * 100))
            displayText: root.freq === null
                         ? root.cardStrings["hardware.na"]
                         : Utils.formatInt(root.freq) + " MHz"
            color: root.cardTh.accent
            visible: root.hasData
        }

        ProgressLine {
            Layout.fillWidth: true
            label: root.cardStrings["gpuInfo.temp"]
            value: root.temp === null ? -1 : root.temp
            displayText: root.temp === null
                         ? root.cardStrings["hardware.na"]
                         : root.temp + " °C"
            color: root.cardTh.success
            visible: root.hasData
        }

        ProgressLine {
            Layout.fillWidth: true
            label: root.cardStrings["gpuInfo.util"]
            value: root.percent === null ? -1 : root.percent
            displayText: root.percent === null
                         ? root.cardStrings["hardware.na"]
                         : root.percent + " %"
            color: root.cardTh.secondary
            visible: root.hasData
        }

        Item { Layout.fillHeight: true }

        Text {
            Layout.fillWidth: true
            visible: !root.hasData
            text: root.cardStrings["gpuInfo.unavailable"]
            color: root.cardTh.textFaint
            font.pixelSize: 11
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
        }
    }
}
