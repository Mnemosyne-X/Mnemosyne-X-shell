pragma Singleton

import QtQuick 6.10
import Quickshell
import Quickshell.Io


Singleton {
    id: root

    property bool active: true

    // ---- System identity ----
    property string hostName: ""
    property string kernelVersion: ""
    property string systemArchitecture: ""
    property string cpuModel: ""
    property string cpuVendor: ""
    property int cpuThreads: 0
    property string cpuGovernor: ""
    property string uptimeText: ""
    property real uptimeSeconds: 0

    // ---- CPU ----
    property real cpuUsage: 0
    property real cpuTemperature: 0
    property real cpuFrequency: 0
    property real cpuMinFrequency: 0
    property real cpuMaxFrequency: 0
    property real cpuLoad1: 0
    property real cpuLoad5: 0
    property real cpuLoad15: 0
    property int loadRunningProcesses: 0
    property int loadTotalProcesses: 0

    // ---- Memory ----
    property real memoryUsed: 0
    property real memoryTotal: 0
    property real memoryAvailable: 0
    property real memoryCached: 0
    property real memoryBuffers: 0
    property real memorySwapUsed: 0
    property real memorySwapTotal: 0
    property real memoryPercent: 0
    property real memorySwapPercent: 0

    // Backwards-compatible aliases
    property real cpuPerc: cpuUsage
    property real memUsed: memoryUsed
    property real memTotal: memoryTotal
    property real memPerc: memoryPercent

    // ---- GPU ----
    property string gpuName: "AMD Radeon"
    property real gpuTemperature: 0
    property real gpuPower: 0
    property real gpuClock: 0
    property real gpuBusyPercent: 0

    // Backwards-compatible aliases
    property real gpuTemp: gpuTemperature
    property real gpuUsage: gpuBusyPercent

    // ---- Disk ----
    property real diskRootUsed: 0
    property real diskRootTotal: 0
    property real diskRootAvailable: 0
    property real diskRootPercent: 0
    property real nvmeTemperature: 0

    // ---- Battery ----
    property bool batteryPresent: false
    property bool batteryCharging: false
    property string batteryStatus: ""
    property real batteryPercent: 0
    property real batteryPowerW: 0
    property real batteryVoltageV: 0
    property real batteryEnergyNow: 0
    property real batteryEnergyFull: 0
    property real batterySecondsRemaining: 0
    property string batteryTimeRemainingText: ""

    // ---- Network ----
    property real networkRxBytes: 0
    property real networkTxBytes: 0
    property real networkDownloadSpeed: 0
    property real networkUploadSpeed: 0
    property string networkInterface: "all"

    // Backwards-compatible aliases
    property real downloadSpeed: networkDownloadSpeed
    property real uploadSpeed: networkUploadSpeed

    // ---- Process lists ----
    property var topCpuProcesses: []
    property var topMemoryProcesses: []

    // ---- Histories for future graphs ----
    property var cpuHistory: []
    property var memoryHistory: []
    property var gpuHistory: []
    property var networkHistory: []

    // ---- Last counters ----
    property real lastCpuTotal: 0
    property real lastCpuIdle: 0
    property real lastNetRx: 0
    property real lastNetTx: 0
    property real lastNetTime: 0

    property int tickCount: 0


    function formatDuration(seconds) {
        if (isNaN(seconds) || seconds < 0)
            return ""

        let s = Math.floor(seconds)
        let days = Math.floor(s / 86400)
        s -= days * 86400
        let hours = Math.floor(s / 3600)
        s -= hours * 3600
        let minutes = Math.floor(s / 60)

        if (days > 0)
            return days + "d " + hours + "h"
        if (hours > 0)
            return hours + "h " + minutes + "m"
        return minutes + "m"
    }


    function pushHistory(history, sample, limit) {
        let next = history.slice()
        next.push(sample)
        while (next.length > limit)
            next.shift()
        return next
    }


    function updateMeta() {
        if (!metaProcess.running)
            metaProcess.running = true
    }


    function updateCPU() {
        if (!cpuProcess.running)
            cpuProcess.running = true
    }


    function updateMemory() {
        if (!memoryProcess.running)
            memoryProcess.running = true
    }


    function updateGPU() {
        if (!gpuProcess.running)
            gpuProcess.running = true
    }


    function updateLoad() {
        if (!loadProcess.running)
            loadProcess.running = true
    }


    function updateDisk() {
        if (!diskProcess.running)
            diskProcess.running = true
    }


    function updateBattery() {
        if (!batteryProcess.running)
            batteryProcess.running = true
    }


    function updateNetwork() {
        if (!networkProcess.running)
            networkProcess.running = true
    }


    function updateTopCpuProcesses() {
        if (!topCpuProcess.running)
            topCpuProcess.running = true
    }


    function updateTopMemoryProcesses() {
        if (!topMemoryProcess.running)
            topMemoryProcess.running = true
    }


    // =====================
    // META / IDENTITY
    // =====================

    Process {
        id: metaProcess

        command: [
            "bash",
            "-c",
            `
            echo "$(hostname 2>/dev/null || echo unknown)"
            echo "$(uname -r 2>/dev/null || echo unknown)"
            echo "$(uname -m 2>/dev/null || echo unknown)"
            echo "$(grep -m1 '^model name' /proc/cpuinfo 2>/dev/null | awk -F': ' '{print $2}')"
            echo "$(grep -m1 '^vendor_id' /proc/cpuinfo 2>/dev/null | awk -F': ' '{print $2}')"
            echo "$(grep -c '^processor' /proc/cpuinfo 2>/dev/null)"
            echo "$(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null)"
            echo "$(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_min_freq 2>/dev/null)"
            echo "$(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_max_freq 2>/dev/null)"
            if command -v lspci >/dev/null 2>&1; then
                lspci | awk '/VGA compatible controller|3D controller/ {sub(/^.*: /, ""); print; exit}'
            fi
            `
        ]

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.split("\n")

                if (lines.length > 0 && lines[0].trim().length > 0)
                    root.hostName = lines[0].trim()

                if (lines.length > 1 && lines[1].trim().length > 0)
                    root.kernelVersion = lines[1].trim()

                if (lines.length > 2 && lines[2].trim().length > 0)
                    root.systemArchitecture = lines[2].trim()

                if (lines.length > 3 && lines[3].trim().length > 0)
                    root.cpuModel = lines[3].trim()

                if (lines.length > 4 && lines[4].trim().length > 0)
                    root.cpuVendor = lines[4].trim()

                if (lines.length > 5 && lines[5].trim().length > 0)
                    root.cpuThreads = Number(lines[5].trim()) || 0

                if (lines.length > 6 && lines[6].trim().length > 0)
                    root.cpuGovernor = lines[6].trim()

                if (lines.length > 7 && lines[7].trim().length > 0) {
                    let minFreq = Number(lines[7].trim())
                    if (!isNaN(minFreq))
                        root.cpuMinFrequency = minFreq / 1000000
                }

                if (lines.length > 8 && lines[8].trim().length > 0) {
                    let maxFreq = Number(lines[8].trim())
                    if (!isNaN(maxFreq))
                        root.cpuMaxFrequency = maxFreq / 1000000
                }

                if (lines.length > 9 && lines[9].trim().length > 0)
                    root.gpuName = lines[9].trim()
            }
        }
    }


    // =====================
    // CPU USAGE
    // =====================

    Process {
        id: cpuProcess

        command: [
            "bash",
            "-c",
            "awk '/^cpu / {print; exit}' /proc/stat"
        ]

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                let data = text.trim().split(/\s+/)

                if (data.length < 5)
                    return

                let user = Number(data[1]) || 0
                let nice = Number(data[2]) || 0
                let system = Number(data[3]) || 0
                let idle = Number(data[4]) || 0
                let iowait = Number(data[5]) || 0
                let irq = Number(data[6]) || 0
                let softirq = Number(data[7]) || 0
                let steal = Number(data[8]) || 0

                let idleAll = idle + iowait
                let total = user + nice + system + idle + iowait + irq + softirq + steal

                if (root.lastCpuTotal > 0) {
                    let totalDiff = total - root.lastCpuTotal
                    let idleDiff = idleAll - root.lastCpuIdle

                    if (totalDiff > 0) {
                        root.cpuUsage = (1 - idleDiff / totalDiff) * 100
                        root.cpuHistory = root.pushHistory(root.cpuHistory, root.cpuUsage, 60)
                    }
                }

                root.lastCpuTotal = total
                root.lastCpuIdle = idleAll

                tempProcess.running = true
                freqProcess.running = true
            }
        }
    }


    // =====================
    // CPU TEMPERATURE
    // =====================

    Process {
        id: tempProcess

        command: [
            "bash",
            "-c",
            `
            for d in /sys/class/hwmon/*; do
                if [ "$(cat "$d/name" 2>/dev/null)" = "k10temp" ]; then
                    cat "$d/temp1_input" 2>/dev/null
                    exit
                fi
            done
            `
        ]

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                let value = Number(text.trim())
                if (!isNaN(value))
                    root.cpuTemperature = value / 1000
            }
        }
    }


    // =====================
    // CPU FREQUENCY
    // =====================

    Process {
        id: freqProcess

        command: [
            "bash",
            "-c",
            "cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq 2>/dev/null"
        ]

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                let value = Number(text.trim())
                if (!isNaN(value))
                    root.cpuFrequency = value / 1000000
            }
        }
    }


    // =====================
    // LOAD AVERAGE / UPTIME
    // =====================

    Process {
        id: loadProcess

        command: [
            "bash",
            "-c",
            "cat /proc/loadavg && echo '---' && cat /proc/uptime"
        ]

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                let parts = text.split("---")
                if (parts.length < 2)
                    return

                let loadLine = parts[0].trim().split(/\s+/)
                if (loadLine.length >= 5) {
                    root.cpuLoad1 = Number(loadLine[0]) || 0
                    root.cpuLoad5 = Number(loadLine[1]) || 0
                    root.cpuLoad15 = Number(loadLine[2]) || 0

                    let procParts = loadLine[3].split("/")
                    if (procParts.length >= 2) {
                        root.loadRunningProcesses = Number(procParts[0]) || 0
                        root.loadTotalProcesses = Number(procParts[1]) || 0
                    }
                }

                let uptimeLine = parts[1].trim().split(/\s+/)
                if (uptimeLine.length >= 1) {
                    let up = Number(uptimeLine[0]) || 0
                    root.uptimeSeconds = up
                    root.uptimeText = root.formatDuration(up)
                }
            }
        }
    }


    // =====================
    // MEMORY
    // =====================

    Process {
        id: memoryProcess

        command: [
            "bash",
            "-c",
            "awk '/^MemTotal:/ {t=$2} /^MemAvailable:/ {a=$2} /^Buffers:/ {b=$2} /^Cached:/ {c=$2} /^SwapTotal:/ {st=$2} /^SwapFree:/ {sf=$2} END {print t, a, b, c, st, sf}' /proc/meminfo"
        ]

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                let data = text.trim().split(/\s+/)

                if (data.length < 6)
                    return

                let totalKb = Number(data[0]) || 0
                let availableKb = Number(data[1]) || 0
                let buffersKb = Number(data[2]) || 0
                let cachedKb = Number(data[3]) || 0
                let swapTotalKb = Number(data[4]) || 0
                let swapFreeKb = Number(data[5]) || 0

                if (totalKb > 0) {
                    let totalBytes = totalKb * 1024
                    let usedBytes = (totalKb - availableKb) * 1024

                    root.memoryTotal = totalBytes / 1024 / 1024 / 1024
                    root.memoryAvailable = availableKb * 1024 / 1024 / 1024
                    root.memoryUsed = usedBytes / 1024 / 1024 / 1024
                    root.memoryPercent = (usedBytes / totalBytes) * 100
                }

                root.memoryBuffers = buffersKb * 1024 / 1024 / 1024
                root.memoryCached = cachedKb * 1024 / 1024 / 1024

                if (swapTotalKb > 0) {
                    let swapTotalBytes = swapTotalKb * 1024
                    let swapUsedBytes = (swapTotalKb - swapFreeKb) * 1024

                    root.memorySwapTotal = swapTotalBytes / 1024 / 1024 / 1024
                    root.memorySwapUsed = swapUsedBytes / 1024 / 1024 / 1024
                    root.memorySwapPercent = (swapUsedBytes / swapTotalBytes) * 100
                }

                root.memoryHistory = root.pushHistory(root.memoryHistory, root.memoryPercent, 60)
            }
        }
    }


    // =====================
    // AMD GPU
    // =====================

    Process {
        id: gpuProcess

        command: [
            "bash",
            "-c",
            `
            for d in /sys/class/hwmon/*; do
                if [ "$(cat "$d/name" 2>/dev/null)" = "amdgpu" ]; then
                    echo "$(cat "$d/temp1_input" 2>/dev/null)"
                    echo "$(cat "$d/power1_average" 2>/dev/null)"
                    echo "$(cat "$d/freq1_input" 2>/dev/null)"
                    break
                fi
            done

            for d in /sys/class/drm/card*/device; do
                if [ -f "$d/gpu_busy_percent" ]; then
                    cat "$d/gpu_busy_percent"
                    break
                fi
            done
            `
        ]

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                let data = text.trim().split("\n")

                if (data.length < 3)
                    return

                let temp = Number(data[0])
                let power = Number(data[1])
                let clock = Number(data[2])
                let busy = data.length >= 4 ? Number(data[3]) : NaN

                if (!isNaN(temp))
                    root.gpuTemperature = temp / 1000

                if (!isNaN(power))
                    root.gpuPower = power / 1000000

                if (!isNaN(clock))
                    root.gpuClock = clock / 1000000

                if (!isNaN(busy)) {
                    root.gpuBusyPercent = busy
                    root.gpuHistory = root.pushHistory(root.gpuHistory, root.gpuBusyPercent, 60)
                } else {
                    root.gpuHistory = root.pushHistory(root.gpuHistory, root.gpuTemperature, 60)
                }
            }
        }
    }


    // =====================
    // DISK / NVME
    // =====================

    Process {
        id: diskProcess

        command: [
            "bash",
            "-c",
            `
            df -B1 / | awk 'NR==2 {print $2, $3, $4, $5}'

            for d in /sys/class/hwmon/*; do
                if [ "$(cat "$d/name" 2>/dev/null)" = "nvme" ]; then
                    cat "$d/temp1_input" 2>/dev/null
                    exit
                fi
            done
            `
        ]

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n")
                if (lines.length < 1)
                    return

                let diskLine = lines[0].trim().split(/\s+/)
                if (diskLine.length >= 4) {
                    let total = Number(diskLine[0]) || 0
                    let used = Number(diskLine[1]) || 0
                    let available = Number(diskLine[2]) || 0
                    let percent = parseFloat(String(diskLine[3]).replace("%", "")) || 0

                    root.diskRootTotal = total / 1024 / 1024 / 1024
                    root.diskRootUsed = used / 1024 / 1024 / 1024
                    root.diskRootAvailable = available / 1024 / 1024 / 1024
                    root.diskRootPercent = percent
                }

                if (lines.length >= 2) {
                    let nvmeTemp = Number(lines[1].trim())
                    if (!isNaN(nvmeTemp))
                        root.nvmeTemperature = nvmeTemp / 1000
                }
            }
        }
    }


    // =====================
    // BATTERY
    // =====================

    Process {
        id: batteryProcess

        command: [
            "bash",
            "-c",
            `
            for d in /sys/class/power_supply/BAT*; do
                if [ -f "$d/capacity" ]; then
                    echo "$d"
                    cat "$d/capacity" 2>/dev/null
                    cat "$d/status" 2>/dev/null
                    cat "$d/power_now" 2>/dev/null || echo 0
                    cat "$d/voltage_now" 2>/dev/null || echo 0
                    cat "$d/energy_now" 2>/dev/null || echo 0
                    cat "$d/energy_full" 2>/dev/null || echo 0
                    exit
                fi
            done
            `
        ]

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n")
                if (lines.length < 2) {
                    root.batteryPresent = false
                    return
                }

                root.batteryPresent = true

                let capacity = Number(lines[1].trim())
                if (!isNaN(capacity))
                    root.batteryPercent = capacity

                if (lines.length >= 3)
                    root.batteryStatus = lines[2].trim()

                root.batteryCharging = root.batteryStatus === "Charging" || root.batteryStatus === "Full"

                if (lines.length >= 4) {
                    let powerNow = Number(lines[3].trim())
                    if (!isNaN(powerNow))
                        root.batteryPowerW = powerNow / 1000000
                }

                if (lines.length >= 5) {
                    let voltageNow = Number(lines[4].trim())
                    if (!isNaN(voltageNow))
                        root.batteryVoltageV = voltageNow / 1000000
                }

                if (lines.length >= 6) {
                    let energyNow = Number(lines[5].trim())
                    if (!isNaN(energyNow))
                        root.batteryEnergyNow = energyNow / 1000000
                }

                if (lines.length >= 7) {
                    let energyFull = Number(lines[6].trim())
                    if (!isNaN(energyFull))
                        root.batteryEnergyFull = energyFull / 1000000
                }

                if (root.batteryEnergyNow > 0 && root.batteryPowerW > 0) {
                    // energy_now / power_now => hours, then convert to seconds
                    let seconds = (root.batteryEnergyNow / root.batteryPowerW) * 3600
                    root.batterySecondsRemaining = seconds
                    root.batteryTimeRemainingText = root.formatDuration(seconds)
                } else {
                    root.batterySecondsRemaining = 0
                    root.batteryTimeRemainingText = ""
                }
            }
        }
    }


    // =====================
    // NETWORK
    // =====================

    Process {
        id: networkProcess

        command: [
            "bash",
            "-c",
            `
            awk 'BEGIN {rx=0; tx=0}
                 /:/ && $1 != "lo:" {
                     rx += $2
                     tx += $10
                 }
                 END {print rx, tx}' /proc/net/dev
            `
        ]

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                let data = text.trim().split(/\s+/)

                if (data.length < 2)
                    return

                let rxBytes = Number(data[0]) || 0
                let txBytes = Number(data[1]) || 0
                let now = Date.now() / 1000

                root.networkRxBytes = rxBytes
                root.networkTxBytes = txBytes

                if (root.lastNetTime > 0) {
                    let dt = now - root.lastNetTime
                    if (dt > 0) {
                        root.networkDownloadSpeed = (rxBytes - root.lastNetRx) / dt
                        root.networkUploadSpeed = (txBytes - root.lastNetTx) / dt

                        root.networkHistory = root.pushHistory(
                            root.networkHistory,
                            {
                                down: root.networkDownloadSpeed,
                                up: root.networkUploadSpeed
                            },
                            60
                        )
                    }
                }

                root.lastNetRx = rxBytes
                root.lastNetTx = txBytes
                root.lastNetTime = now
            }
        }
    }


    // =====================
    // TOP PROCESSES
    // =====================

    Process {
        id: topCpuProcess

        command: [
            "bash",
            "-c",
            "ps -eo pid=,comm=,%cpu= --sort=-%cpu | head -n 6"
        ]

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n").filter(l => l.trim().length > 0)
                let out = []

                for (let i = 0; i < lines.length; i++) {
                    let p = lines[i].trim().split(/\s+/)
                    if (p.length >= 3) {
                        out.push({
                            pid: Number(p[0]) || 0,
                            name: p[1] || "unknown",
                            cpu: Number(p[2]) || 0
                        })
                    }
                }

                root.topCpuProcesses = out
            }
        }
    }

    Process {
        id: topMemoryProcess

        command: [
            "bash",
            "-c",
            "ps -eo pid=,comm=,%mem= --sort=-%mem | head -n 6"
        ]

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n").filter(l => l.trim().length > 0)
                let out = []

                for (let i = 0; i < lines.length; i++) {
                    let p = lines[i].trim().split(/\s+/)
                    if (p.length >= 3) {
                        out.push({
                            pid: Number(p[0]) || 0,
                            name: p[1] || "unknown",
                            mem: Number(p[2]) || 0
                        })
                    }
                }

                root.topMemoryProcesses = out
            }
        }
    }


    // =====================
    // UPDATE LOOP
    // =====================

    Timer {
        interval: 1000
        repeat: true
        running: root.active
        triggeredOnStart: true

        onTriggered: {
            root.tickCount += 1

            updateCPU()
            updateMemory()
            updateGPU()
            updateLoad()
            updateNetwork()

            if (root.tickCount % 5 === 0) {
                updateDisk()
                updateBattery()
                updateTopCpuProcesses()
                updateTopMemoryProcesses()
            }

            if (root.tickCount % 60 === 0) {
                updateMeta()
            }
        }
    }

    Component.onCompleted: {
        console.log("[SystemService] started")

        updateMeta()
        updateCPU()
        updateMemory()
        updateGPU()
        updateLoad()
        updateDisk()
        updateBattery()
        updateNetwork()
        updateTopCpuProcesses()
        updateTopMemoryProcesses()
    }
}
