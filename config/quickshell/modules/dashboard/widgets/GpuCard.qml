import QtQuick 6.10
import QtQuick.Layouts 6.10

Rectangle {
    id: root

    // Placeholder data
    property string model: "AMD Radeon 760M"
    property int usage: 18
    property int vramUsed: 2
    property int vramTotal: 8
    property int temperature: 48
    property int coreClock: 1850
    property int memoryClock: 2400
    property int power: 17
    property string driver: "amdgpu"

    radius: 20
    color: "#111111"

    border.width: 1
    border.color: "#2f2f2f"

    implicitWidth: 380
    implicitHeight: 520

    readonly property real usagePercent: usage / 100
    readonly property real vramPercent: vramUsed / vramTotal

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 22
        spacing: 18

        ColumnLayout {
            spacing: 2

            Text {
                text: "Graphics"
                color: "white"
                font.pixelSize: 22
                font.bold: true
            }

            Text {
                text: root.model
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

            GpuMetric {
                title: "Usage"
                value: usage + "%"
            }

            GpuMetric {
                title: "Temperature"
                value: temperature + "°C"
            }

            GpuMetric {
                title: "Core Clock"
                value: coreClock + " MHz"
            }

            GpuMetric {
                title: "Memory Clock"
                value: memoryClock + " MHz"
            }

            GpuMetric {
                title: "Power"
                value: power + " W"
            }

            GpuMetric {
                title: "Driver"
                value: driver
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "GPU Usage"
                color: "#9d9d9d"
                font.pixelSize: 12
            }

            Rectangle {
                Layout.fillWidth: true
                height: 10
                radius: 5
                color: "#232323"

                Rectangle {
                    width: parent.width * root.usagePercent
                    height: parent.height
                    radius: parent.radius
                    color: "white"
                }
            }

            Text {
                text: usage + "%"
                color: "white"
                font.pixelSize: 12
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "VRAM"
                color: "#9d9d9d"
                font.pixelSize: 12
            }

            Rectangle {
                Layout.fillWidth: true
                height: 10
                radius: 5
                color: "#232323"

                Rectangle {
                    width: parent.width * root.vramPercent
                    height: parent.height
                    radius: parent.radius
                    color: "white"
                }
            }

            Text {
                text: vramUsed + " GB / " + vramTotal + " GB"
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
            text: "Rendering"
            color: "white"
            font.pixelSize: 16
            font.bold: true
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: 12
            columnSpacing: 40

            GpuMetric {
                title: "Encoder"
                value: "Idle"
            }

            GpuMetric {
                title: "Decoder"
                value: "Idle"
            }

            GpuMetric {
                title: "OpenGL"
                value: "4.6"
            }

            GpuMetric {
                title: "Vulkan"
                value: "1.4"
            }
        }

        Item {
            Layout.fillHeight: true
        }
    }

    component GpuMetric : ColumnLayout {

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
