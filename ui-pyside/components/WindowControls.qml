import QtQuick

Row {
    id: controls

    property bool fullscreen: false
    readonly property var controlsTh: backend.theme
    readonly property var controlsStrings: backend.strings

    spacing: 6

    IconButton {
        glyph: "—"
        tooltip: controls.controlsStrings["action.minimize"]
        onClicked: backend.minimizeWindow()
    }

    IconButton {
        glyph: controls.fullscreen ? "❐" : "⛶"
        fullscreen: controls.fullscreen
        tooltip: controls.fullscreen ? controls.controlsStrings["action.exitFullscreen"]
                                     : controls.controlsStrings["action.fullscreen"]
        onClicked: backend.toggleFullscreen()
    }

    IconButton {
        glyph: "✕"
        danger: true
        tooltip: controls.controlsStrings["action.closeToTray"]
        onClicked: backend.hideToTray()
    }
}
