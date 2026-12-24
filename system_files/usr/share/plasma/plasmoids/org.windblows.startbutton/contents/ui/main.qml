/*
    The Start orb on the WindBlows taskbar.

    Click it, or tap the Windows key, and the Start screen opens
    (/usr/share/windblows/start). The Windows key works because this widget
    says it provides "org.kde.plasma.launchermenu": plasmashell sends a lone
    Meta press to the first launcher it finds. Right-click gives the
    shortcuts Windows 8.1 put on its Start button.
*/
import QtQuick
import QtQuick.Layouts

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    preferredRepresentation: fullRepresentation
    Plasmoid.icon: "windblows-start"
    Plasmoid.title: "Start"
    toolTipMainText: "Start"
    toolTipSubText: ""
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Plasmoid.onActivated: run("windblows-start --toggle")

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool inPanel: Plasmoid.formFactor === PlasmaCore.Types.Vertical
                                    || Plasmoid.formFactor === PlasmaCore.Types.Horizontal

    Layout.preferredWidth: inPanel ? (vertical ? width : height) : Kirigami.Units.iconSizes.large
    Layout.preferredHeight: inPanel ? (vertical ? width : height) : Kirigami.Units.iconSizes.large
    Layout.minimumWidth: vertical ? Kirigami.Units.iconSizes.small : Layout.preferredWidth
    Layout.minimumHeight: vertical ? Layout.preferredHeight : Kirigami.Units.iconSizes.small

    // Runs a command line. The executable engine skips a command it is
    // already running, so each call gets a unique (ignored) comment.
    P5Support.DataSource {
        id: shell
        engine: "executable"
        onNewData: (source, data) => disconnectSource(source)
    }
    property int runs: 0
    function run(cmd) {
        runs += 1
        shell.connectSource(cmd + " # " + runs)
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        activeFocusOnTab: true
        onClicked: Plasmoid.activated()

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Space || event.key === Qt.Key_Enter
                    || event.key === Qt.Key_Return || event.key === Qt.Key_Select) {
                Plasmoid.activated()
                event.accepted = true
            }
        }

        Accessible.name: Plasmoid.title
        Accessible.role: Accessible.Button
        Accessible.onPressAction: Plasmoid.activated()

        Kirigami.Icon {
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height)
            height: width
            source: Plasmoid.icon
            active: area.containsMouse
            // the orb glows a little brighter when pressed, like Windows 7's
            scale: area.pressed ? 0.94 : 1
            Behavior on scale { NumberAnimation { duration: 80 } }
        }
    }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: "Apps"
            icon.name: "view-list-icons"
            onTriggered: root.run("windblows-start --apps")
        },
        PlasmaCore.Action {
            text: "Search"
            icon.name: "search"
            onTriggered: root.run("windblows-start --search")
        },
        PlasmaCore.Action {
            text: "File Explorer"
            icon.name: "system-file-manager"
            onTriggered: root.run("kstart --application org.kde.dolphin")
        },
        PlasmaCore.Action {
            text: "Task Manager"
            icon.name: "utilities-system-monitor"
            onTriggered: root.run("kstart --application org.kde.plasma-systemmonitor")
        },
        PlasmaCore.Action {
            text: "Settings"
            icon.name: "preferences-system"
            onTriggered: root.run("kstart --application systemsettings")
        },
        PlasmaCore.Action {
            text: "Run"
            icon.name: "system-run"
            onTriggered: root.run("krunner")
        }
    ]
}
