import QtQuick 6.10
import QtQuick.Controls 6.10
import QtQuick.Layouts 6.10

import "../../../services"
import "../../../ui"

ScrollView {
id: root


clip: true
ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
ScrollBar.vertical.policy: ScrollBar.AsNeeded

readonly property bool wide: width > 1100

ColumnLayout {
    width: root.availableWidth
    spacing: 14

    Header {
        Layout.fillWidth: true
        title: "Argus"
        subtitle: ""
        meta: ""
    }

    Repeater {
        model: ArgusService.sections

        delegate: Surface {
            readonly property var group: modelData

            Layout.fillWidth: true
            padding: 14
            hoverable: false
            fillColor: "#101010"
            borderColor: "#242424"
            radiusValue: 14

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: group.title
                            color: "white"
                            font.pixelSize: 16
                            font.bold: true
                        }

                        Text {
                            text: group.subtitle
                            color: "#8A8A8A"
                            font.pixelSize: 12
                        }
                    }

                    Text {
                        text: String(group.items.length) + " scripts"
                        color: "#666666"
                        font.pixelSize: 12
                        horizontalAlignment: Text.AlignRight
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: root.wide ? 2 : 1
                    columnSpacing: 12
                    rowSpacing: 12

                    Repeater {
                        model: group.items

                        delegate: Surface {
                            readonly property var itemData: modelData

                            Layout.fillWidth: true
                            padding: 12
                            hoverable: true
                            fillColor: "#0F0F0F"
                            borderColor: "#2A2A2A"
                            radiusValue: 12
                            implicitHeight: 82

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    Rectangle {
                                        width: 34
                                        height: 34
                                        radius: 8
                                        color: "#151515"
                                        border.width: 1
                                        border.color: "#2A2A2A"

                                        Text {
                                            anchors.centerIn: parent
                                            text: "›"
                                            color: "white"
                                            font.pixelSize: 18
                                            font.bold: true
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        Text {
                                            text: itemData.title
                                            color: "white"
                                            font.pixelSize: 15
                                            font.bold: true
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            text: itemData.path
                                            color: "#666666"
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Text {
                                        text: "OPEN"
                                        color: "#A3A3A3"
                                        font.pixelSize: 11
                                        font.bold: true
                                        horizontalAlignment: Text.AlignRight
                                    }
                                }

                                Text {
                                    text: itemData.desc
                                    color: "#8A8A8A"
                                    font.pixelSize: 12
                                    wrapMode: Text.WordWrap
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ArgusService.launchItem(itemData)
                            }
                        }
                    }
                }
            }
        }
    }

    Item {
        Layout.fillHeight: true
        Layout.preferredHeight: 8
    }
}


}
