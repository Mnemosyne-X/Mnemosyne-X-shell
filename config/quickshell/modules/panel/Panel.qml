import QtQuick 6.10
import Quickshell
import Quickshell.Wayland

import "../dashboard"

PanelWindow {
    id: root

    // Temporary: always open while developing
    property bool opened: true

    screen: Quickshell.screens[0]

    anchors {
        top: true
        right: true
    }

    margins {
        top: 12
        right: 12
    }

    implicitWidth: 420
    implicitHeight: screen.height - 24

    visible: true
    color: "transparent"

    Rectangle {
        id: panel

        anchors.fill: parent

        radius: 28

        color: "#111111"

        border.width: 1
        border.color: "#2A2A2A"

        x: root.opened ? 0 : width + 20
        opacity: root.opened ? 1.0 : 0.0

        Behavior on x {
            NumberAnimation {
                duration: 220
                easing.type: Easing.OutCubic
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: 180
            }
        }

        Dashboard {
            anchors.fill: parent
        }
    }
}
