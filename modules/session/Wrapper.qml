pragma ComponentBehavior: Bound

import "../drawers" as Drawers
import QtQuick
import Quickshell.Services.UPower
import Nilastia.Config
import qs.components

Item {
    id: root

    required property ScreenState screenState
    required property bool sidebarVisible
    readonly property real nonAnimWidth: content.implicitWidth

    readonly property bool shouldBeActive: screenState.session && Config.session.enabled
    property real offsetScale: shouldBeActive ? 0 : 1
    property real sidebarOffset: sidebarVisible ? 14 : 0

    visible: offsetScale < 1
    property real lastWidth: 200
    onImplicitWidthChanged: {
        if (implicitWidth > 0) {
            lastWidth = implicitWidth;
        }
    }
    anchors.rightMargin: (-lastWidth - 5 - sidebarOffset) * offsetScale
    implicitWidth: content.implicitWidth || lastWidth
    implicitHeight: content.implicitHeight || 510 // Hard coded fallback for first open
    opacity: 1 - offsetScale

    Behavior on offsetScale {
        Anim {}
    }

    Loader {
        id: content

        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left

        active: root.shouldBeActive || root.visible

        layer.enabled: root.visible
            && root.offsetScale > 0 && root.offsetScale < 1
            && GlobalConfig.appearance.motionBlur.enabled
            && !(GlobalConfig.appearance.motionBlur.disableOnBattery && UPower.onBattery)
        layer.smooth: true
        layer.textureSize: Qt.size(Math.max(1, Math.ceil(width * 0.75)), Math.max(1, Math.ceil(height * 0.75)))
        layer.effect: Drawers.MotionBlur {
            progress: root.offsetScale
            axis: Qt.point(1, 0)
        }

        sourceComponent: Content {
            screenState: root.screenState
        }
    }
}
