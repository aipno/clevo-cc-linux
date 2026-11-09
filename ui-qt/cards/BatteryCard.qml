import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

GroupBox {
    id: root
    objectName: "batteryCard"

    property var battery: ({})
    readonly property var s: backend.strings
    readonly property var thresholds: root.battery.thresholds || ({})
    readonly property var nativeControl: root.battery.charge_control || null
    readonly property bool supported: Boolean(root.battery.end_supported
                                               && root.battery.thresholds !== null
                                               && root.battery.thresholds !== undefined
                                               && (!root.battery.start_supported
                                                   || root.thresholds.start !== null
                                                   && root.thresholds.start !== undefined))

    property string startDraft: ""
    property string endDraft: ""
    property bool enabledDraft: true
    property bool editing: false
    property bool pending: false
    property string localError: ""

    title: root.s["battery.title"].replace("{name}", root.battery.name || "?")

    onBatteryChanged: {
        if (root.editing && !root.changed) root.editing = false;
        root.syncFromBattery();
    }
    Component.onCompleted: root.syncFromBattery()

    function syncFromBattery() {
        if (root.editing) return;
        root.startDraft = root.thresholds.start === null || root.thresholds.start === undefined
                          ? "" : String(root.thresholds.start);
        root.endDraft = root.thresholds.end === null || root.thresholds.end === undefined
                        ? "" : String(root.thresholds.end);
        root.enabledDraft = root.thresholds.enabled !== false;
        if (startBox) startBox.value = root.startValue();
        if (endBox) endBox.value = root.endValue();
        if (startSelect) {
            startSelect.currentIndex = root.nativeControl
                    ? (root.nativeControl.start_values || []).indexOf(root.startValue()) : -1;
        }
        if (endSelect) {
            endSelect.currentIndex = root.nativeControl
                    ? (root.nativeControl.end_values || []).indexOf(root.endValue()) : -1;
        }
        if (enabledSwitch) enabledSwitch.checked = root.enabledDraft;
        root.localError = "";
    }

    function startValue() {
        if (!root.battery.start_supported) return -1;
        var value = Number(root.startDraft);
        return root.startDraft === "" || !isFinite(value) ? -1 : Math.round(value);
    }

    function endValue() {
        var value = Number(root.endDraft);
        return root.endDraft === "" || !isFinite(value) ? -1 : Math.round(value);
    }

    function allowed() {
        if (!root.nativeControl) return true;
        var start = root.startValue();
        var end = root.endValue();
        var starts = root.nativeControl.start_values || [];
        var ends = root.nativeControl.end_values || [];
        return start >= 0 && starts.indexOf(start) >= 0 && ends.indexOf(end) >= 0;
    }

    readonly property bool valid: {
        var end = root.endValue();
        if (root.endDraft === "" || end < 1 || end > 100) return false;
        if (!root.battery.start_supported) return true;
        var start = root.startValue();
        return root.startDraft !== "" && start >= 0 && start < end;
    }

    readonly property bool changed: {
        if (root.battery.start_supported && root.startValue() !== root.thresholds.start) return true;
        if (root.endValue() !== root.thresholds.end) return true;
        if (root.nativeControl && root.enabledDraft !== root.thresholds.enabled) return true;
        return false;
    }

    function fieldChanged() {
        root.editing = true;
        root.localError = "";
    }

    function apply() {
        if (!root.supported || !root.valid || !root.allowed() || !root.changed || root.pending) return;
        root.pending = true;
        root.localError = "";
        backend.setChargeThresholds(root.battery.name,
                                    root.battery.start_supported ? root.startValue() : -1,
                                    root.endValue(),
                                    root.nativeControl ? (root.enabledDraft ? 1 : 0) : -1);
    }

    Connections {
        target: backend

        function onOperationFinished(action, ok, detail) {
            if (action !== "thresholds") return;
            root.pending = false;
            if (ok) root.editing = false;
            else root.localError = backend.error;
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        Label {
            Layout.fillWidth: true
            visible: !root.battery.present
            text: root.s["battery.absent"]
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.battery.present

            Label {
                text: root.battery.capacity === null || root.battery.capacity === undefined
                      ? root.s["battery.unknown"] : root.battery.capacity + "%"
                font.bold: true
            }

            Item { Layout.fillWidth: true }

            Label {
                text: {
                    var status = root.battery.status || "Unknown";
                    var key = "battery.status." + status;
                    return root.s[key] !== undefined ? root.s[key] : status;
                }
            }
        }

        ProgressBar {
            Layout.fillWidth: true
            visible: root.battery.present
            from: 0
            to: 100
            value: root.battery.capacity === null || root.battery.capacity === undefined
                   ? 0 : root.battery.capacity
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.battery.present
            spacing: 18

            Label {
                text: root.s["battery.health"].replace(
                          "{value}", root.battery.health_percent === null || root.battery.health_percent === undefined
                                     ? (root.battery.health === "Good" ? root.s["battery.health.good"]
                                                                       : (root.battery.health || root.s["battery.unknown"]))
                                     : Number(root.battery.health_percent).toFixed(1) + "%")
            }

            Label {
                text: root.s["battery.cycles"].replace(
                          "{value}", root.battery.cycle_count === null || root.battery.cycle_count === undefined
                                     ? root.s["battery.unknown"] : root.battery.cycle_count)
            }
        }

        Switch {
            id: enabledSwitch
            visible: root.battery.present && root.nativeControl !== null
            text: root.s["battery.thresholdControl"]
            checked: root.enabledDraft
            enabled: root.supported && !root.pending
            onClicked: {
                root.fieldChanged();
                root.enabledDraft = checked;
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.battery.present

            ComboBox {
                id: startSelect
                visible: root.nativeControl !== null
                Layout.preferredWidth: 140
                enabled: root.supported && root.enabledDraft && !root.pending
                model: root.nativeControl
                       ? (root.nativeControl.start_values || []).map(function(value) { return value + "%"; })
                       : []
                currentIndex: {
                    if (!root.nativeControl) return -1;
                    return (root.nativeControl.start_values || []).indexOf(root.startValue());
                }
                onActivated: function(index) {
                    var values = root.nativeControl ? (root.nativeControl.start_values || []) : [];
                    if (index >= 0 && index < values.length) {
                        root.fieldChanged();
                        root.startDraft = String(values[index]);
                    }
                }
            }

            SpinBox {
                id: startBox
                visible: root.nativeControl === null && root.battery.start_supported
                Layout.preferredWidth: 140
                from: 0
                to: 99
                value: root.startValue()
                editable: true
                enabled: root.supported && !root.pending
                onValueModified: {
                    root.fieldChanged();
                    root.startDraft = String(value);
                }
            }

            ComboBox {
                id: endSelect
                visible: root.nativeControl !== null
                Layout.preferredWidth: 140
                enabled: root.supported && root.enabledDraft && !root.pending
                model: root.nativeControl
                       ? (root.nativeControl.end_values || []).map(function(value) { return value + "%"; })
                       : []
                currentIndex: {
                    if (!root.nativeControl) return -1;
                    return (root.nativeControl.end_values || []).indexOf(root.endValue());
                }
                onActivated: function(index) {
                    var values = root.nativeControl ? (root.nativeControl.end_values || []) : [];
                    if (index >= 0 && index < values.length) {
                        root.fieldChanged();
                        root.endDraft = String(values[index]);
                    }
                }
            }

            SpinBox {
                id: endBox
                visible: root.nativeControl === null && root.battery.end_supported
                Layout.preferredWidth: 140
                from: 1
                to: 100
                value: root.endValue()
                editable: true
                enabled: root.supported && !root.pending
                onValueModified: {
                    root.fieldChanged();
                    root.endDraft = String(value);
                }
            }

            Button {
                text: root.pending ? root.s["curve.saving"] : root.s["battery.save"]
                enabled: root.supported && root.valid && root.allowed() && root.changed
                         && !root.pending && !backend.busy
                onClicked: root.apply()
            }

            Item { Layout.fillWidth: true }
        }

        Label {
            Layout.fillWidth: true
            visible: root.battery.present && !root.supported
            text: root.battery.end_supported ? root.s["battery.unableToRead"]
                                             : root.s["battery.endUnsupported"]
            opacity: 0.7
            wrapMode: Text.WordWrap
        }

        Label {
            Layout.fillWidth: true
            visible: root.battery.present && root.supported && !root.valid
            text: root.s["battery.invalidRange"]
            wrapMode: Text.WordWrap
        }

        Label {
            Layout.fillWidth: true
            visible: root.battery.errors && root.battery.errors.length > 0
            text: root.s["battery.errors"].replace("{errors}", (root.battery.errors || []).join("; "))
            wrapMode: Text.WordWrap
        }

        Label {
            Layout.fillWidth: true
            visible: root.localError !== ""
            text: "⚠ " + root.localError
            wrapMode: Text.WordWrap
        }
    }
}
