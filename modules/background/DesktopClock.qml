pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Nilastia.Config
import qs.components
import qs.services
import qs.utils

Item {
    id: root

    required property Item wallpaper
    required property real absX
    required property real absY

    property real clockScale: Time.clockCustomScale
    readonly property bool bgEnabled: Config.background.desktopClock.background.enabled
    readonly property bool blurEnabled: bgEnabled && Config.background.desktopClock.background.blur && !GameMode.enabled
    readonly property bool invertColors: Config.background.desktopClock.invertColors
    readonly property string colorMode: Config.background.desktopClock.colorMode
    readonly property bool useLightSet: Colours.light ? !invertColors : invertColors
    readonly property color safePrimary: {
        if (colorMode === "white")
            return "#FFFFFF";
        if (colorMode === "dark")
            return "#111318";
        if (colorMode === "accent")
            return useLightSet ? Colours.palette.m3primaryContainer : Colours.palette.m3primary;
        // "contrast": high-legibility foreground subtly tinted with theme primary
        const base = useLightSet ? "#111318" : "#FFFFFF";
        return Qt.tint(base, Qt.alpha(Colours.palette.m3primary, 0.16));
    }
    readonly property color safeSecondary: {
        if (colorMode === "white")
            return Qt.rgba(1, 1, 1, 0.88);
        if (colorMode === "dark")
            return Qt.rgba(0.07, 0.08, 0.1, 0.84);
        if (colorMode === "accent")
            return useLightSet ? Colours.palette.m3secondaryContainer : Colours.palette.m3secondary;
        const base = useLightSet ? "#1E222B" : "#F1F5F9";
        return Qt.tint(base, Qt.alpha(Colours.palette.m3secondary, 0.16));
    }
    readonly property color safeTertiary: {
        if (colorMode === "white")
            return Qt.rgba(1, 1, 1, 0.78);
        if (colorMode === "dark")
            return Qt.rgba(0.07, 0.08, 0.1, 0.72);
        if (colorMode === "accent")
            return useLightSet ? Colours.palette.m3tertiaryContainer : Colours.palette.m3tertiary;
        const base = useLightSet ? "#2B303C" : "#E2E8F0";
        return Qt.tint(base, Qt.alpha(Colours.palette.m3tertiary, 0.16));
    }

    implicitWidth: (styleLoader.item ? styleLoader.item.implicitWidth : 350) + (Tokens.padding.large * 4 * root.clockScale)
    implicitHeight: (styleLoader.item ? styleLoader.item.implicitHeight : 150) + (Tokens.padding.extraLargeIncreased * root.clockScale)

    width: implicitWidth
    height: implicitHeight

    Item {
        id: clockContainer

        anchors.fill: parent

        layer.enabled: Config.background.desktopClock.shadow.enabled
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: root.colorMode === "dark" ? Qt.rgba(1, 1, 1, 0.35) : Qt.rgba(0, 0, 0, 0.85)
            shadowOpacity: root.colorMode === "accent"
                ? Config.background.desktopClock.shadow.opacity
                : Math.max(Config.background.desktopClock.shadow.opacity, 0.82)
            shadowBlur: Config.background.desktopClock.shadow.blur
        }

        Loader {
            asynchronous: true
            anchors.fill: parent
            active: root.blurEnabled

            sourceComponent: MultiEffect {
                source: ShaderEffectSource {
                    id: clockShaderSource
                    sourceItem: root.wallpaper
                    sourceRect: Qt.rect(root.absX, root.absY, root.width, root.height)
                    live: false

                    Connections {
                        target: root
                        function onAbsXChanged() { clockShaderSource.scheduleUpdate(); }
                        function onAbsYChanged() { clockShaderSource.scheduleUpdate(); }
                        function onWidthChanged() { clockShaderSource.scheduleUpdate(); }
                        function onHeightChanged() { clockShaderSource.scheduleUpdate(); }
                    }

                    Connections {
                        target: Wallpapers
                        function onCurrentChanged() { clockShaderSource.scheduleUpdate(); }
                    }
                }
                maskSource: backgroundPlate
                maskEnabled: true
                blurEnabled: true
                blur: 1
                blurMax: 64
                autoPaddingEnabled: false
            }
        }

        StyledRect {
            id: backgroundPlate

            visible: root.bgEnabled
            anchors.fill: parent
            radius: Tokens.rounding.extraLarge * root.clockScale
            opacity: Config.background.desktopClock.background.opacity
            color: Colours.palette.m3surface

            layer.enabled: root.blurEnabled
        }

        Loader {
            id: styleLoader
            anchors.centerIn: parent
            asynchronous: true

            source: {
                const s = (Config.background.desktopClock.style || "default").toLowerCase();
                if (s.startsWith("custom:")) {
                    const name = Config.background.desktopClock.style.slice(7);
                    return `file://${Paths.config}/clocks/${name}.qml`;
                }
                const builtIn = {
                    "pill": "clocks/Pill.qml",
                    "minimal": "clocks/Minimal.qml",
                    "analog": "clocks/Analog.qml",
                    "flower": "clocks/Flower.qml",
                    "clover": "clocks/Clover.qml",
                    "stacked": "clocks/Stacked.qml",
                    "bento": "clocks/Bento.qml",
                    "modern": "clocks/Modern.qml",
                    "pixel": "clocks/Pixel.qml",
                    "coloros": "clocks/ColorOS.qml",
                    "nothing": "clocks/Nothing.qml",
                    "editorial": "clocks/Editorial.qml",
                    "accentsplit": "clocks/AccentSplit.qml",
                    "fluid": "clocks/Fluid.qml"
                };
                return builtIn[s] || "clocks/Default.qml";
            }
        }
    }

    // Outline border when unlocked OR hovered
    StyledRect {
        anchors.fill: parent
        anchors.margins: -4
        color: "transparent"
        border.color: Colours.palette.m3primary
        border.width: 1.5
        radius: backgroundPlate.radius + 4
        visible: !Time.clockLockPosition || dragArea.containsMouse
        opacity: (!Time.clockLockPosition && (dragArea.pressed || resizeArea.pressed)) ? 0.8 : ((!Time.clockLockPosition || dragArea.containsMouse) ? 0.35 : 0.0)

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }
    }

    // Top-right color cycle + lock / unlock control pills
    function cycleColorMode(): void {
        const modes = ["contrast", "white", "dark", "accent"];
        const labels = {
            "contrast": qsTr("Auto Contrast"),
            "white": qsTr("Crisp White"),
            "dark": qsTr("Dark Ink"),
            "accent": qsTr("Theme Accent")
        };
        const cur = (Config.background.desktopClock.colorMode || "contrast").toLowerCase();
        const idx = modes.indexOf(cur);
        const next = modes[(idx + 1) % modes.length];
        GlobalConfig.background.desktopClock.colorMode = next;
        if (typeof Toaster !== "undefined" && Toaster) {
            Toaster.toast(qsTr("Clock Color"), labels[next] || next, "palette");
        }
    }

    Row {
        id: controlPills
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 6
        spacing: 6
        opacity: (dragArea.containsMouse || lockBtnArea.containsMouse || colorBtnArea.containsMouse || !Time.clockLockPosition) ? 0.9 : 0.0
        visible: opacity > 0
        z: 10

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }

        StyledRect {
            width: 28
            height: 28
            radius: 14
            color: Colours.palette.m3surfaceContainerHigh

            MaterialIcon {
                anchors.centerIn: parent
                text: "palette"
                color: Colours.palette.m3primary
                fontStyle: Tokens.font.icon.small
            }

            MouseArea {
                id: colorBtnArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.cycleColorMode()
            }
        }

        StyledRect {
            id: lockPill
            width: 28
            height: 28
            radius: 14
            color: Colours.palette.m3surfaceContainerHigh

            MaterialIcon {
                anchors.centerIn: parent
                text: Time.clockLockPosition ? "lock" : "lock_open"
                color: Time.clockLockPosition ? Colours.palette.m3outline : Colours.palette.m3primary
                fontStyle: Tokens.font.icon.small
            }

            MouseArea {
                id: lockBtnArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                onClicked: {
                    Time.clockLockPosition = !Time.clockLockPosition;
                    Time.saveClockState();
                }

                onDoubleClicked: {
                    Time.resetClock();
                }
            }
        }
    }

    // Drag area for moving
    MouseArea {
        id: dragArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: !Time.clockLockPosition ? Qt.SizeAllCursor : Qt.ArrowCursor

        property point clickPos: "0,0"
        property real startX: 0
        property real startY: 0

        onDoubleClicked: {
            Time.resetClock();
        }

        onPressed: event => {
            if (event.button === Qt.RightButton) {
                Time.clockLockPosition = !Time.clockLockPosition;
                return;
            }
            if (Time.clockLockPosition)
                return;

            clickPos = root.wallpaper ? mapToItem(root.wallpaper, event.x, event.y) : Qt.point(event.x, event.y);
            if (Time.clockHasCustomPosition) {
                startX = Time.clockOffsetX;
                startY = Time.clockOffsetY;
            } else {
                startX = root.parent ? root.parent.x : 0;
                startY = root.parent ? root.parent.y : 0;
            }
        }

        onPositionChanged: event => {
            if (!root.wallpaper) return;
            const curPos = mapToItem(root.wallpaper, event.x, event.y);

            if (Time.clockLockPosition || !pressed || (event.buttons & Qt.LeftButton) === 0)
                return;

            if (!Time.clockHasCustomPosition) {
                startX = root.parent ? root.parent.x : 0;
                startY = root.parent ? root.parent.y : 0;
                Time.clockOffsetX = startX;
                Time.clockOffsetY = startY;
                Time.clockHasCustomPosition = true;
            }

            let newX = startX + (curPos.x - clickPos.x);
            let newY = startY + (curPos.y - clickPos.y);

            let screenWidth = root.wallpaper.width;
            let screenHeight = root.wallpaper.height;

            const edgeMargin = Math.max(Tokens.padding.extraLargeIncreased, Config.border.clampedThickness + 32);
            const leftMargin = Tokens.sizes.bar.innerWidth + edgeMargin;

            const minX = leftMargin;
            const maxX = Math.max(minX, screenWidth - root.width - edgeMargin);
            const minY = edgeMargin;
            const maxY = Math.max(minY, screenHeight - root.height - edgeMargin);

            newX = Math.max(minX, Math.min(maxX, newX));
            newY = Math.max(minY, Math.min(maxY, newY));

            Time.clockOffsetX = newX;
            Time.clockOffsetY = newY;
        }

        onReleased: {
            Time.saveClockState();
        }
    }

    // Corner handle icon when unlocked
    MaterialIcon {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 4
        text: "south_east"
        color: Colours.palette.m3primary
        fontStyle: Tokens.font.icon.small
        visible: !Time.clockLockPosition
        z: 10
    }

    // Resize area for scaling
    MouseArea {
        id: resizeArea
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: 28
        height: 28
        cursorShape: Qt.SizeFDiagCursor
        enabled: !Time.clockLockPosition
        hoverEnabled: true
        z: 10

        property point clickPos: "0,0"
        property real startScale: 1.0

        onPressed: event => {
            clickPos = root.wallpaper ? mapToItem(root.wallpaper, event.x, event.y) : Qt.point(event.x, event.y)
            startScale = Time.clockCustomScale
        }

        onPositionChanged: event => {
            if (!pressed || !root.wallpaper) return;
            let curPos = mapToItem(root.wallpaper, event.x, event.y)
            let dx = curPos.x - clickPos.x
            let dy = curPos.y - clickPos.y
            let delta = (dx + dy) / 2.0
            let newScale = startScale + (delta / 250.0)
            let clampedScale = Math.max(0.5, Math.min(3.0, newScale))
            Time.clockCustomScale = clampedScale

            if (Time.clockHasCustomPosition) {
                let screenWidth = root.wallpaper.width;
                let screenHeight = root.wallpaper.height;
                const edgeMargin = Math.max(Tokens.padding.extraLargeIncreased, Config.border.clampedThickness + 32);
                const leftMargin = Tokens.sizes.bar.innerWidth + edgeMargin;

                const minX = leftMargin;
                const maxX = Math.max(minX, screenWidth - root.width - edgeMargin);
                const minY = edgeMargin;
                const maxY = Math.max(minY, screenHeight - root.height - edgeMargin);

                if (Time.clockOffsetX > maxX) Time.clockOffsetX = maxX;
                if (Time.clockOffsetY > maxY) Time.clockOffsetY = maxY;
            }
        }

        onReleased: {
            Time.saveClockState();
        }
    }

    Behavior on clockScale {
        enabled: !resizeArea.pressed
        Anim {}
    }
}
