import QtQuick

Item {
    id: root

    property real hue: 196
    signal picked(real hue)
    signal committed(real hue)

    readonly property var th: backend.theme
    readonly property var s: backend.strings

    implicitWidth: 300
    implicitHeight: 300

    function hueAt(px, py) {
        var angle = Math.atan2(py - height / 2, px - width / 2) * 180 / Math.PI;
        return (angle + 90 + 360) % 360;
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();
            var cx = width / 2;
            var cy = height / 2;
            var outer = Math.max(20, Math.min(width, height) / 2 - 10);
            var inner = Math.max(12, outer - Math.max(22, outer * 0.17));
            var middle = (outer + inner) / 2;
            var thickness = outer - inner;

            ctx.lineCap = "butt";
            ctx.lineWidth = thickness;
            for (var segment = 0; segment < 180; segment += 1) {
                var from = -Math.PI / 2 + segment / 180 * Math.PI * 2;
                var to = -Math.PI / 2 + (segment + 1.2) / 180 * Math.PI * 2;
                ctx.beginPath();
                ctx.arc(cx, cy, middle, from, to);
                ctx.strokeStyle = "hsl(" + (segment * 2) + ", 100%, 50%)";
                ctx.stroke();
            }

            var markerAngle = -Math.PI / 2 + root.hue / 360 * Math.PI * 2;
            var mx = cx + Math.cos(markerAngle) * middle;
            var my = cy + Math.sin(markerAngle) * middle;
            ctx.beginPath();
            ctx.arc(mx, my, 9, 0, Math.PI * 2);
            ctx.fillStyle = "#ffffff";
            ctx.fill();
            ctx.beginPath();
            ctx.arc(mx, my, 4, 0, Math.PI * 2);
            ctx.fillStyle = "hsl(" + root.hue + ", 100%, 50%)";
            ctx.fill();
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        onPressed: function(mouse) {
            root.hue = root.hueAt(mouse.x, mouse.y);
            root.picked(root.hue);
        }
        onPositionChanged: function(mouse) {
            if (!pressed) return;
            root.hue = root.hueAt(mouse.x, mouse.y);
            root.picked(root.hue);
        }
        onReleased: root.committed(root.hue)
    }

    Text {
        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height) * 0.42
        text: root.s["led.colorBacklight"]
        color: root.th.textSecondary
        font.pixelSize: 13
        font.letterSpacing: 0.4
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
    }

    onHueChanged: canvas.requestPaint()

    Connections {
        target: backend
        function onThemeChanged() { canvas.requestPaint(); }
    }
}
