pragma Singleton

import QtQuick 6.10
import Quickshell

Singleton {
    id: root

    property real temperature: 0
    property real power: 0
    property real clock: 0

    property string device: "AMD Radeon 760M"


    property string hwmonPath: ""


    function findGpuSensor() {

        let result = Quickshell.exec(
            [
                "bash",
                "-c",
                `
                for d in /sys/class/hwmon/*; do
                    if [ "$(cat $d/name 2>/dev/null)" = "amdgpu" ]; then
                        echo $d
                        break
                    fi
                done
                `
            ]
        )

        hwmonPath = result.trim()
    }


    function readValue(file) {

        let result = Quickshell.exec(
            [
                "bash",
                "-c",
                "cat " + hwmonPath + "/" + file + " 2>/dev/null"
            ]
        )

        return Number(result.trim())
    }


    function update() {

        if (hwmonPath === "")
            findGpuSensor()


        if (hwmonPath === "")
            return


        let temp =
            readValue("temp1_input")


        if (!isNaN(temp))
            temperature = temp / 1000



        let power =
            readValue("power1_average")


        if (!isNaN(power))
            power = power / 1000000



        let freq =
            readValue("freq1_input")


        if (!isNaN(freq))
            clock = freq / 1000000
    }



    Timer {

        interval: 1000

        running: true

        repeat: true


        onTriggered: {

            root.update()

        }
    }



    Component.onCompleted: {

        findGpuSensor()

        update()

        console.log(
            "[GPU Service] started:",
            hwmonPath
        )
    }
}
