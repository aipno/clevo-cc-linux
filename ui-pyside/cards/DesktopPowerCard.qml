import QtQuick
import QtQuick.Layouts
import "../components"

GlassCard {
    id: root

    title: backend.strings["power.desktop"]
    icon: "⚡"

    readonly property var power: backend.data.power || ({})
    readonly property string powerError: backend.data.powerError || ""
    readonly property var powerStrings: backend.strings
    readonly property var powerTh: backend.theme
    readonly property var profileMap: [
        { profile: "low-power", mode: "pwrsaving" },
        { profile: "quiet", mode: "quiet" },
        { profile: "balanced", mode: "entertainment" },
        { profile: "performance", mode: "performance" }
    ]
    property var profileList: []
    readonly property string profileSignature: {
        var platform = root.power.platform_profile || ({});
        return (platform.driver || "") + "|" + (platform.choices || []).join(",") + "|" + backend.language;
    }
    readonly property int currentIndex: {
        var current = (root.power.platform_profile || ({})).current;
        for (var i = 0; i < root.profileList.length; i += 1) {
            if (root.profileList[i].profile === current) return i;
        }
        return -1;
    }

    onProfileSignatureChanged: root.refreshProfiles()
    Component.onCompleted: root.refreshProfiles()

    function refreshProfiles() {
        var result = [];
        var platform = root.power.platform_profile || ({});
        if (platform.driver === "clevo-cc") {
            var choices = platform.choices || [];
            for (var i = 0; i < root.profileMap.length; i += 1) {
                var entry = root.profileMap[i];
                if (choices.indexOf(entry.profile) >= 0) {
                    result.push({
                        profile: entry.profile,
                        mode: entry.mode,
                        label: root.powerStrings["power.profile." + entry.profile]
                    });
                }
            }
        }
        root.profileList = result;
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                implicitWidth: 102
                implicitHeight: 30
                radius: 6
                color: root.powerTh.hoverSoft
                border.width: 1
                border.color: root.powerTh.border

                Text {
                    anchors.centerIn: parent
                    text: root.power.ac_online === true
                          ? root.powerStrings["power.acOnline"]
                          : root.power.ac_online === false
                            ? root.powerStrings["power.onBattery"]
                            : root.powerStrings["power.unknownPower"]
                    color: root.power.ac_online === true ? root.powerTh.success : root.powerTh.textSecondary
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }
            }

            Item { Layout.fillWidth: true }

            IconButton {
                glyph: "⟳"
                tooltip: root.powerStrings["power.refresh"]
                onClicked: backend.refresh()
            }
        }

        Text {
            Layout.fillWidth: true
            visible: !root.power.available
            text: root.powerStrings["power.unavailable"]
            color: root.powerTh.textFaint
            font.pixelSize: 12
            wrapMode: Text.WordWrap
        }

        Text {
            Layout.fillWidth: true
            visible: root.powerError !== ""
            text: root.powerError
            color: root.powerTh.warning
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.profileList.length > 0
            spacing: 10

            Text {
                text: root.powerStrings["power.profile"]
                color: root.powerTh.textSecondary
                font.pixelSize: 12
            }

            SelectField {
                fieldWidth: 220
                enabled: !backend.busy
                options: root.profileList.map(function(entry) { return entry.label; })
                currentIndex: root.currentIndex
                onSelected: function(index) {
                    if (index >= 0 && index < root.profileList.length) backend.setPerfMode(root.profileList[index].mode);
                }
            }
        }

        Text {
            Layout.fillWidth: true
            visible: root.power.available && root.profileList.length === 0
            text: {
                var platform = root.power.platform_profile || ({});
                if (platform.choices && platform.choices.length > 0) return root.powerStrings["power.managedByOther"];
                return root.powerStrings["power.noInterface"];
            }
            color: root.powerTh.textFaint
            font.pixelSize: 12
            wrapMode: Text.WordWrap
        }

        Text {
            Layout.fillWidth: true
            visible: root.power.errors && root.power.errors.length > 0
            text: root.powerStrings["power.errors"].replace("{errors}", (root.power.errors || []).join("; "))
            color: root.powerTh.warning
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }
    }
}
