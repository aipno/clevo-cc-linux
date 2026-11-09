import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../utils.js" as Utils

Item {
    id: root

    readonly property var s: backend.strings
    readonly property var curve: backend.data.curve
    readonly property var factoryCurve: backend.data.factoryCurve
    readonly property bool writable: backend.data.curveWritable
    readonly property var cpuTemp: backend.data.cpuTemp
    readonly property var gpuTemp: backend.data.gpuTemp

    property var draftCpu: []
    property var draftGpu1: []
    property var adoptedCpu: []
    property var adoptedGpu1: []
    property var range: Utils.tempRangeOf([
        curve && curve.cpu ? curve.cpu : [],
        curve && curve.gpu1 ? curve.gpu1 : []
    ])
    property int dragChannel: -1
    property int dragIndex: -1
    property bool pending: false
    property string pendingChannels: ""
    property string errorText: ""
    property string noticeText: ""

    readonly property bool dirty: root.curve && root.curve.cpu
                                        ? (!Utils.samePoints(root.draftCpu, root.curve.cpu)
                                           || !Utils.samePoints(root.draftGpu1, root.curve.gpu1))
                                        : false

    onCurveChanged: root.adoptCurve()
    Component.onCompleted: root.adoptCurve()
    onDraftCpuChanged: canvas.requestPaint()
    onDraftGpu1Changed: canvas.requestPaint()
    onRangeChanged: canvas.requestPaint()

    function adoptCurve() {
        if (!root.curve || !root.curve.cpu || !root.curve.gpu1) return;
        var cpu = Utils.copyPoints(root.curve.cpu);
        var gpu = Utils.copyPoints(root.curve.gpu1);
        if (!Utils.samePoints(cpu, root.adoptedCpu) && Utils.samePoints(root.draftCpu, root.adoptedCpu)) {
            root.draftCpu = cpu;
            root.adoptedCpu = Utils.copyPoints(cpu);
        }
        if (!Utils.samePoints(gpu, root.adoptedGpu1) && Utils.samePoints(root.draftGpu1, root.adoptedGpu1)) {
            root.draftGpu1 = gpu;
            root.adoptedGpu1 = Utils.copyPoints(gpu);
        }
    }

    function plotPad() {
        return 0.04 * Math.min(chartBox.width, chartBox.height);
    }

    function xForTemp(temp) {
        var pad = root.plotPad();
        var width = Math.max(1, chartBox.width - pad * 2);
        var span = Math.max(1, root.range.hi - root.range.lo);
        return pad + ((temp - root.range.lo) / span) * width;
    }

    function yForDuty(duty) {
        var pad = root.plotPad();
        var height = Math.max(1, chartBox.height - pad * 2);
        return pad + (1 - duty / 100) * height;
    }

    function tempAt(x) {
        var pad = root.plotPad();
        var width = Math.max(1, chartBox.width - pad * 2);
        var span = Math.max(1, root.range.hi - root.range.lo);
        return root.range.lo + Utils.clamp((x - pad) / width, 0, 1) * span;
    }

    function dutyAt(y) {
        var pad = root.plotPad();
        var height = Math.max(1, chartBox.height - pad * 2);
        return Utils.clamp((1 - (y - pad) / height) * 100, 0, 100);
    }

    function hitTest(x, y) {
        var points = [root.draftCpu, root.draftGpu1];
        var best = null;
        var bestDistance = 16;
        for (var channel = 0; channel < 2; channel += 1) {
            for (var index = 1; index <= 2; index += 1) {
                if (!points[channel] || !points[channel][index]) continue;
                var dx = root.xForTemp(points[channel][index][0]) - x;
                var dy = root.yForDuty(points[channel][index][1]) - y;
                var distance = Math.sqrt(dx * dx + dy * dy);
                if (distance <= bestDistance) {
                    bestDistance = distance;
                    best = { channel: channel, index: index };
                }
            }
        }
        return best;
    }

    function dragTo(x, y) {
        if (root.dragChannel < 0) return;
        var temp = root.tempAt(x);
        var duty = root.dutyAt(y);
        if (root.dragChannel === 0) {
            root.draftCpu = Utils.movePoint(root.draftCpu, root.dragIndex, temp, duty);
        } else {
            root.draftGpu1 = Utils.movePoint(root.draftGpu1, root.dragIndex, temp, duty);
        }
        canvas.requestPaint();
    }

    function readoutPoint(channel, index) {
        var points = channel === 0 ? root.draftCpu : root.draftGpu1;
        return points && points[index] ? points[index] : null;
    }

    function readoutTemp(channel) {
        if (root.dragChannel === channel && root.dragIndex >= 0) {
            var held = root.readoutPoint(channel, root.dragIndex);
            if (held) return held[0];
        }
        return channel === 0 ? root.cpuTemp : root.gpuTemp;
    }

    function readoutDuty(channel) {
        var points = channel === 0 ? root.draftCpu : root.draftGpu1;
        if (root.dragChannel === channel && root.dragIndex >= 0) {
            var held = root.readoutPoint(channel, root.dragIndex);
            if (held) return held[1];
        }
        var temp = root.readoutTemp(channel);
        return temp === null || temp === undefined ? -1 : Utils.dutyAtTemp(temp, points);
    }

    function apply() {
        if (!root.dirty || root.pending) return;
        root.pending = true;
        root.errorText = "";
        root.noticeText = "";
        var cpuDirty = !Utils.samePoints(root.draftCpu, root.curve.cpu);
        var gpuDirty = !Utils.samePoints(root.draftGpu1, root.curve.gpu1);
        root.pendingChannels = cpuDirty && gpuDirty ? "both" : cpuDirty ? "cpu" : "gpu";
        backend.setFanCurve(root.draftCpu, root.draftGpu1);
    }

    function restoreSaved() {
        if (!root.curve) return;
        root.draftCpu = Utils.copyPoints(root.curve.cpu);
        root.draftGpu1 = Utils.copyPoints(root.curve.gpu1);
        root.adoptedCpu = Utils.copyPoints(root.curve.cpu);
        root.adoptedGpu1 = Utils.copyPoints(root.curve.gpu1);
        root.errorText = "";
        root.noticeText = "";
    }

    function restoreDefault() {
        if (!root.factoryCurve || !root.factoryCurve.cpu) {
            root.errorText = root.s["curve.factoryUnknown"];
            root.noticeText = "";
            return;
        }
        root.draftCpu = Utils.copyPoints(root.factoryCurve.cpu);
        root.draftGpu1 = Utils.copyPoints(root.factoryCurve.gpu1);
        root.errorText = "";
        root.noticeText = root.s["curve.loadedFactory"];
    }

    SystemPalette {
        id: sys
        onPaletteChanged: canvas.requestPaint()
    }

    readonly property color cpuColor: sys.highlight
    readonly property color gpuColor: Qt.hsva((sys.highlight.hsvHue + 0.45) % 1, 0.7,
                                              Math.max(0.75, sys.highlight.hsvValue))
    readonly property color faintColor: sys.placeholderText
    readonly property color chartBackground: sys.base
    readonly property color chartBorder: sys.mid
    readonly property color gridColor: sys.mid
    readonly property color handleBorder: sys.highlightedText

    Connections {
        target: backend

        function onOperationFinished(action, ok, detail) {
            if (action !== "curve") return;
            root.pending = false;
            if (ok) {
                root.adoptedCpu = Utils.copyPoints(root.draftCpu);
                root.adoptedGpu1 = Utils.copyPoints(root.draftGpu1);
                if (root.pendingChannels === "cpu") root.noticeText = root.s["curve.savedCpu"];
                else if (root.pendingChannels === "gpu") root.noticeText = root.s["curve.savedGpu"];
                else root.noticeText = root.s["curve.savedBoth"];
                root.errorText = "";
            } else {
                root.errorText = backend.error;
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 32

            ColumnLayout {
                spacing: 2

                Label { text: root.s["curve.cpuFan"]; opacity: 0.7 }

                RowLayout {
                    spacing: 8

                    Label {
                        text: root.readoutTemp(0) === null || root.readoutTemp(0) === undefined
                              ? "—" : root.readoutTemp(0) + "°C"
                        font.bold: true
                    }

                    Label {
                        text: root.readoutDuty(0) < 0 ? "—" : root.readoutDuty(0) + "%"
                        color: root.cpuColor
                        font.bold: true
                    }
                }
            }

            ColumnLayout {
                spacing: 2

                Label { text: root.s["curve.gpuFan"]; opacity: 0.7 }

                RowLayout {
                    spacing: 8

                    Label {
                        text: root.readoutTemp(1) === null || root.readoutTemp(1) === undefined
                              ? "—" : root.readoutTemp(1) + "°C"
                        font.bold: true
                    }

                    Label {
                        text: root.readoutDuty(1) < 0 ? "—" : root.readoutDuty(1) + "%"
                        color: root.gpuColor
                        font.bold: true
                    }
                }
            }

            Item { Layout.fillWidth: true }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            Item {
                Layout.preferredWidth: 34
                Layout.fillHeight: true

                Repeater {
                    model: [100, 75, 50, 25, 0]

                    delegate: Label {
                        x: 0
                        y: {
                            var pad = 0.04 * Math.min(chartBox.width, chartBox.height);
                            return pad + (1 - modelData / 100) * (chartBox.height - pad * 2) - height / 2;
                        }
                        width: 32
                        text: modelData + "%"
                        color: root.faintColor
                        font.pointSize: Qt.application.font.pointSize - 1
                        horizontalAlignment: Text.AlignRight
                    }
                }
            }

            Rectangle {
                id: chartBox
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 150
                color: root.chartBackground
                border.width: 1
                border.color: root.chartBorder

                Canvas {
                    id: canvas
                    anchors.fill: parent
                    antialiasing: true

                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.reset();
                        if (!root.draftCpu || root.draftCpu.length < 2) return;
                        var pad = 0.04 * Math.min(width, height);
                        var innerW = Math.max(1, width - pad * 2);
                        var innerH = Math.max(1, height - pad * 2);
                        var span = Math.max(1, root.range.hi - root.range.lo);

                        function px(temp) {
                            return pad + ((temp - root.range.lo) / span) * innerW;
                        }
                        function py(duty) {
                            return pad + (1 - duty / 100) * innerH;
                        }
                        function drawLine(points, color, active) {
                            if (!points || points.length < 2) return;
                            ctx.beginPath();
                            ctx.moveTo(px(points[0][0]), py(points[0][1]));
                            for (var i = 0; i < points.length - 1; i += 1) {
                                var a = points[i];
                                var b = points[i + 1];
                                var ax = px(a[0]);
                                var ay = py(a[1]);
                                var bx = px(b[0]);
                                var by = py(b[1]);
                                var middle = (ax + bx) / 2;
                                ctx.bezierCurveTo(middle, ay, middle, by, bx, by);
                            }
                            ctx.lineWidth = active ? 2.25 : 1.75;
                            ctx.lineCap = "round";
                            ctx.lineJoin = "round";
                            ctx.strokeStyle = color;
                            ctx.stroke();
                        }

                        ctx.setLineDash([2, 3]);
                        ctx.lineWidth = 1;
                        ctx.strokeStyle = root.gridColor;
                        [25, 50, 75].forEach(function(duty) {
                            ctx.beginPath();
                            ctx.moveTo(pad, py(duty));
                            ctx.lineTo(width - pad, py(duty));
                            ctx.stroke();
                        });
                        ctx.setLineDash([]);

                        drawLine(root.draftCpu, root.cpuColor, root.dragChannel === 0);
                        drawLine(root.draftGpu1, root.gpuColor, root.dragChannel === 1);

                        function drawHandles(points, color, channel) {
                            if (!points) return;
                            for (var i = 1; i <= 2; i += 1) {
                                if (!points[i]) continue;
                                var size = root.dragChannel === channel && root.dragIndex === i ? 15 : 13;
                                var hx = px(points[i][0]) - size / 2;
                                var hy = py(points[i][1]) - size / 2;
                                ctx.fillStyle = color;
                                ctx.fillRect(hx, hy, size, size);
                                ctx.lineWidth = 2;
                                ctx.strokeStyle = root.handleBorder;
                                ctx.strokeRect(hx, hy, size, size);
                            }
                        }

                        drawHandles(root.draftCpu, root.cpuColor, 0);
                        drawHandles(root.draftGpu1, root.gpuColor, 1);
                    }

                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: root.writable ? (root.dragChannel >= 0 ? Qt.ClosedHandCursor : Qt.CrossCursor)
                                               : Qt.ArrowCursor

                    onPressed: function(mouse) {
                        if (!root.writable) return;
                        var hit = root.hitTest(mouse.x, mouse.y);
                        if (hit) {
                            root.dragChannel = hit.channel;
                            root.dragIndex = hit.index;
                            mouse.accepted = true;
                        }
                    }
                    onPositionChanged: function(mouse) {
                        if (root.dragChannel >= 0 && pressed) root.dragTo(mouse.x, mouse.y);
                    }
                    onReleased: {
                        root.dragChannel = -1;
                        root.dragIndex = -1;
                        canvas.requestPaint();
                    }
                    onCanceled: {
                        root.dragChannel = -1;
                        root.dragIndex = -1;
                        canvas.requestPaint();
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Item { Layout.preferredWidth: 34 }

            Item {
                Layout.fillWidth: true
                height: 16

                Repeater {
                    model: 5

                    delegate: Label {
                        x: {
                            var pad = 0.04 * Math.min(chartBox.width, chartBox.height);
                            var span = Math.max(1, root.range.hi - root.range.lo);
                            var innerW = Math.max(1, chartBox.width - pad * 2);
                            return pad + (index / 4) * innerW - width / 2;
                        }
                        text: Math.round(root.range.lo + (index / 4) * (root.range.hi - root.range.lo)) + "°C"
                        color: root.faintColor
                        font.pointSize: Qt.application.font.pointSize - 1
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Button {
                text: root.pending ? root.s["curve.saving"] : root.s["curve.save"]
                enabled: root.dirty && !root.pending && root.writable
                onClicked: root.apply()
            }

            Button {
                text: root.s["curve.restoreSaved"]
                enabled: root.dirty && !root.pending && root.writable
                onClicked: root.restoreSaved()
            }

            Button {
                text: root.s["curve.restoreDefault"]
                enabled: !root.pending && root.writable
                onClicked: root.restoreDefault()
            }

            Label {
                visible: root.dirty
                text: root.s["curve.notApplied"]
                opacity: 0.7
            }

            Item { Layout.fillWidth: true }

            Label {
                text: root.s["curve.dragHint"]
                opacity: 0.7
            }
        }

        Label {
            Layout.fillWidth: true
            visible: root.errorText !== ""
            text: "⚠ " + root.errorText
            wrapMode: Text.WordWrap
        }

        Label {
            Layout.fillWidth: true
            visible: root.noticeText !== ""
            text: root.noticeText
            opacity: 0.7
            wrapMode: Text.WordWrap
        }
    }
}
