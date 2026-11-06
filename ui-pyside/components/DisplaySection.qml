import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: root
    spacing: 0

    readonly property var ap: backend.appearance
    readonly property var dTh: backend.theme
    readonly property var s: backend.strings
    readonly property var presets: ({
        "16:9": [
            [568, 320], [854, 480], [1024, 576], [1280, 720],
            [1600, 900], [1920, 1080], [2560, 1440], [3840, 2160]
        ],
        "16:10": [
            [1280, 800], [1440, 900], [1680, 1050],
            [1920, 1200], [2560, 1600], [3840, 2400]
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
        title: root.s["display.aspect"]
        description: root.s["display.aspectDesc"]

        RowLayout {
            spacing: 6

            ModeButton {
                implicitWidth: 86
                implicitHeight: 34
                label: "16:9"
                selected: root.ap.aspect === "16:9"
                onClicked: backend.setDisplay("16:9", 1600, 900)
            }

            ModeButton {
                implicitWidth: 86
                implicitHeight: 34
                label: "16:10"
                selected: root.ap.aspect === "16:10"
                onClicked: backend.setDisplay("16:10", 1440, 900)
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

    SettingsRow {
        Layout.fillWidth: true
        title: root.s["display.scale"]
        description: root.s["display.scaleDesc"]

        RowLayout {
            spacing: 8

            Text {
                text: root.ap.scale + "%"
                color: root.dTh.textSecondary
                font.pixelSize: 12
            }

            PlaceholderControl {
                feature: root.s["display.scale"]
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
