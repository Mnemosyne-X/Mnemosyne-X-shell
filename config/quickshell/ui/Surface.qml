import QtQuick 6.10
import QtQuick.Layouts 6.10

import "../core"

Rectangle {
    id: root

    property int padding: Theme.padL
    property color fillColor: Theme.surface
    property color borderColor: Theme.border
    property real radiusValue: Theme.radiusMedium
    property bool hoverable: false

    default property alias contentData: contentColumn.data

    color: fillColor
    radius: radiusValue
    border.width: 1
    border.color: borderColor
    clip: true

    implicitWidth: 320
    implicitHeight: contentColumn.implicitHeight + padding * 2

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

    ColumnLayout {
        id: contentColumn

        anchors.fill: parent
        anchors.margins: root.padding
        spacing: Theme.gapM
    }

    MouseArea {
        anchors.fill: parent

        hoverEnabled: root.hoverable
        acceptedButtons: Qt.NoButton

        onEntered: {
            if (root.hoverable) {
                root.fillColor = Theme.surfaceHover
                root.borderColor = Theme.borderStrong
            }
        }

        onExited: {
            if (root.hoverable) {
                root.fillColor = Theme.surface
                root.borderColor = Theme.border
            }
        }
    }
}
