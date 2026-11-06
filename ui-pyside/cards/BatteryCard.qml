import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../components"
import "../utils.js" as Utils

GlassCard {
    id: root
    objectName: "batteryCard"

    property var battery: ({})
    readonly property var batteryStrings: backend.strings
    readonly property var batteryTh: backend.theme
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

    title: root.batteryStrings["battery.title"].replace("{name}", root.battery.name || "?")
    icon: "▮"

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
        if (startField) startField.text = root.startDraft;
        if (endField) endField.text = root.endDraft;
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
            if (ok) {
                root.editing = false;
            } else {
                root.localError = backend.error;
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 10

        Text {
            Layout.fillWidth: true
            visible: !root.battery.present
            text: root.batteryStrings["battery.absent"]
            color: root.batteryTh.textSecondary
            font.pixelSize: 12
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.battery.present
            spacing: 12

            Text {
                text: root.battery.capacity === null || root.battery.capacity === undefined
                      ? root.batteryStrings["battery.unknown"] : root.battery.capacity + "%"
                color: root.batteryTh.textPrimary
                font.pixelSize: 28
                font.weight: Font.DemiBold
            }

            Item { Layout.fillWidth: true }

            Text {
                text: {
                    var status = root.battery.status || "Unknown";
                    var key = "battery.status." + status;
                    return root.batteryStrings[key] !== undefined ? root.batteryStrings[key] : status;
                }
                color: root.batteryTh.textSecondary
                font.pixelSize: 12
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 6
            radius: 3
            color: root.batteryTh.hover
            visible: root.battery.present

            Rectangle {
                width: root.battery.capacity === null || root.battery.capacity === undefined
                       ? 0 : Math.min(100, Math.max(0, root.battery.capacity)) / 100 * parent.width
                height: parent.height
                radius: 3
                color: root.batteryTh.success
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.battery.present
            spacing: 18

            Text {
                text: root.batteryStrings["battery.health"].replace(
                          "{value}", root.battery.health_percent === null || root.battery.health_percent === undefined
                                     ? (root.battery.health === "Good" ? root.batteryStrings["battery.health.good"]
                                                                       : (root.battery.health || root.batteryStrings["battery.unknown"]))
                                     : Number(root.battery.health_percent).toFixed(1) + "%")
                color: root.batteryTh.textSecondary
                font.pixelSize: 11
            }

            Text {
                text: root.batteryStrings["battery.cycles"].replace(
                          "{value}", root.battery.cycle_count === null || root.battery.cycle_count === undefined
                                     ? root.batteryStrings["battery.unknown"] : root.battery.cycle_count)
                color: root.batteryTh.textSecondary
                font.pixelSize: 11
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.battery.present && root.nativeControl !== null
            spacing: 10

            ToggleSwitch {
                id: enabledSwitch
                checked: root.enabledDraft
                enabled: root.supported && !root.pending
                onToggled: {
                    root.fieldChanged();
                    root.enabledDraft = checked;
                }
            }

            Text {
                text: root.batteryStrings["battery.thresholdControl"]
                color: root.batteryTh.textSecondary
                font.pixelSize: 12
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.battery.present
            spacing: 10

            SelectField {
                visible: root.nativeControl !== null
                fieldWidth: 160
                enabled: root.supported && root.enabledDraft && !root.pending
                options: root.nativeControl ? (root.nativeControl.start_values || []).map(function(value) { return value + "%"; }) : []
                currentIndex: {
                    if (!root.nativeControl) return -1;
                    var values = root.nativeControl.start_values || [];
                    return values.indexOf(root.startValue());
                }
                onSelected: function(index) {
                    var values = root.nativeControl ? (root.nativeControl.start_values || []) : [];
                    if (index >= 0 && index < values.length) {
                        root.fieldChanged();
                        root.startDraft = String(values[index]);
                    }
                }
            }

            TextField {
                id: startField
                visible: root.nativeControl === null && root.battery.start_supported
                width: 140
                height: 36
                text: root.startDraft
                enabled: root.supported && !root.pending
                placeholderText: root.batteryStrings["battery.startCharge"]
                placeholderTextColor: root.batteryTh.textFaint
                color: root.batteryTh.textPrimary
                font.pixelSize: 12
                leftPadding: 10
                validator: IntValidator { bottom: 0; top: 99 }
                background: Rectangle {
                    radius: 6
                    color: root.batteryTh.hoverSoft
                    border.width: 1
                    border.color: root.batteryTh.border
                }
                onTextEdited: {
                    root.fieldChanged();
                    root.startDraft = text;
                }
            }

            SelectField {
                visible: root.nativeControl !== null
                fieldWidth: 160
                enabled: root.supported && root.enabledDraft && !root.pending
                options: root.nativeControl ? (root.nativeControl.end_values || []).map(function(value) { return value + "%"; }) : []
                currentIndex: {
                    if (!root.nativeControl) return -1;
                    var values = root.nativeControl.end_values || [];
                    return values.indexOf(root.endValue());
                }
                onSelected: function(index) {
                    var values = root.nativeControl ? (root.nativeControl.end_values || []) : [];
                    if (index >= 0 && index < values.length) {
                        root.fieldChanged();
                        root.endDraft = String(values[index]);
                    }
                }
            }

            TextField {
                id: endField
                visible: root.nativeControl === null && root.battery.end_supported
                width: 140
                height: 36
                text: root.endDraft
                enabled: root.supported && !root.pending
                placeholderText: root.batteryStrings["battery.stopCharge"]
                placeholderTextColor: root.batteryTh.textFaint
                color: root.batteryTh.textPrimary
                font.pixelSize: 12
                leftPadding: 10
                validator: IntValidator { bottom: 1; top: 100 }
                background: Rectangle {
                    radius: 6
                    color: root.batteryTh.hoverSoft
                    border.width: 1
                    border.color: root.batteryTh.border
                }
                onTextEdited: {
                    root.fieldChanged();
                    root.endDraft = text;
                }
            }

            ModeButton {
                implicitWidth: 84
                implicitHeight: 36
                label: root.pending ? root.batteryStrings["curve.saving"] : root.batteryStrings["battery.save"]
                enabled: root.supported && root.valid && root.allowed() && root.changed
                         && !root.pending && !backend.busy
                onClicked: root.apply()
            }
        }

        Text {
            Layout.fillWidth: true
            visible: root.battery.present && !root.supported
            text: root.battery.end_supported ? root.batteryStrings["battery.unableToRead"]
                                             : root.batteryStrings["battery.endUnsupported"]
            color: root.batteryTh.textFaint
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }

        Text {
            Layout.fillWidth: true
            visible: root.battery.present && root.supported && !root.valid
            text: root.batteryStrings["battery.invalidRange"]
            color: root.batteryTh.warning
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }

        Text {
            Layout.fillWidth: true
            visible: root.battery.errors && root.battery.errors.length > 0
            text: root.batteryStrings["battery.errors"].replace("{errors}", (root.battery.errors || []).join("; "))
            color: root.batteryTh.warning
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }

        Text {
            Layout.fillWidth: true
            visible: root.localError !== ""
            text: root.localError
            color: root.batteryTh.danger
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }
    }
}
