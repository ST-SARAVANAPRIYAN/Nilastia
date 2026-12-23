import QtQuick
import Quickshell.Services.UPower
import Nilastia.Config
import qs.components
import "../../modules/drawers" as Drawers

Flickable {
    id: root

    property bool doneFakeFlick

    maximumFlickVelocity: 3000

    layer.enabled: visible && Math.abs(verticalVelocity) > 60
        && GlobalConfig.appearance.motionBlur.enabled
        && !(GlobalConfig.appearance.motionBlur.disableOnBattery && UPower.onBattery)
    layer.smooth: true
    layer.textureSize: Qt.size(Math.max(1, Math.ceil(width * 0.75)), Math.max(1, Math.ceil(height * 0.75)))
    layer.effect: Drawers.MotionBlur {
        progress: Math.min(1, Math.abs(root.verticalVelocity) / 2400) * 0.5
        axis: Qt.point(0, 1)
    }

    rebound: Transition {
        onRunningChanged: {
            if (!running && !root.doneFakeFlick) {
                root.doneFakeFlick = true;
                root.flick(1, 1);
                root.flick(-1, -1);
                Qt.callLater(() => root.cancelFlick());
            }
        }

        Anim {
            properties: "x,y"
        }
    }

    Timer {
        running: root.doneFakeFlick
        interval: 10
        onTriggered: root.doneFakeFlick = false
    }
}
