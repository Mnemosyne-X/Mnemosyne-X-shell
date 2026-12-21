import QtQuick 6.10
import QtQuick.Controls 6.10
import QtQuick.Layouts 6.10

import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire

import "../../../ui"

ScrollView {
    id: root

    clip: true
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
    ScrollBar.vertical.policy: ScrollBar.AsNeeded

    readonly property bool wide: root.width > 1000

    function two(n) {
        return n < 10 ? "0" + n : String(n)
    }

    function formatTime(seconds) {
        if (seconds === undefined || seconds === null || isNaN(seconds) || seconds < 0)
            return "0:00"

        var s = Math.floor(seconds)
        var h = Math.floor(s / 3600)
        var m = Math.floor((s % 3600) / 60)
        var sec = s % 60

        if (h > 0)
            return h + ":" + two(m) + ":" + two(sec)

        return m + ":" + two(sec)
    }

    ColumnLayout {
        width: root.availableWidth
        spacing: 14

        Header {
            Layout.fillWidth: true
            title: "Media"
            subtitle: "Players, outputs, and live stream control"
            meta: Pipewire.ready ? "PipeWire ready" : "Audio graph loading…"
        }

        Surface {
            Layout.fillWidth: true
            padding: 14
            hoverable: true

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10

                Text {
                    text: "Now Playing"
                    color: "#A3A3A3"
                    font.pixelSize: 12
                    font.bold: true
                    font.letterSpacing: 1.1
                    font.capitalization: Font.AllUppercase
                }

                Repeater {
                    model: Mpris.players

                    delegate: PlayerCard {
                        player: modelData
                        Layout.fillWidth: true
                    }
                }

                Text {
                    visible: (Mpris.players.count || 0) === 0
                    text: "No MPRIS players found"
                    color: "#8A8A8A"
                    font.pixelSize: 13
                }
            }
        }

        Surface {
            Layout.fillWidth: true
            padding: 14
            hoverable: true

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: "Output devices"
                        color: "#A3A3A3"
                        font.pixelSize: 12
                        font.bold: true
                        font.letterSpacing: 1.1
                        font.capitalization: Font.AllUppercase
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "Speakers, Bluetooth, HDMI"
                        color: "#666666"
                        font.pixelSize: 12
                    }
                }

                OutputCard {
                    visible: Pipewire.defaultAudioSink !== null
                    sink: Pipewire.defaultAudioSink
                }

                Text {
                    visible: Pipewire.defaultAudioSink === null
                    text: Pipewire.ready ? "No default audio sink available" : "Audio graph is still loading"
                    color: "#8A8A8A"
                    font.pixelSize: 13
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: root.wide ? 2 : 1
                    columnSpacing: 12
                    rowSpacing: 12

                    Repeater {
                        model: Pipewire.nodes

                        delegate: SinkCard {
                            node: modelData
                            Layout.fillWidth: true
                        }
                    }
                }
            }
        }

        Surface {
            Layout.fillWidth: true
            padding: 14
            hoverable: true

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: "Application streams"
                        color: "#A3A3A3"
                        font.pixelSize: 12
                        font.bold: true
                        font.letterSpacing: 1.1
                        font.capitalization: Font.AllUppercase
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "Per-app volume"
                        color: "#666666"
                        font.pixelSize: 12
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: root.wide ? 2 : 1
                    columnSpacing: 12
                    rowSpacing: 12

                    Repeater {
                        model: Pipewire.nodes

                        delegate: StreamCard {
                            node: modelData
                            Layout.fillWidth: true
                        }
                    }
                }

                Text {
                    visible: Pipewire.ready && (Pipewire.nodes.count || 0) === 0
                    text: "No PipeWire nodes found"
                    color: "#8A8A8A"
                    font.pixelSize: 13
                }
            }
        }
    }

    component IconButton: Rectangle {
        id: btn

        property string glyph: "•"
        property bool enabled: true
        signal clicked()

        width: 34
        height: 34
        radius: 8
        color: enabled ? "#111111" : "#0B0B0B"
        border.width: 1
        border.color: enabled ? "#2A2A2A" : "#1A1A1A"
        opacity: enabled ? 1.0 : 0.45

        Text {
            anchors.centerIn: parent
            text: btn.glyph
            color: "white"
            font.pixelSize: 16
            font.bold: true
        }

        MouseArea {
            anchors.fill: parent
            enabled: btn.enabled
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }

    component OutputSlider: Slider {
        id: s

        from: 0
        to: 1
        stepSize: 0.01

        background: Rectangle {
            implicitHeight: 6
            radius: 3
            color: "#242424"

            Rectangle {
                width: s.visualPosition * parent.width
                height: parent.height
                radius: parent.radius
                color: "white"
            }
        }

        handle: Rectangle {
            x: s.leftPadding + s.visualPosition * (s.availableWidth - width)
            y: s.topPadding + s.availableHeight / 2 - height / 2
            width: 14
            height: 14
            radius: 7
            color: "white"
            border.width: 1
            border.color: "#000000"
        }
    }

    component PlayerCard: Surface {
        id: card

        property var player: null

        padding: 14
        hoverable: true
        fillColor: card.player && card.player.isPlaying ? "#141414" : "#101010"
        borderColor: card.player && card.player.isPlaying ? "#3A3A3A" : "#242424"

        Timer {
            interval: 1000
            repeat: true
            running: card.player && card.player.isPlaying && card.player.positionSupported
            onTriggered: card.player.positionChanged()
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    width: 72
                    height: 72
                    radius: 12
                    color: "#1A1A1A"
                    border.width: 1
                    border.color: "#2A2A2A"
                    clip: true

                    Image {
                        anchors.fill: parent
                        source: card.player && card.player.trackArtUrl ? card.player.trackArtUrl : ""
                        visible: source.length > 0
                        fillMode: Image.PreserveAspectCrop
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: !card.player || !card.player.trackArtUrl || card.player.trackArtUrl.length === 0
                        text: "♪"
                        color: "white"
                        font.pixelSize: 26
                        font.bold: true
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Text {
                        text: card.player ? (card.player.trackTitle || "Unknown Title") : "No player"
                        color: "white"
                        font.pixelSize: 18
                        font.bold: true
                        wrapMode: Text.WordWrap
                        elide: Text.ElideRight
                    }

                    Text {
                        text: card.player ? (card.player.trackArtist || "Unknown Artist") : ""
                        color: "#A3A3A3"
                        font.pixelSize: 13
                        elide: Text.ElideRight
                    }

                    Text {
                        text: card.player ? (card.player.trackAlbum || "Unknown Album") : ""
                        color: "#666666"
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                }

                Text {
                    text: card.player && card.player.isPlaying ? "Playing" : "Paused"
                    color: card.player && card.player.isPlaying ? "#FFFFFF" : "#8A8A8A"
                    font.pixelSize: 12
                    font.bold: true
                    horizontalAlignment: Text.AlignRight
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 6
                radius: 3
                color: "#242424"

                Rectangle {
                    width: parent.width * (
                        card.player && card.player.length > 0
                        ? Math.max(0, Math.min(1, card.player.position / card.player.length))
                        : 0
                    )
                    height: parent.height
                    radius: parent.radius
                    color: "white"

                    Behavior on width {
                        NumberAnimation { duration: 180 }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: card.player ? (formatTime(card.player.position) + " / " + formatTime(card.player.length)) : "0:00 / 0:00"
                    color: "#8A8A8A"
                    font.pixelSize: 12
                }

                Item { Layout.fillWidth: true }

                IconButton {
                    glyph: "⏮"
                    enabled: card.player && card.player.canGoPrevious
                    onClicked: card.player.previous()
                }

                IconButton {
                    glyph: "−10"
                    enabled: card.player && card.player.canSeek
                    onClicked: card.player.seek(-10)
                }

                IconButton {
                    glyph: card.player && card.player.isPlaying ? "⏸" : "▶"
                    enabled: card.player && card.player.canTogglePlaying
                    onClicked: card.player.togglePlaying()
                }

                IconButton {
                    glyph: "+10"
                    enabled: card.player && card.player.canSeek
                    onClicked: card.player.seek(10)
                }

                IconButton {
                    glyph: "⏭"
                    enabled: card.player && card.player.canGoNext
                    onClicked: card.player.next()
                }

                IconButton {
                    glyph: "⏹"
                    enabled: card.player && card.player.canControl
                    onClicked: card.player.stop()
                }

                IconButton {
                    glyph: "↺"
                    enabled: card.player && card.player.canRaise
                    onClicked: card.player.raise()
                }
            }

            OutputSlider {
                Layout.fillWidth: true
                visible: card.player && card.player.volumeSupported && card.player.canControl
                enabled: visible
                value: card.player ? card.player.volume : 1.0

                onMoved: {
                    if (card.player && card.player.volumeSupported && card.player.canControl)
                        card.player.volume = value
                }
            }

            Text {
                visible: card.player && card.player.volumeSupported && card.player.canControl
                text: "Player volume: " + Math.round((card.player ? card.player.volume : 1.0) * 100) + "%"
                color: "#8A8A8A"
                font.pixelSize: 12
            }

            Text {
                visible: card.player && !card.player.volumeSupported
                text: "Volume control not supported by this player"
                color: "#666666"
                font.pixelSize: 12
            }
        }
    }

    component OutputCard: Surface {
        id: card

        property var sink: null

        padding: 12
        hoverable: true
        fillColor: "#101010"
        borderColor: "#242424"

        PwObjectTracker {
            objects: [card.sink]
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        text: card.sink ? (card.sink.description || card.sink.nickname || "Default output") : "No output"
                        color: "white"
                        font.pixelSize: 15
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    Text {
                        text: card.sink && card.sink.audio && card.sink.audio.muted ? "Muted" : "Active"
                        color: "#8A8A8A"
                        font.pixelSize: 12
                    }
                }

                IconButton {
                    glyph: card.sink && card.sink.audio && card.sink.audio.muted ? "U" : "M"
                    enabled: card.sink && card.sink.audio
                    onClicked: {
                        if (card.sink && card.sink.audio)
                            card.sink.audio.muted = !card.sink.audio.muted
                    }
                }
            }

            OutputSlider {
                Layout.fillWidth: true
                enabled: card.sink && card.sink.audio
                visible: enabled
                value: card.sink && card.sink.audio ? card.sink.audio.volume : 1.0

                onMoved: {
                    if (card.sink && card.sink.audio)
                        card.sink.audio.volume = value
                }
            }

            Text {
                visible: card.sink && card.sink.audio
                text: "Output volume: " + Math.round((card.sink && card.sink.audio ? card.sink.audio.volume : 1.0) * 100) + "%"
                color: "#8A8A8A"
                font.pixelSize: 12
            }

            Text {
                visible: card.sink
                text: "Click to set as default output"
                color: "#666666"
                font.pixelSize: 11
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (card.sink)
                        Pipewire.preferredDefaultAudioSink = card.sink
                }
            }
        }
    }

    component SinkCard: Surface {
        id: card

        property var node: null

        visible: card.node && card.node.audio && card.node.isSink && !card.node.isStream
        padding: 12
        hoverable: true
        fillColor: "#101010"
        borderColor: "#242424"

        PwObjectTracker {
            objects: [card.node]
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        text: card.node ? (card.node.description || card.node.nickname || "Output") : "Output"
                        color: "white"
                        font.pixelSize: 15
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    Text {
                        text: card.node && card.node.properties
                              ? (card.node.properties["application.name"] || card.node.properties["media.name"] || "")
                              : ""
                        visible: text.length > 0
                        color: "#8A8A8A"
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                }

                Text {
                    text: card.node && card.node.audio && card.node.audio.muted ? "Muted" : "Active"
                    color: card.node && card.node.audio && card.node.audio.muted ? "#8A8A8A" : "#FFFFFF"
                    font.pixelSize: 12
                    font.bold: true
                }
            }

            OutputSlider {
                Layout.fillWidth: true
                enabled: card.node && card.node.audio
                visible: enabled
                value: card.node && card.node.audio ? card.node.audio.volume : 1.0

                onMoved: {
                    if (card.node && card.node.audio)
                        card.node.audio.volume = value
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Volume: " + Math.round((card.node && card.node.audio ? card.node.audio.volume : 1.0) * 100) + "%"
                    color: "#8A8A8A"
                    font.pixelSize: 12
                }

                Item { Layout.fillWidth: true }

                IconButton {
                    glyph: "⟲"
                    enabled: card.node
                    onClicked: {
                        if (card.node)
                            Pipewire.preferredDefaultAudioSink = card.node
                    }
                }

                IconButton {
                    glyph: card.node && card.node.audio && card.node.audio.muted ? "U" : "M"
                    enabled: card.node && card.node.audio
                    onClicked: {
                        if (card.node && card.node.audio)
                            card.node.audio.muted = !card.node.audio.muted
                    }
                }
            }
        }
    }

    component StreamCard: Surface {
        id: card

        property var node: null

        visible: card.node && card.node.isStream && card.node.audio && !card.node.isSink
        padding: 12
        hoverable: true
        fillColor: "#101010"
        borderColor: "#242424"

        PwObjectTracker {
            objects: [card.node]
        }

        readonly property string appName: {
            if (!card.node || !card.node.properties)
                return "Stream"

            return card.node.properties["application.name"]
                    || card.node.properties["media.name"]
                    || card.node.description
                    || "Stream"
        }

        readonly property string mediaLine: {
            if (!card.node || !card.node.properties)
                return ""

            return card.node.properties["media.title"]
                    || card.node.properties["media.artist"]
                    || ""
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        text: card.appName
                        color: "white"
                        font.pixelSize: 15
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    Text {
                        text: card.mediaLine
                        visible: card.mediaLine.length > 0
                        color: "#8A8A8A"
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }

                    Text {
                        text: card.node && card.node.description ? card.node.description : ""
                        color: "#666666"
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }

                Text {
                    text: card.node && card.node.audio && card.node.audio.muted ? "Muted" : "Live"
                    color: card.node && card.node.audio && card.node.audio.muted ? "#8A8A8A" : "#FFFFFF"
                    font.pixelSize: 12
                    font.bold: true
                }
            }

            OutputSlider {
                Layout.fillWidth: true
                enabled: card.node && card.node.audio
                visible: enabled
                value: card.node && card.node.audio ? card.node.audio.volume : 1.0

                onMoved: {
                    if (card.node && card.node.audio)
                        card.node.audio.volume = value
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                visible: card.node && card.node.audio

                Text {
                    text: "Stream volume: " + Math.round((card.node && card.node.audio ? card.node.audio.volume : 1.0) * 100) + "%"
                    color: "#8A8A8A"
                    font.pixelSize: 12
                }

                Item { Layout.fillWidth: true }

                IconButton {
                    glyph: card.node && card.node.audio && card.node.audio.muted ? "U" : "M"
                    enabled: card.node && card.node.audio
                    onClicked: {
                        if (card.node && card.node.audio)
                            card.node.audio.muted = !card.node.audio.muted
                    }
                }
            }
        }
    }
}
