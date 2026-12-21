import QtQuick 6.10
import QtQuick.Layouts 6.10

Item {
    id: root

    property string title: "Mnemosyne"
    property string subtitle: "Dashboard"

    implicitHeight: 72

    ColumnLayout {
        anchors.fill: parent
        spacing: 2

        Text {
            text: root.title
            color: "white"
            font.pixelSize: 28
            font.bold: true
        }

        Text {
            text: root.subtitle
            color: "#808080"
            font.pixelSize: 13
        }
    }
}
