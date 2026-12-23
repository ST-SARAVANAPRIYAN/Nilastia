import QtQuick
import QtQuick.Layouts
import Nilastia.Config
import qs.components
import qs.components.controls
import Nilastia.Services
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root
    isSubPage: true

    title: qsTr("Animations")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        height: implicitHeight
        spacing: Tokens.spacing.extraSmall / 2

        // Animation Presets
        SectionHeader {
            first: true
            text: qsTr("Animation Presets")
        }

        ConnectedRect {
            first: true
            last: true
            Layout.fillWidth: true
            implicitHeight: presetCol.implicitHeight + Tokens.padding.large * 2

            ColumnLayout {
                id: presetCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: Tokens.padding.largeIncreased
                spacing: Tokens.spacing.medium

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    StyledText {
                        text: qsTr("Motion Profiles")
                        font: Tokens.font.body.small
                        color: Colours.palette.m3onSurface
                    }

                    StyledText {
                        text: {
                            if (Compositor.active_animation_preset === "speed" || Compositor.active_animation_preset === "snappy")
                                return qsTr("Speed: Clean zero-overshoot snap. High slider = maximum instantaneous speed without visual stutter.");
                            if (Compositor.active_animation_preset === "punchy" || Compositor.active_animation_preset === "bouncy")
                                return qsTr("Punchy: Tactile spring physics. High slider = deep, playful bounce with rich spring rebound.");
                            if (Compositor.active_animation_preset === "smooth" || Compositor.active_animation_preset === "cinematic")
                                return qsTr("Smooth: Luxurious fluid glide with soft organic deceleration. High slider = ultra-cinematic, deep fluid glide.");
                            return qsTr("Custom: Fine-tuned spring damping and stiffness values.");
                        }
                        font: Tokens.font.label.small
                        color: Colours.palette.m3outline
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    IconTextButton {
                        Layout.fillWidth: true
                        icon: "movie"
                        text: qsTr("Smooth")
                        type: (Compositor.active_animation_preset === "smooth" || Compositor.active_animation_preset === "cinematic") ? IconTextButton.Filled : IconTextButton.Tonal
                        onClicked: Compositor.applyAnimationPreset("smooth")
                    }

                    IconTextButton {
                        Layout.fillWidth: true
                        icon: "sports_volleyball"
                        text: qsTr("Punchy")
                        type: (Compositor.active_animation_preset === "punchy" || Compositor.active_animation_preset === "bouncy") ? IconTextButton.Filled : IconTextButton.Tonal
                        onClicked: Compositor.applyAnimationPreset("punchy")
                    }

                    IconTextButton {
                        Layout.fillWidth: true
                        icon: "bolt"
                        text: qsTr("Speed")
                        type: (Compositor.active_animation_preset === "speed" || Compositor.active_animation_preset === "snappy") ? IconTextButton.Filled : IconTextButton.Tonal
                        onClicked: Compositor.applyAnimationPreset("speed")
                    }
                }

                // Dedicated Personality Intensity Slider
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.extraSmall
                    Layout.topMargin: Tokens.spacing.small

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spacing.small

                        StyledText {
                            Layout.fillWidth: true
                            text: {
                                if (Compositor.active_animation_preset === "speed" || Compositor.active_animation_preset === "snappy")
                                    return qsTr("Speed Intensity: Level %1/10").arg(Compositor.speed_intensity);
                                if (Compositor.active_animation_preset === "punchy" || Compositor.active_animation_preset === "bouncy")
                                    return qsTr("Punch / Bounce Intensity: Level %1/10").arg(Compositor.punchy_intensity);
                                return qsTr("Smoothness Intensity: Level %1/10").arg(Compositor.smooth_intensity);
                            }
                            font: Tokens.font.body.small
                            color: Colours.palette.m3onSurface
                        }

                        StyledText {
                            text: {
                                const val = Compositor.active_preset_intensity;
                                if (Compositor.active_animation_preset === "speed" || Compositor.active_animation_preset === "snappy") {
                                    if (val <= 3) return qsTr("Moderate Fast");
                                    if (val <= 7) return qsTr("Pro Snappy");
                                    return qsTr("Instantaneous");
                                }
                                if (Compositor.active_animation_preset === "punchy" || Compositor.active_animation_preset === "bouncy") {
                                    if (val <= 3) return qsTr("Subtle Cushion");
                                    if (val <= 7) return qsTr("Tactile Spring");
                                    return qsTr("Deep Punchy Rebound");
                                }
                                if (val <= 3) return qsTr("Crisp Smooth");
                                if (val <= 7) return qsTr("Fluid Cinematic");
                                return qsTr("Ultra Luxury Glide");
                            }
                            font: Tokens.font.label.small
                            color: Colours.palette.m3primary
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        implicitHeight: 24

                        WheelHandler {
                            onWheel: event => {
                                const step = 1;
                                const current = Compositor.active_preset_intensity;
                                if (event.angleDelta.y > 0)
                                    Compositor.setPresetIntensity(Math.min(10, current + step));
                                else if (event.angleDelta.y < 0)
                                    Compositor.setPresetIntensity(Math.max(1, current - step));
                            }
                        }

                        StyledSlider {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            implicitHeight: parent.implicitHeight

                            value: (Compositor.active_preset_intensity - 1) / 9.0
                            onInteraction: v => {
                                const lvl = Math.round(1 + Math.max(0, Math.min(1, v)) * 9);
                                Compositor.setPresetIntensity(lvl);
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true

                        StyledText {
                            text: {
                                if (Compositor.active_animation_preset === "speed" || Compositor.active_animation_preset === "snappy")
                                    return qsTr("1 (Standard Fast)");
                                if (Compositor.active_animation_preset === "punchy" || Compositor.active_animation_preset === "bouncy")
                                    return qsTr("1 (Light Punch)");
                                return qsTr("1 (Crisp / Lower Smooth)");
                            }
                            font: Tokens.font.label.small
                            color: Colours.palette.m3outline
                        }

                        Item { Layout.fillWidth: true }

                        StyledText {
                            text: {
                                if (Compositor.active_animation_preset === "speed" || Compositor.active_animation_preset === "snappy")
                                    return qsTr("10 (Instant Snap)");
                                if (Compositor.active_animation_preset === "punchy" || Compositor.active_animation_preset === "bouncy")
                                    return qsTr("10 (Good Punchy Bounce)");
                                return qsTr("10 (Ultra Cinematic Glide)");
                            }
                            font: Tokens.font.label.small
                            color: Colours.palette.m3outline
                        }
                    }
                }
            }
        }

        // Global animation settings
        SectionHeader {
            text: qsTr("Global Animation Options")
        }

        ToggleRow {
            first: true
            text: qsTr("Enable desktop animations")
            subtext: qsTr("Toggle compositor animation transitions globally")
            checked: !Compositor.animations_off
            onToggled: Compositor.saveValue("animations_off", !checked)
        }

        StepperRow {
            last: true
            label: qsTr("Slowdown multiplier")
            subtext: qsTr("Increases animation durations globally (1.0 is default)")
            value: Compositor.animations_slowdown
            from: 0.1
            to: 10.0
            stepSize: 0.1
            onMoved: v => Compositor.saveValue("animations_slowdown", parseFloat(v.toFixed(1)))
        }

        // Shell Motion Blur
        SectionHeader {
            text: qsTr("Shell Motion Blur")
        }

        ToggleRow {
            first: true
            last: !GlobalConfig.appearance.motionBlur.enabled
            text: qsTr("Enable directional motion blur")
            subtext: qsTr("Lightweight velocity-based directional blur during drawer slides")
            checked: GlobalConfig.appearance.motionBlur.enabled
            onToggled: GlobalConfig.appearance.motionBlur.enabled = checked
        }

        SliderRow {
            visible: GlobalConfig.appearance.motionBlur.enabled
            label: qsTr("Motion blur intensity")
            value: (GlobalConfig.appearance.motionBlur.strength - 0.1) / 0.9
            valueLabel: Math.round(GlobalConfig.appearance.motionBlur.strength * 100) + "%"
            onMoved: v => GlobalConfig.appearance.motionBlur.strength = parseFloat((0.1 + v * 0.9).toFixed(2))
        }

        ToggleRow {
            last: true
            visible: GlobalConfig.appearance.motionBlur.enabled
            text: qsTr("Disable on battery power")
            subtext: qsTr("Automatically skip offscreen blur layers when unplugged")
            checked: GlobalConfig.appearance.motionBlur.disableOnBattery
            onToggled: GlobalConfig.appearance.motionBlur.disableOnBattery = checked
        }

        // Workspace Transitions
        SectionHeader {
            text: qsTr("Workspace Switching")
        }

        StepperRow {
            first: true
            label: qsTr("Switch damping ratio")
            subtext: qsTr("Workspace bounce level (< 1.0 bouncy, 1.0 neutral, > 1.0 sluggish)")
            value: Compositor.ws_damping
            from: 0.05
            to: 2.0
            stepSize: 0.05
            onMoved: v => Compositor.saveValue("ws_damping", parseFloat(v.toFixed(2)))
        }

        StepperRow {
            last: true
            label: qsTr("Switch stiffness")
            subtext: qsTr("Spring snappiness speed (120–250 fluid smooth, 500+ snappy)")
            value: Compositor.ws_stiffness
            from: 25
            to: 1500
            stepSize: 25
            onMoved: v => Compositor.saveValue("ws_stiffness", Math.round(v))
        }

        // Horizontal View Navigation
        SectionHeader {
            text: qsTr("Horizontal Column Navigation")
        }

        StepperRow {
            first: true
            label: qsTr("Scroll damping ratio")
            subtext: qsTr("Horizontal strip bounce level (< 1.0 bouncy, 1.0 neutral)")
            value: Compositor.horizontal_view_damping
            from: 0.05
            to: 2.0
            stepSize: 0.05
            onMoved: v => Compositor.saveValue("horizontal_view_damping", parseFloat(v.toFixed(2)))
        }

        StepperRow {
            last: true
            label: qsTr("Scroll stiffness")
            subtext: qsTr("Horizontal column navigation speed (115–250 smooth, 500+ snappy)")
            value: Compositor.horizontal_view_stiffness
            from: 25
            to: 1500
            stepSize: 25
            onMoved: v => Compositor.saveValue("horizontal_view_stiffness", Math.round(v))
        }

        // Window Movement & Dragging
        SectionHeader {
            text: qsTr("Window Movement & Drag")
        }

        StepperRow {
            first: true
            label: qsTr("Movement damping ratio")
            subtext: qsTr("Drag & drop settle bounce level")
            value: Compositor.window_movement_damping
            from: 0.05
            to: 2.0
            stepSize: 0.05
            onMoved: v => Compositor.saveValue("window_movement_damping", parseFloat(v.toFixed(2)))
        }

        StepperRow {
            last: true
            label: qsTr("Movement stiffness")
            subtext: qsTr("Window snap-into-column tracking speed (115–250 smooth, 500+ snappy)")
            value: Compositor.window_movement_stiffness
            from: 25
            to: 1500
            stepSize: 25
            onMoved: v => Compositor.saveValue("window_movement_stiffness", Math.round(v))
        }

        // Window Open
        SectionHeader {
            text: qsTr("Window Open Transitions")
        }

        StepperRow {
            first: true
            label: qsTr("Open damping ratio")
            subtext: qsTr("Window expansion bounce level (< 1.0 bouncy, 1.0 neutral)")
            value: Compositor.win_open_damping
            from: 0.05
            to: 2.0
            stepSize: 0.05
            onMoved: v => Compositor.saveValue("win_open_damping", parseFloat(v.toFixed(2)))
        }

        StepperRow {
            last: true
            label: qsTr("Open stiffness")
            subtext: qsTr("Window entry snap speed (130–250 smooth, 500+ snappy)")
            value: Compositor.win_open_stiffness
            from: 25
            to: 1500
            stepSize: 25
            onMoved: v => Compositor.saveValue("win_open_stiffness", Math.round(v))
        }

        // Window Close
        SectionHeader {
            text: qsTr("Window Close Transitions")
        }

        StepperRow {
            first: true
            label: qsTr("Close damping ratio")
            subtext: qsTr("Window exit fade bounce level")
            value: Compositor.win_close_damping
            from: 0.05
            to: 2.0
            stepSize: 0.05
            onMoved: v => Compositor.saveValue("win_close_damping", parseFloat(v.toFixed(2)))
        }

        StepperRow {
            last: true
            label: qsTr("Close stiffness")
            subtext: qsTr("Window exit speed (150–300 smooth, 500+ snappy)")
            value: Compositor.win_close_stiffness
            from: 25
            to: 1500
            stepSize: 25
            onMoved: v => Compositor.saveValue("win_close_stiffness", Math.round(v))
        }

        // Window Resize
        SectionHeader {
            text: qsTr("Window Resize Animations")
        }

        StepperRow {
            first: true
            label: qsTr("Resize damping ratio")
            subtext: qsTr("Window border resize bounce level")
            value: Compositor.resize_damping
            from: 0.05
            to: 2.0
            stepSize: 0.05
            onMoved: v => Compositor.saveValue("resize_damping", parseFloat(v.toFixed(2)))
        }

        StepperRow {
            last: true
            label: qsTr("Resize stiffness")
            subtext: qsTr("Border resize animation track speed (115–250 smooth, 500+ snappy)")
            value: Compositor.resize_stiffness
            from: 25
            to: 1500
            stepSize: 25
            onMoved: v => Compositor.saveValue("resize_stiffness", Math.round(v))
        }

        // Overview Mode Transitions
        SectionHeader {
            text: qsTr("Overview Mode Transitions")
        }

        StepperRow {
            first: true
            label: qsTr("Overview damping ratio")
            subtext: qsTr("Overview zoom in/out bounce level")
            value: Compositor.overview_damping
            from: 0.05
            to: 2.0
            stepSize: 0.05
            onMoved: v => Compositor.saveValue("overview_damping", parseFloat(v.toFixed(2)))
        }

        StepperRow {
            last: true
            label: qsTr("Overview stiffness")
            subtext: qsTr("Overview zoom transition speed (115–250 smooth, 500+ snappy)")
            value: Compositor.overview_stiffness
            from: 25
            to: 1500
            stepSize: 25
            onMoved: v => Compositor.saveValue("overview_stiffness", Math.round(v))
        }
    }
}
