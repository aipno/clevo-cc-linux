import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Dialog {
    id: dialog
    objectName: "settingsDialog"

    readonly property var s: backend.strings

    title: dialog.s["settings.title"]
    modal: true
    width: 520
    standardButtons: Dialog.Close

    contentItem: ColumnLayout {
        spacing: 10

        RowLayout {
            Label {
                Layout.fillWidth: true
                text: dialog.s["application.language"]
            }

            ComboBox {
                Layout.preferredWidth: 180
                model: [dialog.s["application.langZh"], dialog.s["application.langEn"]]
                currentIndex: backend.language === "zh" ? 0 : 1
                onActivated: function(index) { backend.language = index === 0 ? "zh" : "en"; }
            }
        }

        Label {
            Layout.fillWidth: true
            text: dialog.s["application.languageDesc"]
            opacity: 0.7
            wrapMode: Text.WordWrap
        }

        RowLayout {
            Label {
                Layout.fillWidth: true
                text: dialog.s["application.autostart"]
            }

            Switch {
                id: autostartSwitch
                checked: backend.autostart
                enabled: backend.autostartKnown
                onClicked: backend.setAutostart(checked)
            }
        }

        Label {
            Layout.fillWidth: true
            text: dialog.s["application.autostartDesc"]
            opacity: 0.7
            wrapMode: Text.WordWrap
        }

        Label {
            Layout.fillWidth: true
            text: dialog.s["application.closeBehavior"]
            font.bold: true
        }

        Label {
            Layout.fillWidth: true
            text: dialog.s["application.closeBehaviorDesc"]
            opacity: 0.7
            wrapMode: Text.WordWrap
        }

        Button {
            text: dialog.s["action.quit"]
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
