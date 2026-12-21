import QtQuick 6.10
import QtQuick.Layouts 6.10

import "../../../../services"

Rectangle {
    id: root

    property var cpu: CpuService

    radius: 20

    color: "#111111"

    border.width: 1
    border.color: "#2f2f2f"

    implicitWidth: 380
    implicitHeight: 520


    ColumnLayout {

        anchors.fill: parent
        anchors.margins: 22

        spacing: 18


        ColumnLayout {

            spacing: 2


            Text {
                text: "CPU"

                color: "white"

                font.pixelSize: 22
                font.bold: true
            }


            Text {

                text: cpu.model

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



            CpuMetric {
                title: "Usage"
                value: cpu.usage.toFixed(0) + "%"
            }


            CpuMetric {
                title: "Temperature"
                value: cpu.temperature.toFixed(0) + "°C"
            }


            CpuMetric {
                title: "Frequency"
                value: cpu.frequency.toFixed(2) + " GHz"
            }


            CpuMetric {
                title: "Power"
                value: cpu.power.toFixed(1) + " W"
            }


            CpuMetric {
                title: "Processes"
                value: cpu.processes
            }


            CpuMetric {
                title: "Threads"
                value: cpu.threads
            }


            CpuMetric {
                title: "Uptime"
                value: cpu.uptime
            }

        }



        Rectangle {

            Layout.fillWidth: true

            height: 1

            color: "#262626"
        }



        Text {

            text: "Per-Core Usage"

            color: "white"

            font.pixelSize: 16

            font.bold: true
        }



        ColumnLayout {

            Layout.fillWidth: true

            spacing: 8



            Repeater {

                model: cpu.coreUsage.length



                RowLayout {


                    required property int index


                    spacing: 10



                    Text {

                        text: "Core " + index

                        color: "#b5b5b5"

                        font.pixelSize: 12

                        Layout.preferredWidth: 58
                    }



                    Rectangle {

                        Layout.fillWidth: true

                        height: 8

                        radius: 4


                        color: "#242424"



                        Rectangle {

                            width:
                                parent.width *
                                (cpu.coreUsage[index] / 100)


                            height: parent.height


                            radius: 4


                            color: "white"
                        }
                    }



                    Text {

                        text:
                            cpu.coreUsage[index].toFixed(0)
                            + "%"


                        color: "white"

                        font.pixelSize: 12

                        Layout.preferredWidth: 34
                    }
                }
            }
        }



        Item {
            Layout.fillHeight: true
        }
    }




    component CpuMetric : ColumnLayout {


        required property string title

        required property string value



        spacing: 2



        Text {

            text: title

            color: "#808080"

            font.pixelSize: 11
        }



        Text {

            text: value

            color: "white"

            font.pixelSize: 15

            font.bold: true
        }
    }
}
