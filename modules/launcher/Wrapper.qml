pragma ComponentBehavior: Bound

import "../drawers" as Drawers
import QtQuick
import Quickshell.Services.UPower
import Quickshell
import Nilastia.Config
import qs.components
import qs.modules.launcher.services

Item {
    id: root

    required property ShellScreen screen
    required property ScreenState screenState
    required property var panels

    readonly property bool shouldBeActive: screenState.launcher && Config.launcher.enabled

    readonly property real maxHeight: {
        let max = screen.height - Config.border.thickness * 2 + Tokens.padding.extraLarge;
        if (screenState.dashboard)
            max -= panels.dashboard.nonAnimHeight;
        return max;
    }

    property real offsetScale: shouldBeActive ? 0 : 1

    onShouldBeActiveChanged: {
        if (shouldBeActive)
            implicitHeight = Qt.binding(() => content.implicitHeight);
        else
            implicitHeight = implicitHeight; // Break binding during close anim
    }

    visible: offsetScale < 1
    y: parent ? parent.height - implicitHeight + (implicitHeight + 5) * offsetScale : 0
    height: implicitHeight
    width: implicitWidth
    implicitHeight: content.implicitHeight
    implicitWidth: content.implicitWidth || 630 // Hard coded fallback for first open
    opacity: 1 - offsetScale

    Component.onCompleted: Qt.callLater(() => Apps) // Load apps on init

    Behavior on offsetScale {
        Anim {
            duration: 360
            easing.type: Easing.OutQuart
        }
    }

    Loader {
        id: content

        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter

        asynchronous: true
        active: true
        visible: root.visible

        layer.enabled: root.visible
            && root.offsetScale > 0 && root.offsetScale < 1
            && GlobalConfig.appearance.motionBlur.enabled
            && !(GlobalConfig.appearance.motionBlur.disableOnBattery && UPower.onBattery)
        layer.smooth: true
        layer.textureSize: Qt.size(Math.max(1, Math.ceil(width * 0.75)), Math.max(1, Math.ceil(height * 0.75)))
        layer.effect: Drawers.MotionBlur {
            progress: root.offsetScale
            axis: Qt.point(0, 1)
        }

        sourceComponent: Content {
            screenState: root.screenState
            panels: root.panels
            maxHeight: root.maxHeight
        }
    }
}
