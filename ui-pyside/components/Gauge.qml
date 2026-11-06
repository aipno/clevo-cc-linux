import QtQuick

Item {
    id: root

    property int value: 0
    property string label: ""
    property color color: "#6ea8ff"
    property real scaleMax: 100
    property string suffix: "%"
    property int valuePixelSize: 24

    implicitWidth: 132
    implicitHeight: 132

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: root.controlTh.hoverSoft
        border.width: 1
        border.color: root.controlTh.border
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();
            var center = width / 2;
            var radius = Math.max(1, (Math.min(width, height) - 10) / 2);
            var fraction = root.scaleMax > 0
                           ? Math.max(0, Math.min(1, root.value / root.scaleMax))
                           : 0;
            ctx.lineWidth = 5;
            ctx.lineCap = "round";
            ctx.beginPath();
            ctx.arc(center, center, radius, 0, Math.PI * 2);
            ctx.strokeStyle = root.controlTh.border;
            ctx.stroke();
            if (fraction > 0) {
                ctx.beginPath();
                ctx.arc(center, center, radius, -Math.PI / 2, -Math.PI / 2 + fraction * Math.PI * 2);
                ctx.strokeStyle = root.color;
                ctx.stroke();
            }
        }
    }

    readonly property var controlTh: backend.theme

    Row {
        id: valueRow
        anchors.centerIn: parent
        spacing: root.suffix === "%" ? 1 : 6

        Text {
            id: valueText
            text: Math.round(root.value)
            color: root.controlTh.textPrimary
            font.pixelSize: root.valuePixelSize
            font.weight: Font.DemiBold
        }

        Text {
            anchors.baseline: valueText.baseline
            text: root.suffix
            color: root.controlTh.textSecondary
            font.pixelSize: 13
        }
    }

    Text {
        visible: root.label !== ""
        anchors.top: parent.bottom
        anchors.topMargin: 6
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.label
        color: root.controlTh.textSecondary
        font.pixelSize: 11
        font.letterSpacing: 0.8
        font.capitalization: Font.AllUppercase
    }

    onValueChanged: canvas.requestPaint()
    onScaleMaxChanged: canvas.requestPaint()
    onColorChanged: canvas.requestPaint()

    Connections {
        target: backend
        function onThemeChanged() { canvas.requestPaint() }
    }
}
