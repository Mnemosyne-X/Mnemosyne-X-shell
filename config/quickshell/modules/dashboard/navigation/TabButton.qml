import QtQuick 6.10

import "../../../core"

Rectangle {
    id: root

    required property string text
    property bool selected: false

    signal clicked()

    implicitWidth: 100
    implicitHeight: 38

    radius: Theme.radiusSmall

    color: selected
           ? Theme.surfaceRaised
           : "transparent"

    border.width: 1
    border.color: selected
                  ? Theme.borderStrong
                  : Theme.border

    Behavior on color {
        ColorAnimation {
            duration: Theme.animationFast
        }
    }

    Behavior on border.color {
        ColorAnimation {
            duration: Theme.animationFast
        }
    }

    Text {
        anchors.centerIn: parent

        text: root.text

        color: root.selected
               ? Theme.textPrimary
               : Theme.textSecondary

        font.pixelSize: 13
        font.bold: root.selected
    }

    MouseArea {
        anchors.fill: parent

        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        onEntered: {
            if (!root.selected)
                root.color = Theme.surfaceHover
        }

        onExited: {
            if (!root.selected)
                root.color = "transparent"
        }

        onClicked: root.clicked()
    }
}
