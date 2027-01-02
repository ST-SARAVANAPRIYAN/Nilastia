pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Nilastia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils

ColumnLayout {
    id: gallery

    Layout.fillWidth: true
    spacing: Tokens.spacing.small

    readonly property var builtInStyles: [
        { id: "default", name: qsTr("Default"), file: "Default.qml" },
        { id: "modern", name: qsTr("Modern"), file: "Modern.qml" },
        { id: "pixel", name: qsTr("Pixel"), file: "Pixel.qml" },
        { id: "coloros", name: qsTr("ColorOS"), file: "ColorOS.qml" },
        { id: "nothing", name: qsTr("Nothing Dot"), file: "Nothing.qml" },
        { id: "editorial", name: qsTr("Editorial"), file: "Editorial.qml" },
        { id: "accentsplit", name: qsTr("Infinity Split"), file: "AccentSplit.qml" },
        { id: "fluid", name: qsTr("Fluid Pill"), file: "Fluid.qml" },
        { id: "stacked", name: qsTr("Stacked"), file: "Stacked.qml" },
        { id: "minimal", name: qsTr("Minimal"), file: "Minimal.qml" },
        { id: "pill", name: qsTr("Pill"), file: "Pill.qml" },
        { id: "bento", name: qsTr("Bento"), file: "Bento.qml" },
        { id: "flower", name: qsTr("Flower"), file: "Flower.qml" },
        { id: "analog", name: qsTr("Analog"), file: "Analog.qml" },
        { id: "clover", name: qsTr("Clover"), file: "Clover.qml" }
    ]

    property var customStyles: []
    readonly property var allStyles: builtInStyles.concat(customStyles)

    function refreshCustomClocks(): void {
        if (!scanClocksProc.running)
            scanClocksProc.running = true;
    }

    Component.onCompleted: refreshCustomClocks()

    RowLayout {
        Layout.fillWidth: true
        spacing: Tokens.spacing.small

        StyledText {
            Layout.fillWidth: true
            text: qsTr("Clock Styles (%1)").arg(gallery.allStyles.length)
            font: Tokens.font.title.small
        }

        IconTextButton {
            icon: "upload_file"
            text: qsTr("Import .qml")
            type: IconTextButton.Tonal
            isRound: true
            onClicked: importClockZenityProc.running = true
        }

        IconButton {
            icon: "refresh"
            type: IconButton.Tonal
            isRound: true
            onClicked: gallery.refreshCustomClocks()
        }
    }

    ListView {
        id: stripView
        Layout.fillWidth: true
        implicitHeight: 136
        orientation: ListView.Horizontal
        spacing: Tokens.spacing.small
        clip: true
        model: gallery.allStyles

        delegate: StyledRect {
            id: card
            required property var modelData

            readonly property bool isSelected: (Config.background.desktopClock.style || "default").toLowerCase() === modelData.id.toLowerCase()
            readonly property bool isCustom: modelData.custom === true

            width: 176
            height: 130
            radius: Tokens.rounding.medium
            color: Colours.palette.m3surfaceContainerHigh
            border.width: isSelected ? 2 : 1
            border.color: isSelected ? Colours.palette.m3primary : Colours.palette.m3outlineVariant
            clip: true

            Image {
                anchors.fill: parent
                source: `file://${Paths.state}/wallpaper/thumbnail.jpg`
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                opacity: 0.72
            }

            Rectangle {
                anchors.fill: parent
                color: (Config.background.desktopClock.colorMode || "contrast") === "dark"
                    ? Qt.rgba(1, 1, 1, 0.35)
                    : Qt.rgba(0, 0, 0, 0.32)
            }

            Item {
                id: root
                anchors.fill: parent
                anchors.bottomMargin: 26

                property real clockScale: 1.0
                readonly property string colorMode: Config.background.desktopClock.colorMode || "contrast"
                readonly property bool invertColors: Config.background.desktopClock.invertColors
                readonly property bool useLightSet: Colours.light ? !invertColors : invertColors
                readonly property color safePrimary: {
                    if (colorMode === "white") return "#FFFFFF";
                    if (colorMode === "dark") return "#111318";
                    if (colorMode === "accent") return useLightSet ? Colours.palette.m3primaryContainer : Colours.palette.m3primary;
                    return Qt.tint(useLightSet ? "#111318" : "#FFFFFF", Qt.alpha(Colours.palette.m3primary, 0.16));
                }
                readonly property color safeSecondary: {
                    if (colorMode === "white") return Qt.rgba(1, 1, 1, 0.88);
                    if (colorMode === "dark") return Qt.rgba(0.07, 0.08, 0.1, 0.84);
                    if (colorMode === "accent") return useLightSet ? Colours.palette.m3secondaryContainer : Colours.palette.m3secondary;
                    return Qt.tint(useLightSet ? "#1E222B" : "#F1F5F9", Qt.alpha(Colours.palette.m3secondary, 0.16));
                }
                readonly property color safeTertiary: {
                    if (colorMode === "white") return Qt.rgba(1, 1, 1, 0.78);
                    if (colorMode === "dark") return Qt.rgba(0.07, 0.08, 0.1, 0.72);
                    if (colorMode === "accent") return useLightSet ? Colours.palette.m3tertiaryContainer : Colours.palette.m3tertiary;
                    return Qt.tint(useLightSet ? "#2B303C" : "#E2E8F0", Qt.alpha(Colours.palette.m3tertiary, 0.16));
                }

                Loader {
                    id: previewLoader
                    anchors.centerIn: parent
                    width: item ? item.implicitWidth : 0
                    height: item ? item.implicitHeight : 0
                    active: gallery.visible
                    asynchronous: true
                    source: card.isCustom
                        ? card.modelData.path
                        : Qt.resolvedUrl(`../../../background/clocks/${card.modelData.file}`)
                    transformOrigin: Item.Center
                    scale: {
                        if (!item) return 0.28;
                        const w = Math.max(120, item.implicitWidth);
                        const h = Math.max(70, item.implicitHeight);
                        return Math.min(0.36, (root.width - 18) / w, (root.height - 12) / h);
                    }
                }
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 26
                color: isSelected
                    ? Qt.alpha(Colours.palette.m3primaryContainer, 0.92)
                    : Qt.alpha(Colours.palette.m3surfaceContainerHighest, 0.88)

                StyledText {
                    anchors.left: parent.left
                    anchors.right: card.isCustom ? delBtn.left : parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 8
                    anchors.rightMargin: 6
                    text: card.modelData.name
                    font: Tokens.font.label.small
                    color: isSelected ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                    elide: Text.ElideRight
                }

                IconButton {
                    id: delBtn
                    visible: card.isCustom
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.rightMargin: 2
                    icon: "close"
                    type: IconButton.Text
                    isRound: true
                    onClicked: {
                        deleteClockProc.targetId = card.modelData.id;
                        deleteClockProc.command = ["rm", "-f", `${Paths.config}/clocks/${card.modelData.name}.qml`];
                        deleteClockProc.running = true;
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                anchors.bottomMargin: card.isCustom ? 26 : 0
                cursorShape: Qt.PointingHandCursor
                onClicked: GlobalConfig.background.desktopClock.style = card.modelData.id
            }
        }
    }

    Item {
        visible: false
        Layout.preferredWidth: 0
        Layout.preferredHeight: 0

        Process {
            id: scanClocksProc
            command: ["sh", "-c", "mkdir -p \"$1/clocks\" && for f in \"$1/clocks\"/*.qml; do [ -e \"$f\" ] && basename \"$f\" .qml; done", "sh", Paths.config]
            stdout: StdioCollector {
                onStreamFinished: {
                    const lines = text.trim().split("\n").filter(l => l.trim().length > 0);
                    gallery.customStyles = lines.map(name => ({
                        id: "custom:" + name,
                        name: name,
                        custom: true,
                        path: `file://${Paths.config}/clocks/${name}.qml`
                    }));
                }
            }
        }

        Process {
            id: importClockZenityProc
            command: ["zenity", "--file-selection", "--title=Import Custom QML Clock", "--file-filter=QML Clocks | *.qml"]
            stdout: StdioCollector { id: importClockOut }
            onExited: (exitCode, exitStatus) => {
                if (exitCode === 0) {
                    const src = importClockOut.text.trim();
                    if (src) {
                        const base = src.split("/").pop().replace(/\.qml$/i, "");
                        copyClockProc.targetStyleId = "custom:" + base;
                        copyClockProc.command = ["sh", "-c", "mkdir -p \"$1/clocks\" && cp -f \"$2\" \"$1/clocks/$3.qml\"", "sh", Paths.config, src, base];
                        copyClockProc.running = true;
                    }
                }
            }
        }

        Process {
            id: copyClockProc
            property string targetStyleId: ""
            onExited: (exitCode, exitStatus) => {
                if (exitCode === 0 && targetStyleId) {
                    GlobalConfig.background.desktopClock.style = targetStyleId;
                    gallery.refreshCustomClocks();
                    if (typeof Toaster !== "undefined" && Toaster) {
                        Toaster.toast(qsTr("Custom Clock Imported"), targetStyleId.slice(7), "schedule");
                    }
                }
            }
        }

        Process {
            id: deleteClockProc
            property string targetId: ""
            onExited: (exitCode, exitStatus) => {
                if ((Config.background.desktopClock.style || "").toLowerCase() === targetId.toLowerCase()) {
                    GlobalConfig.background.desktopClock.style = "default";
                }
                gallery.refreshCustomClocks();
            }
        }
    }
}
