pragma ComponentBehavior: Bound

import QtQuick
import QtMultimedia
import Quickshell.Io
import Quickshell.Services.UPower
import Nilastia.Config
import qs.components
import qs.components.filedialog
import qs.components.images
import qs.services
import qs.utils

Item {
    id: root

    property string source: Wallpapers.current
    property CachingImage current
    property bool completed

    // Helper functions to resolve types inline to avoid QML binding race conditions
    function checkIsVideo(path) {
        if (!path) return false;
        let lower = path.toLowerCase();
        return lower.endsWith(".mp4") || lower.endsWith(".webm") || lower.endsWith(".mkv") || lower.endsWith(".mov");
    }

    function checkIsGif(path) {
        if (!path) return false;
        return path.toLowerCase().endsWith(".gif");
    }

    readonly property string wallpaperType: {
        if (!source) return "none";
        if (checkIsGif(source)) return "gif";
        if (checkIsVideo(source)) return "video";
        return "static";
    }

    // Fullscreen/Covered detection for energy savings (0 FPS when covered)
    readonly property bool isFullscreen: Hypr.activeToplevel !== null && Hypr.activeToplevel.lastIpcObject.fullscreen > 0 && !Hypr.inOverview
    readonly property bool hasOpenWindows: Hypr.anyWindowVisible && !Hypr.inOverview
    readonly property bool wallpaperCovered: isFullscreen
    readonly property bool videoPaused: isFullscreen || hasOpenWindows || (Config.background.pauseLiveWallpaperOnBattery && UPower.onBattery)

    onSourceChanged: {
        let isStatic = source && !checkIsVideo(source) && !checkIsGif(source);
        if (isStatic) {
            if (!current || current.path !== source) {
                // Destroy old to prevent overlay
                if (current) current.destroy();
                current = imgComp.createObject(root, {
                    path: source
                });
            }
        } else {
            if (current) {
                current.destroy();
                current = null;
            }
        }
        completed = true;
    }

    Component.onCompleted: {
        let isStatic = source && !checkIsVideo(source) && !checkIsGif(source);
        if (isStatic) {
            Qt.callLater(() => {
                if (!current) {
                    current = imgComp.createObject(root, {
                        path: source
                    });
                }
                completed = true;
            });
        } else {
            completed = true;
        }
    }

    // --- Renderer 1: Static Image ---
    // Rendered via dynamically created CachingImage (current)

    // --- Renderer 2: Video Mode ---
    Item {
        id: videoContainer
        anchors.fill: parent
        visible: root.wallpaperType === "video"
        opacity: visible ? 1 : 0
        Behavior on opacity { Anim { type: Anim.SlowEffects } }

        Loader {
            anchors.fill: parent
            active: root.wallpaperType === "video" && !root.isFullscreen
            
            sourceComponent: VideoOutput {
                id: videoOutput
                anchors.fill: parent
                fillMode: VideoOutput.PreserveAspectCrop

                MediaPlayer {
                    id: player
                    source: "file://" + root.source
                    videoOutput: videoOutput
                    loops: MediaPlayer.Infinite
                    
                    Component.onCompleted: {
                        if (!root.videoPaused) {
                            player.play();
                        }
                    }
                }

                Connections {
                    target: root
                    function onVideoPausedChanged() {
                        if (root.videoPaused) {
                            player.pause();
                        } else {
                            player.play();
                        }
                    }
                }
            }
        }
    }

    // --- Renderer 3: Animated GIF ---
    Item {
        id: gifContainer
        anchors.fill: parent
        visible: root.wallpaperType === "gif"
        opacity: visible ? 1 : 0
        Behavior on opacity { Anim { type: Anim.SlowEffects } }

        Loader {
            anchors.fill: parent
            active: root.wallpaperType === "gif"

            sourceComponent: AnimatedImage {
                anchors.fill: parent
                source: "file://" + root.source
                fillMode: AnimatedImage.PreserveAspectCrop
                
                // Stop animating when covered, windows open, or battery saver is active
                playing: !root.videoPaused
            }
        }
    }

    // Fallback UI if wallpaper missing
    Loader {
        asynchronous: true
        anchors.fill: parent
        active: root.completed && !root.source

        sourceComponent: StyledRect {
            color: Colours.palette.m3surfaceContainer

            Row {
                anchors.centerIn: parent
                spacing: Tokens.spacing.largeIncreased

                MaterialIcon {
                    text: "sentiment_stressed"
                    color: Colours.palette.m3onSurfaceVariant
                    fontStyle: Tokens.font.icon.builders.extraLarge.scale(5).build()
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Tokens.spacing.small

                    StyledText {
                        text: qsTr("Wallpaper missing?")
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.builders.large.size(28 * 2).weight(Font.Bold).build()
                    }

                    StyledRect {
                        implicitWidth: selectWallText.implicitWidth + Tokens.padding.extraLargeIncreased
                        implicitHeight: selectWallText.implicitHeight + Tokens.padding.small

                        radius: Tokens.rounding.full
                        color: Colours.palette.m3primary

                        FileDialog {
                            id: dialog

                            title: qsTr("Select a wallpaper (Image, GIF, or Video)")
                            filterLabel: qsTr("Supported Wallpaper Files")
                            filters: ["jpg", "jpeg", "png", "webp", "gif", "mp4", "webm", "mkv"]
                            onAccepted: path => Wallpapers.setWallpaper(path)
                        }

                        StateLayer {
                            radius: parent.radius
                            color: Colours.palette.m3onPrimary
                            onClicked: dialog.open()
                        }

                        StyledText {
                            id: selectWallText

                            anchors.centerIn: parent

                            text: qsTr("Set it now!")
                            color: Colours.palette.m3onPrimary
                            font: Tokens.font.body.large
                        }
                    }
                }
            }
        }
    }

    // Component for dynamically spawning static CachingImage objects
    Component {
        id: imgComp

        CachingImage {
            id: img
            anchors.fill: parent
            opacity: 0

            Component.onCompleted: {
                if (status === Image.Ready) {
                    opacity = 1;
                }
            }

            onStatusChanged: {
                if (status === Image.Ready)
                    anim.start();
            }

            Anim on opacity {
                id: anim
                type: Anim.SlowEffects
                running: false
                from: 0
                to: 1
            }

            Timer {
                running: root.current !== img && root.current?.status === Image.Ready
                interval: anim.duration
                onTriggered: img.destroy()
            }
        }
    }
}
