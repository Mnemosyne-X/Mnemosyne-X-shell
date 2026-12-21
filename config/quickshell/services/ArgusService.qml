pragma Singleton

import QtQuick 6.10
import Quickshell
import Quickshell.Io

Singleton {
id: root


// ============================================================
// Configuration
// ============================================================

readonly property string argusRoot: Quickshell.env("HOME") + "/.local/bin/argus"

// ============================================================
// State
// ============================================================

property bool launching: false
property string lastLaunchedTitle: ""
property string lastLaunchedPath: ""

signal launched(string title, string path)

// ============================================================
// Script catalog
// ============================================================

readonly property var sections: [
    {
        title: "Maintenance",
        subtitle: "Health, update, and cleanup",
        items: [
            {
                title: "Doctor",
                path: "maintenance/doctor.sh",
                desc: "Check for broken config and missing pieces."
            },
            {
                title: "Health",
                path: "maintenance/health.sh",
                desc: "Quick system health snapshot."
            },
            {
                title: "Update",
                path: "maintenance/update.sh",
                desc: "Refresh packages and maintenance tasks."
            }
        ]
    },

    {
        title: "Cleanup",
        subtitle: "Remove junk and stale files",
        items: [
            {
                title: "System",
                path: "cleanup/system.sh",
                desc: "System cleanup routines."
            },
            {
                title: "Temp",
                path: "cleanup/tmp.sh",
                desc: "Purge temporary files and stale leftovers."
            }
        ]
    },

    {
        title: "Logs",
        subtitle: "Inspect journal and traces",
        items: [
            {
                title: "Journal",
                path: "logs/journal.sh",
                desc: "Inspect filtered system logs in Kitty."
            }
        ]
    },

    {
        title: "Network",
        subtitle: "DNS and link overview",
        items: [
            {
                title: "DNS",
                path: "network/dns.sh",
                desc: "DNS troubleshooting and configuration checks."
            },
            {
                title: "Overview",
                path: "network/overview.sh",
                desc: "Network status, interfaces, and routing."
            }
        ]
    },

    {
        title: "Packages",
        subtitle: "Search, cache, and orphans",
        items: [
            {
                title: "Cache",
                path: "packages/cache.sh",
                desc: "Package cache maintenance."
            },
            {
                title: "Orphans",
                path: "packages/orphans.sh",
                desc: "Find and handle orphaned packages."
            },
            {
                title: "Search",
                path: "packages/search.sh",
                desc: "Search package names and descriptions."
            }
        ]
    },

    {
        title: "Security",
        subtitle: "Firewall, ports, services, VPN",
        items: [
            {
                title: "Audit",
                path: "security/audit.sh",
                desc: "Security audit helpers and checks."
            },
            {
                title: "Firewall",
                path: "security/firewall.sh",
                desc: "Firewall status and rules."
            },
            {
                title: "Ports",
                path: "security/ports.sh",
                desc: "Inspect open ports and listeners."
            },
            {
                title: "Services",
                path: "security/services.sh",
                desc: "Inspect security-relevant services."
            },
            {
                title: "VPN",
                path: "security/vpn.sh",
                desc: "Inspect VPN status and connectivity."
            }
        ]
    }
]

// ============================================================
// Process
// ============================================================

Process {
    id: launcher
    running: false

    stdout: StdioCollector {
        onStreamFinished: {
            root.launching = false
        }
    }
}

// ============================================================
// Helpers
// ============================================================

function fullPath(relativePath) {
    if (!relativePath)
        return ""

    return root.argusRoot + "/" + relativePath
}

function launch(relativePath, title) {
    if (!relativePath)
        return

    root.lastLaunchedTitle = title || relativePath
    root.lastLaunchedPath = relativePath

    launcher.command = [
        "kitty",
        "-e",
        "bash",
        "-lc",
        "cd \"" + root.argusRoot + "\" && exec bash \"./" + relativePath + "\""
    ]

    root.launching = true
    launcher.running = true

    root.launched(root.lastLaunchedTitle, root.lastLaunchedPath)
}

function launchItem(item) {
    if (!item || !item.path)
        return

    launch(item.path, item.title || item.path)
}

function sectionByTitle(name) {
    if (!name)
        return null

    for (var i = 0; i < root.sections.length; i++) {
        if (root.sections[i].title === name)
            return root.sections[i]
    }

    return null
}

function allItems() {
    var out = []

    for (var i = 0; i < root.sections.length; i++) {
        var section = root.sections[i]

        for (var j = 0; j < section.items.length; j++) {
            out.push(section.items[j])
        }
    }

    return out
}

function sectionCount() {
    return root.sections.length
}

function scriptCount() {
    var count = 0

    for (var i = 0; i < root.sections.length; i++) {
        count += root.sections[i].items.length
    }

    return count
}


}
