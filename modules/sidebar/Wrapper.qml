pragma ComponentBehavior: Bound

import "../drawers" as Drawers
import QtQuick
import Quickshell.Services.UPower
import Nilastia
import Nilastia.Config
import qs.components

Item {
    id: root

    required property ScreenState screenState
    readonly property Props props: Props {}

    readonly property bool shouldBeActive: screenState.sidebar && Config.sidebar.enabled
    property real offsetScale: shouldBeActive ? 0 : 1

    visible: offsetScale < 1
    anchors.rightMargin: (-implicitWidth - 5) * offsetScale
    implicitWidth: Tokens.sizes.sidebar.width
    opacity: 1 - offsetScale

    Behavior on offsetScale {
        Anim {}
    }

    Loader {
        id: content

        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.leftMargin: Tokens.padding.large
        anchors.margins: CUtils.clamp(anchors.leftMargin - Config.border.thickness, 0, anchors.leftMargin)
        anchors.bottomMargin: 0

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
            implicitWidth: Tokens.sizes.sidebar.width - content.anchors.leftMargin - content.anchors.margins
            props: root.props
            screenState: root.screenState
        }
    }
}
