pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.UPower
import Nilastia.Config
import qs.components
import qs.modules.bar.popouts // Need to import this module so the Wrapper type is the same as others
import qs.modules.drawers as Drawers

Item {
    id: root

    required property ShellScreen screen
    required property real borderThickness

    readonly property alias content: content
    property real offsetScale: x > 0 || content.hasCurrent ? 0 : 1

    visible: width > 0 && height > 0
    clip: true

    implicitWidth: content.implicitWidth * (1 - offsetScale)
    implicitHeight: content.implicitHeight

    x: content.isDetached ? (parent.width - content.nonAnimWidth) / 2 : 0
    y: {
        if (content.isDetached)
            return (parent.height - content.nonAnimHeight) / 2;

        const off = content.currentCenter - borderThickness - content.nonAnimHeight / 2;
        const diff = parent.height - Math.floor(off + content.nonAnimHeight);
        if (diff < 0)
            return off + diff;
        return Math.max(off, 0);
    }

    Behavior on offsetScale {
        Anim {}
    }

    Behavior on x {
        Anim {
            duration: content.animLength
            easing: content.animCurve
        }
    }

    Behavior on y {
        enabled: root.offsetScale < 1

        Anim {
            duration: content.animLength
            easing: content.animCurve
        }
    }

    Wrapper {
        id: content

        screen: root.screen
        offsetScale: root.offsetScale

        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.leftMargin: (-implicitWidth - 5) * root.offsetScale

        layer.enabled: root.visible && root.offsetScale > 0 && root.offsetScale < 1
            && GlobalConfig.appearance.motionBlur.enabled
            && !(GlobalConfig.appearance.motionBlur.disableOnBattery && UPower.onBattery)
        layer.smooth: true
        layer.textureSize: Qt.size(Math.max(1, Math.ceil(width * 0.75)), Math.max(1, Math.ceil(height * 0.75)))
        layer.effect: Drawers.MotionBlur {
            progress: root.offsetScale
            axis: Qt.point(1, 0)
        }
    }
}
