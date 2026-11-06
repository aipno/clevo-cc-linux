import QtQuick
import QtQuick.Controls
import "../utils.js" as Utils

Item {
    id: root
    objectName: "colorPicker"

    property string value: "#00aaff"
    property var swatches: []
    property bool expanded: false
    property string currentHex: "#00aaff"
    property string hexDraft: "00aaff"
    property real hue: 196
    property real sat: 1
    property real val: 1
    property bool dragging: false
    signal picked(string hex)

    readonly property var pickerTh: backend.theme
    readonly property var pickerStrings: backend.strings

    implicitWidth: root.expanded ? 260 : 38
    implicitHeight: content.implicitHeight

    function syncFromHex(hex) {
        var rgb = Utils.hexToRgb(hex);
        if (!rgb) return;
        var hsv = Utils.rgbToHsv(rgb);
        root.hue = hsv.h;
        root.sat = hsv.s;
        root.val = hsv.v;
        root.currentHex = Utils.rgbToHex(rgb);
        root.hexDraft = root.currentHex.substring(1);
    }

    function updateFromHsv() {
        root.currentHex = Utils.rgbToHex(Utils.hsvToRgb({ h: root.hue, s: root.sat, v: root.val }));
        root.hexDraft = root.currentHex.substring(1);
    }

    function commit() {
        root.picked(root.currentHex);
    }

    onValueChanged: {
        if (!root.dragging) root.syncFromHex(root.value);
    }

    Component.onCompleted: root.syncFromHex(root.value)

    Column {
        id: content
        width: parent.width
        spacing: 6

    Rectangle {
        id: trigger
        width: 38
        height: 30
        x: root.width - width
        radius: 6
        color: root.currentHex
        border.width: 1
        border.color: root.pickerTh.border

        Rectangle {
            anchors.fill: parent
            anchors.margins: 3
            radius: 4
            color: "transparent"
            border.width: 1
            border.color: "#66FFFFFF"
        }

        MouseArea {
            id: triggerMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expanded = !root.expanded
        }

        ToolTip.visible: triggerMouse.containsMouse
        ToolTip.text: root.pickerStrings["rgb.color"]
    }

    Rectangle {
        width: root.width
        height: panel.implicitHeight + 20
        visible: root.expanded
        radius: 8
        color: root.pickerTh.modal
        border.width: 1
        border.color: root.pickerTh.border

        Column {
            id: panel
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 10
            spacing: 8

            Item {
                width: parent.width
                height: 18

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.pickerStrings["rgb.color"]
                    color: root.pickerTh.textSecondary
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: "×"
                    color: closeMouse.containsMouse ? root.pickerTh.textPrimary : root.pickerTh.textFaint
                    font.pixelSize: 16

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        anchors.margins: -6
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.expanded = false
                    }
                }
            }

            Rectangle {
                id: sv
                width: parent.width
                height: 130
                radius: 5
                clip: true

                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#ffffff" }
                    GradientStop {
                        position: 1.0
                        color: Utils.rgbToHex(Utils.hsvToRgb({ h: root.hue, s: 1, v: 1 }))
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: "#00FFFFFF" }
                        GradientStop { position: 1.0; color: "#FF000000" }
                    }
                }

                Rectangle {
                    width: 12
                    height: 12
                    radius: 3
                    x: Utils.clamp(root.sat, 0, 1) * sv.width - width / 2
                    y: (1 - Utils.clamp(root.val, 0, 1)) * sv.height - height / 2
                    color: "transparent"
                    border.width: 2
                    border.color: "#FFFFFF"
                }

                MouseArea {
                    anchors.fill: parent
                    onPressed: function(mouse) {
                        root.dragging = true;
                        updateSv(mouse.x, mouse.y);
                    }
                    onPositionChanged: function(mouse) {
                        if (pressed) updateSv(mouse.x, mouse.y);
                    }
                    onReleased: {
                        root.dragging = false;
                        root.commit();
                    }
                    onCanceled: root.dragging = false

                    function updateSv(x, y) {
                        root.sat = Utils.clamp(x / sv.width, 0, 1);
                        root.val = 1 - Utils.clamp(y / sv.height, 0, 1);
                        root.updateFromHsv();
                    }
                }
            }

            Rectangle {
                id: hueBar
                width: parent.width
                height: 12
                radius: 6
                clip: true

                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#ff0000" }
                    GradientStop { position: 0.167; color: "#ffff00" }
                    GradientStop { position: 0.333; color: "#00ff00" }
                    GradientStop { position: 0.5; color: "#00ffff" }
                    GradientStop { position: 0.667; color: "#0000ff" }
                    GradientStop { position: 0.833; color: "#ff00ff" }
                    GradientStop { position: 1.0; color: "#ff0000" }
                }

                Rectangle {
                    width: 8
                    height: 16
                    radius: 3
                    y: -2
                    x: Utils.clamp(root.hue / 360, 0, 1) * (hueBar.width - width)
                    color: "transparent"
                    border.width: 2
                    border.color: "#FFFFFF"
                }

                MouseArea {
                    anchors.fill: parent
                    onPressed: function(mouse) {
                        root.dragging = true;
                        updateHue(mouse.x);
                    }
                    onPositionChanged: function(mouse) {
                        if (pressed) updateHue(mouse.x);
                    }
                    onReleased: {
                        root.dragging = false;
                        root.commit();
                    }
                    onCanceled: root.dragging = false

                    function updateHue(x) {
                        root.hue = Utils.clamp(x / hueBar.width, 0, 1) * 360;
                        root.updateFromHsv();
                    }
                }
            }

            TextField {
                width: parent.width
                height: 32
                text: root.hexDraft
                color: root.pickerTh.textPrimary
                placeholderText: "RRGGBB"
                placeholderTextColor: root.pickerTh.textFaint
                font.pixelSize: 12
                selectByMouse: true
                leftPadding: 10
                background: Rectangle {
                    radius: 5
                    color: root.pickerTh.hoverSoft
                    border.width: 1
                    border.color: root.pickerTh.border
                }
                onEditingFinished: {
                    var rgb = Utils.hexToRgb(text);
                    if (rgb) {
                        root.syncFromHex(Utils.rgbToHex(rgb));
                        root.commit();
                    } else {
                        root.hexDraft = root.currentHex.substring(1);
                    }
                }
            }

            Flow {
                width: parent.width
                spacing: 6

                Repeater {
                    model: root.swatches

                    delegate: Rectangle {
                        width: 24
                        height: 24
                        radius: 4
                        color: Utils.rgbToHex(modelData)
                        border.width: 1
                        border.color: root.pickerTh.border

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.syncFromHex(Utils.rgbToHex(modelData));
                                root.commit();
                                root.expanded = false;
                            }
                        }
                    }
                }
            }
        }
    }
    }
}
