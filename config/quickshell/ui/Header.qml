import QtQuick 6.10
import QtQuick.Layouts 6.10

import "../core"

Item {
    id: root

    property string title: "System"
    property string subtitle: "Live telemetry"
    property string meta: ""

    implicitWidth: 320
    implicitHeight: headerColumn.implicitHeight + Theme.gapM

    ColumnLayout {
        id: headerColumn
        anchors.fill: parent
        spacing: Theme.gapS

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.gapM

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Theme.gapXS

                Text {
                    text: root.title
                    color: Theme.textPrimary
                    font.pixelSize: 30
                    font.bold: true
                    font.letterSpacing: 0.4
                }

                Text {
                    text: root.subtitle
                    visible: root.subtitle.length > 0
                    color: Theme.textSecondary
                    font.pixelSize: 13
                }
            }

            Text {
                text: root.meta
                visible: root.meta.length > 0
                color: Theme.textMuted
                font.pixelSize: 12
                horizontalAlignment: Text.AlignRight
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.border
            opacity: 0.9
        }
    }
}
