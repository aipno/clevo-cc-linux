import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../cards"

Item {
    id: root

    readonly property var power: backend.data.power || ({})
    readonly property var batteries: root.power.batteries || []
    property var batteryNames: []
    readonly property string batterySignature: root.batteries.map(function(battery) {
        return battery.name || "";
    }).join("|")

    onBatterySignatureChanged: root.refreshBatteryNames()
    Component.onCompleted: root.refreshBatteryNames()

    function refreshBatteryNames() {
        root.batteryNames = root.batteries.map(function(battery) { return battery.name || ""; });
    }

    function batteryFor(name) {
        for (var i = 0; i < root.batteries.length; i += 1) {
            if ((root.batteries[i].name || "") === name) return root.batteries[i];
        }
        return ({});
    }

    RowLayout {
        anchors.fill: parent
        spacing: 16

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: (root.width - 16) / 2
            spacing: 16

            DesktopPowerCard {
                Layout.fillWidth: true
            }

            Item { Layout.fillHeight: true }
        }

        ScrollView {
            id: batteryScroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: (root.width - 16) / 2
            clip: true
            contentWidth: availableWidth
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

            ColumnLayout {
                width: batteryScroll.availableWidth
                spacing: 16

                Repeater {
                    model: root.batteryNames

                    delegate: BatteryCard {
                        Layout.fillWidth: true
                        battery: root.batteryFor(modelData)
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: !root.power.available
                    text: backend.strings["power.loading"]
                    color: backend.theme.textFaint
                    font.pixelSize: 12
                }

                Text {
                    Layout.fillWidth: true
                    visible: root.power.available && root.batteries.length === 0
                    text: backend.strings["battery.absent"]
                    color: backend.theme.textFaint
                    font.pixelSize: 12
                }

                Item { Layout.fillHeight: true }
            }
        }
    }
}
