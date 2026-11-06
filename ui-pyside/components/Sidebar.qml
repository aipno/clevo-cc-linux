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
    radius: 4
    color: sidebarTh.surface
    border.width: 1
    border.color: sidebarTh.border

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 16

        Text {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            text: sidebar.sidebarStrings["app.title"]
            color: sidebar.sidebarTh.textPrimary
            font.pixelSize: 15
            font.weight: Font.DemiBold
            elide: Text.ElideRight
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
