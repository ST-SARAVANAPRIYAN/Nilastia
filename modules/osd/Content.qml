pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import Nilastia
import Nilastia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils

Item {
    id: root

    required property Brightness.Monitor monitor
    required property ScreenState screenState

    required property real volume
    required property bool muted
    required property real sourceVolume
    required property bool sourceMuted
    required property real brightness

    property bool expanded: false
    signal interacted()

    onVisibleChanged: {
        if (!visible)
            expanded = false;
    }

    implicitWidth: layout.implicitWidth + Tokens.padding.large + layout.anchors.horizontalCenterOffset * 2
    implicitHeight: layout.implicitHeight + Tokens.padding.large * 2

    RowLayout {
        id: layout

        anchors.centerIn: parent
        anchors.horizontalCenterOffset: CUtils.clamp(Tokens.padding.large - Config.border.thickness, 0, Tokens.padding.large) / 2
        spacing: Tokens.spacing.medium

        // Expanded per-app sliders (Android-style left-expanding mixer)
        Repeater {
            model: root.expanded ? Audio.streams : []

            delegate: ColumnLayout {
                id: appCol

                required property PwNode modelData
                readonly property real appVol: Audio.getStreamVolume(modelData)
                readonly property bool appMuted: Audio.getStreamMuted(modelData)

                spacing: Tokens.spacing.small
                Layout.alignment: Qt.AlignTop

                CustomMouseArea {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: Tokens.sizes.osd.sliderWidth
                    implicitHeight: Tokens.sizes.osd.sliderHeight

                    function onWheel(event: WheelEvent) {
                        root.interacted();
                        if (event.angleDelta.y > 0)
                            Audio.incrementStreamVolume(appCol.modelData);
                        else if (event.angleDelta.y < 0)
                            Audio.decrementStreamVolume(appCol.modelData);
                    }

                    FilledSlider {
                        anchors.fill: parent
                        opacity: appCol.appMuted ? 0.55 : 1.0

                        icon: Audio.getStreamIcon(appCol.modelData)
                        value: appCol.appVol
                        to: GlobalConfig.services.maxVolume
                        onMoved: {
                            root.interacted();
                            Audio.setStreamVolume(appCol.modelData, value);
                        }
                    }
                }

                // App mute button + compact app name
                StyledRect {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: Tokens.sizes.osd.sliderWidth
                    implicitHeight: 28
                    radius: Tokens.rounding.full
                    color: appCol.appMuted ? Colours.palette.m3errorContainer : Colours.layer(Colours.palette.m3surfaceContainer, 2)

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: appCol.appMuted ? "volume_off" : "volume_up"
                        fontStyle: Tokens.font.icon.small
                        color: appCol.appMuted ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurfaceVariant
                    }

                    StateLayer {
                        radius: parent.radius
                        color: appCol.appMuted ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurface
                        onClicked: {
                            root.interacted();
                            Audio.toggleStreamMuted(appCol.modelData);
                        }
                    }
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.maximumWidth: Tokens.sizes.osd.sliderWidth + 12
                    horizontalAlignment: Text.AlignHCenter
                    text: Audio.getStreamName(appCol.modelData)
                    elide: Text.ElideRight
                    font: Tokens.font.label.small
                    color: appCol.appMuted ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
                }
            }
        }

        ColumnLayout {
            id: masterCol
            spacing: Tokens.spacing.medium
            Layout.alignment: Qt.AlignTop

            // Speaker volume
            CustomMouseArea {
                function onWheel(event: WheelEvent) {
                    root.interacted();
                    if (event.angleDelta.y > 0)
                        Audio.incrementVolume();
                    else if (event.angleDelta.y < 0)
                        Audio.decrementVolume();
                }

                implicitWidth: Tokens.sizes.osd.sliderWidth
                implicitHeight: Tokens.sizes.osd.sliderHeight

                FilledSlider {
                    anchors.fill: parent

                    icon: Icons.getVolumeIcon(value, root.muted)
                    value: root.volume
                    to: GlobalConfig.services.maxVolume
                    onMoved: {
                        root.interacted();
                        Audio.setVolume(value);
                    }
                }
            }

            // Android-style expand pill when apps are playing audio
            StyledRect {
                visible: Audio.streams.length > 0
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: Tokens.sizes.osd.sliderWidth
                implicitHeight: 28
                radius: Tokens.rounding.full
                color: root.expanded ? Colours.palette.m3primaryContainer : Colours.layer(Colours.palette.m3surfaceContainer, 2)

                RowLayout {
                    id: expandRow
                    anchors.centerIn: parent
                    spacing: 3

                    MaterialIcon {
                        text: root.expanded ? "close" : "tune"
                        fontStyle: Tokens.font.icon.small
                        color: root.expanded ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                    }

                    StyledText {
                        visible: !root.expanded
                        text: `${Audio.streams.length}`
                        font: Tokens.font.label.small
                        color: Colours.palette.m3onSurfaceVariant
                    }
                }

                StateLayer {
                    radius: parent.radius
                    color: root.expanded ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                    onClicked: {
                        root.interacted();
                        root.expanded = !root.expanded;
                    }
                }
            }

            // Microphone volume
            WrappedLoader {
                shouldBeActive: Config.osd.enableMicrophone && (!Config.osd.enableBrightness || !root.screenState.session)

                sourceComponent: CustomMouseArea {
                    function onWheel(event: WheelEvent) {
                        root.interacted();
                        if (event.angleDelta.y > 0)
                            Audio.incrementSourceVolume();
                        else if (event.angleDelta.y < 0)
                            Audio.decrementSourceVolume();
                    }

                    implicitWidth: Tokens.sizes.osd.sliderWidth
                    implicitHeight: Tokens.sizes.osd.sliderHeight

                    FilledSlider {
                        anchors.fill: parent

                        icon: Icons.getMicVolumeIcon(value, root.sourceMuted)
                        value: root.sourceVolume
                        to: GlobalConfig.services.maxVolume
                        onMoved: {
                            root.interacted();
                            Audio.setSourceVolume(value);
                        }
                    }
                }
            }

            // Brightness
            WrappedLoader {
                shouldBeActive: Config.osd.enableBrightness

                sourceComponent: CustomMouseArea {
                    function onWheel(event: WheelEvent) {
                        root.interacted();
                        const monitor = root.monitor;
                        if (!monitor)
                            return;
                        if (event.angleDelta.y > 0)
                            monitor.setBrightness(monitor.brightness + GlobalConfig.services.brightnessIncrement);
                        else if (event.angleDelta.y < 0)
                            monitor.setBrightness(monitor.brightness - GlobalConfig.services.brightnessIncrement);
                    }

                    implicitWidth: Tokens.sizes.osd.sliderWidth
                    implicitHeight: Tokens.sizes.osd.sliderHeight

                    FilledSlider {
                        anchors.fill: parent

                        icon: `brightness_${(Math.round(value * 6) + 1)}`
                        value: root.brightness
                        onMoved: {
                            root.interacted();
                            root.monitor?.setBrightness(value);
                        }
                    }
                }
            }
        }
    }

    component WrappedLoader: Loader {
        required property bool shouldBeActive

        asynchronous: true
        Layout.preferredHeight: shouldBeActive ? Tokens.sizes.osd.sliderHeight : 0
        opacity: shouldBeActive ? 1 : 0
        active: opacity > 0
        visible: active

        Behavior on Layout.preferredHeight {
            Anim {
                type: Anim.Emphasized
            }
        }

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }
    }
}
