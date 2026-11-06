import QtQuick
import QtQuick.Layouts
import "../components"

GlassCard {
    id: root

    title: backend.strings["rgb.effects"]
    icon: "✦"

    property var state: backend.data.keyboard || ({})
    readonly property var keyboardStrings: backend.strings
    readonly property var keyboardTh: backend.theme
    readonly property bool writable: Boolean(root.state.available && root.state.writable)
    readonly property bool busy: backend.busy
    property var modeList: ["off", "static"]
    readonly property string modeSignature: (root.state.modes && root.state.modes.length
                                              ? root.state.modes : ["off", "static"]).join(",")

    onModeSignatureChanged: root.refreshModes()
    Component.onCompleted: root.refreshModes()

    function refreshModes() {
        var available = root.state.modes && root.state.modes.length ? root.state.modes : ["off", "static"];
        var order = ["off", "static"];
        root.modeList = available.slice().sort(function(left, right) {
            var a = order.indexOf(left);
            var b = order.indexOf(right);
            if (a < 0) a = order.length;
            if (b < 0) b = order.length;
            return a - b;
        });
    }

    function supportedModes() {
        return root.modeList;
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 12

        GridLayout {
            Layout.fillWidth: true
            columns: 3
            columnSpacing: 8
            rowSpacing: 8

            Repeater {
                model: root.modeList

                delegate: Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 58
                    radius: 8
                    color: root.state.mode === modelData ? root.keyboardTh.accentStrong
                                                         : (modeMouse.containsMouse ? root.keyboardTh.hover
                                                                                    : root.keyboardTh.hoverSoft)
                    border.width: root.state.mode === modelData ? 2 : 1
                    border.color: root.state.mode === modelData ? root.keyboardTh.accent : root.keyboardTh.border
                    opacity: root.writable && !root.busy ? 1 : 0.4

                    Column {
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: root.keyboardStrings["rgb.mode." + modelData] !== undefined
                                  ? root.keyboardStrings["rgb.mode." + modelData] : modelData
                            color: root.state.mode === modelData ? "#ffffff" : root.keyboardTh.textSecondary
                            font.pixelSize: 12
                            font.weight: root.state.mode === modelData ? Font.DemiBold : Font.Medium
                        }

                        Text {
                            text: root.keyboardStrings["rgb.modeSubtitle." + modelData] !== undefined
                                  ? root.keyboardStrings["rgb.modeSubtitle." + modelData] : ""
                            color: root.keyboardTh.textFaint
                            font.pixelSize: 9
                        }
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 9
                        anchors.top: parent.top
                        anchors.topMargin: 8
                        text: root.state.mode === modelData ? "✓" : "●"
                        color: root.state.mode === modelData ? "#ffffff"
                                                             : (modelData === "off" ? "#64748b" : "#22d3ee")
                        font.pixelSize: modelData === "off" ? 11 : 9
                    }

                    MouseArea {
                        id: modeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: root.writable && !root.busy
                        cursorShape: Qt.PointingHandCursor
                        onClicked: backend.setKeyboardMode(modelData)
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            visible: Boolean(root.state.backend)
            text: root.keyboardStrings["rgb.backend." + root.state.backend] !== undefined
                  ? root.keyboardStrings["rgb.backend." + root.state.backend] : root.state.backend
            color: root.keyboardTh.textFaint
            font.pixelSize: 11
        }
    }
}
