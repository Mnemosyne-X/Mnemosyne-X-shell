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

    readonly property bool wide: root.width > 1100
    readonly property int fullSpan: root.wide ? 2 : 1

    ColumnLayout {
        width: root.availableWidth
        spacing: 14

        Header {
            Layout.fillWidth: true
            title: "System"
            subtitle: SystemService.hostName || "Live telemetry"
            meta: SystemService.kernelVersion || ""
        }

        GridLayout {
            Layout.fillWidth: true
            columns: root.wide ? 2 : 1
            columnSpacing: 12
            rowSpacing: 12

            // ============================================================
            // Identity
            // ============================================================

            Surface {
                Layout.fillWidth: true
                Layout.columnSpan: root.fullSpan
                padding: 14
                hoverable: true

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: "Identity"
                        color: "#A3A3A3"
                        font.pixelSize: 12
                        font.bold: true
                        font.letterSpacing: 1.1
                        font.capitalization: Font.AllUppercase
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: root.wide ? 4 : 2
                        columnSpacing: 16
                        rowSpacing: 8

                        Text { text: "Host"; color: "#666666"; font.pixelSize: 12 }
                        Text { text: SystemService.hostName || "—"; color: "white"; font.pixelSize: 13; elide: Text.ElideRight }

                        Text { text: "Kernel"; color: "#666666"; font.pixelSize: 12 }
                        Text { text: SystemService.kernelVersion || "—"; color: "white"; font.pixelSize: 13; elide: Text.ElideRight }

                        Text { text: "Arch"; color: "#666666"; font.pixelSize: 12 }
                        Text { text: SystemService.systemArchitecture || "—"; color: "white"; font.pixelSize: 13 }

                        Text { text: "Uptime"; color: "#666666"; font.pixelSize: 12 }
                        Text { text: SystemService.uptimeText || "—"; color: "white"; font.pixelSize: 13 }
                    }
                }
            }

            // ============================================================
            // CPU
            // ============================================================

            Surface {
                Layout.fillWidth: true
                padding: 14
                hoverable: true

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: "CPU"
                        color: "#A3A3A3"
                        font.pixelSize: 12
                        font.bold: true
                        font.letterSpacing: 1.1
                        font.capitalization: Font.AllUppercase
                    }

                    Text {
                        text: SystemService.cpuModel || "Unknown CPU"
                        color: "white"
                        font.pixelSize: 18
                        font.bold: true
                        wrapMode: Text.WordWrap
                    }

                    Text {
                        text:
                            (SystemService.cpuUsage || 0).toFixed(1) + "%  •  "
                            + (SystemService.cpuTemperature || 0).toFixed(1) + "°C  •  "
                            + (SystemService.cpuFrequency || 0).toFixed(2) + " GHz"
                        color: "#A3A3A3"
                        font.pixelSize: 13
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 6
                        radius: 3
                        color: "#242424"

                        Rectangle {
                            width: parent.width * Math.max(0, Math.min(1, (SystemService.cpuUsage || 0) / 100))
                            height: parent.height
                            radius: parent.radius
                            color: "white"

                            Behavior on width {
                                NumberAnimation { duration: 180 }
                            }
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 16
                        rowSpacing: 6

                        Text { text: "Governor"; color: "#666666"; font.pixelSize: 12 }
                        Text { text: SystemService.cpuGovernor || "—"; color: "white"; font.pixelSize: 12 }

                        Text { text: "Threads"; color: "#666666"; font.pixelSize: 12 }
                        Text { text: String(SystemService.cpuThreads || 0); color: "white"; font.pixelSize: 12 }

                        Text { text: "Load 1m"; color: "#666666"; font.pixelSize: 12 }
                        Text { text: String(SystemService.cpuLoad1 || 0); color: "white"; font.pixelSize: 12 }

                        Text { text: "Load 5m"; color: "#666666"; font.pixelSize: 12 }
                        Text { text: String(SystemService.cpuLoad5 || 0); color: "white"; font.pixelSize: 12 }

                        Text { text: "Load 15m"; color: "#666666"; font.pixelSize: 12 }
                        Text { text: String(SystemService.cpuLoad15 || 0); color: "white"; font.pixelSize: 12 }

                        Text { text: "Processes"; color: "#666666"; font.pixelSize: 12 }
                        Text {
                            text: (SystemService.loadRunningProcesses || 0) + " / " + (SystemService.loadTotalProcesses || 0)
                            color: "white"
                            font.pixelSize: 12
                        }
                    }
                }
            }

            // ============================================================
            // Memory
            // ============================================================

            Surface {
                Layout.fillWidth: true
                padding: 14
                hoverable: true

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: "Memory"
                        color: "#A3A3A3"
                        font.pixelSize: 12
                        font.bold: true
                        font.letterSpacing: 1.1
                        font.capitalization: Font.AllUppercase
                    }

                    Text {
                        text:
                            (SystemService.memoryUsed || 0).toFixed(2)
                            + " GB / "
                            + (SystemService.memoryTotal || 0).toFixed(2)
                            + " GB"
                        color: "white"
                        font.pixelSize: 18
                        font.bold: true
                    }

                    Text {
                        text: (SystemService.memoryPercent || 0).toFixed(1) + "% used"
                        color: "#A3A3A3"
                        font.pixelSize: 13
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 6
                        radius: 3
                        color: "#242424"

                        Rectangle {
                            width: parent.width * Math.max(0, Math.min(1, (SystemService.memoryPercent || 0) / 100))
                            height: parent.height
                            radius: parent.radius
                            color: "white"

                            Behavior on width {
                                NumberAnimation { duration: 180 }
                            }
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 16
                        rowSpacing: 6

                        Text { text: "Available"; color: "#666666"; font.pixelSize: 12 }
                        Text { text: (SystemService.memoryAvailable || 0).toFixed(2) + " GB"; color: "white"; font.pixelSize: 12 }

                        Text { text: "Cached"; color: "#666666"; font.pixelSize: 12 }
                        Text { text: (SystemService.memoryCached || 0).toFixed(2) + " GB"; color: "white"; font.pixelSize: 12 }

                        Text { text: "Buffers"; color: "#666666"; font.pixelSize: 12 }
                        Text { text: (SystemService.memoryBuffers || 0).toFixed(2) + " GB"; color: "white"; font.pixelSize: 12 }

                        Text { text: "Swap"; color: "#666666"; font.pixelSize: 12 }
                        Text {
                            text:
                                (SystemService.memorySwapUsed || 0).toFixed(2)
                                + " / "
                                + (SystemService.memorySwapTotal || 0).toFixed(2)
                                + " GB"
                            color: "white"
                            font.pixelSize: 12
                        }
                    }
                }
            }

            // ============================================================
            // GPU
            // ============================================================

            Surface {
                Layout.fillWidth: true
                Layout.columnSpan: root.fullSpan
                padding: 14
                hoverable: true

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: "GPU"
                        color: "#A3A3A3"
                        font.pixelSize: 12
                        font.bold: true
                        font.letterSpacing: 1.1
                        font.capitalization: Font.AllUppercase
                    }

                    Text {
                        text: SystemService.gpuName || "GPU"
                        color: "white"
                        font.pixelSize: 18
                        font.bold: true
                        wrapMode: Text.WordWrap
                    }

                    Text {
                        text:
                            (SystemService.gpuTemperature || 0).toFixed(1) + "°C  •  "
                            + (SystemService.gpuClock || 0).toFixed(0) + " MHz  •  "
                            + (SystemService.gpuPower || 0).toFixed(2) + " W"
                        color: "#A3A3A3"
                        font.pixelSize: 13
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 6
                        radius: 3
                        color: "#242424"

                        Rectangle {
                            width: parent.width * Math.max(0, Math.min(1, (SystemService.gpuBusyPercent || 0) / 100))
                            height: parent.height
                            radius: parent.radius
                            color: "white"

                            Behavior on width {
                                NumberAnimation { duration: 180 }
                            }
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: root.wide ? 4 : 2
                        columnSpacing: 16
                        rowSpacing: 6

                        Text { text: "Busy"; color: "#666666"; font.pixelSize: 12 }
                        Text { text: (SystemService.gpuBusyPercent || 0).toFixed(1) + "%"; color: "white"; font.pixelSize: 12 }

                        Text { text: "Temp"; color: "#666666"; font.pixelSize: 12 }
                        Text { text: (SystemService.gpuTemperature || 0).toFixed(1) + "°C"; color: "white"; font.pixelSize: 12 }

                        Text { text: "Clock"; color: "#666666"; font.pixelSize: 12 }
                        Text { text: (SystemService.gpuClock || 0).toFixed(0) + " MHz"; color: "white"; font.pixelSize: 12 }

                        Text { text: "Power"; color: "#666666"; font.pixelSize: 12 }
                        Text { text: (SystemService.gpuPower || 0).toFixed(2) + " W"; color: "white"; font.pixelSize: 12 }
                    }
                }
            }

            // ============================================================
            // Storage
            // ============================================================

            Surface {
                Layout.fillWidth: true
                padding: 14
                hoverable: true

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: "Storage"
                        color: "#A3A3A3"
                        font.pixelSize: 12
                        font.bold: true
                        font.letterSpacing: 1.1
                        font.capitalization: Font.AllUppercase
                    }

                    Text {
                        text:
                            (SystemService.diskRootUsed || 0).toFixed(2)
                            + " GB / "
                            + (SystemService.diskRootTotal || 0).toFixed(2)
                            + " GB"
                        color: "white"
                        font.pixelSize: 18
                        font.bold: true
                    }

                    Text {
                        text: (SystemService.diskRootPercent || 0).toFixed(1) + "% used"
                        color: "#A3A3A3"
                        font.pixelSize: 13
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 6
                        radius: 3
                        color: "#242424"

                        Rectangle {
                            width: parent.width * Math.max(0, Math.min(1, (SystemService.diskRootPercent || 0) / 100))
                            height: parent.height
                            radius: parent.radius
                            color: "white"

                            Behavior on width {
                                NumberAnimation { duration: 180 }
                            }
                        }
                    }

                    Text {
                        text: "NVMe temp: " + (SystemService.nvmeTemperature || 0).toFixed(1) + "°C"
                        color: "#A3A3A3"
                        font.pixelSize: 13
                    }
                }
            }

            // ============================================================
            // Battery
            // ============================================================

            Surface {
                Layout.fillWidth: true
                padding: 14
                hoverable: true

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: "Battery"
                        color: "#A3A3A3"
                        font.pixelSize: 12
                        font.bold: true
                        font.letterSpacing: 1.1
                        font.capitalization: Font.AllUppercase
                    }

                    Text {
                        text: SystemService.batteryPresent ? (SystemService.batteryPercent || 0).toFixed(0) + "%" : "No battery detected"
                        color: "white"
                        font.pixelSize: 18
                        font.bold: true
                    }

                    Text {
                        text:
                            SystemService.batteryPresent
                            ? ((SystemService.batteryCharging ? "Charging" : SystemService.batteryStatus || "Idle")
                               + (SystemService.batteryTimeRemainingText ? (" • " + SystemService.batteryTimeRemainingText) : ""))
                            : ""
                        color: "#A3A3A3"
                        font.pixelSize: 13
                        visible: SystemService.batteryPresent
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 16
                        rowSpacing: 6
                        visible: SystemService.batteryPresent

                        Text { text: "Power"; color: "#666666"; font.pixelSize: 12 }
                        Text { text: (SystemService.batteryPowerW || 0).toFixed(2) + " W"; color: "white"; font.pixelSize: 12 }

                        Text { text: "Voltage"; color: "#666666"; font.pixelSize: 12 }
                        Text { text: (SystemService.batteryVoltageV || 0).toFixed(2) + " V"; color: "white"; font.pixelSize: 12 }

                        Text { text: "Energy now"; color: "#666666"; font.pixelSize: 12 }
                        Text { text: (SystemService.batteryEnergyNow || 0).toFixed(2) + " Wh"; color: "white"; font.pixelSize: 12 }

                        Text { text: "Energy full"; color: "#666666"; font.pixelSize: 12 }
                        Text { text: (SystemService.batteryEnergyFull || 0).toFixed(2) + " Wh"; color: "white"; font.pixelSize: 12 }
                    }
                }
            }

            // ============================================================
            // Network
            // ============================================================

            Surface {
                Layout.fillWidth: true
                Layout.columnSpan: root.fullSpan
                padding: 14
                hoverable: true

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: "Network"
                        color: "#A3A3A3"
                        font.pixelSize: 12
                        font.bold: true
                        font.letterSpacing: 1.1
                        font.capitalization: Font.AllUppercase
                    }

                    Text {
                        text:
                            "↓ "
                            + ((SystemService.networkDownloadSpeed || 0) / 1024).toFixed(1)
                            + " KB/s   ↑ "
                            + ((SystemService.networkUploadSpeed || 0) / 1024).toFixed(1)
                            + " KB/s"
                        color: "white"
                        font.pixelSize: 18
                        font.bold: true
                    }

                    Text {
                        text:
                            "RX "
                            + String(SystemService.networkRxBytes || 0)
                            + " bytes   •   TX "
                            + String(SystemService.networkTxBytes || 0)
                            + " bytes"
                        color: "#A3A3A3"
                        font.pixelSize: 13
                    }

                    Text {
                        text: "Interface: " + (SystemService.networkInterface || "all")
                        color: "#A3A3A3"
                        font.pixelSize: 13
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
