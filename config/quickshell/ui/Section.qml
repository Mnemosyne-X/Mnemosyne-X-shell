import QtQuick 6.10
import QtQuick.Layouts 6.10

import "../core"

Item {
    id: root

    property string title: ""
    property string subtitle: ""
    property string meta: ""

    default property alias contentData: card.contentData

    implicitWidth: sectionColumn.implicitWidth
    implicitHeight: sectionColumn.implicitHeight

    ColumnLayout {
        id: sectionColumn
        anchors.fill: parent
        spacing: Theme.gapS

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.gapM

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    text: root.title
                    visible: root.title.length > 0
                    color: Theme.textPrimary
                    font.pixelSize: 13
                    font.bold: true
                    font.letterSpacing: 1.2
                    font.capitalization: Font.AllUppercase
                }

                Text {
                    text: root.subtitle
                    visible: root.subtitle.length > 0
                    color: Theme.textMuted
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
            }

            Text {
                text: root.meta
                visible: root.meta.length > 0
                color: Theme.textSecondary
                font.pixelSize: 12
                horizontalAlignment: Text.AlignRight
            }
        }

        Surface {
            id: card
            Layout.fillWidth: true
            padding: Theme.padL
            fillColor: Theme.surfaceRaised
            borderColor: Theme.border
            radiusValue: Theme.radiusLarge
            hoverable: false
        }
    }
}
