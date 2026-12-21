pragma Singleton

import QtQuick 6.10

QtObject {
    property color background: "#050505"
    property color surface: "#0C0C0C"
    property color surfaceRaised: "#111111"
    property color surfaceHover: "#151515"

    property color border: "#232323"
    property color borderStrong: "#3A3A3A"

    property color textPrimary: "#F2F2F2"
    property color textSecondary: "#9A9A9A"
    property color textMuted: "#646464"

    property color accent: "#FFFFFF"

    property int radiusSmall: 8
    property int radiusMedium: 12
    property int radiusLarge: 16

    property int padXS: 6
    property int padS: 10
    property int padM: 14
    property int padL: 18
    property int padXL: 22

    property int gapXS: 4
    property int gapS: 8
    property int gapM: 12
    property int gapL: 16

    property int animationFast: 120
    property int animationNormal: 180
    property int animationSlow: 240
}
