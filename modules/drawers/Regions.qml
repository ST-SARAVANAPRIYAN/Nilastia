pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Nilastia.Config
import qs.modules.bar as Bar
import qs.components

Region {
    id: root

    required property Bar.BarWrapper bar
    required property Panels panels
    required property var win

    readonly property real borderThickness: win.contentItem.Config.border.enabled ? win.contentItem.Config.border.thickness : 0
    readonly property real clampedThickness: win.contentItem.Config.border.clampedThickness
    readonly property var config: win.contentItem.Config
    readonly property real extraLargeRounding: win.contentItem.Tokens.rounding.extraLarge
    readonly property real edgeTriggerSize: 4

    function isTriggerable(cfg) {
        if (!cfg || !cfg.enabled)
            return false;
        if (cfg.revealMode !== undefined && cfg.revealMode !== "")
            return cfg.revealMode === "click" || cfg.revealMode === "hover";
        return cfg.showOnHover ?? false;
    }

    function panelTriggerHeight(panel, cfg) {
        if (!panel) return 0;
        if (panel.offsetScale < 1)
            return panel.height + root.borderThickness;
        if (isTriggerable(cfg))
            return Math.max(root.borderThickness, root.edgeTriggerSize);
        return root.borderThickness;
    }

    function panelTriggerWidth(panel, cfg) {
        if (!panel) return 0;
        if (panel.offsetScale < 1)
            return panel.width + root.borderThickness;
        if (isTriggerable(cfg))
            return Math.max(root.borderThickness, root.edgeTriggerSize);
        return root.borderThickness;
    }

    x: bar.clampedWidth + win.dragMaskPadding
    y: clampedThickness + win.dragMaskPadding
    width: win.width - bar.clampedWidth - clampedThickness - win.dragMaskPadding * 2
    height: win.height - clampedThickness * 2 - win.dragMaskPadding * 2
    intersection: Intersection.Xor

    R {
        panel: root.panels.dashboard
        y: 0
        height: root.panelTriggerHeight(panel, root.config.dashboard)
    }

    R {
        panel: root.panels.launcher
        y: root.win.height - height
        height: root.panelTriggerHeight(panel, root.config.launcher)
    }

    R {
        panel: root.panels.clipboard
        y: root.win.height - height
        height: panel ? (panel.offsetScale < 1 ? panel.height + root.borderThickness : root.borderThickness) : 0
    }

    R {
        id: sessionRegion

        panel: root.panels.sessionWrapper
        x: root.win.width - width
        width: panel ? (root.panels.session.offsetScale < 1 ? panel.width + root.borderThickness : 0) + sidebarRegion.width : 0
    }

    R {
        id: sidebarRegion

        panel: root.panels.sidebar
        x: root.win.width - width
        width: root.panelTriggerWidth(panel, root.config.sidebar)
    }

    R {
        panel: root.panels.osdWrapper
        x: root.win.width - width
        width: panel ? (root.panels.osd.offsetScale < 1 ? panel.width + root.borderThickness : (root.isTriggerable(root.config.osd) ? root.edgeTriggerSize : 0)) + sessionRegion.width : 0
    }

    R {
        panel: root.panels.notifications
        y: 0
        height: panel ? panel.height + root.borderThickness : 0
    }

    R {
        panel: root.panels.utilities
        y: root.win.height - height
        height: root.panelTriggerHeight(panel, root.config.utilities)
    }

    R {
        panel: root.panels.popoutsWrapper
        width: panel ? (panel.offsetScale < 1 ? panel.width : 0) : 0
    }

    component R: Region {
        required property Item panel

        x: panel ? panel.x + root.bar.implicitWidth : 0
        y: panel ? panel.y + root.borderThickness : 0
        width: panel ? panel.width : 0
        height: panel ? panel.height : 0
        radius: panel && panel.offsetScale < 1 ? root.extraLargeRounding : 0
        intersection: Intersection.Subtract
    }
}
