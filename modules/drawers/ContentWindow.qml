pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Nilastia.Blobs
import Nilastia.Config
import Nilastia.Services
import qs.components
import qs.components.containers
import qs.services
import qs.modules.bar

StyledWindow {
    id: root

    readonly property alias bar: bar
    readonly property alias panels: panels
    readonly property alias interactionWrapper: interactions
    readonly property alias dashBg: dashBg
    readonly property alias launcherBg: launcherBg
    readonly property alias sidebarBg: sidebarBg
    readonly property alias clipboardBg: clipboardBg
    readonly property alias sessionBg: sessionBg
    readonly property alias popoutBg: popoutBg
    readonly property alias utilsBg: utilsBg
    readonly property alias osdBg: osdBg
    readonly property alias notifsBg: notifsBg

    readonly property ScreenState screenState: ShellState.forScreen(screen)

    readonly property var monitor: Hypr.monitorFor(screen)
    readonly property bool hasSpecialWorkspace: (monitor?.lastIpcObject?.specialWorkspace?.name?.length ?? 0) > 0
    readonly property bool hasFullscreenOnNormalWs: monitor?.activeWorkspace?.toplevels?.values?.some(t => t.lastIpcObject?.fullscreen > 1) ?? false
    readonly property bool hasFullscreen: {
        if (hasSpecialWorkspace) {
            const specialName = monitor?.lastIpcObject?.specialWorkspace?.name;
            if (!specialName)
                return false;
            const specialWs = Hypr.workspaces?.values?.find(ws => ws.name === specialName);
            return specialWs?.toplevels?.values?.some(t => t.lastIpcObject?.fullscreen > 1) ?? false;
        }
        return hasFullscreenOnNormalWs;
    }

    property real fsTransitionProg: hasFullscreen ? 1 : 0
    readonly property real sdfBorderOffset: 1.5 + 2 * fsTransitionProg // SDFs joins are not exact, so offset by 2px to ensure nothing shows
    readonly property real borderThickness: (contentItem.Config.border.enabled ? contentItem.Config.border.thickness : 0) * (1 - fsTransitionProg)
    readonly property real borderRounding: (contentItem.Config.border.enabled ? contentItem.Config.border.rounding : 0) * (1 - fsTransitionProg)
    readonly property real shadowOpacity: 0.7 * (1 - fsTransitionProg)
    readonly property real borderLayoutThickness: hasFullscreen ? 0 : (contentItem.Config.border.enabled ? contentItem.Config.border.thickness : 0)

    property color surfaceColour: Colours.tPalette.m3surface

    readonly property bool anyPanelOpen: isTransitioning
        || screenState.launcher
        || screenState.session
        || screenState.dashboard
        || screenState.sidebar
        || screenState.clipboard
        || screenState.utilities
        || screenState.osd
        || panels.popouts.hasCurrent
        || (panels.osd && panels.osd.offsetScale < 1.0)
        || panels.notifications.visible

    readonly property bool focusGrabActive: {
        const s = root.screenState;
        const conf = root.contentItem.Config;
        if ((s.launcher && conf.launcher.enabled) || (s.session && conf.session.enabled) || (s.sidebar && conf.sidebar.enabled) || s.clipboard)
            return true;
        if ((!conf.dashboard.showOnHover || conf.dashboard.revealMode === "click") && s.dashboard && conf.dashboard.enabled)
            return true;
        if (panels.popouts.currentName.startsWith("traymenu") && (panels.popouts.current as StackView)?.depth > 1)
            return true;
        return false;
    }

    readonly property int dragMaskPadding: {
        if (root.focusGrabActive || panels.popouts.isDetached)
            return 0;

        if (monitor?.lastIpcObject.specialWorkspace?.name || monitor?.activeWorkspace?.lastIpcObject.windows > 0)
            return 0;

        const conf = contentItem.Config;
        const anyDragPanel = ["dashboard", "launcher", "session", "sidebar"].some(p => {
            const c = conf[p];
            return c && c.enabled && (c.revealMode === "drag" || (!c.revealMode && !c.showOnHover));
        });
        if (!anyDragPanel)
            return 0;

        const thresholds = [];
        for (const panel of ["dashboard", "launcher", "session", "sidebar"])
            if (contentItem.Config[panel].enabled)
                thresholds.push(contentItem.Config[panel].dragThreshold);
        return Math.min(30, Math.max(...thresholds));
    }

    onHasFullscreenChanged: {
        screenState.launcher = false;
        screenState.session = false;
        screenState.dashboard = false;
        panels.popouts.close();
    }

    name: "drawers"
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: (fsTransitionProg > 0 && contentItem.Config.general.showOverFullscreen) || (hasSpecialWorkspace && hasFullscreenOnNormalWs) ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.keyboardFocus: screenState.launcher || screenState.session || screenState.clipboard ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    mask: (isTransitioning || screenState.launcher || screenState.session || screenState.dashboard || screenState.clipboard) ? null : (hasFullscreen ? emptyRegion : regions)

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true

    Behavior on fsTransitionProg {
        Anim {}
    }

    Behavior on surfaceColour {
        CAnim {}
    }

    Region {
        id: emptyRegion

        x: panels.notifications.x + bar.implicitWidth
        y: panels.notifications.y + root.borderThickness
        width: panels.notifications.width
        height: panels.notifications.height

        Region {
            x: root.width - width
            y: panels.osdWrapper.y + root.borderThickness
            width: panels.osdWrapper.width * (1 - panels.osd.offsetScale) + root.borderThickness
            height: panels.osd.height
        }
    }

    Regions {
        id: regions

        bar: bar
        panels: panels
        win: root
    }



    StyledRect {
        anchors.fill: parent
        opacity: (root.screenState.session && Config.session.enabled) || panels.popouts.detachedMode !== "" ? 0.5 : 0
        color: Colours.palette.m3scrim

        Behavior on opacity {
            Anim {
                type: Anim.SlowEffects
            }
        }
    }

    readonly property bool isTransitioning: {
        if (typeof panels === "undefined" || !panels) return false;
        
        const launcherScale = panels.launcher ? panels.launcher.offsetScale : 1;
        const clipboardScale = panels.clipboard ? panels.clipboard.offsetScale : 1;
        const dashboardScale = panels.dashboard ? panels.dashboard.offsetScale : 1;
        const sidebarScale = panels.sidebar ? panels.sidebar.offsetScale : 1;
        const sessionScale = panels.session ? panels.session.offsetScale : 1;
        const utilitiesScale = panels.utilities ? panels.utilities.offsetScale : 1;
        const popoutsScale = panels.popoutsWrapper ? panels.popoutsWrapper.offsetScale : 1;
        const osdScale = panels.osd ? panels.osd.offsetScale : 1;
        
        return (launcherScale > 0 && launcherScale < 1) ||
               (clipboardScale > 0 && clipboardScale < 1) ||
               (dashboardScale > 0 && dashboardScale < 1) ||
               (sidebarScale > 0 && sidebarScale < 1) ||
               (sessionScale > 0 && sessionScale < 1) ||
               (utilitiesScale > 0 && utilitiesScale < 1) ||
               (popoutsScale > 0 && popoutsScale < 1) ||
               (osdScale > 0 && osdScale < 1);
    }

    Item {
        id: shellShadows
        anchors.fill: parent
        visible: Config.appearance.shellShadow.enabled && opacity > 0
        opacity: root.shadowOpacity
        Behavior on opacity { Anim {} }

        component PanelShadow: ShaderEffect {
            id: shadowComp
            required property Item bg
            property bool active: true

            readonly property real pad: Math.max(Compositor.shadow_softness, 32) + 8.0
            readonly property real itemW: bg ? (bg.width > 0 ? bg.width : bg.implicitWidth) : 0
            readonly property real itemH: bg ? (bg.height > 0 ? bg.height : bg.implicitHeight) : 0

            visible: Boolean(active && bg && bg.visible && itemW > 0 && itemH > 0 && opacity > 0.01)
            opacity: {
                if (!active || !bg || !bg.visible) return 0.0;
                if (bg.panel) {
                    if (bg.panel.offsetScale !== undefined) {
                        return (1.0 - bg.panel.offsetScale) * (bg.panel.opacity !== undefined ? bg.panel.opacity : 1.0);
                    }
                    if (bg.panel.opacity !== undefined) return bg.panel.opacity;
                }
                return bg.opacity !== undefined ? bg.opacity : 1.0;
            }

            x: bg ? bg.x - pad : 0
            y: bg ? bg.y - pad : 0
            width: Math.max(1, itemW + pad * 2)
            height: Math.max(1, itemH + pad * 2)

            property real radius: bg ? (bg.radius || 0) : 0
            property vector2d resolution: Qt.vector2d(width, height)
            property vector2d center: Qt.vector2d(pad + itemW * 0.5, pad + itemH * 0.5)
            property vector2d halfSize: Qt.vector2d(itemW * 0.5, itemH * 0.5)
            property color shadowColor: Compositor.shadow_color || Colours.palette.m3shadow || "#000000"
            property real shadowSoftness: Compositor.shadow_softness
            property real shadowOpacity: 1.0

            fragmentShader: Qt.resolvedUrl("shaders/panel_edge_shadow.frag.qsb")
        }

        // Left Bar Shadow (when bar is expanded beyond border thickness)
        ShaderEffect {
            readonly property real pad: Math.max(Compositor.shadow_softness, 32) + 8.0
            readonly property real barW: bar.implicitWidth

            visible: barW > root.borderThickness && opacity > 0.01
            x: -pad
            y: -pad
            width: Math.max(1, barW + pad * 2)
            height: Math.max(1, root.height + pad * 2)

            property real radius: 0
            property vector2d resolution: Qt.vector2d(width, height)
            property vector2d center: Qt.vector2d(pad + barW * 0.5, pad + root.height * 0.5)
            property vector2d halfSize: Qt.vector2d(barW * 0.5, root.height * 0.5)
            property color shadowColor: Compositor.shadow_color || Colours.palette.m3shadow || "#000000"
            property real shadowSoftness: Compositor.shadow_softness
            property real shadowOpacity: 1.0

            fragmentShader: Qt.resolvedUrl("shaders/panel_edge_shadow.frag.qsb")
        }

        PanelShadow {
            bg: dashBg
            active: root.screenState.dashboard || panels.dashboard.visible
        }
        PanelShadow {
            bg: launcherBg
            active: root.screenState.launcher || panels.launcher.visible
        }
        PanelShadow {
            bg: clipboardBg
            active: root.screenState.clipboard || panels.clipboard.visible
        }
        PanelShadow {
            bg: sessionBg
            active: root.screenState.session || panels.session.visible
        }
        PanelShadow {
            bg: sidebarBg
            active: root.screenState.sidebar || panels.sidebar.visible
        }
        PanelShadow {
            bg: osdBg
            active: root.screenState.osd || panels.osd.visible
        }
        PanelShadow {
            bg: notifsBg
            active: panels.notifications.visible
        }
        PanelShadow {
            bg: utilsBg
            active: root.screenState.utilities || root.screenState.sidebar || panels.utilities.visible
        }
        PanelShadow {
            bg: popoutBg
            active: panels.popouts.hasCurrent
        }
    }

    Item {
        anchors.fill: parent
        opacity: root.surfaceColour.a
        layer.enabled: false

        BlobGroup {
            id: blobGroup

            color: root.surfaceColour
            smoothing: root.contentItem.Config.border.smoothing
            glassIntensity: (GlobalConfig.appearance.transparency.enabled && GlobalConfig.appearance.transparency.liquidGlass)
                ? GlobalConfig.appearance.transparency.liquidGlassIntensity * (1.0 - root.fsTransitionProg)
                : 0.0
        }

        BlobInvertedRect {
            anchors.fill: parent
            anchors.margins: -50 // Make border thicker to smooth out bulge from closed drawers
            group: blobGroup
            radius: root.borderRounding
            visible: Boolean(root.borderThickness > 0 || root.borderRounding > 0 || bar.implicitWidth > 0)
            borderLeft: bar.implicitWidth - anchors.margins - root.sdfBorderOffset
            borderRight: root.borderThickness - anchors.margins - root.sdfBorderOffset
            borderTop: root.borderThickness - anchors.margins - root.sdfBorderOffset
            borderBottom: root.borderThickness - anchors.margins - root.sdfBorderOffset
        }

        PanelBg {
            id: dashBg
            objectName: "dashBg"

            panel: panels.dashboard
            deformAmount: 0.0
        }

        PanelBg {
            id: launcherBg
            objectName: "launcherBg"

            panel: panels.launcher
            deformAmount: 0.1
        }

        PanelBg {
            id: clipboardBg
            objectName: "clipboardBg"

            panel: panels.clipboard
            deformAmount: 0.1
        }

        PanelBg {
            id: sessionBg
            objectName: "sessionBg"

            panel: panels.sessionWrapper
            visible: panels.session.visible && panels.session.opacity > 0
            deformAmount: 0.2
            x: panels.sessionWrapper.x + panels.session.x + bar.implicitWidth
            implicitWidth: panels.session.width
        }

        PanelBg {
            id: sidebarBg
            objectName: "sidebarBg"

            panel: panels.sidebar
            deformAmount: 0.03
            implicitHeight: panel.height * (1 / rawDeformMatrix.m22) + 2
            exclude: panels.sidebar.offsetScale > 0.08 ? [] : [utilsBg]
            bottomLeftRadius: Math.max(0, Math.min(1, panels.sidebar.offsetScale / 0.3)) * radius
        }

        PanelBg {
            id: osdBg
            objectName: "osdBg"

            panel: panels.osdWrapper
            visible: panels.osd.visible && panels.osd.opacity > 0
            deformAmount: 0.25
            x: panels.osdWrapper.x + panels.osd.x + bar.implicitWidth
            implicitWidth: panels.osd.width
        }

        PanelBg {
            id: notifsBg
            objectName: "notifsBg"

            panel: panels.notifications
        }

        PanelBg {
            id: utilsBg
            objectName: "utilsBg"

            panel: panels.utilities
            deformAmount: panels.sidebar.visible ? 0.1 : 0.15
            exclude: panels.sidebar.offsetScale > 0.08 ? [] : [sidebarBg]
            topLeftRadius: Math.max(0, Math.min(1, panels.sidebar.offsetScale / 0.3)) * radius
        }

        PanelBg {
            id: popoutBg
            objectName: "popoutBg"

            // Extra width to prevent vertical movement deformation partially detaching panel from bar
            property real extraWidth: panels.popouts.isDetached ? 0 : 0.2

            panel: panels.popoutsWrapper
            deformAmount: panels.popouts.isDetached ? 0.05 : panels.popouts.hasCurrent ? 0.15 : 0.1
            x: panels.popoutsWrapper.x + panels.popouts.x + bar.implicitWidth - panels.popouts.width * extraWidth
            implicitWidth: panels.popouts.width * (1 + extraWidth)

            Behavior on extraWidth {
                Anim {}
            }
        }
    }

    Interactions {
        id: interactions
        objectName: "interactionWrapper"

        screen: root.screen
        popouts: panels.popouts
        screenState: root.screenState
        panels: panels
        bar: bar
        borderThickness: root.borderLayoutThickness
        fullscreen: root.hasFullscreen

        Panels {
            id: panels

            screen: root.screen
            screenState: root.screenState
            bar: bar
            borderThickness: root.borderThickness

            utilities.horizontalStretch: (sidebarBg.rawDeformMatrix.m11 - 1) / 2 + 1
            utilities.deformMatrix: utilsBg.rawDeformMatrix

            launcher.transform: Matrix4x4 {
                matrix: launcherBg.deformMatrix
            }
            clipboard.transform: Matrix4x4 {
                matrix: clipboardBg.deformMatrix
            }
            session.transform: Matrix4x4 {
                matrix: sessionBg.deformMatrix
            }
            sidebar.transform: Matrix4x4 {
                matrix: sidebarBg.deformMatrix
            }
            osd.transform: Matrix4x4 {
                matrix: osdBg.deformMatrix
            }
            notifications.transform: Matrix4x4 {
                matrix: notifsBg.deformMatrix
            }
            utilities.transform: Matrix4x4 {
                matrix: utilsBg.deformMatrix
            }
            popouts.transform: Matrix4x4 {
                matrix: popoutBg.deformMatrix
            }
        }

        BarWrapper {
            id: bar

            anchors.top: parent.top
            anchors.bottom: parent.bottom

            screen: root.screen
            screenState: root.screenState
            popouts: panels.popouts

            fullscreen: root.hasFullscreen
        }
    }

    ShellState.ComponentRef {
        screen: root.screen
        slot: "rootWindow"
        component: root
    }

    ShellState.ComponentRef {
        screen: root.screen
        slot: "interactionWrapper"
        component: interactions
    }

    ShellState.ComponentRef {
        screen: root.screen
        slot: "bar"
        component: bar
    }

    ShellState.ComponentRef {
        screen: root.screen
        slot: "panels"
        component: panels
    }

    component PanelBg: BlobRect {
        required property Item panel
        property real deformAmount: 0.15

        group: blobGroup
        visible: panel ? (panel.visible && panel.opacity > 0) : false
        x: panel ? panel.x + bar.implicitWidth : 0
        y: panel ? panel.y + root.borderThickness : 0
        implicitWidth: panel ? panel.width : 0
        implicitHeight: panel ? panel.height : 0
        radius: Tokens.rounding.extraLarge
        deformScale: (deformAmount * Config.appearance.deformScale) / 10000
    }

    // Apple-style Liquid Glass Specular Rim & Sheen (0% idle cost: active only when panels are visible)
    Item {
        id: liquidGlassRims
        anchors.fill: parent
        z: 0
        visible: GlobalConfig.appearance.transparency.enabled && GlobalConfig.appearance.transparency.liquidGlass && opacity > 0
        opacity: 1.0 - root.fsTransitionProg

        component PanelGlass: Item {
            required property Item bg
            readonly property real intensity: GlobalConfig.appearance.transparency.liquidGlassIntensity

            visible: Boolean(bg && bg.visible && width > 4 && height > 4 && opacity > 0.01)
            opacity: {
                if (!bg || !bg.visible) return 0.0;
                if (bg.panel && bg.panel.offsetScale !== undefined)
                    return Math.max(0, 1.0 - bg.panel.offsetScale) * (bg.panel.opacity !== undefined ? bg.panel.opacity : 1.0);
                return bg.opacity !== undefined ? bg.opacity : 1.0;
            }
            x: bg ? bg.x : 0
            y: bg ? bg.y : 0
            width: bg ? bg.width : 0
            height: bg ? bg.height : 0

            // Soft top-to-bottom glass sheen (no 4-corner border so SDF inverse curves stay seamless)
            Rectangle {
                anchors.fill: parent
                radius: bg ? (bg.radius || 0) : 0
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.09 * intensity) }
                    GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.02 * intensity) }
                    GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
                }
            }
        }

        PanelGlass { bg: dashBg }
        PanelGlass { bg: launcherBg }
        PanelGlass { bg: clipboardBg }
        PanelGlass { bg: sessionBg }
        PanelGlass { bg: sidebarBg }
        PanelGlass { bg: popoutBg }
        PanelGlass { bg: utilsBg }
        PanelGlass { bg: osdBg }
        PanelGlass { bg: notifsBg }
    }

    readonly property bool shellBlurActive: Compositor.layer_blur_enabled && GlobalConfig.appearance.transparency.enabled
    readonly property bool barBlurOpen: bar.implicitWidth > root.borderThickness
        || root.screenState.dashboard
        || root.screenState.launcher
        || panels.popouts.hasCurrent
        || bar.isHovered
    readonly property bool anyBlurPanelOpen: dashBg.visible
        || launcherBg.visible
        || sidebarBg.visible
        || clipboardBg.visible
        || sessionBg.visible
        || popoutBg.visible
        || utilsBg.visible
        || osdBg.visible
        || notifsBg.visible

    // Keep blurRegionRef permanently bound with a 1x1 anchor so Niri never blurs the entire surface,
    // tracking each panel's live visible bounds so blur slides and bounces in sync with the shell.
    BackgroundEffect.blurRegion: blurRegionRef

    Region {
        id: blurRegionRef

        Region {
            x: 0
            y: 0
            width: 1
            height: 1
        }

        Region {
            x: 0
            y: 0
            width: shellBlurActive && barBlurOpen && (bar.implicitWidth > root.borderThickness) ? bar.implicitWidth : 0
            height: shellBlurActive && barBlurOpen ? root.height : 0
        }

        Region {
            id: dashBlur
            readonly property bool active: shellBlurActive && dashBg.visible
            readonly property int bx: Math.floor(dashBg.x + dashBg.width * 0.5 * (1 - dashBg.rawDeformMatrix.m11) + dashBg.rawDeformMatrix.m14)
            readonly property int by: Math.floor(dashBg.y + dashBg.height * 0.5 * (1 - dashBg.rawDeformMatrix.m22) + dashBg.rawDeformMatrix.m24)
            readonly property int bw: Math.ceil(dashBg.width * dashBg.rawDeformMatrix.m11)
            readonly property int bh: Math.ceil(dashBg.height * dashBg.rawDeformMatrix.m22)
            readonly property int topY: Math.max(0, by)
            x: bx
            y: topY
            width: active ? bw : 0
            height: active ? Math.max(0, by + bh - topY) : 0
            radius: dashBg.radius
        }

        // True concave inverse-curve fillets for Dashboard (top edge)
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: dashBlur.bx - r; y: 0; width: dashBlur.active ? r : 0; height: dashBlur.active ? r : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: dashBlur.bx - r * 2; y: 0; width: dashBlur.active ? r * 2 : 0; height: dashBlur.active ? r * 2 : 0; radius: r
            intersection: Intersection.Subtract
        }
        Region {
            x: dashBlur.bx; y: 0; width: dashBlur.active ? dashBg.radius : 0; height: dashBlur.active ? Math.max(0, dashBlur.topY + dashBg.radius) : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: dashBlur.bx + dashBlur.bw; y: 0; width: dashBlur.active ? r : 0; height: dashBlur.active ? r : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: dashBlur.bx + dashBlur.bw; y: 0; width: dashBlur.active ? r * 2 : 0; height: dashBlur.active ? r * 2 : 0; radius: r
            intersection: Intersection.Subtract
        }
        Region {
            x: dashBlur.bx + dashBlur.bw - dashBg.radius; y: 0; width: dashBlur.active ? dashBg.radius : 0; height: dashBlur.active ? Math.max(0, dashBlur.topY + dashBg.radius) : 0
        }

        Region {
            id: launcherBlur
            readonly property bool active: shellBlurActive && launcherBg.visible
            readonly property real bx: launcherBg.x + launcherBg.width * 0.5 * (1 - launcherBg.rawDeformMatrix.m11) + launcherBg.rawDeformMatrix.m14
            readonly property real by: launcherBg.y + launcherBg.height * 0.5 * (1 - launcherBg.rawDeformMatrix.m22) + launcherBg.rawDeformMatrix.m24
            readonly property real bw: launcherBg.width * launcherBg.rawDeformMatrix.m11
            readonly property real bh: launcherBg.height * launcherBg.rawDeformMatrix.m22
            x: bx
            y: by
            width: active ? bw : 0
            height: active ? Math.max(0, Math.min(root.height, by + bh) - by) : 0
            radius: launcherBg.radius
        }

        // True concave inverse-curve fillets for Launcher (bottom edge)
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: launcherBlur.bx - r; y: launcherBlur.by + launcherBlur.bh - r; width: launcherBlur.active ? r : 0; height: launcherBlur.active ? r : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: launcherBlur.bx - r * 2; y: launcherBlur.by + launcherBlur.bh - r * 2; width: launcherBlur.active ? r * 2 : 0; height: launcherBlur.active ? r * 2 : 0; radius: r
            intersection: Intersection.Subtract
        }
        Region {
            x: launcherBlur.bx; y: launcherBlur.by + launcherBlur.bh - launcherBg.radius; width: launcherBlur.active ? launcherBg.radius : 0; height: launcherBlur.active ? launcherBg.radius : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: launcherBlur.bx + launcherBlur.bw; y: launcherBlur.by + launcherBlur.bh - r; width: launcherBlur.active ? r : 0; height: launcherBlur.active ? r : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: launcherBlur.bx + launcherBlur.bw; y: launcherBlur.by + launcherBlur.bh - r * 2; width: launcherBlur.active ? r * 2 : 0; height: launcherBlur.active ? r * 2 : 0; radius: r
            intersection: Intersection.Subtract
        }
        Region {
            x: launcherBlur.bx + launcherBlur.bw - launcherBg.radius; y: launcherBlur.by + launcherBlur.bh - launcherBg.radius; width: launcherBlur.active ? launcherBg.radius : 0; height: launcherBlur.active ? launcherBg.radius : 0
        }

        Region {
            id: sidebarBlur
            readonly property bool active: shellBlurActive && sidebarBg.visible
            readonly property real bx: sidebarBg.x + sidebarBg.width * 0.5 * (1 - sidebarBg.rawDeformMatrix.m11) + sidebarBg.rawDeformMatrix.m14
            readonly property real by: sidebarBg.y + sidebarBg.height * 0.5 * (1 - sidebarBg.rawDeformMatrix.m22) + sidebarBg.rawDeformMatrix.m24
            readonly property real bw: sidebarBg.width * sidebarBg.rawDeformMatrix.m11
            readonly property real bh: sidebarBg.height * sidebarBg.rawDeformMatrix.m22
            x: bx
            y: by
            width: active ? Math.max(0, Math.min(root.width, bx + bw) - bx) : 0
            height: active ? bh : 0
            radius: sidebarBg.radius
        }

        // True concave inverse-curve fillets for Sidebar (right edge)
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: sidebarBlur.bx + sidebarBlur.bw - r; y: sidebarBlur.by - r; width: sidebarBlur.active ? r : 0; height: sidebarBlur.active ? r : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: sidebarBlur.bx + sidebarBlur.bw - r * 2; y: sidebarBlur.by - r * 2; width: sidebarBlur.active ? r * 2 : 0; height: sidebarBlur.active ? r * 2 : 0; radius: r
            intersection: Intersection.Subtract
        }
        Region {
            x: sidebarBlur.bx + sidebarBlur.bw - sidebarBg.radius; y: sidebarBlur.by; width: sidebarBlur.active ? sidebarBg.radius : 0; height: sidebarBlur.active ? sidebarBg.radius : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: sidebarBlur.bx + sidebarBlur.bw - r; y: sidebarBlur.by + sidebarBlur.bh; width: sidebarBlur.active ? r : 0; height: sidebarBlur.active ? r : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: sidebarBlur.bx + sidebarBlur.bw - r * 2; y: sidebarBlur.by + sidebarBlur.bh; width: sidebarBlur.active ? r * 2 : 0; height: sidebarBlur.active ? r * 2 : 0; radius: r
            intersection: Intersection.Subtract
        }
        Region {
            x: sidebarBlur.bx + sidebarBlur.bw - sidebarBg.radius; y: sidebarBlur.by + sidebarBlur.bh - sidebarBg.radius; width: sidebarBlur.active ? sidebarBg.radius : 0; height: sidebarBlur.active ? sidebarBg.radius : 0
        }

        Region {
            id: clipboardBlur
            readonly property bool active: shellBlurActive && clipboardBg.visible
            readonly property real bx: clipboardBg.x + clipboardBg.width * 0.5 * (1 - clipboardBg.rawDeformMatrix.m11) + clipboardBg.rawDeformMatrix.m14
            readonly property real by: clipboardBg.y + clipboardBg.height * 0.5 * (1 - clipboardBg.rawDeformMatrix.m22) + clipboardBg.rawDeformMatrix.m24
            readonly property real bw: clipboardBg.width * clipboardBg.rawDeformMatrix.m11
            readonly property real bh: clipboardBg.height * clipboardBg.rawDeformMatrix.m22
            x: bx
            y: by
            width: active ? bw : 0
            height: active ? Math.max(0, Math.min(root.height, by + bh) - by) : 0
            radius: clipboardBg.radius
        }

        // True concave inverse-curve fillets for Clipboard (bottom edge)
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: clipboardBlur.bx - r; y: clipboardBlur.by + clipboardBlur.bh - r; width: clipboardBlur.active ? r : 0; height: clipboardBlur.active ? r : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: clipboardBlur.bx - r * 2; y: clipboardBlur.by + clipboardBlur.bh - r * 2; width: clipboardBlur.active ? r * 2 : 0; height: clipboardBlur.active ? r * 2 : 0; radius: r
            intersection: Intersection.Subtract
        }
        Region {
            x: clipboardBlur.bx; y: clipboardBlur.by + clipboardBlur.bh - clipboardBg.radius; width: clipboardBlur.active ? clipboardBg.radius : 0; height: clipboardBlur.active ? clipboardBg.radius : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: clipboardBlur.bx + clipboardBlur.bw; y: clipboardBlur.by + clipboardBlur.bh - r; width: clipboardBlur.active ? r : 0; height: clipboardBlur.active ? r : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: clipboardBlur.bx + clipboardBlur.bw; y: clipboardBlur.by + clipboardBlur.bh - r * 2; width: clipboardBlur.active ? r * 2 : 0; height: clipboardBlur.active ? r * 2 : 0; radius: r
            intersection: Intersection.Subtract
        }
        Region {
            x: clipboardBlur.bx + clipboardBlur.bw - clipboardBg.radius; y: clipboardBlur.by + clipboardBlur.bh - clipboardBg.radius; width: clipboardBlur.active ? clipboardBg.radius : 0; height: clipboardBlur.active ? clipboardBg.radius : 0
        }

        Region {
            id: sessionBlur
            readonly property bool active: shellBlurActive && sessionBg.visible
            readonly property real bx: sessionBg.x + sessionBg.width * 0.5 * (1 - sessionBg.rawDeformMatrix.m11) + sessionBg.rawDeformMatrix.m14
            readonly property real by: sessionBg.y + sessionBg.height * 0.5 * (1 - sessionBg.rawDeformMatrix.m22) + sessionBg.rawDeformMatrix.m24
            readonly property real bw: sessionBg.width * sessionBg.rawDeformMatrix.m11
            readonly property real bh: sessionBg.height * sessionBg.rawDeformMatrix.m22
            x: bx
            y: by
            width: active ? Math.max(0, Math.min(root.width, bx + bw) - bx) : 0
            height: active ? bh : 0
            radius: sessionBg.radius
        }

        // True concave inverse-curve fillets for Session (right edge)
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: sessionBlur.bx + sessionBlur.bw - r; y: sessionBlur.by - r; width: sessionBlur.active ? r : 0; height: sessionBlur.active ? r : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: sessionBlur.bx + sessionBlur.bw - r * 2; y: sessionBlur.by - r * 2; width: sessionBlur.active ? r * 2 : 0; height: sessionBlur.active ? r * 2 : 0; radius: r
            intersection: Intersection.Subtract
        }
        Region {
            x: sessionBlur.bx + sessionBlur.bw - sessionBg.radius; y: sessionBlur.by; width: sessionBlur.active ? sessionBg.radius : 0; height: sessionBlur.active ? sessionBg.radius : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: sessionBlur.bx + sessionBlur.bw - r; y: sessionBlur.by + sessionBlur.bh; width: sessionBlur.active ? r : 0; height: sessionBlur.active ? r : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: sessionBlur.bx + sessionBlur.bw - r * 2; y: sessionBlur.by + sessionBlur.bh; width: sessionBlur.active ? r * 2 : 0; height: sessionBlur.active ? r * 2 : 0; radius: r
            intersection: Intersection.Subtract
        }
        Region {
            x: sessionBlur.bx + sessionBlur.bw - sessionBg.radius; y: sessionBlur.by + sessionBlur.bh - sessionBg.radius; width: sessionBlur.active ? sessionBg.radius : 0; height: sessionBlur.active ? sessionBg.radius : 0
        }

        Region {
            id: popoutBlur
            readonly property bool active: shellBlurActive && popoutBg.visible
            readonly property real bx: popoutBg.x + popoutBg.width * 0.5 * (1 - popoutBg.rawDeformMatrix.m11) + popoutBg.rawDeformMatrix.m14
            readonly property real by: popoutBg.y + popoutBg.height * 0.5 * (1 - popoutBg.rawDeformMatrix.m22) + popoutBg.rawDeformMatrix.m24
            readonly property real bw: popoutBg.width * popoutBg.rawDeformMatrix.m11
            readonly property real bh: popoutBg.height * popoutBg.rawDeformMatrix.m22
            readonly property int clampedX: Math.max(bar.implicitWidth, bx)
            x: clampedX
            y: by
            width: active ? Math.max(0, bx + bw - clampedX) : 0
            height: active ? bh : 0
            radius: popoutBg.radius
        }

        // True concave inverse-curve fillets for Popouts (left edge against Bar, clamped to bar.implicitWidth so it never carves holes in the bar)
        Region {
            readonly property bool active: popoutBlur.active && !panels.popouts.isDetached
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: bar.implicitWidth; y: popoutBlur.by - r; width: active ? r : 0; height: active ? r : 0
        }
        Region {
            readonly property bool active: popoutBlur.active && !panels.popouts.isDetached
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: bar.implicitWidth; y: popoutBlur.by - r * 2; width: active ? r * 2 : 0; height: active ? r * 2 : 0; radius: r
            intersection: Intersection.Subtract
        }
        Region {
            readonly property bool active: popoutBlur.active && !panels.popouts.isDetached
            x: bar.implicitWidth; y: popoutBlur.by; width: active ? popoutBg.radius : 0; height: active ? popoutBg.radius : 0
        }
        Region {
            readonly property bool active: popoutBlur.active && !panels.popouts.isDetached
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: bar.implicitWidth; y: popoutBlur.by + popoutBlur.bh; width: active ? r : 0; height: active ? r : 0
        }
        Region {
            readonly property bool active: popoutBlur.active && !panels.popouts.isDetached
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: bar.implicitWidth; y: popoutBlur.by + popoutBlur.bh; width: active ? r * 2 : 0; height: active ? r * 2 : 0; radius: r
            intersection: Intersection.Subtract
        }
        Region {
            readonly property bool active: popoutBlur.active && !panels.popouts.isDetached
            x: bar.implicitWidth; y: popoutBlur.by + popoutBlur.bh - popoutBg.radius; width: active ? popoutBg.radius : 0; height: active ? popoutBg.radius : 0
        }

        Region {
            id: utilsBlur
            readonly property bool active: shellBlurActive && utilsBg.visible
            readonly property real bx: utilsBg.x + utilsBg.width * 0.5 * (1 - utilsBg.rawDeformMatrix.m11) + utilsBg.rawDeformMatrix.m14
            readonly property real by: utilsBg.y + utilsBg.height * 0.5 * (1 - utilsBg.rawDeformMatrix.m22) + utilsBg.rawDeformMatrix.m24
            readonly property real bw: utilsBg.width * utilsBg.rawDeformMatrix.m11
            readonly property real bh: utilsBg.height * utilsBg.rawDeformMatrix.m22
            x: bx
            y: by
            width: active ? bw : 0
            height: active ? Math.max(0, Math.min(root.height, by + bh) - by) : 0
            radius: utilsBg.radius
        }

        // True concave inverse-curve fillets & corner fill for Utilities (bottom-right corner)
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: utilsBlur.bx + utilsBlur.bw - r; y: utilsBlur.by - r; width: utilsBlur.active ? r : 0; height: utilsBlur.active ? r : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: utilsBlur.bx + utilsBlur.bw - r * 2; y: utilsBlur.by - r * 2; width: utilsBlur.active ? r * 2 : 0; height: utilsBlur.active ? r * 2 : 0; radius: r
            intersection: Intersection.Subtract
        }
        Region {
            x: utilsBlur.bx + utilsBlur.bw - utilsBg.radius; y: utilsBlur.by; width: utilsBlur.active ? utilsBg.radius : 0; height: utilsBlur.active ? utilsBg.radius : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: utilsBlur.bx - r; y: utilsBlur.by + utilsBlur.bh - r; width: utilsBlur.active ? r : 0; height: utilsBlur.active ? r : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: utilsBlur.bx - r * 2; y: utilsBlur.by + utilsBlur.bh - r * 2; width: utilsBlur.active ? r * 2 : 0; height: utilsBlur.active ? r * 2 : 0; radius: r
            intersection: Intersection.Subtract
        }
        Region {
            x: utilsBlur.bx; y: utilsBlur.by + utilsBlur.bh - utilsBg.radius; width: utilsBlur.active ? utilsBg.radius : 0; height: utilsBlur.active ? utilsBg.radius : 0
        }
        Region {
            x: utilsBlur.bx + utilsBlur.bw - utilsBg.radius; y: utilsBlur.by + utilsBlur.bh - utilsBg.radius; width: utilsBlur.active ? utilsBg.radius : 0; height: utilsBlur.active ? utilsBg.radius : 0
        }

        Region {
            id: osdBlur
            readonly property bool active: shellBlurActive && osdBg.visible
            readonly property real bx: osdBg.x + osdBg.width * 0.5 * (1 - osdBg.rawDeformMatrix.m11) + osdBg.rawDeformMatrix.m14
            readonly property real by: osdBg.y + osdBg.height * 0.5 * (1 - osdBg.rawDeformMatrix.m22) + osdBg.rawDeformMatrix.m24
            readonly property real bw: osdBg.width * osdBg.rawDeformMatrix.m11
            readonly property real bh: osdBg.height * osdBg.rawDeformMatrix.m22
            x: bx
            y: by
            width: active ? Math.max(0, Math.min(root.width, bx + bw) - bx) : 0
            height: active ? bh : 0
            radius: osdBg.radius
        }

        // True concave inverse-curve fillets for OSD (right edge)
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: osdBlur.bx + osdBlur.bw - r; y: osdBlur.by - r; width: osdBlur.active ? r : 0; height: osdBlur.active ? r : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: osdBlur.bx + osdBlur.bw - r * 2; y: osdBlur.by - r * 2; width: osdBlur.active ? r * 2 : 0; height: osdBlur.active ? r * 2 : 0; radius: r
            intersection: Intersection.Subtract
        }
        Region {
            x: osdBlur.bx + osdBlur.bw - osdBg.radius; y: osdBlur.by; width: osdBlur.active ? osdBg.radius : 0; height: osdBlur.active ? osdBg.radius : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: osdBlur.bx + osdBlur.bw - r; y: osdBlur.by + osdBlur.bh; width: osdBlur.active ? r : 0; height: osdBlur.active ? r : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: osdBlur.bx + osdBlur.bw - r * 2; y: osdBlur.by + osdBlur.bh; width: osdBlur.active ? r * 2 : 0; height: osdBlur.active ? r * 2 : 0; radius: r
            intersection: Intersection.Subtract
        }
        Region {
            x: osdBlur.bx + osdBlur.bw - osdBg.radius; y: osdBlur.by + osdBlur.bh - osdBg.radius; width: osdBlur.active ? osdBg.radius : 0; height: osdBlur.active ? osdBg.radius : 0
        }

        Region {
            id: notifsBlur
            readonly property bool active: shellBlurActive && notifsBg.visible
            readonly property int bx: Math.floor(notifsBg.x + notifsBg.width * 0.5 * (1 - notifsBg.rawDeformMatrix.m11) + notifsBg.rawDeformMatrix.m14)
            readonly property int by: Math.floor(notifsBg.y + notifsBg.height * 0.5 * (1 - notifsBg.rawDeformMatrix.m22) + notifsBg.rawDeformMatrix.m24)
            readonly property int bw: Math.ceil(notifsBg.width * notifsBg.rawDeformMatrix.m11)
            readonly property int bh: Math.ceil(notifsBg.height * notifsBg.rawDeformMatrix.m22)
            x: bx
            y: by
            width: active ? bw : 0
            height: active ? bh : 0
            radius: notifsBg.radius
        }

        // True concave inverse-curve fillets & corner fill for Notifications (top-right corner)
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: notifsBlur.bx - r; y: 0; width: notifsBlur.active ? r : 0; height: notifsBlur.active ? r : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: notifsBlur.bx - r * 2; y: 0; width: notifsBlur.active ? r * 2 : 0; height: notifsBlur.active ? r * 2 : 0; radius: r
            intersection: Intersection.Subtract
        }
        Region {
            x: notifsBlur.bx; y: 0; width: notifsBlur.active ? notifsBg.radius : 0; height: notifsBlur.active ? Math.max(0, notifsBlur.by + notifsBg.radius) : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: notifsBlur.bx + notifsBlur.bw - r; y: notifsBlur.by + notifsBlur.bh; width: notifsBlur.active ? r : 0; height: notifsBlur.active ? r : 0
        }
        Region {
            readonly property int r: Math.max(4, Math.round(blobGroup.smoothing * 0.65))
            x: notifsBlur.bx + notifsBlur.bw - r * 2; y: notifsBlur.by + notifsBlur.bh; width: notifsBlur.active ? r * 2 : 0; height: notifsBlur.active ? r * 2 : 0; radius: r
            intersection: Intersection.Subtract
        }
        Region {
            x: notifsBlur.bx + notifsBlur.bw - notifsBg.radius; y: notifsBlur.by + notifsBlur.bh - notifsBg.radius; width: notifsBlur.active ? Math.max(0, root.width - (notifsBlur.bx + notifsBlur.bw - notifsBg.radius)) : 0; height: notifsBlur.active ? notifsBg.radius : 0
        }
        Region {
            x: notifsBlur.bx + notifsBlur.bw - notifsBg.radius; y: 0; width: notifsBlur.active ? Math.max(0, root.width - (notifsBlur.bx + notifsBlur.bw - notifsBg.radius)) : 0; height: notifsBlur.active ? Math.max(0, notifsBlur.by + notifsBg.radius) : 0
        }
    }
}
