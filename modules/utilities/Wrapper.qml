pragma ComponentBehavior: Bound

import "../drawers" as Drawers
import QtQuick
import Quickshell
import Quickshell.Services.UPower
import Nilastia
import Nilastia.Config
import qs.components
import qs.modules.sidebar as Sidebar
import qs.modules.bar.popouts as BarPopouts
import qs.services

Item {
    id: root

    required property ScreenState screenState
    required property Sidebar.Wrapper sidebar
    required property BarPopouts.Wrapper popouts
    property real horizontalStretch
    property matrix4x4 deformMatrix

    readonly property PersistentProperties props: PersistentProperties {
        property bool recordingListExpanded: false
        property string recordingConfirmDelete
        property string recordingMode

        reloadableId: "utilities"
    }
    readonly property bool shouldBeActive: screenState.sidebar || (screenState.utilities && Config.utilities.enabled && !(screenState.session && Config.session.enabled))
    readonly property real totalPadding: content.anchors.margins + CUtils.clamp(content.anchors.margins - Config.border.thickness, 0, content.anchors.margins)
    readonly property real nonAnimHeight: ((content.item as Content)?.nonAnimHeight ?? 0) + totalPadding
    property real offsetScale: shouldBeActive ? 0 : 1
    property real sidebarLerp

    visible: offsetScale < 1
    y: parent ? parent.height - (nonAnimHeight || implicitHeight) + ((nonAnimHeight || implicitHeight) + 5) * offsetScale : 0
    height: implicitHeight
    width: implicitWidth
    implicitHeight: content.implicitHeight + totalPadding
    implicitWidth: sidebar.width * (1 - sidebar.offsetScale) * horizontalStretch * sidebarLerp + Tokens.sizes.utilities.width * (1 - sidebarLerp)
    opacity: 1 - offsetScale

    states: State {
        name: "attachedToSidebar"
        when: root.screenState.sidebar

        PropertyChanges {
            root.sidebarLerp: 1
        }
    }

    transitions: [
        Transition {
            from: ""

            Anim {
                property: "sidebarLerp"
                duration: Tokens.anim.durations.expressiveDefaultSpatial / 2
                easing: Tokens.anim.standardAccel
            }
        },
        Transition {
            to: ""

            Anim {
                property: "sidebarLerp"
                duration: Tokens.anim.durations.expressiveDefaultSpatial / 2
                easing: Tokens.anim.standardDecel
            }
        }
    ]

    Behavior on offsetScale {
        Anim {
            duration: 360
            easing.type: Easing.OutQuart
        }
    }

    property bool keepWarm: false

    onVisibleChanged: {
        if (visible) {
            keepWarm = true;
            idleUnloadTimer.stop();
        } else if (keepWarm) {
            idleUnloadTimer.restart();
        }
    }

    Timer {
        id: idleUnloadTimer
        interval: 60000
        onTriggered: root.keepWarm = false
    }

    Loader {
        id: content

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: Tokens.padding.large

        asynchronous: true
        active: root.shouldBeActive || root.visible || root.keepWarm
        visible: root.visible

        layer.enabled: root.visible
            && root.offsetScale > 0 && root.offsetScale < 1
            && ShellState.motionBlurAllowed
        layer.smooth: true
        layer.textureSize: Qt.size(Math.max(1, Math.ceil(width * ShellState.motionBlurFboScale)), Math.max(1, Math.ceil(height * ShellState.motionBlurFboScale)))
        layer.effect: Drawers.MotionBlur {
            progress: root.offsetScale
            axis: Qt.point(0, 1)
        }

        sourceComponent: Content {
            implicitWidth: root.implicitWidth - root.totalPadding
            props: root.props
            screenState: root.screenState
            popouts: root.popouts
            deformMatrix: root.deformMatrix
        }
    }
}
