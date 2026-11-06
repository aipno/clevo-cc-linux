import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Rectangle {
    id: sidebar

    property string currentPage: "overview"
    signal navigate(string page)
    signal settingsClicked()

    readonly property var sidebarTh: backend.theme
    readonly property var sidebarStrings: backend.strings
    readonly property var navItems: [
        { id: "overview", label: sidebarStrings["page.overview"], glyph: "▦" },
        { id: "fans", label: sidebarStrings["page.fans"], glyph: "✇" },
        { id: "rgb", label: sidebarStrings["page.rgb"], glyph: "✦" },
        { id: "power", label: sidebarStrings["page.power"], glyph: "⚡" }
    ]

    implicitWidth: 240
    radius: 8
    color: sidebarTh.surface
    border.width: 1
    border.color: sidebarTh.border

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 16

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                width: 36
                height: 36
                radius: 7
                color: backend.logoUrl === "" ? sidebar.sidebarTh.accentSoft : "transparent"
                border.width: 1
                border.color: sidebar.sidebarTh.border
                clip: true

                Image {
                    anchors.fill: parent
                    visible: backend.logoUrl !== ""
                    source: backend.logoUrl
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 72
                    sourceSize.height: 72
                }

                Text {
                    anchors.centerIn: parent
                    visible: backend.logoUrl === ""
                    text: "⚡"
                    color: sidebar.sidebarTh.textPrimary
                    font.pixelSize: 18
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                visible: backend.appearance.brandTitle !== "" || backend.appearance.brandSubtitle !== ""

                Text {
                    Layout.fillWidth: true
                    text: backend.appearance.brandTitle
                    visible: text !== ""
                    color: sidebar.sidebarTh.textPrimary
                    font.pixelSize: 14
                    font.weight: Font.Bold
                    font.letterSpacing: 2.4
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: backend.appearance.brandSubtitle
                    visible: text !== ""
                    color: sidebar.sidebarTh.textFaint
                    font.pixelSize: 10
                    font.letterSpacing: 2.8
                    elide: Text.ElideRight
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                model: sidebar.navItems

                delegate: NavButton {
                    Layout.fillWidth: true
                    glyph: modelData.glyph
                    label: modelData.label
                    selected: sidebar.currentPage === modelData.id
                    onClicked: sidebar.navigate(modelData.id)
                }
            }
        }

        Item { Layout.fillHeight: true }

        NavButton {
            Layout.fillWidth: true
            glyph: "⚙"
            label: sidebar.sidebarStrings["sidebar.settings"]
            onClicked: sidebar.settingsClicked()
        }

        Text {
            Layout.fillWidth: true
            text: sidebar.sidebarStrings["footer.dbus"]
            color: sidebar.sidebarTh.textFaint
            font.pixelSize: 10
            horizontalAlignment: Text.AlignHCenter
        }
    }
}
