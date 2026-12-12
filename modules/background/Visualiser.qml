pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.UPower
import Nilastia.Config
import Nilastia.Services
import qs.components
import qs.services

Item {
    id: root

    required property ShellScreen screen
    required property Item wallpaper

    // 0: Gradient Bars, 1: Flowing Mirror Wave, 2: Segmented Cyber Bars, 3: Bass Pulse Aura
    readonly property int visualiserStyle: ShellState.visualiserStyle

    readonly property bool hasAudio: Players.list.some(p => p.isPlaying) || (Audio.streams && Audio.streams.some(s => s.ready && !s.audio?.muted))
    readonly property bool shouldBeActive: Config.background.visualiser.enabled && hasAudio && (!Config.background.visualiser.autoHide || (Hypr.monitorFor(screen)?.activeWorkspace?.toplevels?.values.every(t => t.lastIpcObject?.floating) ?? true))
    readonly property bool isPowerSaver: PowerProfiles.profile === PowerProfile.PowerSaver
    property real offset: shouldBeActive ? 0 : screen.height * 0.2

    opacity: shouldBeActive ? 1 : 0

    Loader {
        asynchronous: true
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.topMargin: root.offset
        anchors.bottomMargin: -root.offset
        height: parent.height * 0.4

        active: root.opacity > 0

        sourceComponent: Item {
            id: shaderHost

            property real elapsed: 0.0
            property var smoothed: new Array(32).fill(0.015)

            ServiceRef {
                service: Audio.cava
            }

            ShaderEffect {
                id: shader

                anchors.fill: parent
                anchors.margins: Config.border.thickness
                anchors.leftMargin: (ShellState.componentsFor(root.screen)?.bar?.exclusiveZone ?? 0) + Tokens.spacing.small * Config.background.visualiser.spacing

                readonly property vector2d resolution: Qt.vector2d(width, height)
                readonly property color primaryColor: Qt.alpha(Colours.palette.m3primary, 0.75)
                readonly property color secondaryColor: Qt.alpha(Colours.palette.m3inversePrimary, 0.65)
                property real time: shaderHost.elapsed
                readonly property real style: root.visualiserStyle
                readonly property real rounding: Config.background.visualiser.rounding
                readonly property real spacing: Config.background.visualiser.spacing
                readonly property real blurEnabled: (!root.isPowerSaver && Config.background.visualiser.blur) ? 1.0 : 0.0
                readonly property real barCount: Math.min(32, Math.max(4, Audio.cava.values?.length ?? 20))

                property vector4d bars0: Qt.vector4d(0.015, 0.015, 0.015, 0.015)
                property vector4d bars1: Qt.vector4d(0.015, 0.015, 0.015, 0.015)
                property vector4d bars2: Qt.vector4d(0.015, 0.015, 0.015, 0.015)
                property vector4d bars3: Qt.vector4d(0.015, 0.015, 0.015, 0.015)
                property vector4d bars4: Qt.vector4d(0.015, 0.015, 0.015, 0.015)
                property vector4d bars5: Qt.vector4d(0.015, 0.015, 0.015, 0.015)
                property vector4d bars6: Qt.vector4d(0.015, 0.015, 0.015, 0.015)
                property vector4d bars7: Qt.vector4d(0.015, 0.015, 0.015, 0.015)

                fragmentShader: Qt.resolvedUrl("shaders/audio_visualiser.frag.qsb")

                Behavior on anchors.leftMargin {
                    Anim {}
                }
            }

            FrameAnimation {
                running: root.opacity > 0
                onTriggered: {
                    shaderHost.elapsed += frameTime;
                    const vals = Audio.cava.values;
                    const count = vals ? Math.min(32, vals.length) : 0;
                    const tau = Math.max(20, Tokens.anim.durations.normal) / 3.0;
                    const alpha = 1.0 - Math.exp(-(frameTime * 1000.0) / tau);
                    const s = shaderHost.smoothed;

                    for (let i = 0; i < 32; i++) {
                        const target = i < count ? Math.max(0.015, Math.min(1.0, vals[i])) : 0.015;
                        s[i] += (target - s[i]) * alpha;
                    }

                    shader.bars0 = Qt.vector4d(s[0], s[1], s[2], s[3]);
                    shader.bars1 = Qt.vector4d(s[4], s[5], s[6], s[7]);
                    shader.bars2 = Qt.vector4d(s[8], s[9], s[10], s[11]);
                    shader.bars3 = Qt.vector4d(s[12], s[13], s[14], s[15]);
                    shader.bars4 = Qt.vector4d(s[16], s[17], s[18], s[19]);
                    shader.bars5 = Qt.vector4d(s[20], s[21], s[22], s[23]);
                    shader.bars6 = Qt.vector4d(s[24], s[25], s[26], s[27]);
                    shader.bars7 = Qt.vector4d(s[28], s[29], s[30], s[31]);
                }
            }
        }
    }

    Behavior on offset {
        Anim {}
    }

    Behavior on opacity {
        Anim {
            type: Anim.DefaultEffects
        }
    }
}
