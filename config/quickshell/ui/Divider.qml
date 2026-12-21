import QtQuick 6.10

import "../core"

Rectangle {
    id: root

    property bool vertical: false
    property int thickness: 1
    property color lineColor: Theme.border

    implicitWidth: vertical ? thickness : 100
    implicitHeight: vertical ? 100 : thickness

    color: lineColor
    opacity: 0.9
}
