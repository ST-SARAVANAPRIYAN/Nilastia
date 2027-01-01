pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import QtMultimedia
import QtQuick.Layouts
import Nilastia.Components
import Nilastia.Config
import qs.components
import qs.components.controls
import qs.components.images
import qs.components.filedialog
import qs.services
import qs.utils
import qs.modules.nexus.common
import "../../background"
import "wallandstyle"

PageBase {
    id: root

    title: qsTr("Wallpaper & lockscreen")

    readonly property list<MenuItem> lockTimeoutsList: [
        MenuItem { text: qsTr("1 minute"); property int value: 60 },
        MenuItem { text: qsTr("2 minutes"); property int value: 120 },
        MenuItem { text: qsTr("3 minutes"); property int value: 180 },
        MenuItem { text: qsTr("5 minutes"); property int value: 300 },
        MenuItem { text: qsTr("10 minutes"); property int value: 600 },
        MenuItem { text: qsTr("15 minutes"); property int value: 900 },
        MenuItem { text: qsTr("30 minutes"); property int value: 1800 },
        MenuItem { text: qsTr("Never"); property int value: 0 }
    ]

    readonly property list<MenuItem> dpmsTimeoutsList: [
        MenuItem { text: qsTr("1 minute"); property int value: 60 },
        MenuItem { text: qsTr("2 minutes"); property int value: 120 },
        MenuItem { text: qsTr("3 minutes"); property int value: 180 },
        MenuItem { text: qsTr("5 minutes"); property int value: 300 },
        MenuItem { text: qsTr("10 minutes"); property int value: 600 },
        MenuItem { text: qsTr("15 minutes"); property int value: 900 },
        MenuItem { text: qsTr("30 minutes"); property int value: 1800 },
        MenuItem { text: qsTr("Never"); property int value: 0 }
    ]

    readonly property list<MenuItem> suspendTimeoutsList: [
        MenuItem { text: qsTr("5 minutes"); property int value: 300 },
        MenuItem { text: qsTr("10 minutes"); property int value: 600 },
        MenuItem { text: qsTr("15 minutes"); property int value: 900 },
        MenuItem { text: qsTr("30 minutes"); property int value: 1800 },
        MenuItem { text: qsTr("45 minutes"); property int value: 2700 },
        MenuItem { text: qsTr("1 hour"); property int value: 3600 },
        MenuItem { text: qsTr("Never"); property int value: 0 }
    ]

    readonly property list<MenuItem> visualiserStylesList: [
        MenuItem { text: qsTr("Gradient Bars"); property int value: 0 },
        MenuItem { text: qsTr("Mirror Wave"); property int value: 1 }
    ]

    readonly property list<MenuItem> clockColorModesList: [
        MenuItem { text: qsTr("Auto Contrast (Recommended)"); property string value: "contrast" },
        MenuItem { text: qsTr("Crisp White"); property string value: "white" },
        MenuItem { text: qsTr("Dark Ink"); property string value: "dark" },
        MenuItem { text: qsTr("Theme Accent"); property string value: "accent" }
    ]

    property var depthModels: []
    property bool depthRuntimeReady: false
    property bool depthBusy: false
    property real depthProgress: -1
    property string depthStage: ""
    property string depthErrorMsg: ""
    property var pendingDownloadModel: null

    function refreshDepthModels(): void {
        if (!depthModelsProc.running)
            depthModelsProc.running = true;
    }

    function findDepthModelObj(id: string) {
        for (let i = 0; i < root.depthModels.length; i++) {
            if (root.depthModels[i].id === id)
                return root.depthModels[i];
        }
        return null;
    }

    function startDepthExtract(modelId: string): void {
        root.pendingDownloadModel = null;
        root.depthBusy = true;
        root.depthProgress = -1;
        root.depthErrorMsg = "";
        root.depthStage = qsTr("Preparing '%1'...").arg(modelId);
        depthActionProc.mode = "extract";
        depthActionProc.targetModel = modelId;
        depthActionProc.outBuf = "";
        depthActionProc.errBuf = "";
        depthActionProc.command = ["nilastia", "depth", "extract", "--model", modelId];
        depthActionProc.running = true;
    }

    Component.onCompleted: refreshDepthModels()

    function getTimeoutItem(list, val) {
        for (let i = 0; i < list.length; i++) {
            if (list[i].value === val) return list[i];
        }
        return list[0];
    }

    function updateIdleTimeout(index, val, idleAction, returnAction) {
        let currentList = JSON.parse(JSON.stringify(GlobalConfig.general.idle.timeouts));
        if (!currentList || currentList.length <= index) return;
        currentList[index].timeout = val;
        currentList[index].enabled = (val > 0);
        if (idleAction) currentList[index].idleAction = idleAction;
        if (returnAction) currentList[index].returnAction = returnAction;
        GlobalConfig.general.idle.timeouts = currentList;
    }

    readonly property bool supportsLightMode: [
        "dynamic", "nilastia", "gruvbox", "everforest", "catppuccin", "rosepine",
        "angel", "fieldsoftheshire", "vitesse", "sakura", "zengarden"
    ].includes(Colours.scheme)

    function checkIsVideo(path) {
        if (!path) return false;
        let p = path.toLowerCase();
        return p.endsWith(".mp4") || p.endsWith(".webm") || p.endsWith(".mkv");
    }



    readonly property list<MenuItem> clockStylesList: [
        MenuItem {
            text: qsTr("Default")
            property string value: "default"
        },
        MenuItem {
            text: qsTr("Pill")
            property string value: "pill"
        },
        MenuItem {
            text: qsTr("Minimal")
            property string value: "minimal"
        },
        MenuItem {
            text: qsTr("M3 Analog (Classic)")
            property string value: "analog"
        },
        MenuItem {
            text: qsTr("M3 Analog (Flower)")
            property string value: "flower"
        },
        MenuItem {
            text: qsTr("M3 Analog (Clover)")
            property string value: "clover"
        },
        MenuItem {
            text: qsTr("M3 Stacked")
            property string value: "stacked"
        },
        MenuItem {
            text: qsTr("M3 Bento")
            property string value: "bento"
        }
    ]

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        height: implicitHeight
        spacing: Tokens.spacing.extraSmall / 2

        StyledClippingRect {
            id: wallWrapper

            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: Tokens.spacing.large
            implicitWidth: {
                const screen = root.nState.screen;
                return implicitHeight / screen.height * screen.width;
            }
            implicitHeight: {
                const screen = root.nState.screen;
                const cWidth = root.cappedWidth;
                return Math.min(Math.round(cWidth * 0.4), cWidth / screen.width * screen.height);
            }

            color: Colours.tPalette.m3surfaceContainer
            radius: Tokens.rounding.large

            Loader {
                anchors.centerIn: parent
                opacity: Config.background.wallpaperEnabled ? 0 : 1
                active: opacity > 0

                sourceComponent: ColumnLayout {
                    spacing: Tokens.spacing.extraSmall

                    MaterialIcon {
                        Layout.alignment: Qt.AlignHCenter
                        text: "hide_image"
                        color: Colours.palette.m3onSurfaceVariant
                        fontStyle: Tokens.font.icon.extraLarge
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: qsTr("Wallpaper disabled")
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.large
                    }
                }

                Behavior on opacity {
                    Anim {
                        type: Anim.SlowEffects
                    }
                }
            }

            Item {
                anchors.fill: parent
                opacity: Config.background.wallpaperEnabled ? 1 : 0

                Behavior on opacity {
                    Anim {
                        type: Anim.SlowEffects
                    }
                }

                Loader {
                    id: wallIndicatorLoader

                    anchors.centerIn: parent

                    opacity: 0
                    active: opacity > 0

                    sourceComponent: StyledRect {
                        implicitWidth: wallLoadingIndicator.implicitSize + Tokens.padding.largeIncreased * 2
                        implicitHeight: wallLoadingIndicator.implicitSize + Tokens.padding.largeIncreased * 2

                        color: Colours.palette.m3primaryContainer
                        radius: Tokens.rounding.full

                        LoadingIndicator {
                            id: wallLoadingIndicator

                            anchors.centerIn: parent
                            containsIcon: true
                            implicitSize: Math.min(wallWrapper.implicitWidth, wallWrapper.implicitHeight) * 0.4
                        }
                    }

                    Behavior on opacity {
                        Anim {
                            type: Anim.DefaultEffects
                        }
                    }
                }

                Timer {
                    id: wallLoadDebounceTimer

                    interval: 100
                    onTriggered: {
                        let showLoader = true;
                        if (wallPreviewLoader.item) {
                            if (root.checkIsVideo(Wallpapers.currentPreviewPath)) {
                                if (wallPreviewLoader.item.player && wallPreviewLoader.item.player.playbackState === MediaPlayer.PlayingState) {
                                    showLoader = false;
                                }
                            } else {
                                if (wallPreviewLoader.item.status === Image.Ready) {
                                    showLoader = false;
                                }
                            }
                        }
                        if (showLoader) {
                            wallIndicatorLoader.opacity = 1;
                        }
                    }
                }

                 Loader {
                    id: wallPreviewLoader
                    anchors.fill: parent
                    sourceComponent: root.checkIsVideo(Wallpapers.currentPreviewPath) ? videoPreview : imagePreview
                }

                Connections {
                    target: Wallpapers
                    function onCurrentPreviewPathChanged() {
                        wallLoadDebounceTimer.restart();
                    }
                }

                Component {
                    id: imagePreview
                    FadeImage {
                        anchors.fill: parent
                        source: Wallpapers.currentPreviewPath
                        preventInit: wallIndicatorLoader.opacity > 0
                        fadeOutAnim: Anim.DefaultEffects
                        fadeInAnim: Anim.SlowEffects

                        onStatusChanged: {
                            if (status === Image.Ready) {
                                wallLoadDebounceTimer.stop();
                                wallIndicatorLoader.opacity = 0;
                            }
                        }
                    }
                }

                Component {
                    id: videoPreview
                    VideoOutput {
                        id: videoOutput
                        anchors.fill: parent
                        fillMode: VideoOutput.PreserveAspectCrop

                        property alias player: player

                        MediaPlayer {
                            id: player
                            source: "file://" + Wallpapers.currentPreviewPath
                            videoOutput: videoOutput
                            loops: MediaPlayer.Infinite

                            Component.onCompleted: player.play()

                            onPlaybackStateChanged: {
                                if (playbackState === MediaPlayer.PlayingState) {
                                    wallLoadDebounceTimer.stop();
                                    wallIndicatorLoader.opacity = 0;
                                }
                            }
                        }
                    }
                }
            }
        }

        Flickable {
            id: buttonRowFlickable
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: Tokens.spacing.large
            implicitHeight: buttonRow.implicitHeight
            contentWidth: Math.max(width, buttonRow.implicitWidth)
            flickableDirection: Flickable.HorizontalFlick
            clip: true
            interactive: buttonRow.implicitWidth > width

            ButtonRow {
                id: buttonRow
                width: implicitWidth
                anchors.verticalCenter: parent.verticalCenter
                x: parent.width > implicitWidth ? (parent.width - implicitWidth) / 2 : 0
                spacing: Tokens.spacing.small

                IconTextButton {
                    icon: "wallpaper"
                    text: qsTr("Wallpapers")
                    font: Tokens.font.body.large
                    isRound: true
                    shapeMorph: true
                    type: IconTextButton.Tonal
                    horizontalPadding: Tokens.padding.extraLarge
                    verticalPadding: Tokens.padding.medium
                    disabled: !Config.background.wallpaperEnabled
                    onClicked: root.nState.openSubPage(1) // Wallpaper page
                }

                IconTextButton {
                    icon: "palette"
                    text: qsTr("Colours")
                    font: Tokens.font.body.large
                    isRound: true
                    shapeMorph: true
                    type: IconTextButton.Tonal
                    horizontalPadding: Tokens.padding.extraLarge
                    verticalPadding: Tokens.padding.medium
                    onClicked: root.nState.openSubPage(3) // Colours page
                }

                IconTextButton {
                    icon: "lock"
                    text: qsTr("Lockscreen")
                    font: Tokens.font.body.large
                    isRound: true
                    shapeMorph: true
                    type: IconTextButton.Tonal
                    horizontalPadding: Tokens.padding.extraLarge
                    verticalPadding: Tokens.padding.medium
                    onClicked: root.nState.openSubPage(4) // Lockscreen page
                }
            }
        }

        SectionHeader {
            text: qsTr("Wallpaper")
        }

        ToggleRow {
            first: true
            last: !Config.background.backdropEnabled
            text: qsTr("Display wallpaper")
            checked: Config.background.wallpaperEnabled
            onToggled: GlobalConfig.background.wallpaperEnabled = checked
        }

        SectionHeader {
            visible: Config.background.wallpaperEnabled
            text: qsTr("Overview Backdrop")
        }

        ToggleRow {
            visible: Config.background.wallpaperEnabled
            first: true
            last: !Config.background.backdropEnabled
            text: qsTr("Enable overview backdrop")
            subtext: qsTr("Show a backdrop wallpaper when entering overview mode")
            checked: Config.background.backdropEnabled
            onToggled: GlobalConfig.background.backdropEnabled = checked
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: Config.background.wallpaperEnabled && Config.background.backdropEnabled
            spacing: Tokens.spacing.extraSmall / 2

            ToggleRow {
                text: qsTr("Use main wallpaper")
                subtext: qsTr("Use the same image as the desktop wallpaper")
                checked: Config.background.backdropUseMainWallpaper
                onToggled: GlobalConfig.background.backdropUseMainWallpaper = checked
            }

            ToggleRow {
                text: qsTr("Hide main wallpaper")
                subtext: qsTr("Permanently show the blurred backdrop on the desktop")
                checked: Config.background.backdropHideWallpaper
                onToggled: GlobalConfig.background.backdropHideWallpaper = checked
            }

            RowButton {
                visible: !Config.background.backdropUseMainWallpaper
                text: qsTr("Select backdrop wallpaper")
                subtext: Config.background.backdropWallpaperPath ? Config.background.backdropWallpaperPath.split("/").pop() : qsTr("No custom backdrop selected")
                icon: "wallpaper"

                FileDialog {
                    id: backdropDialog
                    title: qsTr("Select backdrop wallpaper (Image or Video)")
                    filterLabel: qsTr("Supported Wallpaper Files")
                    filters: ["jpg", "jpeg", "png", "webp", "gif", "mp4", "webm", "mkv"]
                    onAccepted: path => GlobalConfig.background.backdropWallpaperPath = path
                }
                onClicked: backdropDialog.open()
            }

            StepperRow {
                label: qsTr("Backdrop blur strength")
                subtext: qsTr("Apply blur effect to the backdrop (px)")
                value: Math.round(Config.background.backdropBlurRadius)
                from: 0
                to: 64
                stepSize: 4
                onMoved: (value) => GlobalConfig.background.backdropBlurRadius = Math.round(value)
            }

            StepperRow {
                label: qsTr("Backdrop dim strength")
                subtext: qsTr("Fade the backdrop towards dark (%)")
                value: Math.round(Config.background.backdropDim)
                from: 0
                to: 100
                stepSize: 5
                onMoved: (value) => GlobalConfig.background.backdropDim = Math.round(value)
            }

            ToggleRow {
                text: qsTr("Enable vignette effect")
                subtext: qsTr("Apply a dark border vignette overlay")
                checked: Config.background.backdropVignetteEnabled
                onToggled: GlobalConfig.background.backdropVignetteEnabled = checked
            }

            StepperRow {
                visible: Config.background.backdropVignetteEnabled
                label: qsTr("Vignette intensity")
                subtext: qsTr("Darkness of the vignette border (%)")
                value: Math.round(Config.background.backdropVignetteIntensity * 100)
                from: 10
                to: 100
                stepSize: 5
                onMoved: (value) => GlobalConfig.background.backdropVignetteIntensity = value / 100.0
            }

            StepperRow {
                visible: Config.background.backdropVignetteEnabled
                last: true
                label: qsTr("Vignette radius")
                subtext: qsTr("Size of the clear center region (%)")
                value: Math.round(Config.background.backdropVignetteRadius * 100)
                from: 10
                to: 90
                stepSize: 5
                onMoved: (value) => GlobalConfig.background.backdropVignetteRadius = value / 100.0
            }
        }

        SectionHeader {
            visible: Config.background.wallpaperEnabled
            text: qsTr("Wallpaper Performance")
        }

        ToggleRow {
            visible: Config.background.wallpaperEnabled
            first: true
            last: true
            text: qsTr("Pause live wallpaper on battery")
            subtext: qsTr("Pause GIF and video wallpapers when running on battery to save power")
            checked: Config.background.pauseLiveWallpaperOnBattery
            onToggled: GlobalConfig.background.pauseLiveWallpaperOnBattery = checked
        }

        SectionHeader {
            text: qsTr("Theme Mode")
        }

        ToggleRow {
            first: true
            last: true
            text: qsTr("Dark theme")
            checked: !Colours.light
            disabled: !root.supportsLightMode
            subtext: root.supportsLightMode ? "" : qsTr("Active scheme only supports dark mode")
            onToggled: Colours.setMode(checked ? "dark" : "light")
        }

        SectionHeader {
            text: qsTr("Background Components")
        }

        ToggleRow {
            first: true
            last: !Config.background.desktopClock.enabled
            text: qsTr("Desktop clock")
            subtext: qsTr("Show a clock on the desktop background")
            checked: Config.background.desktopClock.enabled
            onToggled: GlobalConfig.background.desktopClock.enabled = checked
        }

        ClockStyleGallery {
            visible: Config.background.desktopClock.enabled
        }

        SelectRow {
            visible: Config.background.desktopClock.enabled
            label: qsTr("Clock color mode")
            subtext: qsTr("Improve clock legibility over bright or colorful wallpapers")
            menuItems: root.clockColorModesList
            active: {
                const mode = (Config.background.desktopClock.colorMode || "contrast").toLowerCase();
                for (let i = 0; i < root.clockColorModesList.length; i++) {
                    if (root.clockColorModesList[i].value === mode) {
                        return root.clockColorModesList[i];
                    }
                }
                return root.clockColorModesList[0];
            }
            onSelected: item => {
                GlobalConfig.background.desktopClock.colorMode = item.value;
            }
        }

        ToggleRow {
            visible: Config.background.desktopClock.enabled
            text: qsTr("Lock clock position")
            subtext: checked ? qsTr("Clock position is locked") : qsTr("Drag clock on desktop to reposition")
            checked: Time.clockLockPosition
            onToggled: Time.clockLockPosition = checked
        }

        ToggleRow {
            visible: Config.background.desktopClock.enabled
            text: qsTr("Use 24-hour format")
            subtext: checked ? qsTr("Display time in 24h format") : qsTr("Display time in 12h format")
            checked: Time.clockTimeFormat === "24h"
            onToggled: Time.clockTimeFormat = checked ? "24h" : "12h"
        }

        ToggleRow {
            visible: Config.background.desktopClock.enabled && Time.clockTimeFormat === "12h"
            text: qsTr("Show AM/PM indicator")
            checked: Time.clockShowAmPm
            onToggled: Time.clockShowAmPm = checked
        }

        ToggleRow {
            visible: Config.background.desktopClock.enabled
            text: qsTr("Show weather on clock")
            checked: Config.background.desktopClock.showWeather
            onToggled: GlobalConfig.background.desktopClock.showWeather = checked
        }

        ToggleRow {
            visible: Config.background.desktopClock.enabled
            text: qsTr("Show date on clock")
            checked: Config.background.desktopClock.showDate
            onToggled: GlobalConfig.background.desktopClock.showDate = checked
        }

        ToggleRow {
            visible: Config.background.desktopClock.enabled
            text: qsTr("Clock drop shadow")
            checked: Config.background.desktopClock.shadow.enabled
            onToggled: GlobalConfig.background.desktopClock.shadow.enabled = checked
        }

        ToggleRow {
            visible: Config.background.desktopClock.enabled
            text: qsTr("Clock background plate")
            checked: Config.background.desktopClock.background.enabled
            onToggled: GlobalConfig.background.desktopClock.background.enabled = checked
        }

        RowButton {
            visible: Config.background.desktopClock.enabled
            text: qsTr("Reset Desktop Clock")
            subtext: qsTr("Restore default position, scale, and time formats")
            icon: "restart_alt"
            onClicked: {
                Time.resetClock();
            }
        }

        SectionHeader {
            text: qsTr("Depth Wallpaper (Clock Behind Subject)")
        }

        ToggleRow {
            first: true
            last: !Config.background.depthEnabled
            text: qsTr("Foreground cutout layer")
            subtext: Config.background.depthForegroundPath !== ""
                ? Config.background.depthForegroundPath
                : qsTr("Layer a transparent subject PNG in front of the desktop clock")
            checked: Config.background.depthEnabled
            onToggled: GlobalConfig.background.depthEnabled = checked
        }

        RowButton {
            visible: Config.background.depthEnabled
            text: qsTr("Import Foreground PNG")
            subtext: qsTr("Choose a transparent PNG via system file picker (0 MB extra)")
            icon: "image"
            enabled: !root.depthBusy
            onClicked: depthFgZenityProc.running = true
        }

        RowButton {
            visible: Config.background.depthEnabled
            last: Config.background.depthForegroundPath === "" && !root.depthBusy && root.pendingDownloadModel === null && root.depthErrorMsg === ""
            text: root.depthBusy && depthActionProc.mode === "extract"
                ? qsTr("Extracting Foreground...")
                : qsTr("Auto-Extract from Current Wallpaper")
            subtext: {
                const m = root.findDepthModelObj(Config.background.depthModel);
                if (m && !m.downloaded)
                    return qsTr("Model '%1' (~%2 MB) — will ask before downloading").arg(m.name).arg(m.size_mb.toFixed(1));
                return qsTr("Using cached AI model '%1'").arg(Config.background.depthModel);
            }
            icon: "auto_fix_high"
            enabled: !root.depthBusy
            onClicked: {
                root.depthErrorMsg = "";
                const m = root.findDepthModelObj(Config.background.depthModel);
                if (m && !m.downloaded) {
                    root.pendingDownloadModel = m;
                } else {
                    root.startDepthExtract(Config.background.depthModel);
                }
            }
        }

        RowButton {
            visible: Config.background.depthEnabled && Config.background.depthForegroundPath !== ""
            last: !root.depthBusy && root.pendingDownloadModel === null && root.depthErrorMsg === ""
            text: qsTr("Clear Foreground Cutout")
            subtext: qsTr("Remove the active foreground overlay")
            icon: "delete_outline"
            enabled: !root.depthBusy
            onClicked: {
                GlobalConfig.background.depthForegroundPath = "";
                GlobalConfig.background.depthEnabled = false;
                root.depthErrorMsg = "";
                root.depthStage = "";
            }
        }

        // Ask-before-download confirmation card
        StyledRect {
            visible: Config.background.depthEnabled && root.pendingDownloadModel !== null && !root.depthBusy
            Layout.fillWidth: true
            implicitHeight: askCol.implicitHeight + Tokens.padding.medium * 2
            radius: Tokens.rounding.large
            color: Colours.palette.m3surfaceContainerHigh

            ColumnLayout {
                id: askCol
                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                spacing: Tokens.spacing.small

                StyledText {
                    Layout.fillWidth: true
                    text: root.pendingDownloadModel
                        ? qsTr("Download '%1' (~%2 MB)?").arg(root.pendingDownloadModel.name).arg(root.pendingDownloadModel.size_mb.toFixed(1))
                        : ""
                    font: Tokens.font.title.small
                }

                StyledText {
                    Layout.fillWidth: true
                    text: root.depthRuntimeReady
                        ? qsTr("Cached locally for future wallpapers. You can delete it anytime below.")
                        : qsTr("Also fetches ONNX Runtime (~15 MB) once. Cached locally for offline reuse.")
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurfaceVariant
                    wrapMode: Text.Wrap
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    Item { Layout.fillWidth: true }

                    TextButton {
                        text: qsTr("Cancel")
                        type: TextButton.Tonal
                        isRound: true
                        onClicked: root.pendingDownloadModel = null
                    }

                    IconTextButton {
                        icon: "download"
                        text: qsTr("Download & Extract")
                        type: IconTextButton.Filled
                        isRound: true
                        onClicked: {
                            if (root.pendingDownloadModel)
                                root.startDepthExtract(root.pendingDownloadModel.id);
                        }
                    }
                }
            }
        }

        // Clean Progress Card
        StyledRect {
            visible: Config.background.depthEnabled && root.depthBusy
            Layout.fillWidth: true
            implicitHeight: progCol.implicitHeight + Tokens.padding.medium * 2
            radius: Tokens.rounding.large
            color: Colours.palette.m3surfaceContainerHigh

            ColumnLayout {
                id: progCol
                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                spacing: Tokens.spacing.small

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    LoadingIndicator {
                        implicitSize: 22
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: root.depthStage !== "" ? root.depthStage : qsTr("Working...")
                        font: Tokens.font.body.small
                        elide: Text.ElideRight
                    }
                }

                StyledRect {
                    visible: root.depthProgress >= 0
                    Layout.fillWidth: true
                    implicitHeight: 6
                    radius: 3
                    color: Colours.palette.m3surfaceContainerHighest

                    StyledRect {
                        width: parent.width * Math.max(0, Math.min(1, root.depthProgress))
                        height: parent.height
                        radius: 3
                        color: Colours.palette.m3primary
                    }
                }
            }
        }

        // Clean Error Banner
        StyledRect {
            visible: Config.background.depthEnabled && root.depthErrorMsg !== ""
            Layout.fillWidth: true
            implicitHeight: depthErrRow.implicitHeight + Tokens.padding.small * 2
            radius: Tokens.rounding.medium
            color: Colours.palette.m3errorContainer

            RowLayout {
                id: depthErrRow
                anchors.fill: parent
                anchors.margins: Tokens.padding.small
                spacing: Tokens.spacing.small

                StyledText {
                    Layout.fillWidth: true
                    text: root.depthErrorMsg
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onErrorContainer
                    wrapMode: Text.Wrap
                }

                IconButton {
                    icon: "close"
                    type: IconButton.Text
                    isRound: true
                    onClicked: root.depthErrorMsg = ""
                }
            }
        }

        // Foreground Cutout Adjustment Editor
        SectionHeader {
            visible: Config.background.depthEnabled && Config.background.depthForegroundPath !== ""
            text: qsTr("Adjust Foreground Cutout")
        }

        SliderRow {
            visible: Config.background.depthEnabled && Config.background.depthForegroundPath !== ""
            first: true
            icon: "zoom_in"
            label: qsTr("Scale")
            valueLabel: `${Math.round(Config.background.depthScale * 100)}%`
            value: Math.max(0, Math.min(1, (Config.background.depthScale - 0.5) / 1.5))
            onMoved: v => GlobalConfig.background.depthScale = 0.5 + v * 1.5
        }

        SliderRow {
            visible: Config.background.depthEnabled && Config.background.depthForegroundPath !== ""
            icon: "swap_horiz"
            label: qsTr("Horizontal offset")
            valueLabel: `${Math.round(Config.background.depthOffsetX)} px`
            value: Math.max(0, Math.min(1, (Config.background.depthOffsetX + 500) / 1000))
            onMoved: v => GlobalConfig.background.depthOffsetX = Math.round((v - 0.5) * 1000)
        }

        SliderRow {
            visible: Config.background.depthEnabled && Config.background.depthForegroundPath !== ""
            icon: "swap_vert"
            label: qsTr("Vertical offset")
            valueLabel: `${Math.round(Config.background.depthOffsetY)} px`
            value: Math.max(0, Math.min(1, (Config.background.depthOffsetY + 500) / 1000))
            onMoved: v => GlobalConfig.background.depthOffsetY = Math.round((v - 0.5) * 1000)
        }

        SliderRow {
            visible: Config.background.depthEnabled && Config.background.depthForegroundPath !== ""
            icon: "opacity"
            label: qsTr("Opacity")
            valueLabel: `${Math.round(Config.background.depthOpacity * 100)}%`
            value: Math.max(0, Math.min(1, Config.background.depthOpacity))
            onMoved: v => GlobalConfig.background.depthOpacity = v
        }

        RowButton {
            visible: Config.background.depthEnabled && Config.background.depthForegroundPath !== ""
            last: true
            text: qsTr("Reset Cutout Adjustments")
            subtext: qsTr("Restore 100% scale, centered position, and full opacity")
            icon: "restart_alt"
            onClicked: {
                GlobalConfig.background.depthScale = 1.0;
                GlobalConfig.background.depthOffsetX = 0.0;
                GlobalConfig.background.depthOffsetY = 0.0;
                GlobalConfig.background.depthOpacity = 1.0;
            }
        }

        SectionHeader {
            visible: Config.background.depthEnabled
            text: qsTr("AI Extraction Models (Optional Downloads)")
        }

        Repeater {
            model: Config.background.depthEnabled ? root.depthModels : []

            delegate: ConnectedRect {
                id: modelRow
                required property var modelData
                required property int index

                Layout.fillWidth: true
                first: index === 0
                last: index === root.depthModels.length - 1
                implicitHeight: modelRowLayout.implicitHeight + Tokens.padding.medium * 2

                RowLayout {
                    id: modelRowLayout
                    anchors.fill: parent
                    anchors.margins: Tokens.padding.medium
                    anchors.leftMargin: Tokens.padding.largeIncreased
                    anchors.rightMargin: Tokens.padding.largeIncreased
                    spacing: Tokens.spacing.small

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        StyledText {
                            Layout.fillWidth: true
                            text: `${modelRow.modelData.name} • ${modelRow.modelData.size_mb.toFixed(1)} MB (${modelRow.modelData.license})`
                            font: Tokens.font.body.small
                            elide: Text.ElideRight
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: modelRow.modelData.description
                            font: Tokens.font.label.small
                            color: Colours.palette.m3onSurfaceVariant
                            elide: Text.ElideRight
                        }
                    }

                    TextButton {
                        text: Config.background.depthModel === modelRow.modelData.id ? qsTr("Selected") : qsTr("Use")
                        type: Config.background.depthModel === modelRow.modelData.id ? TextButton.Filled : TextButton.Tonal
                        isRound: true
                        enabled: !root.depthBusy
                        onClicked: GlobalConfig.background.depthModel = modelRow.modelData.id
                    }

                    IconButton {
                        visible: !modelRow.modelData.downloaded
                        icon: "download"
                        type: IconButton.Tonal
                        isRound: true
                        enabled: !root.depthBusy
                        onClicked: {
                            root.depthBusy = true;
                            root.depthProgress = -1;
                            root.depthErrorMsg = "";
                            root.pendingDownloadModel = null;
                            root.depthStage = qsTr("Downloading %1 (~%2 MB)...").arg(modelRow.modelData.name).arg(modelRow.modelData.size_mb.toFixed(1));
                            depthActionProc.mode = "download";
                            depthActionProc.targetModel = modelRow.modelData.id;
                            depthActionProc.outBuf = "";
                            depthActionProc.errBuf = "";
                            depthActionProc.command = ["nilastia", "depth", "download", modelRow.modelData.id];
                            depthActionProc.running = true;
                        }
                    }

                    IconButton {
                        visible: modelRow.modelData.downloaded
                        icon: "delete"
                        type: IconButton.Tonal
                        isRound: true
                        enabled: !root.depthBusy
                        onClicked: {
                            root.depthBusy = true;
                            root.depthProgress = -1;
                            root.depthErrorMsg = "";
                            root.depthStage = qsTr("Removing %1...").arg(modelRow.modelData.name);
                            depthActionProc.mode = "delete";
                            depthActionProc.targetModel = modelRow.modelData.id;
                            depthActionProc.outBuf = "";
                            depthActionProc.errBuf = "";
                            depthActionProc.command = ["nilastia", "depth", "delete", modelRow.modelData.id];
                            depthActionProc.running = true;
                        }
                    }
                }
            }
        }

        SectionHeader {
            text: qsTr("Visualiser")
        }

        ToggleRow {
            first: true
            last: !Config.background.visualiser.enabled
            text: qsTr("Audio visualiser")
            subtext: qsTr("Show an interactive audio visualiser on the desktop background")
            checked: Config.background.visualiser.enabled
            onToggled: GlobalConfig.background.visualiser.enabled = checked
        }

        SelectRow {
            last: true
            visible: Config.background.visualiser.enabled
            label: qsTr("Visualiser style")
            subtext: qsTr("Choose shader style for the desktop audio visualiser")
            menuItems: root.visualiserStylesList
            active: root.getTimeoutItem(root.visualiserStylesList, ShellState.visualiserStyle)
            onSelected: item => {
                ShellState.visualiserStyle = item.value;
            }
        }

        SectionHeader {
            text: qsTr("Lockscreen")
        }

        RowButton {
            first: true
            last: true
            text: qsTr("Lockscreen & Idle Settings")
            subtext: qsTr("Configure screen lock timeout, display power-off, suspend, and gaming rules")
            icon: "lock"
            onClicked: root.nState.openSubPage(4)
        }

        Item {
            visible: false
            Layout.preferredWidth: 0
            Layout.preferredHeight: 0

            Process {
                id: depthModelsProc
                command: ["nilastia", "depth", "models", "--json"]
                stdout: StdioCollector {
                    onStreamFinished: {
                        try {
                            const parsed = JSON.parse(text.trim());
                            root.depthRuntimeReady = parsed.runtime_ready === true;
                            root.depthModels = parsed.models || [];
                        } catch (e) {}
                    }
                }
            }

            Process {
                id: depthActionProc
                property string mode: ""
                property string targetModel: ""
                property string outBuf: ""
                property string errBuf: ""

                stdout: StdioCollector {
                    onStreamFinished: depthActionProc.outBuf = text.trim()
                }
                stderr: SplitParser {
                    onRead: data => {
                        const line = data.trim();
                        if (line.startsWith("PROGRESS ")) {
                            const parts = line.split(" ");
                            if (parts.length >= 4) {
                                const pct = parseInt(parts[1], 10);
                                if (!isNaN(pct)) {
                                    root.depthProgress = pct / 100.0;
                                    root.depthStage = qsTr("Downloading %1% (%2 / %3 MB)").arg(pct).arg(parts[2]).arg(parts[3]);
                                }
                            }
                        } else if (line.startsWith("STAGE ")) {
                            root.depthProgress = -1;
                            root.depthStage = line.slice(6);
                        } else if (line.length > 0) {
                            depthActionProc.errBuf = depthActionProc.errBuf ? (depthActionProc.errBuf + "\n" + line) : line;
                        }
                    }
                }
                onExited: (exitCode, exitStatus) => {
                    root.depthBusy = false;
                    root.depthProgress = -1;
                    root.depthStage = "";
                    if (exitCode === 0) {
                        if (depthActionProc.mode === "extract" && depthActionProc.outBuf !== "") {
                            GlobalConfig.background.depthForegroundPath = depthActionProc.outBuf;
                            GlobalConfig.background.depthEnabled = true;
                            if (typeof Toaster !== "undefined" && Toaster) {
                                Toaster.toast(qsTr("Depth Wallpaper Ready"), qsTr("Foreground cutout applied"), "layers");
                            }
                        } else if (depthActionProc.mode === "download") {
                            GlobalConfig.background.depthModel = depthActionProc.targetModel;
                            if (typeof Toaster !== "undefined" && Toaster) {
                                Toaster.toast(qsTr("Model Downloaded"), depthActionProc.targetModel, "download_done");
                            }
                        }
                    } else {
                        root.depthErrorMsg = depthActionProc.errBuf || qsTr("Depth operation failed (exit %1)").arg(exitCode);
                    }
                    root.refreshDepthModels();
                }
            }

            Process {
                id: depthFgZenityProc
                command: ["zenity", "--file-selection", "--title=Select Foreground Cutout PNG", "--file-filter=Transparent Images | *.png *.webp"]
                stdout: StdioCollector {
                    id: depthFgCollector
                }
                onExited: (exitCode, exitStatus) => {
                    if (exitCode === 0) {
                        const chosen = depthFgCollector.text.trim();
                        if (chosen) {
                            GlobalConfig.background.depthForegroundPath = chosen;
                            GlobalConfig.background.depthEnabled = true;
                            root.depthErrorMsg = "";
                        }
                    }
                }
            }
        }
    }
}
