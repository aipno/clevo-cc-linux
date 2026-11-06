import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../components"

ColumnLayout {
    id: root
    spacing: 0

    readonly property var ap: backend.appearance
    readonly property var pTh: backend.theme
    readonly property var s: backend.strings

    SettingsRow {
        Layout.fillWidth: true
        title: root.s["personalization.themeMode"]
        description: root.s["personalization.themeModeDesc"]

        RowLayout {
            spacing: 6

            ModeButton {
                implicitWidth: 96
                implicitHeight: 34
                label: root.s["personalization.dark"]
                selected: root.ap.mode === "dark"
                onClicked: backend.setAppearance("mode", "dark")
            }

            ModeButton {
                implicitWidth: 96
                implicitHeight: 34
                label: root.s["personalization.light"]
                selected: root.ap.mode === "light"
                onClicked: backend.setAppearance("mode", "light")
            }
        }
    }

    SettingsRow {
        Layout.fillWidth: true
        title: root.s["personalization.wallpaper"]
        description: root.s["personalization.wallpaperDesc"]

        RowLayout {
            spacing: 6

            ModeButton {
                implicitWidth: 120
                implicitHeight: 34
                label: root.s["action.chooseImage"]
                onClicked: backend.chooseWallpaper()
            }

            FlatButton {
                Layout.alignment: Qt.AlignTop
                label: root.s["action.reset"]
                enabled: backend.wallpaperIsCustom
                onClicked: backend.resetWallpaper()
            }
        }
    }

    SettingsRow {
        Layout.fillWidth: true
        title: root.s["personalization.accent"]
        description: root.s["personalization.accentDesc"]

        RowLayout {
            spacing: 6

            ColorPicker {
                value: root.ap.accent !== "" ? root.ap.accent : root.pTh.accent
                swatches: backend.palette.swatches
                onPicked: function(hex) { backend.setAppearance("accent", hex); }
            }

            FlatButton {
                Layout.alignment: Qt.AlignTop
                label: root.s["action.default"]
                enabled: root.ap.accent !== ""
                onClicked: backend.setAppearance("accent", "")
            }
        }
    }

    SettingsRow {
        Layout.fillWidth: true
        title: root.s["personalization.surface"]
        description: root.s["personalization.surfaceDesc"]

        RowLayout {
            spacing: 6

            ColorPicker {
                value: root.ap.surface !== "" ? root.ap.surface
                                              : (root.pTh.dark ? "#000000" : "#ffffff")
                swatches: backend.palette.swatches
                onPicked: function(hex) { backend.setAppearance("surface", hex); }
            }

            FlatButton {
                Layout.alignment: Qt.AlignTop
                label: root.s["action.default"]
                enabled: root.ap.surface !== ""
                onClicked: backend.setAppearance("surface", "")
            }
        }
    }

    SettingsRow {
        Layout.fillWidth: true
        title: root.s["personalization.opacity"]
        description: root.s["personalization.opacityDesc"]

        RowLayout {
            spacing: 8

            ModernSlider {
                id: opacitySlider
                Layout.preferredWidth: 210
                from: 0.05
                to: 1.0
                stepSize: 0.01
                value: root.ap.opacity >= 0 ? root.ap.opacity : (root.pTh.dark ? 0.42 : 0.55)
                onMoved: backend.setAppearance("opacity", value)
            }

            Text {
                width: 42
                text: Math.round((root.ap.opacity >= 0 ? root.ap.opacity
                                                       : (root.pTh.dark ? 0.42 : 0.55)) * 100) + "%"
                color: root.pTh.textSecondary
                font.pixelSize: 12
            }

            FlatButton {
                Layout.alignment: Qt.AlignTop
                label: root.s["action.default"]
                enabled: root.ap.opacity >= 0
                onClicked: backend.setAppearance("opacity", -1)
            }
        }
    }

    SettingsRow {
        Layout.fillWidth: true
        title: root.s["personalization.animations"]
        description: root.s["personalization.animationsDesc"]

        RowLayout {
            spacing: 8

            ToggleSwitch {
                id: animationsSwitch
                checked: root.ap.animationsEnabled
                onToggled: function(value) { backend.setAppearance("animationsEnabled", value); }
            }

            Text {
                text: root.ap.animationsEnabled ? root.s["personalization.on"] : root.s["personalization.off"]
                color: root.pTh.textSecondary
                font.pixelSize: 12
            }
        }
    }

    SettingsRow {
        Layout.fillWidth: true
        title: root.s["personalization.animationSpeed"]
        description: root.s["personalization.animationSpeedDesc"]

        RowLayout {
            spacing: 8

            ModernSlider {
                id: animationSlider
                Layout.preferredWidth: 210
                from: 50
                to: 200
                stepSize: 10
                value: root.ap.animationSpeed
                enabled: root.ap.animationsEnabled
                onMoved: backend.setAppearance("animationSpeed", Math.round(value))
            }

            Text {
                width: 42
                text: root.ap.animationSpeed + "%"
                color: root.pTh.textSecondary
                font.pixelSize: 12
            }

            FlatButton {
                Layout.alignment: Qt.AlignTop
                label: root.s["action.default"]
                enabled: root.ap.animationSpeed !== 100
                onClicked: backend.setAppearance("animationSpeed", 100)
            }
        }
    }

    SettingsRow {
        Layout.fillWidth: true
        title: root.s["personalization.textColor"]
        description: root.s["personalization.textColorDesc"]

        RowLayout {
            spacing: 6

            ColorPicker {
                value: root.ap.textColor !== "" ? root.ap.textColor
                                                : (root.pTh.dark ? "#ffffff" : "#111417")
                swatches: backend.palette.swatches
                onPicked: function(hex) { backend.setAppearance("textColor", hex); }
            }

            FlatButton {
                Layout.alignment: Qt.AlignTop
                label: root.s["action.default"]
                enabled: root.ap.textColor !== ""
                onClicked: backend.setAppearance("textColor", "")
            }
        }
    }

    SettingsRow {
        Layout.fillWidth: true
        title: root.s["personalization.brandTitle"]
        description: root.s["personalization.brandTitleDesc"]

        RowLayout {
            spacing: 6

            TextField {
                width: 120
                height: 34
                text: root.ap.brandTitle
                color: root.pTh.textPrimary
                font.pixelSize: 12
                leftPadding: 9
                placeholderText: "CLEVO"
                placeholderTextColor: root.pTh.textFaint
                background: Rectangle {
                    radius: 6
                    color: root.pTh.hoverSoft
                    border.width: 1
                    border.color: root.pTh.border
                }
                onEditingFinished: backend.setAppearance("brandTitle", text)
            }

            TextField {
                width: 120
                height: 34
                text: root.ap.brandSubtitle
                color: root.pTh.textPrimary
                font.pixelSize: 12
                leftPadding: 9
                placeholderText: "CONTROL"
                placeholderTextColor: root.pTh.textFaint
                background: Rectangle {
                    radius: 6
                    color: root.pTh.hoverSoft
                    border.width: 1
                    border.color: root.pTh.border
                }
                onEditingFinished: backend.setAppearance("brandSubtitle", text)
            }
        }
    }

    SettingsRow {
        Layout.fillWidth: true
        title: root.s["personalization.logo"]
        description: root.s["personalization.logoDesc"]

        RowLayout {
            spacing: 8

            Rectangle {
                width: 42
                height: 30
                radius: 5
                color: root.pTh.hoverSoft
                border.width: 1
                border.color: root.pTh.border
                clip: true

                Image {
                    anchors.fill: parent
                    visible: backend.logoUrl !== ""
                    source: backend.logoUrl
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 84
                    sourceSize.height: 60
                }

                Text {
                    anchors.centerIn: parent
                    visible: backend.logoUrl === ""
                    text: "⚡"
                    color: root.pTh.textFaint
                    font.pixelSize: 13
                }
            }

            ModeButton {
                implicitWidth: 120
                implicitHeight: 34
                label: root.s["action.chooseImage"]
                onClicked: backend.chooseLogo()
            }

            FlatButton {
                Layout.alignment: Qt.AlignTop
                label: root.s["action.reset"]
                enabled: backend.logoIsCustom
                onClicked: backend.resetLogo()
            }
        }
    }

    Connections {
        target: backend
        function onAppearanceChanged() {
            if (!opacitySlider.pressed) {
                opacitySlider.value = root.ap.opacity >= 0 ? root.ap.opacity
                                                           : (root.pTh.dark ? 0.42 : 0.55);
            }
            if (!animationSlider.pressed) animationSlider.value = root.ap.animationSpeed;
            animationsSwitch.checked = root.ap.animationsEnabled;
        }
    }
}
