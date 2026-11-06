import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../components"

GlassCard {
    id: root

    title: backend.strings["prefs.title"]
    icon: "▦"

    readonly property var usage: backend.data.usage || ({})
    readonly property var locks: root.usage.locks || ({})
    readonly property var cardStrings: backend.strings
    readonly property var cardTh: backend.theme

    readonly property var items: [
        { glyph: "⊞", label: root.cardStrings["prefs.winLock"], available: false, active: false },
        { glyph: "⇄", label: root.cardStrings["prefs.winFnSwap"], available: false, active: false },
        { glyph: "fn", label: root.cardStrings["prefs.fnLock"], available: false, active: false },
        { glyph: "◉", label: root.cardStrings["prefs.camera"], available: false, active: false },
        { glyph: "▭", label: root.cardStrings["prefs.touchpad"], available: false, active: false },
        { glyph: "✈", label: root.cardStrings["prefs.airplane"], available: false, active: false },
        { glyph: "Num", label: root.cardStrings["prefs.numLock"],
          available: root.locks.num !== null && root.locks.num !== undefined,
          active: root.locks.num === true },
        { glyph: "Scr", label: root.cardStrings["prefs.scrLock"],
          available: root.locks.scroll !== null && root.locks.scroll !== undefined,
          active: root.locks.scroll === true },
        { glyph: "Caps", label: root.cardStrings["prefs.capsLock"],
          available: root.locks.caps !== null && root.locks.caps !== undefined,
          active: root.locks.caps === true }
    ]

    GridLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        columns: 3
        columnSpacing: 6
        rowSpacing: 6

        Repeater {
            model: root.items

            delegate: Rectangle {
                id: tile

                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 40
                radius: 6
                color: modelData.active ? root.cardTh.accentSoft : root.cardTh.hoverSoft
                border.width: 1
                border.color: modelData.active ? root.cardTh.accentBorder : root.cardTh.border
                opacity: modelData.available ? 1 : 0.38

                Column {
                    anchors.centerIn: parent
                    spacing: 1

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData.glyph
                        color: modelData.active ? root.cardTh.accent : root.cardTh.textSecondary
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData.label
                        color: root.cardTh.textSecondary
                        font.pixelSize: 8
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    id: hover
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.NoButton
                }

                ToolTip.visible: hover.containsMouse
                ToolTip.delay: 300
                ToolTip.text: modelData.available
                              ? (modelData.active ? root.cardStrings["prefs.readonlyOn"]
                                                  : root.cardStrings["prefs.readonlyOff"])
                              : root.cardStrings["prefs.unsupported"]
            }
        }
    }
}
