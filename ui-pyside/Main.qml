import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import "components"
import "pages"

ApplicationWindow {
    id: window

    readonly property var s: backend.strings
    readonly property var th: backend.theme
    readonly property var ap: backend.appearance

    property string currentPage: "overview"
    property bool settingsOpen: false
    property string toastText: ""
    property bool fullscreen: visibility === Window.FullScreen

    readonly property int designWidth: 1600
    readonly property int designHeight: window.th.designHeight
    readonly property real fitScale: Math.min(width / designWidth, height / designHeight, 4)
    readonly property int pageIndex: currentPage === "overview" ? 0
                                     : currentPage === "fans" ? 1
                                     : currentPage === "rgb" ? 2 : 3

    width: 1600
    height: 900
    minimumWidth: 568
    minimumHeight: 320
    visible: true
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "#05070b"
    title: window.s["app.title"]

    onCurrentPageChanged: enterAnimation.restart()

    Component.onCompleted: {
        if (backend.startHidden) window.hide();
        enterAnimation.restart();
    }

    onClosing: function(close) {
        if (backend.quitting) return;
        close.accepted = false;
        if (backend.trayAvailable) backend.hideToTray();
        else backend.quitApp();
    }

    Shortcut {
        sequence: "Escape"
        enabled: window.settingsOpen
        onActivated: window.settingsOpen = false
    }

    Connections {
        target: backend
        function onNotified(message) {
            window.toastText = message;
            toastTimer.restart();
        }
    }

    Timer {
        id: toastTimer
        interval: 3200
        onTriggered: window.toastText = ""
    }

    Item {
        anchors.fill: parent
        clip: true

        Item {
            id: surface
            width: window.designWidth
            height: window.designHeight
            x: Math.round((parent.width - width * window.fitScale) / 2)
            y: Math.round((parent.height - height * window.fitScale) / 2)

            transform: Scale {
                origin.x: 0
                origin.y: 0
                xScale: window.fitScale
                yScale: window.fitScale
            }

            Rectangle {
                anchors.fill: parent
                color: window.th.dark ? "#05070b" : "#e9ebee"
            }

            Image {
                anchors.fill: parent
                source: backend.wallpaperUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
            }

            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop {
                        position: 0.0
                        color: window.th.dark ? "#66000000" : "#44FFFFFF"
                    }
                    GradientStop {
                        position: 0.5
                        color: window.th.dark ? "#33000000" : "#22FFFFFF"
                    }
                    GradientStop {
                        position: 1.0
                        color: window.th.dark ? "#88000000" : "#55FFFFFF"
                    }
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 16

                Sidebar {
                    Layout.preferredWidth: 240
                    Layout.minimumWidth: 210
                    Layout.maximumWidth: 240
                    Layout.fillHeight: true
                    currentPage: window.currentPage
                    onNavigate: function(page) { window.currentPage = page; }
                    onSettingsClicked: window.settingsOpen = true
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 16

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 64
                        radius: 8
                        color: window.th.surface
                        border.width: 1
                        border.color: window.th.border

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton
                            onPressed: window.startSystemMove()
                            onDoubleClicked: {
                                if (window.visibility === Window.Maximized) window.showNormal();
                                else window.showMaximized();
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 12
                            spacing: 10

                            Text {
                                Layout.fillWidth: true
                                text: window.s["page." + window.currentPage]
                                color: window.th.textPrimary
                                font.pixelSize: 16
                                font.weight: Font.DemiBold
                            }

                            RowLayout {
                                spacing: 7

                                Rectangle {
                                    width: 8
                                    height: 8
                                    radius: 4
                                    color: backend.busy ? window.th.warning
                                                        : backend.data.daemonOk ? window.th.success
                                                                                : window.th.danger
                                }

                                Text {
                                    text: backend.busy ? window.s["status.writing"]
                                                       : backend.data.daemonOk ? window.s["status.online"]
                                                                               : window.s["status.offline"]
                                    color: backend.busy ? window.th.warning
                                                        : backend.data.daemonOk ? window.th.success
                                                                                : window.th.danger
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                    font.letterSpacing: 0.6
                                }

                                Rectangle {
                                    implicitWidth: freshnessText.implicitWidth + 12
                                    implicitHeight: 20
                                    radius: 5
                                    visible: backend.data.daemonOk
                                    color: backend.data.freshness === "fresh" ? window.th.successSoft
                                         : backend.data.freshness === "stale" ? window.th.warningSoft
                                                                              : window.th.hoverSoft
                                    border.width: 1
                                    border.color: window.th.border

                                    Text {
                                        id: freshnessText
                                        anchors.centerIn: parent
                                        text: window.s["freshness." + (backend.data.freshness || "unknown")]
                                        color: backend.data.freshness === "fresh" ? window.th.success
                                             : backend.data.freshness === "stale" ? window.th.warning
                                                                                  : window.th.textFaint
                                        font.pixelSize: 9
                                    }
                                }
                            }

                            ModeButton {
                                implicitWidth: backend.language === "zh" ? 54 : 66
                                implicitHeight: 32
                                label: backend.language === "zh" ? "EN" : "中文"
                                onClicked: backend.language = backend.language === "zh" ? "en" : "zh"
                            }

                            IconButton {
                                glyph: "⟳"
                                tooltip: window.s["action.refresh"]
                                onClicked: backend.refresh()
                            }

                            WindowControls {
                                fullscreen: window.fullscreen
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 38
                        visible: backend.error !== ""
                        radius: 6
                        color: window.th.dangerSoft
                        border.width: 1
                        border.color: window.th.danger

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 4
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                text: backend.error
                                color: window.th.danger
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }

                            IconButton {
                                width: 26
                                height: 26
                                glyph: "✕"
                                tooltip: window.s["action.close"]
                                onClicked: backend.clearError()
                            }
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true

                        Item {
                            id: pageMotion
                            anchors.fill: parent

                            StackLayout {
                                anchors.fill: parent
                                currentIndex: window.pageIndex

                                OverviewPage { }
                                FansPage { }
                                RgbPage { }
                                PowerPage { }
                            }
                        }
                    }
                }
            }

            SettingsDialog {
                anchors.fill: parent
                opened: window.settingsOpen
                onClosed: window.settingsOpen = false
            }

            Rectangle {
                id: toast
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 24
                width: Math.min(560, toastLabel.implicitWidth + 44)
                height: 40
                radius: 8
                visible: window.toastText !== ""
                color: window.th.tooltip
                border.width: 1
                border.color: window.th.border
                z: 300

                Text {
                    id: toastLabel
                    anchors.centerIn: parent
                    width: Math.min(520, implicitWidth)
                    text: window.toastText
                    color: window.th.textPrimary
                    font.pixelSize: 12
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }
    }

    SequentialAnimation {
        id: enterAnimation

        ParallelAnimation {
            NumberAnimation {
                target: pageMotion
                property: "opacity"
                from: 0
                to: 1
                duration: window.th.motionDuration
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: pageMotion
                property: "y"
                from: 10
                to: 0
                duration: window.th.motionDuration
                easing.type: Easing.OutCubic
            }
        }
    }

    MouseArea {
        width: parent.width
        height: 6
        anchors.top: parent.top
        enabled: !window.fullscreen
        cursorShape: Qt.SizeVerCursor
        onPressed: window.startSystemResize(Qt.TopEdge)
    }

    MouseArea {
        width: parent.width
        height: 6
        anchors.bottom: parent.bottom
        enabled: !window.fullscreen
        cursorShape: Qt.SizeVerCursor
        onPressed: window.startSystemResize(Qt.BottomEdge)
    }

    MouseArea {
        width: 6
        height: parent.height
        anchors.left: parent.left
        enabled: !window.fullscreen
        cursorShape: Qt.SizeHorCursor
        onPressed: window.startSystemResize(Qt.LeftEdge)
    }

    MouseArea {
        width: 6
        height: parent.height
        anchors.right: parent.right
        enabled: !window.fullscreen
        cursorShape: Qt.SizeHorCursor
        onPressed: window.startSystemResize(Qt.RightEdge)
    }

    MouseArea {
        width: 12
        height: 12
        anchors.left: parent.left
        anchors.top: parent.top
        enabled: !window.fullscreen
        cursorShape: Qt.SizeFDiagCursor
        onPressed: window.startSystemResize(Qt.LeftEdge | Qt.TopEdge)
    }

    MouseArea {
        width: 12
        height: 12
        anchors.right: parent.right
        anchors.top: parent.top
        enabled: !window.fullscreen
        cursorShape: Qt.SizeBDiagCursor
        onPressed: window.startSystemResize(Qt.RightEdge | Qt.TopEdge)
    }

    MouseArea {
        width: 12
        height: 12
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        enabled: !window.fullscreen
        cursorShape: Qt.SizeBDiagCursor
        onPressed: window.startSystemResize(Qt.LeftEdge | Qt.BottomEdge)
    }

    MouseArea {
        width: 12
        height: 12
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        enabled: !window.fullscreen
        cursorShape: Qt.SizeFDiagCursor
        onPressed: window.startSystemResize(Qt.RightEdge | Qt.BottomEdge)
    }
}
