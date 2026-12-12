pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import M3Shapes
import Nilastia.Config
import Nilastia.Services
import qs.components
import qs.components.widgets
import qs.services

Item {
    id: root

    readonly property real spacing: Tokens.spacing.medium
    readonly property real maxMagnitude: Math.max(8, (implicitWidth - cover.implicitWidth) / 2 - spacing)
    property var smoothed: new Array(32).fill(0.02)

    ServiceRef {
        service: Audio.cava
    }

    ShaderEffect {
        id: ringShader

        anchors.fill: parent

        readonly property vector2d resolution: Qt.vector2d(width, height)
        property color primaryColor: Colours.palette.m3primary
        readonly property color secondaryColor: Colours.palette.m3inversePrimary
        readonly property real innerRadius: cover.implicitWidth * 0.5 + root.spacing
        readonly property real maxMagnitude: root.maxMagnitude
        readonly property real barCount: Math.min(32, Math.max(4, GlobalConfig.services.visualiserBars))
        readonly property real rounded: root.Tokens.rounding.scale === 0 ? 0.0 : 1.0

        property vector4d bars0: Qt.vector4d(0.02, 0.02, 0.02, 0.02)
        property vector4d bars1: Qt.vector4d(0.02, 0.02, 0.02, 0.02)
        property vector4d bars2: Qt.vector4d(0.02, 0.02, 0.02, 0.02)
        property vector4d bars3: Qt.vector4d(0.02, 0.02, 0.02, 0.02)
        property vector4d bars4: Qt.vector4d(0.02, 0.02, 0.02, 0.02)
        property vector4d bars5: Qt.vector4d(0.02, 0.02, 0.02, 0.02)
        property vector4d bars6: Qt.vector4d(0.02, 0.02, 0.02, 0.02)
        property vector4d bars7: Qt.vector4d(0.02, 0.02, 0.02, 0.02)

        fragmentShader: Qt.resolvedUrl("shaders/cover_ring.frag.qsb")

        Behavior on primaryColor {
            CAnim {}
        }
    }

    FrameAnimation {
        running: root.visible
        onTriggered: {
            const vals = Audio.cava.values;
            const count = vals ? Math.min(32, vals.length) : 0;
            const alpha = 1.0 - Math.exp(-(frameTime * 1000.0) / 55.0);
            const s = root.smoothed;

            for (let i = 0; i < 32; i++) {
                const target = i < count ? Math.max(0.02, Math.min(1.0, vals[i])) : 0.02;
                s[i] += (target - s[i]) * alpha;
            }

            ringShader.bars0 = Qt.vector4d(s[0], s[1], s[2], s[3]);
            ringShader.bars1 = Qt.vector4d(s[4], s[5], s[6], s[7]);
            ringShader.bars2 = Qt.vector4d(s[8], s[9], s[10], s[11]);
            ringShader.bars3 = Qt.vector4d(s[12], s[13], s[14], s[15]);
            ringShader.bars4 = Qt.vector4d(s[16], s[17], s[18], s[19]);
            ringShader.bars5 = Qt.vector4d(s[20], s[21], s[22], s[23]);
            ringShader.bars6 = Qt.vector4d(s[24], s[25], s[26], s[27]);
            ringShader.bars7 = Qt.vector4d(s[28], s[29], s[30], s[31]);
        }
    }

    CoverArt {
        id: cover

        anchors.centerIn: parent
        shape.shape: MaterialShape.Cookie9Sided
        implicitWidth: Tokens.sizes.dashboard.mediaCoverArtSize
        implicitHeight: Tokens.sizes.dashboard.mediaCoverArtSize
    }
}
