import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../cards"

Item {
    id: root

    readonly property var s: backend.strings
    readonly property var power: backend.data.power || ({})
    readonly property var batteries: root.power.batteries || []
    property var batteryNames: []
    readonly property string batterySignature: root.batteries.map(function(battery) {
        return battery.name || "";
    }).join("|")
    property var profileList: []
    readonly property string profileSignature: {
        var platform = root.power.platform_profile || ({});
        return (platform.driver || "") + "|" + (platform.choices || []).join(",") + "|" + backend.language;
    }
    readonly property var profileMap: [
        { profile: "low-power", mode: "pwrsaving" },
        { profile: "quiet", mode: "quiet" },
        { profile: "balanced", mode: "entertainment" },
        { profile: "performance", mode: "performance" }
    ]
    readonly property int currentProfileIndex: {
        var current = (root.power.platform_profile || ({})).current;
        for (var i = 0; i < root.profileList.length; i += 1) {
            if (root.profileList[i].profile === current) return i;
        }
        return -1;
    }

    onBatterySignatureChanged: root.refreshBatteryNames()
    onProfileSignatureChanged: root.refreshProfiles()
    Component.onCompleted: {
        root.refreshBatteryNames();
        root.refreshProfiles();
    }

    function refreshBatteryNames() {
        root.batteryNames = root.batteries.map(function(battery) { return battery.name || ""; });
    }

    function refreshProfiles() {
        var platform = root.power.platform_profile || ({});
        var result = [];
        if (platform.driver === "clevo-cc") {
            var choices = platform.choices || [];
            for (var i = 0; i < root.profileMap.length; i += 1) {
                var entry = root.profileMap[i];
                if (choices.indexOf(entry.profile) >= 0) {
                    result.push({
                        profile: entry.profile,
                        mode: entry.mode,
                        label: root.s["power.profile." + entry.profile]
                    });
                }
            }
        }
        root.profileList = result;
    }

    function batteryFor(name) {
        for (var i = 0; i < root.batteries.length; i += 1) {
            if ((root.batteries[i].name || "") === name) return root.batteries[i];
        }
        return ({});
    }

    ScrollView {
        id: scroll
        anchors.fill: parent
        contentWidth: availableWidth
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

        ColumnLayout {
            width: scroll.availableWidth
            spacing: 12

            Item { Layout.preferredHeight: 6 }

            GroupBox {
                title: root.s["power.desktop"]
                Layout.fillWidth: true

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 8

                    Label {
                        text: root.power.ac_online === true
                              ? root.s["power.acOnline"]
                              : root.power.ac_online === false
                                ? root.s["power.onBattery"]
                                : root.s["power.unknownPower"]
                        font.bold: true
                    }

                    RowLayout {
                        visible: root.profileList.length > 0
                        Label { text: root.s["power.profile"] }
                        ComboBox {
                            Layout.preferredWidth: 220
                            enabled: !backend.busy
                            model: root.profileList.map(function(entry) { return entry.label; })
                            currentIndex: root.currentProfileIndex
                            onActivated: function(index) {
                                if (index >= 0 && index < root.profileList.length) {
                                    backend.setPerfMode(root.profileList[index].mode);
                                }
                            }
                        }
                        Item { Layout.fillWidth: true }
                    }

                    Label {
                        Layout.fillWidth: true
                        visible: !root.power.available
                        text: root.s["power.unavailable"]
                        opacity: 0.7
                        wrapMode: Text.WordWrap
                    }

                    Label {
                        Layout.fillWidth: true
                        visible: root.power.available && root.profileList.length === 0
                        text: {
                            var platform = root.power.platform_profile || ({});
                            if (platform.choices && platform.choices.length > 0) return root.s["power.managedByOther"];
                            return root.s["power.noInterface"];
                        }
                        opacity: 0.7
                        wrapMode: Text.WordWrap
                    }

                    Label {
                        Layout.fillWidth: true
                        visible: root.power.errors && root.power.errors.length > 0
                        text: root.s["power.errors"].replace("{errors}", (root.power.errors || []).join("; "))
                        wrapMode: Text.WordWrap
                    }
                }
            }

            Repeater {
                model: root.batteryNames

                delegate: BatteryCard {
                    Layout.fillWidth: true
                    battery: root.batteryFor(modelData)
                }
            }

            Label {
                Layout.fillWidth: true
                visible: !root.power.available
                text: root.s["power.loading"]
                opacity: 0.7
            }

            Label {
                Layout.fillWidth: true
                visible: root.power.available && root.batteries.length === 0
                text: root.s["battery.absent"]
                opacity: 0.7
            }

            Item { Layout.fillHeight: true }
        }
    }
}
