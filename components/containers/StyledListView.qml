import QtQuick
import qs.components
import qs.services
import "../../modules/drawers" as Drawers

ListView {
    id: root

    property bool doneFakeFlick
    property real extraBlurProgress: 0

    readonly property bool _motionBlurAllowed: ShellState.motionBlurAllowed
    readonly property bool _flickingBlur: Math.abs(verticalVelocity) > 60
    readonly property bool _extraBlur: extraBlurProgress > 0.001 && extraBlurProgress < 0.999

    maximumFlickVelocity: 3000

    layer.enabled: visible && (_flickingBlur || _extraBlur) && _motionBlurAllowed
    layer.smooth: true
    layer.textureSize: Qt.size(Math.max(1, Math.ceil(width * ShellState.motionBlurFboScale)), Math.max(1, Math.ceil(height * ShellState.motionBlurFboScale)))
    layer.effect: Drawers.MotionBlur {
        progress: root._flickingBlur
            ? Math.min(1, Math.abs(root.verticalVelocity) / 2400) * 0.5
            : root.extraBlurProgress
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
