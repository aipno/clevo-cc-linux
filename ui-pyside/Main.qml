import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: window
    width: 1180
    height: 760
    minimumWidth: 1000
    minimumHeight: 680
    visible: true
    title: "Clevo Control · P16 24"
    color: "#0f1115"

    property color accent: "#6ea8ff"
    property color textMain: "#eef3fb"
    property color textDim: "#8e98aa"
    property color cardBg: "#171a21"
    property color cardBorder: "#262b36"

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 24
        spacing: 16

        // ------------------------------------------------------------ header
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                width: 4
                height: 44
                radius: 2
                color: window.accent
            }

            ColumnLayout {
                spacing: 2
                Text {
                    text: "CLEVO CONTROL"
                    color: window.textMain
                    font.pixelSize: 20
                    font.weight: Font.DemiBold
                    font.letterSpacing: 1.2
                }
                Text {
                    text: "P16 24 · fan / power / battery"
                    color: window.textDim
                    font.pixelSize: 12
                }
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                width: 8
                height: 8
                radius: 4
                color: backend.data.daemonOk ? "#62d18b" : "#ff6b6b"
            }

            Text {
                text: backend.data.daemonOk
                      ? (backend.busy ? "WRITING…" : "DAEMON ONLINE")
                      : "DAEMON OFFLINE"
                color: backend.data.daemonOk ? "#8fdcaa" : "#ff9b9b"
                font.pixelSize: 11
                font.bold: true
                font.letterSpacing: 0.8
            }

            Button {
                id: refreshButton
                text: "REFRESH"
                enabled: !backend.busy
                implicitHeight: 32
                padding: 12
                onClicked: backend.refresh()
                background: Rectangle {
                    radius: 8
                    color: refreshButton.hovered ? "#242a35" : "#1a1e27"
                    border.width: 1
                    border.color: "#2a303c"
                }
                contentItem: Text {
                    text: refreshButton.text
                    color: "#aeb7c7"
                    font.pixelSize: 11
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }

        // -------------------------------------------------------------- body
        RowLayout {
            id: body
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 16

            // ------------------------------------------------------ left
            ColumnLayout {
                id: leftCol
                Layout.preferredWidth: 360
                Layout.minimumWidth: 320
                Layout.maximumWidth: 360
                Layout.fillHeight: true
                spacing: 16

                FanCard {
                    title: "CPU FAN"
                    rpm: backend.data.cpuRpm
                    tempC: backend.data.cpuTemp
                    accentColor: window.accent
                }

                FanCard {
                    title: "GPU1 FAN"
                    rpm: backend.data.gpuRpm
                    tempC: backend.data.gpuTemp
                    accentColor: "#8be0b5"
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 164
                    radius: 16
                    color: window.cardBg
                    border.width: 1
                    border.color: window.cardBorder

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "BATTERY"
                                color: window.textDim
                                font.pixelSize: 11
                                font.bold: true
                                font.letterSpacing: 1.4
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: backend.data.acOnline ? "AC ONLINE" : "ON BATTERY"
                                color: backend.data.acOnline ? "#8fdcaa" : "#c4ccda"
                                font.pixelSize: 11
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Text {
                                text: backend.data.batteryPercent
                                color: window.textMain
                                font.pixelSize: 34
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: "%"
                                color: window.textDim
                                font.pixelSize: 14
                                Layout.alignment: Qt.AlignBottom
                                Layout.bottomMargin: 7
                            }
                            Item { Layout.fillWidth: true }
                            ColumnLayout {
                                spacing: 1
                                Text {
                                    text: "CHARGE LIMIT"
                                    color: window.textDim
                                    font.pixelSize: 10
                                    font.letterSpacing: 1
                                    horizontalAlignment: Text.AlignRight
                                    Layout.alignment: Qt.AlignRight
                                }
                                Text {
                                    text: backend.data.thresholdEnabled
                                          ? backend.data.thresholdStart + "–" + backend.data.thresholdEnd + "%"
                                          : "off"
                                    color: "#c4ccda"
                                    font.pixelSize: 13
                                    horizontalAlignment: Text.AlignRight
                                    Layout.alignment: Qt.AlignRight
                                }
                            }
                        }

                        ProgressBar {
                            id: batteryBar
                            Layout.fillWidth: true
                            Layout.preferredHeight: 8
                            value: Math.max(0, Math.min(1, backend.data.batteryPercent / 100))
                            background: Rectangle { color: "#232936"; radius: 4 }
                            contentItem: Item {
                                Rectangle {
                                    width: batteryBar.visualPosition * parent.width
                                    height: parent.height
                                    radius: 4
                                    color: "#8be0b5"
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: backend.data.batteryStatus
                                color: window.textDim
                                font.pixelSize: 11
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: "Health "
                                      + (backend.data.healthPercent !== null
                                         ? backend.data.healthPercent.toFixed(1) + "%"
                                         : "--")
                                color: window.textDim
                                font.pixelSize: 11
                            }
                        }
                    }
                }

                Item { Layout.fillHeight: true }
            }

            // ----------------------------------------------------- right
            ColumnLayout {
                id: rightCol
                Layout.fillWidth: true
                Layout.minimumWidth: 540
                Layout.fillHeight: true
                spacing: 16

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 164
                    radius: 16
                    color: window.cardBg
                    border.width: 1
                    border.color: window.cardBorder

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "FAN MODE"
                                color: window.textDim
                                font.pixelSize: 11
                                font.bold: true
                                font.letterSpacing: 1.4
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: backend.data.fanModeName.toUpperCase()
                                color: window.accent
                                font.pixelSize: 11
                                font.bold: true
                                font.letterSpacing: 0.8
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            ModeButton {
                                Layout.fillWidth: true
                                text: "Auto"
                                selected: backend.data.fanModeName === "auto"
                                enabled: backend.data.writable && !backend.busy
                                onClicked: backend.setFanMode("auto")
                            }
                            ModeButton {
                                Layout.fillWidth: true
                                text: "Quiet"
                                selected: backend.data.fanModeName === "quiet"
                                enabled: backend.data.writable && !backend.busy
                                onClicked: backend.setFanMode("quiet")
                            }
                            ModeButton {
                                Layout.fillWidth: true
                                text: "MaxQ"
                                selected: backend.data.fanModeName === "maxq"
                                enabled: backend.data.writable && !backend.busy
                                onClicked: backend.setFanMode("maxq")
                            }
                            ModeButton {
                                Layout.fillWidth: true
                                text: "Max"
                                selected: backend.data.fanModeName === "max"
                                enabled: backend.data.writable && !backend.busy
                                onClicked: backend.setFanMode("max")
                            }
                        }

                        Text {
                            text: "Firmware fan table · writes through org.clevo.CC"
                            color: "#6f7a8c"
                            font.pixelSize: 11
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 164
                    radius: 16
                    color: window.cardBg
                    border.width: 1
                    border.color: window.cardBorder

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "PERFORMANCE MODE"
                                color: window.textDim
                                font.pixelSize: 11
                                font.bold: true
                                font.letterSpacing: 1.4
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: backend.data.perfModeName.toUpperCase()
                                color: "#8be0b5"
                                font.pixelSize: 11
                                font.bold: true
                                font.letterSpacing: 0.8
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            ModeButton {
                                Layout.fillWidth: true
                                text: "Quiet"
                                selected: backend.data.perfModeName === "quiet"
                                enabled: backend.data.quietSupported && !backend.busy
                                onClicked: backend.setPerfMode("quiet")
                            }
                            ModeButton {
                                Layout.fillWidth: true
                                text: "Power Saver"
                                selected: backend.data.perfModeName === "pwrsaving"
                                enabled: backend.data.powerSavingSupported && !backend.busy
                                onClicked: backend.setPerfMode("pwrsaving")
                            }
                            ModeButton {
                                Layout.fillWidth: true
                                text: "Performance"
                                selected: backend.data.perfModeName === "performance"
                                enabled: backend.data.performanceSupported && !backend.busy
                                onClicked: backend.setPerfMode("performance")
                            }
                            ModeButton {
                                Layout.fillWidth: true
                                text: "Entertainment"
                                selected: backend.data.perfModeName === "entertainment"
                                enabled: backend.data.entertainmentSupported && !backend.busy
                                onClicked: backend.setPerfMode("entertainment")
                            }
                        }

                        Text {
                            text: "Maps to the ACPI platform-profile where available"
                            color: "#6f7a8c"
                            font.pixelSize: 11
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 200
                    Layout.minimumHeight: 150
                    radius: 16
                    color: window.cardBg
                    border.width: 1
                    border.color: window.cardBorder

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 6

                        Text {
                            text: "THIS UNIT"
                            color: window.textDim
                            font.pixelSize: 11
                            font.bold: true
                            font.letterSpacing: 1.4
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Custom curve: written and stored, but not applied by this P16 24 firmware. A 100% flat curve still ran at ~6057/4446 RPM vs the real max 7435/7140. Use Auto / Quiet / MaxQ / Max."
                            color: "#b9c2d1"
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "RGB: " + (backend.data.rgbAvailable
                                            ? "available"
                                            : "not supported · firmware kb_type=" + backend.data.rgbType)
                            color: backend.data.rgbAvailable ? "#8fdcaa" : "#d8b070"
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                        }

                        Text {
                            Layout.fillWidth: true
                            text: backend.data.curveText
                            color: "#6f7a8c"
                            font.pixelSize: 10
                            font.family: "monospace"
                            wrapMode: Text.WordWrap
                        }

                        Item { Layout.fillHeight: true }
                    }
                }

                Item { Layout.fillHeight: true }
            }
        }

        // ------------------------------------------------------------ footer
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
                Layout.fillWidth: true
                text: backend.error.length > 0
                      ? backend.error
                      : "Updated " + backend.data.lastUpdate
                        + " · " + backend.data.fanCount + " fans"
                color: backend.error.length > 0 ? "#ff9b9b" : "#6f7a8c"
                font.pixelSize: 11
                elide: Text.ElideRight
            }

            Text {
                text: "org.clevo.CC · D-Bus"
                color: "#4d5666"
                font.pixelSize: 11
            }
        }
    }
}
