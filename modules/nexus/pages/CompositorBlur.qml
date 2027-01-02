import QtQuick
import QtQuick.Layouts
import Nilastia.Config
import qs.components.controls
import Nilastia.Services
import qs.components
import qs.modules.nexus.common
import qs.services

PageBase {
    id: root
    isSubPage: true

    title: qsTr("Blur & Transparency")

    function autoTuneLiquidGlass(intensity) {
        const I = Math.max(0.0, Math.min(1.0, intensity));
        const lum = typeof Colours !== "undefined" ? (Colours.wallLuminance ?? 0.3) : 0.3;
        const isLight = typeof Colours !== "undefined" ? Boolean(Colours.light) : false;

        // Refractive translucency tuned to wallpaper luminance and theme polarity
        const base = isLight
            ? Math.max(0.34, Math.min(0.72, 0.58 - 0.14 * I - 0.06 * lum))
            : Math.max(0.24, Math.min(0.62, 0.46 - 0.14 * I + 0.08 * lum));
        const layers = Math.max(0.18, Math.min(0.48, base * 0.68));

        // Chromatic vibrancy boost & micro-grain dither behind frosted glass
        const sat = parseFloat((1.18 + 0.42 * I).toFixed(1));
        const noise = parseFloat((0.008 + 0.014 * (1.0 - I * 0.5)).toFixed(2));
        const passes = Math.round(3 + 2 * I);
        const offset = parseFloat((2.2 + 1.6 * I).toFixed(1));
        const inactiveOp = parseFloat(Math.max(0.76, Math.min(0.92, 0.88 - 0.10 * I)).toFixed(2));

        GlobalConfig.general.battery.preferredShellTransparency = true;
        GlobalConfig.general.battery.preferredLayerBlur = true;
        GlobalConfig.general.battery.preferredWindowBlur = true;
        GlobalConfig.general.battery.preferredInactiveOpacity = inactiveOp;

        GlobalConfig.appearance.transparency.enabled = true;
        GlobalConfig.appearance.transparency.base = parseFloat(base.toFixed(2));
        GlobalConfig.appearance.transparency.layers = parseFloat(layers.toFixed(2));

        Compositor.saveValue("layer_blur_enabled", true);
        Compositor.saveValue("shell_blur_saturation", sat);
        Compositor.saveValue("shell_blur_noise", noise);
        Compositor.saveValue("window_blur_enabled", true);
        Compositor.saveValue("blur_passes", passes);
        Compositor.saveValue("blur_offset", offset);
        Compositor.saveValue("blur_saturation", sat);
        Compositor.saveValue("blur_noise", noise);
        Compositor.saveValue("inactive_opacity", inactiveOp);
        Compositor.saveValue("blur_xray", false);
    }

    function applyPreset(presetName) {
        if (presetName === "clear_glass") {
            GlobalConfig.general.battery.preferredWindowBlur = true;
            GlobalConfig.general.battery.preferredLayerBlur = true;
            GlobalConfig.general.battery.preferredShellTransparency = true;
            GlobalConfig.general.battery.preferredActiveOpacity = 0.92;
            GlobalConfig.general.battery.preferredInactiveOpacity = 0.82;
            GlobalConfig.appearance.transparency.enabled = true;
            GlobalConfig.appearance.transparency.base = 0.42;
            GlobalConfig.appearance.transparency.layers = 0.30;
            Compositor.saveValue("window_blur_enabled", true);
            Compositor.saveValue("active_opacity", 0.92);
            Compositor.saveValue("inactive_opacity", 0.82);
            Compositor.saveValue("blur_passes", 3);
            Compositor.saveValue("blur_offset", 2.5);
            Compositor.saveValue("blur_noise", 0.01);
            Compositor.saveValue("blur_saturation", 1.3);
            Compositor.saveValue("layer_blur_enabled", true);
            Compositor.saveValue("shell_blur_noise", 0.0);
            Compositor.saveValue("shell_blur_saturation", 1.3);
            Compositor.saveValue("blur_xray", false);
        } else if (presetName === "frosted") {
            GlobalConfig.general.battery.preferredWindowBlur = true;
            GlobalConfig.general.battery.preferredLayerBlur = true;
            GlobalConfig.general.battery.preferredShellTransparency = true;
            GlobalConfig.general.battery.preferredActiveOpacity = 0.95;
            GlobalConfig.general.battery.preferredInactiveOpacity = 0.85;
            GlobalConfig.appearance.transparency.enabled = true;
            GlobalConfig.appearance.transparency.base = 0.65;
            GlobalConfig.appearance.transparency.layers = 0.45;
            Compositor.saveValue("window_blur_enabled", true);
            Compositor.saveValue("active_opacity", 0.95);
            Compositor.saveValue("inactive_opacity", 0.85);
            Compositor.saveValue("blur_passes", 4);
            Compositor.saveValue("blur_offset", 3.5);
            Compositor.saveValue("blur_noise", 0.02);
            Compositor.saveValue("blur_saturation", 1.1);
            Compositor.saveValue("layer_blur_enabled", true);
            Compositor.saveValue("shell_blur_noise", 0.02);
            Compositor.saveValue("shell_blur_saturation", 1.1);
            Compositor.saveValue("blur_xray", false);
        } else if (presetName === "deep_velvet") {
            GlobalConfig.general.battery.preferredWindowBlur = true;
            GlobalConfig.general.battery.preferredLayerBlur = true;
            GlobalConfig.general.battery.preferredShellTransparency = true;
            GlobalConfig.general.battery.preferredActiveOpacity = 0.97;
            GlobalConfig.general.battery.preferredInactiveOpacity = 0.88;
            GlobalConfig.appearance.transparency.enabled = true;
            GlobalConfig.appearance.transparency.base = 0.78;
            GlobalConfig.appearance.transparency.layers = 0.58;
            Compositor.saveValue("window_blur_enabled", true);
            Compositor.saveValue("active_opacity", 0.97);
            Compositor.saveValue("inactive_opacity", 0.88);
            Compositor.saveValue("blur_passes", 6);
            Compositor.saveValue("blur_offset", 4.5);
            Compositor.saveValue("blur_noise", 0.03);
            Compositor.saveValue("blur_saturation", 1.2);
            Compositor.saveValue("layer_blur_enabled", true);
            Compositor.saveValue("shell_blur_noise", 0.03);
            Compositor.saveValue("shell_blur_saturation", 1.2);
            Compositor.saveValue("blur_xray", false);
        } else if (presetName === "battery") {
            GlobalConfig.general.battery.preferredWindowBlur = false;
            GlobalConfig.general.battery.preferredLayerBlur = false;
            GlobalConfig.general.battery.preferredShellTransparency = false;
            GlobalConfig.general.battery.preferredActiveOpacity = 1.0;
            GlobalConfig.general.battery.preferredInactiveOpacity = 1.0;
            GlobalConfig.general.battery.adaptiveBlur = true;
            GlobalConfig.appearance.transparency.enabled = false;
            Compositor.saveValue("window_blur_enabled", false);
            Compositor.saveValue("layer_blur_enabled", false);
            Compositor.saveValue("active_opacity", 1.0);
            Compositor.saveValue("inactive_opacity", 1.0);
        }
        if (typeof Toaster !== "undefined" && Toaster) {
            Toaster.toast(qsTr("Blur Preset Applied"), presetName.replace("_", " "), "blur_on");
        }
    }

    function resetToRecommended() {
        GlobalConfig.general.battery.preferredWindowBlur = true;
        GlobalConfig.general.battery.preferredLayerBlur = true;
        GlobalConfig.general.battery.adaptiveBlur = false;
        GlobalConfig.general.battery.adaptiveOpacity = false;
        GlobalConfig.general.battery.preferredActiveOpacity = 1.0;
        GlobalConfig.general.battery.preferredInactiveOpacity = 0.85;
        GlobalConfig.general.battery.preferredShellTransparency = false;
        Compositor.saveValue("active_opacity", 1.0);
        Compositor.saveValue("inactive_opacity", 0.85);
        Compositor.saveValue("window_blur_enabled", true);
        Compositor.saveValue("blur_passes", 4);
        Compositor.saveValue("blur_offset", 3.0);
        Compositor.saveValue("blur_noise", 0.02);
        Compositor.saveValue("blur_saturation", 1.5);
        Compositor.saveValue("layer_blur_enabled", true);
        Compositor.saveValue("shell_blur_noise", 0.0);
        Compositor.saveValue("shell_blur_saturation", 1.0);
        GlobalConfig.appearance.transparency.enabled = false;
        GlobalConfig.appearance.transparency.base = 0.85;
        GlobalConfig.appearance.transparency.layers = 0.40;
        Compositor.saveValue("prefer_no_csd", true);
        Compositor.saveValue("blur_xray", false);
        Compositor.saveValue("opacity_exclusions", "brave-browser,antigravity-ide,org.quickshell");
    }

    property var runningAppsModel: {
        if (!Hypr || !Hypr._windowsRaw) return [];
        let currentExclusions = Compositor.opacity_exclusions ? Compositor.opacity_exclusions.split(",") : [];
        let apps = [];
        let seen = new Set();
        for (let w of Hypr._windowsRaw) {
            let appId = w.app_id;
            if (!appId) continue;
            if (currentExclusions.indexOf(appId) !== -1) continue;
            if (seen.has(appId)) continue;
            seen.add(appId);
            
            let name = w.title || appId;
            if (name.length > 25) {
                name = name.substring(0, 22) + "...";
            }
            apps.push({ appId: appId, name: name });
        }
        return apps;
    }

    function addExclusion(appId) {
        if (!appId) return;
        let currentExclusions = Compositor.opacity_exclusions ? Compositor.opacity_exclusions.split(",") : [];
        if (currentExclusions.indexOf(appId) === -1) {
            currentExclusions.push(appId);
            Compositor.saveValue("opacity_exclusions", currentExclusions.filter(x => x.trim() !== "").join(","));
        }
    }

    function removeExclusion(appId) {
        if (!appId) return;
        let currentExclusions = Compositor.opacity_exclusions ? Compositor.opacity_exclusions.split(",") : [];
        let index = currentExclusions.indexOf(appId);
        if (index !== -1) {
            currentExclusions.splice(index, 1);
            Compositor.saveValue("opacity_exclusions", currentExclusions.filter(x => x.trim() !== "").join(","));
        }
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        height: implicitHeight
        spacing: Tokens.spacing.extraSmall / 2

        // Quick UX Presets Section
        SectionHeader {
            first: true
            text: qsTr("Blur Presets")
        }

        StyledRect {
            Layout.fillWidth: true
            implicitHeight: presetsFlow.implicitHeight + Tokens.padding.medium * 2
            radius: Tokens.rounding.medium
            color: Colours.palette.m3surfaceContainer

            Flow {
                id: presetsFlow
                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                spacing: Tokens.spacing.small

                IconTextButton {
                    icon: "water_drop"
                    text: qsTr("Clear Glass")
                    type: GlobalConfig.appearance.transparency.enabled && Compositor.layer_blur_enabled && Compositor.window_blur_enabled && GlobalConfig.appearance.transparency.base <= 0.50
                        ? IconTextButton.Filled
                        : IconTextButton.Tonal
                    isRound: true
                    onClicked: root.applyPreset("clear_glass")
                }

                IconTextButton {
                    icon: "blur_on"
                    text: qsTr("Frosted Matte")
                    type: GlobalConfig.appearance.transparency.enabled && Compositor.layer_blur_enabled && Compositor.window_blur_enabled && GlobalConfig.appearance.transparency.base > 0.50 && GlobalConfig.appearance.transparency.base <= 0.72
                        ? IconTextButton.Filled
                        : IconTextButton.Tonal
                    isRound: true
                    onClicked: root.applyPreset("frosted")
                }

                IconTextButton {
                    icon: "diamond"
                    text: qsTr("Deep Velvet")
                    type: GlobalConfig.appearance.transparency.enabled && Compositor.layer_blur_enabled && Compositor.window_blur_enabled && GlobalConfig.appearance.transparency.base > 0.72
                        ? IconTextButton.Filled
                        : IconTextButton.Tonal
                    isRound: true
                    onClicked: root.applyPreset("deep_velvet")
                }

                IconTextButton {
                    icon: "battery_saver"
                    text: qsTr("Battery / Solid")
                    type: !GlobalConfig.appearance.transparency.enabled && !Compositor.layer_blur_enabled && !Compositor.window_blur_enabled
                        ? IconTextButton.Filled
                        : IconTextButton.Tonal
                    isRound: true
                    onClicked: root.applyPreset("battery")
                }
            }
        }

        // Window Transparency Section
        SectionHeader {
            text: qsTr("Window Transparency")
        }

        SliderRow {
            first: true
            icon: "opacity"
            label: qsTr("Focused window opacity")
            valueLabel: Math.round(value * 100) + "%"
            value: Compositor.active_opacity
            onMoved: (val) => {
                let num = parseFloat(val.toFixed(2));
                GlobalConfig.general.battery.preferredActiveOpacity = num;
                Compositor.saveValue("active_opacity", num);
            }
        }

        SliderRow {
            last: true
            icon: "opacity"
            label: qsTr("Unfocused window opacity")
            valueLabel: Math.round(value * 100) + "%"
            value: Compositor.inactive_opacity
            onMoved: (val) => {
                let num = parseFloat(val.toFixed(2));
                GlobalConfig.general.battery.preferredInactiveOpacity = num;
                Compositor.saveValue("inactive_opacity", num);
            }
        }

        // Opacity Exclusions Section
        SectionHeader {
            text: qsTr("Opacity Exclusions")
        }

        StyledRect {
            Layout.fillWidth: true
            implicitHeight: exclusionsLayout.implicitHeight + Tokens.padding.medium * 2
            radius: Tokens.rounding.medium
            color: Colours.palette.m3surfaceContainer

            ColumnLayout {
                id: exclusionsLayout
                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                spacing: Tokens.spacing.medium

                StyledText {
                    text: qsTr("Excluded applications will not have forced window opacity rules applied.")
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.small
                    Layout.fillWidth: true
                }

                // Current exclusions chips
                Flow {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small
                    visible: (Compositor.opacity_exclusions ? Compositor.opacity_exclusions.split(",").filter(x => x.trim() !== "").length : 0) > 0

                    Repeater {
                        model: Compositor.opacity_exclusions ? Compositor.opacity_exclusions.split(",").filter(x => x.trim() !== "") : []
                        delegate: StyledRect {
                            implicitWidth: appRow.implicitWidth + Tokens.padding.medium * 2
                            implicitHeight: 32
                            radius: Tokens.rounding.small
                            color: Colours.palette.m3surfaceVariant

                            RowLayout {
                                id: appRow
                                anchors.fill: parent
                                anchors.leftMargin: Tokens.padding.medium
                                anchors.rightMargin: Tokens.padding.extraSmall
                                spacing: Tokens.spacing.extraSmall

                                StyledText {
                                    text: modelData
                                    color: Colours.palette.m3onSurfaceVariant
                                    font: Tokens.font.body.medium
                                }

                                IconButton {
                                    icon: "close"
                                    type: IconButton.Text
                                    inactiveOnColour: Colours.palette.m3onSurfaceVariant
                                    font: Tokens.font.icon.small
                                    padding: Tokens.padding.extraSmall / 2
                                    onClicked: removeExclusion(modelData)
                                }
                            }
                        }
                    }
                }

                // Add manual input
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    StyledTextField {
                        id: manualExcludeInput
                        Layout.fillWidth: true
                        placeholderText: qsTr("Add manually (e.g. firefox)")
                        onAccepted: {
                            if (text.trim() !== "") {
                                addExclusion(text.trim());
                                text = "";
                            }
                        }
                    }

                    IconButton {
                        icon: "add"
                        onClicked: {
                            if (manualExcludeInput.text.trim() !== "") {
                                addExclusion(manualExcludeInput.text.trim());
                                manualExcludeInput.text = "";
                            }
                        }
                    }
                }

                // Add from running apps
                StyledText {
                    text: qsTr("Click to exclude running apps:")
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.label.medium
                    visible: runningAppsModel.length > 0
                    Layout.topMargin: Tokens.spacing.extraSmall
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small
                    visible: runningAppsModel.length > 0

                    Repeater {
                        model: runningAppsModel
                        delegate: StyledRect {
                            implicitWidth: runningAppRow.implicitWidth + Tokens.padding.medium * 2
                            implicitHeight: 32
                            radius: Tokens.rounding.small
                            color: Colours.palette.m3surfaceVariant

                            StateLayer {
                                radius: parent.radius
                                onClicked: addExclusion(modelData.appId)
                            }

                            RowLayout {
                                id: runningAppRow
                                anchors.fill: parent
                                anchors.leftMargin: Tokens.padding.medium
                                anchors.rightMargin: Tokens.padding.medium
                                spacing: Tokens.spacing.extraSmall

                                StyledText {
                                    text: modelData.name
                                    color: Colours.palette.m3onSurfaceVariant
                                    font: Tokens.font.body.medium
                                }

                                StyledText {
                                    text: "(" + modelData.appId + ")"
                                    color: Colours.palette.m3onSurfaceVariant
                                    font: Tokens.font.label.small
                                    opacity: 0.6
                                }
                            }
                        }
                    }
                }
            }
        }

        // Window Background Blur Section
        SectionHeader {
            text: qsTr("Window Background Blur")
        }

        ToggleRow {
            first: true
            last: true
            text: qsTr("Enable window background blur")
            subtext: qsTr("Apply blur filters behind transparent windows")
            checked: Compositor.window_blur_enabled
            onClicked: {
                let targetState = !Compositor.window_blur_enabled;
                GlobalConfig.general.battery.preferredWindowBlur = targetState;
                Compositor.saveValue("window_blur_enabled", targetState);
                if (targetState && Compositor.blur_passes === 0) {
                    Compositor.saveValue("blur_passes", 4); // Default to 4 passes
                } else if (!targetState) {
                    Compositor.saveValue("blur_passes", 0); // Disable passes
                }
            }
        }

        // Sub-settings for Blur (only active/visible when blur passes > 0)
        ColumnLayout {
            Layout.fillWidth: true
            visible: Compositor.blur_passes > 0
            spacing: Tokens.spacing.extraSmall / 2


            StepperRow {
                label: qsTr("Blur passes")
                subtext: qsTr("Higher values increase blur strength & smooth quality")
                value: Compositor.blur_passes
                from: 1
                to: 10
                stepSize: 1
                onMoved: (value) => Compositor.saveValue("blur_passes", Math.round(value))
            }

            StepperRow {
                label: qsTr("Blur offset")
                subtext: qsTr("Offset radius for blur filter convolution (px)")
                value: Compositor.blur_offset
                from: 0.0
                to: 15.0
                stepSize: 0.5
                onMoved: (value) => Compositor.saveValue("blur_offset", parseFloat(value.toFixed(1)))
            }

            StepperRow {
                label: qsTr("Blur noise overlay")
                subtext: qsTr("Reduces color banding in blurred areas")
                value: Compositor.blur_noise
                from: 0.0
                to: 0.5
                stepSize: 0.01
                onMoved: (value) => Compositor.saveValue("blur_noise", parseFloat(value.toFixed(2)))
            }

            StepperRow {
                label: qsTr("Blur color saturation")
                subtext: qsTr("Color vibrancy/intensity boost behind windows")
                value: Compositor.blur_saturation
                from: 0.0
                to: 3.0
                stepSize: 0.1
                onMoved: (value) => Compositor.saveValue("blur_saturation", parseFloat(value.toFixed(1)))
            }

            ToggleRow {
                last: true
                text: qsTr("X-ray blur mode")
                subtext: qsTr("Sample only wallpaper for blur to maximize GPU rendering performance")
                checked: Compositor.blur_xray
                onToggled: Compositor.saveValue("blur_xray", checked)
            }
        }

        // Shell Transparency & Layer Blur Section
        SectionHeader {
            text: qsTr("Shell Transparency & Layer Blur")
        }

        ToggleRow {
            first: true
            last: !Colours.transparency.enabled && !Compositor.layer_blur_enabled
            text: qsTr("Enable shell transparency")
            subtext: qsTr("Allow background to show through drawers, panels, and taskbar")
            checked: Colours.transparency.enabled
            onToggled: {
                GlobalConfig.general.battery.preferredShellTransparency = checked;
                GlobalConfig.appearance.transparency.enabled = checked;
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: Colours.transparency.enabled
            spacing: Tokens.spacing.extraSmall / 2

            SliderRow {
                icon: "opacity"
                label: qsTr("Shell base opacity")
                valueLabel: Math.round(value * 100) + "%"
                value: Colours.transparency.base
                onMoved: v => GlobalConfig.appearance.transparency.base = v
            }

            SliderRow {
                last: true
                icon: "layers"
                label: qsTr("Shell layers opacity")
                valueLabel: Math.round(value * 100) + "%"
                value: Colours.transparency.layers
                onMoved: v => GlobalConfig.appearance.transparency.layers = v
            }
        }

        // Dedicated Liquid Glass Section (independent from Blur Presets)
        SectionHeader {
            text: qsTr("Liquid Glass")
        }

        Timer {
            id: glassAutoTuneTimer
            interval: 150
            onTriggered: {
                if (GlobalConfig.appearance.transparency.liquidGlass) {
                    root.autoTuneLiquidGlass(GlobalConfig.appearance.transparency.liquidGlassIntensity);
                }
            }
        }

        ToggleRow {
            first: true
            last: !GlobalConfig.appearance.transparency.liquidGlass
            text: qsTr("Apple Liquid Glass rim & sheen")
            subtext: GlobalConfig.appearance.transparency.enabled
                ? qsTr("SDF Fresnel specular rim, bounce refraction, and auto-tuned optical blur")
                : qsTr("Automatically enables translucency and optical blur tuning when activated")
            checked: GlobalConfig.appearance.transparency.liquidGlass
            onToggled: {
                GlobalConfig.appearance.transparency.liquidGlass = checked;
                if (checked) {
                    root.autoTuneLiquidGlass(GlobalConfig.appearance.transparency.liquidGlassIntensity);
                }
            }
        }

        SliderRow {
            visible: GlobalConfig.appearance.transparency.liquidGlass
            icon: "flare"
            label: qsTr("Glass rim & optical intensity")
            valueLabel: Math.round(value * 100) + "%"
            value: GlobalConfig.appearance.transparency.liquidGlassIntensity
            onMoved: v => {
                GlobalConfig.appearance.transparency.liquidGlassIntensity = v;
                glassAutoTuneTimer.restart();
            }
        }

        StyledRect {
            visible: GlobalConfig.appearance.transparency.liquidGlass
            Layout.fillWidth: true
            implicitHeight: glassTuneRow.implicitHeight + Tokens.padding.medium * 2
            radius: Tokens.rounding.medium
            bottomLeftRadius: Tokens.rounding.medium
            bottomRightRadius: Tokens.rounding.medium
            color: Colours.palette.m3surfaceContainer

            RowLayout {
                id: glassTuneRow
                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                spacing: Tokens.spacing.medium

                StyledText {
                    Layout.fillWidth: true
                    text: qsTr("Optical tune: Base %1% • Sat %2× • %3 passes (%4px)")
                        .arg(Math.round(GlobalConfig.appearance.transparency.base * 100))
                        .arg(Compositor.shell_blur_saturation.toFixed(1))
                        .arg(Compositor.blur_passes)
                        .arg(Compositor.blur_offset.toFixed(1))
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.label.medium
                }

                IconTextButton {
                    icon: "auto_fix_high"
                    text: qsTr("Auto-Tune")
                    type: IconTextButton.Tonal
                    isRound: true
                    onClicked: root.autoTuneLiquidGlass(GlobalConfig.appearance.transparency.liquidGlassIntensity)
                }
            }
        }

        ToggleRow {
            last: true
            text: qsTr("Enable blur on system layers")
            subtext: Colours.transparency.enabled
                ? qsTr("Apply compositor blur behind taskbar, launcher, sidebar, and shell panels")
                : qsTr("Requires shell transparency enabled above to reveal blur")
            checked: Compositor.layer_blur_enabled
            onToggled: {
                GlobalConfig.general.battery.preferredLayerBlur = checked;
                Compositor.saveValue("layer_blur_enabled", checked);
                if (checked && !Colours.transparency.enabled) {
                    GlobalConfig.general.battery.preferredShellTransparency = true;
                    GlobalConfig.appearance.transparency.enabled = true;
                }
            }
        }

        // Power Optimisation Section
        SectionHeader {
            text: qsTr("Power Optimisation")
        }

        ToggleRow {
            first: true
            last: !GlobalConfig.general.battery.adaptiveBlur
            text: qsTr("Adaptive compositor blur")
            subtext: qsTr("Temporarily disable window and layer blur on battery power to extend battery life")
            checked: GlobalConfig.general.battery.adaptiveBlur
            onToggled: GlobalConfig.general.battery.adaptiveBlur = checked
        }

        ToggleRow {
            last: true
            visible: GlobalConfig.general.battery.adaptiveBlur
            text: qsTr("Full opacity on battery")
            subtext: qsTr("Make active windows, inactive windows, and shell panels 100% opaque on battery")
            checked: GlobalConfig.general.battery.adaptiveOpacity
            onToggled: GlobalConfig.general.battery.adaptiveOpacity = checked
        }

        // Decorations Section
        SectionHeader {
            text: qsTr("Window Decorations")
        }

        ToggleRow {
            first: true
            last: true
            text: qsTr("Prefer no Client-Side Decorations (CSD)")
            subtext: qsTr("Enforce server-side window framing to avoid app control overlaps")
            checked: Compositor.prefer_no_csd
            onClicked: {
                Compositor.saveValue("prefer_no_csd", !Compositor.prefer_no_csd);
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.padding.medium
            Layout.bottomMargin: Tokens.padding.medium

            Item {
                Layout.fillWidth: true
            }

            IconTextButton {
                Layout.alignment: Qt.AlignHCenter
                icon: "restart_alt"
                text: qsTr("Reset to Recommended Defaults")
                onClicked: root.resetToRecommended()
            }

            Item {
                Layout.fillWidth: true
            }
        }
    }
}
