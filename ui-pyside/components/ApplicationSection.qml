import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: root
    spacing: 0

    readonly property var aTh: backend.theme
    readonly property var s: backend.strings

    SettingsRow {
        Layout.fillWidth: true
        title: root.s["application.autostart"]
        description: root.s["application.autostartDesc"]

        RowLayout {
            spacing: 8

            ToggleSwitch {
                id: autostartSwitch
                checked: backend.autostart
                enabled: backend.autostartKnown
                onToggled: function(value) { backend.setAutostart(value); }
            }

            Text {
                text: backend.autostart ? root.s["personalization.on"] : root.s["personalization.off"]
                color: root.aTh.textSecondary
                font.pixelSize: 12
            }

            FlatButton {
                visible: !backend.autostartKnown
                label: root.s["action.refresh"]
                onClicked: backend.refreshAutostart()
            }
        }
    }

    SettingsRow {
        Layout.fillWidth: true
        title: root.s["application.language"]
        description: root.s["application.languageDesc"]

        RowLayout {
            spacing: 6

            ModeButton {
                implicitWidth: 90
                implicitHeight: 34
                label: root.s["application.langZh"]
                selected: backend.language === "zh"
                onClicked: backend.language = "zh"
            }

            ModeButton {
                implicitWidth: 90
                implicitHeight: 34
                label: root.s["application.langEn"]
                selected: backend.language === "en"
                onClicked: backend.language = "en"
            }
        }
    }

    SettingsRow {
        Layout.fillWidth: true
        title: root.s["application.closeBehavior"]
        description: root.s["application.closeBehaviorDesc"]

        Text {
            text: root.s["application.hideToTray"]
            color: root.aTh.textSecondary
            font.pixelSize: 12
        }
    }

    SettingsRow {
        Layout.fillWidth: true
        title: root.s["application.quit"]
        description: root.s["application.quitDesc"]

        ModeButton {
            implicitWidth: 90
            implicitHeight: 36
            label: root.s["action.quit"]
            danger: true
            onClicked: backend.quitApp()
        }
    }

    Connections {
        target: backend
        function onAutostartChanged() {
            autostartSwitch.checked = backend.autostart;
        }
    }
}
