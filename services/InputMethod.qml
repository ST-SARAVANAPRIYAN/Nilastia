pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool available: false
    property string currentIm: ""
    readonly property bool isJapanese: currentIm.toLowerCase().includes("mozc")
        || currentIm.toLowerCase().includes("anthy")
        || currentIm.toLowerCase().includes("kkc")
        || currentIm.toLowerCase().includes("skk")
    readonly property string shortLabel: isJapanese ? "あ" : "EN"

    function refresh(): void {
        if (!queryProc.running)
            queryProc.running = true;
    }

    function toggle(): void {
        if (!toggleProc.running)
            toggleProc.running = true;
    }

    function openConfig(): void {
        Quickshell.execDetached(["fcitx5-configtool"]);
    }

    Component.onCompleted: refresh()

    Timer {
        interval: 3000
        repeat: true
        running: true
        onTriggered: root.refresh()
    }

    Process {
        id: queryProc
        command: ["fcitx5-remote", "-n"]
        stdout: StdioCollector {
            onStreamFinished: {
                const name = text.trim();
                if (name.length > 0) {
                    root.available = true;
                    root.currentIm = name;
                } else {
                    root.available = false;
                    root.currentIm = "";
                }
            }
        }
        onExited: exitCode => {
            if (exitCode !== 0) {
                root.available = false;
                root.currentIm = "";
            }
        }
    }

    Process {
        id: toggleProc
        command: ["fcitx5-remote", "-t"]
        onExited: root.refresh()
    }
}
