import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "pages"
import "components"

ApplicationWindow {
    id: window

    readonly property var s: backend.strings
    readonly property var pageNames: ["overview", "fans", "rgb", "power"]
    readonly property int pageIndex: Math.max(0, pageNames.indexOf(currentPage))

    property string currentPage: "overview"
    property string toastText: ""

    width: 1000
    height: 760
    minimumWidth: 640
    minimumHeight: 480
    visible: true
    title: s["app.title"]

    function statusText() {
        if (backend.busy) return s["status.writing"];
        if (!backend.data.daemonOk) return s["status.offline"];
        return s["status.online"] + " · " + s["freshness." + (backend.data.freshness || "unknown")];
    }

    onCurrentPageChanged: {
        // pageIndex is a binding and may still hold the old value inside this
        // handler, so derive the tab index from the page name directly.
        var index = pageNames.indexOf(currentPage);
        if (index >= 0 && tabs.currentIndex !== index) tabs.currentIndex = index;
        backend.setActivePage(currentPage);
    }

    Component.onCompleted: {
        tabs.currentIndex = pageIndex;
        backend.setActivePage(currentPage);
        if (backend.startHidden) hide();
    }

    onClosing: function(close) {
        if (backend.quitting) return;
        close.accepted = false;
        if (backend.trayAvailable) backend.hideToTray();
        else backend.quitApp();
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
        interval: 3500
        onTriggered: window.toastText = ""
    }

    header: ToolBar {
        RowLayout {
            anchors.fill: parent
            spacing: 8

            TabBar {
                id: tabs
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter

                onCurrentIndexChanged: window.currentPage = window.pageNames[currentIndex]

                TabButton { text: window.s["page.overview"] }
                TabButton { text: window.s["page.fans"] }
                TabButton { text: window.s["page.rgb"] }
                TabButton { text: window.s["page.power"] }
            }

            ToolButton {
                text: "⟳"
                Accessible.name: window.s["action.refresh"]
                ToolTip.visible: hovered
                ToolTip.text: window.s["action.refresh"]
                onClicked: backend.refresh()
            }

            ToolButton {
                text: backend.language === "zh" ? "EN" : "中文"
                Accessible.name: window.s["action.switchLanguage"]
                ToolTip.visible: hovered
                ToolTip.text: window.s["action.switchLanguage"]
                onClicked: backend.language = backend.language === "zh" ? "en" : "zh"
            }

            ToolButton {
                text: "⚙"
                Accessible.name: window.s["sidebar.settings"]
                ToolTip.visible: hovered
                ToolTip.text: window.s["sidebar.settings"]
                onClicked: settingsDialog.open()
            }
        }
    }

    footer: ToolBar {
        RowLayout {
            anchors.fill: parent
            spacing: 8

            Label { text: window.statusText() }

            Label {
                Layout.fillWidth: true
                text: backend.error !== "" ? "⚠ " + backend.error : window.toastText
                elide: Text.ElideRight
            }

            ToolButton {
                visible: backend.error !== ""
                text: "✕"
                Accessible.name: window.s["action.close"]
                ToolTip.visible: hovered
                ToolTip.text: window.s["action.close"]
                onClicked: backend.clearError()
            }
        }
    }

    StackLayout {
        anchors.fill: parent
        anchors.margins: 12
        currentIndex: window.pageIndex

        OverviewPage {
            onNavigateRequested: function(page) { window.currentPage = page; }
        }
        FansPage { }
        RgbPage { }
        PowerPage { }
    }

    SettingsDialog {
        id: settingsDialog
    }
}
