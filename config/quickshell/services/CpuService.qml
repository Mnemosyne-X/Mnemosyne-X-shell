pragma Singleton

import QtQuick 6.10

QtObject {

    id: root


    property string model: "AMD Ryzen 5 8645HS"


    property real usage: 0
    property real temperature: 42
    property real frequency: 0
    property real power: 0


    property int processes: 0
    property int threads: 12


    property string uptime: "0h"


    property var coreUsage: [
        0,0,0,0,
        0,0,0,0,
        0,0,0,0
    ]
}
