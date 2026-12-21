//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QSG_RENDER_LOOP=threaded
//@ pragma Env QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000

import Quickshell
import QtQuick 6.10

import "modules/panel"
import "modules/dashboard"


ShellRoot {

    id: root


    Panel {
        id: panel
    }


    Dashboard {
        id: dashboard
    }


    Component.onCompleted: {
        console.log("[Mnemosyne-Shell] Loaded")
    }
}
