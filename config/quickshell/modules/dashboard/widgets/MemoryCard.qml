import QtQuick 6.10
import QtQuick.Layouts 6.10

Rectangle {
    id: root

    // Placeholder data
    property real used: 6.2
    property real total: 15.1
    property real available: 8.9
    property real cached: 1.8
    property real buffers: 0.3
    property real swapUsed: 0.0
    property real swapTotal: 8.0

    property var topProcesses: [
        { name: "Firefox", memory: "2.3 GB" },
        { name: "Docker",  memory: "1.1 GB" },
        { name: "kitty",   memory: "420 MB" },
        { name: "code",    memory: "380 MB" },
        { name: "Hyprland",memory: "110 MB" }
    ]

    radius: 20
    color: "#111111"

    border.width: 1
    border.color: "#2f2f2f"

    implicitWidth: 380
    implicitHeight: 520

    readonly property real percent: used / total

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 22
        spacing: 18

        ColumnLayout {
            spacing: 2

            Text {
                text: "Memory"
                color: "white"
                font.pixelSize: 22
                font.bold: true
            }

            Text {
                text: "System RAM"
                color: "#8d8d8d"
                font.pixelSize: 13
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: "#262626"
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: 14
            columnSpacing: 40

            MemoryMetric {
                title: "Used"
                value: used.toFixed(1) + " GB"
            }

            MemoryMetric {
                title: "Available"
                value: available.toFixed(1) + " GB"
            }

            MemoryMetric {
                title: "Cached"
                value: cached.toFixed(1) + " GB"
            }

            MemoryMetric {
                title: "Buffers"
                value: (buffers * 1024).toFixed(0) + " MB"
            }

            MemoryMetric {
                title: "Swap Used"
                value: swapUsed.toFixed(1) + " GB"
            }

            MemoryMetric {
                title: "Swap Total"
                value: swapTotal.toFixed(1) + " GB"
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "Usage"
                color: "#9d9d9d"
                font.pixelSize: 12
            }

            Rectangle {
                Layout.fillWidth: true
                height: 10
                radius: 5
                color: "#232323"

                Rectangle {
                    width: parent.width * root.percent
                    height: parent.height
                    radius: parent.radius

                    color: "white"
                }
            }

            Text {
                text: Math.round(root.percent * 100) + "% of " + total.toFixed(1) + " GB"
                color: "white"
                font.pixelSize: 12
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: "#262626"
        }

        Text {
            text: "Top Memory Consumers"
            color: "white"
            font.pixelSize: 16
            font.bold: true
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10

            Repeater {
                model: root.topProcesses

                RowLayout {

                    required property var modelData

                    Layout.fillWidth: true

                    Text {
                        Layout.fillWidth: true
                        text: modelData.name
                        color: "white"
                        font.pixelSize: 13
                    }

                    Text {
                        text: modelData.memory
                        color: "#9c9c9c"
                        font.pixelSize: 12
                    }
                }
            }
        }

        Item {
            Layout.fillHeight: true
        }
    }

    component MemoryMetric : ColumnLayout {

        required property string title
        required property string value

        spacing: 2

        Text {
            text: parent.title
            color: "#808080"
            font.pixelSize: 11
        }

        Text {
            text: parent.value
            color: "white"
            font.pixelSize: 15
            font.bold: true
        }
    }
}
