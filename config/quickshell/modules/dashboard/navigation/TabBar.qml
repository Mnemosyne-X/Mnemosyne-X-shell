import QtQuick 6.10
import QtQuick.Layouts 6.10

import "../../../core"

RowLayout {
    id: root

    property int currentIndex: 0

    signal tabSelected(int index)

    implicitHeight: 38
    spacing: Theme.gapS

    TabButton {
        text: "System"
        selected: root.currentIndex === 0
        onClicked: root.tabSelected(0)
    }

    TabButton {
        text: "Media"
        selected: root.currentIndex === 1
        onClicked: root.tabSelected(1)
    }

    TabButton {
        text: "Argus"
        selected: root.currentIndex === 2
        onClicked: root.tabSelected(2)
    }
}
