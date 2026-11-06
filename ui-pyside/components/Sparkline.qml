import QtQuick

Item {
    id: root

    property var values: []
    property color color: "#6ea8ff"

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();
            if (!root.values || root.values.length < 2 || width <= 0 || height <= 0) return;
            var pad = 6;
            var minimum = Math.min.apply(null, root.values);
            var maximum = Math.max.apply(null, root.values);
            var span = Math.max(1, maximum - minimum);
            var step = (width - pad * 2) / (root.values.length - 1);
            var points = [];
            for (var i = 0; i < root.values.length; i += 1) {
                points.push({
                    x: pad + i * step,
                    y: pad + (1 - (root.values[i] - minimum) / span) * (height - pad * 2)
                });
            }
            ctx.beginPath();
            ctx.moveTo(points[0].x, points[0].y);
            for (var k = 0; k < points.length - 1; k += 1) {
                var a = points[k];
                var b = points[k + 1];
                var mid = (a.x + b.x) / 2;
                ctx.bezierCurveTo(mid, a.y, mid, b.y, b.x, b.y);
            }
            ctx.lineWidth = 1.75;
            ctx.lineCap = "round";
            ctx.lineJoin = "round";
            ctx.strokeStyle = root.color;
            ctx.stroke();
        }
    }

    onValuesChanged: canvas.requestPaint()
    onColorChanged: canvas.requestPaint()
    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()

    Connections {
        target: backend
        function onThemeChanged() { canvas.requestPaint() }
    }
}
