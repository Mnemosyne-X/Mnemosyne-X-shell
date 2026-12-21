import QtQuick 6.10
import QtQuick.Layouts 6.10

import "navigation"
import "pages"

Item {
    id: root

    anchors.fill: parent

    property int currentPage: 0

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 28
        spacing: 24

        Header {
            Layout.fillWidth: true

            title: "Mnemosyne"
            subtitle: "Dashboard"
        }

        TabBar {
            Layout.fillWidth: true

            currentIndex: root.currentPage

            onTabSelected: function(index) {
                root.currentPage = index
            }
        }

        StackLayout {
            id: stack

            Layout.fillWidth: true
            Layout.fillHeight: true

            currentIndex: root.currentPage

            System {
                Layout.fillWidth: true
                Layout.fillHeight: true
            }

            Media {
                Layout.fillWidth: true
                Layout.fillHeight: true
            }

            Argus {
                Layout.fillWidth: true
                Layout.fillHeight: true
            }
        }
    }
}
