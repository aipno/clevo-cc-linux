import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: root
    spacing: 0

    readonly property var ap: backend.appearance
    readonly property var s: backend.strings
    readonly property var presets: ({
        "16:9": [
            [568, 320], [854, 480], [1024, 576], [1280, 720]
        ],
        "16:10": [
            [1024, 640], [1280, 800]
        ]
    })
    readonly property var currentPresets: root.presets[root.ap.aspect] || []
    readonly property int currentIndex: {
        for (var i = 0; i < root.currentPresets.length; i += 1) {
            if (root.currentPresets[i][0] === root.ap.displayWidth
                    && root.currentPresets[i][1] === root.ap.displayHeight) return i;
        }
        return -1;
    }

    SettingsRow {
        Layout.fillWidth: true
        title: root.s["appearance.themeMode"]
        description: root.s["appearance.themeModeDesc"]

        RowLayout {
            spacing: 6

            ModeButton {
                implicitWidth: 86
                implicitHeight: 34
                label: root.s["appearance.dark"]
                selected: root.ap.mode === "dark"
                onClicked: backend.setAppearance("mode", "dark")
            }

            ModeButton {
                implicitWidth: 86
                implicitHeight: 34
                label: root.s["appearance.light"]
                selected: root.ap.mode === "light"
                onClicked: backend.setAppearance("mode", "light")
            }
        }
    }

    SettingsRow {
        Layout.fillWidth: true
        title: root.s["display.aspect"]
        description: root.s["display.aspectDesc"]

        RowLayout {
            spacing: 6

            ModeButton {
                implicitWidth: 86
                implicitHeight: 34
                label: "16:9"
                selected: root.ap.aspect === "16:9"
                onClicked: backend.setDisplay("16:9", 1280, 720)
            }

            ModeButton {
                implicitWidth: 86
                implicitHeight: 34
                label: "16:10"
                selected: root.ap.aspect === "16:10"
                onClicked: backend.setDisplay("16:10", 1280, 800)
            }
        }
    }

    SettingsRow {
        Layout.fillWidth: true
        title: root.s["display.resolution"]
        description: root.s["display.resolutionDesc"].replace("{aspect}", root.ap.aspect)

        SelectField {
            fieldWidth: 190
            options: root.currentPresets.map(function(preset) {
                return preset[0] + " × " + preset[1];
            })
            currentIndex: root.currentIndex
            onSelected: function(index) {
                if (index < 0 || index >= root.currentPresets.length) return;
                var preset = root.currentPresets[index];
                backend.setDisplay(root.ap.aspect, preset[0], preset[1]);
            }
        }
    }

    Item { Layout.preferredHeight: 14 }

    FlatButton {
        Layout.fillWidth: true
        implicitWidth: 220
        label: root.s["display.reset"]
        onClicked: backend.resetDisplay()
    }
}
