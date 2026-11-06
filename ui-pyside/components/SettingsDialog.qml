import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Item {
    id: root
    objectName: "settingsDialog"

    property bool opened: false
    signal closed()

    anchors.fill: parent
    visible: opened
    z: 200

    readonly property var settingsTh: backend.theme
    readonly property var settingsStrings: backend.strings
    readonly property var sections: [
        { key: "personalization", glyph: "◈" },
        { key: "display", glyph: "▤" },
        { key: "keyboard", glyph: "⌨" },
        { key: "application", glyph: "⏻" }
    ]
    property int activeIndex: 0
    onActiveIndexChanged: sectionFade.restart()

    Rectangle {
        anchors.fill: parent
        color: "#8C000000"

        MouseArea {
            anchors.fill: parent
            onClicked: root.closed()
        }
    }

    Rectangle {
        id: panel
        width: Math.min(1040, parent.width - 80)
        height: Math.min(650, parent.height - 80)
        anchors.centerIn: parent
        radius: 10
        color: root.settingsTh.modal
        border.width: 1
        border.color: root.settingsTh.border

        MouseArea {
            anchors.fill: parent
            onClicked: mouse.accepted = true
        }

        RowLayout {
            anchors.fill: parent
            spacing: 0

            Rectangle {
                Layout.preferredWidth: 210
                Layout.fillHeight: true
                color: "transparent"

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 4

                    Text {
                        Layout.leftMargin: 8
                        Layout.bottomMargin: 8
                        text: root.settingsStrings["settings.title"]
                        color: root.settingsTh.textFaint
                        font.pixelSize: 10
                        font.letterSpacing: 1.6
                        font.capitalization: Font.AllUppercase
                    }

                    Repeater {
                        model: root.sections

                        delegate: NavButton {
                            Layout.fillWidth: true
                            glyph: modelData.glyph
                            label: root.settingsStrings["settings.nav." + modelData.key]
                            selected: root.activeIndex === index
                            onClicked: root.activeIndex = index
                        }
                    }

                    Item { Layout.fillHeight: true }
                }
            }

            Rectangle {
                Layout.preferredWidth: 1
                Layout.fillHeight: true
                color: root.settingsTh.border
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    Layout.margins: 16
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: root.settingsStrings["settings.nav." + root.sections[root.activeIndex].key]
                        color: root.settingsTh.textPrimary
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                    }

                    IconButton {
                        glyph: "✕"
                        tooltip: root.settingsStrings["settings.close"]
                        onClicked: root.closed()
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: root.settingsTh.border
                }

                ScrollView {
                    id: scroll
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: availableWidth
                    contentHeight: stack.implicitHeight
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                    StackLayout {
                        id: stack
                        width: scroll.availableWidth
                        currentIndex: root.activeIndex

                        PersonalizationSection { }
                        DisplaySection { }
                        KeyboardSection { }
                        ApplicationSection { }
                    }
                }
            }
        }
    }

    NumberAnimation {
        id: sectionFade
        target: stack
        property: "opacity"
        from: 0
        to: 1
        duration: root.settingsTh.motionDuration
        easing.type: Easing.OutCubic
    }
}
