pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Nilastia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils

Scope {
    id: root

    property bool showPrompt: false
    readonly property string markerPath: `${Paths.state}/minimal_pending`

    FileView {
        id: markerView
        path: root.markerPath
        watchChanges: true
        onLoaded: {
            if (text().trim().length > 0)
                showTimer.restart();
        }
        onLoadFailed: root.showPrompt = false
    }

    Timer {
        id: showTimer
        interval: 2200
        repeat: false
        onTriggered: root.showPrompt = true
    }

    function dismissMarker(): void {
        root.showPrompt = false;
        Quickshell.execDetached(["rm", "-f", root.markerPath]);
    }

    function launchExtras(): void {
        root.showPrompt = false;
        Quickshell.execDetached([
            "sh", "-c",
            "TERM_BIN=$(command -v foot || command -v kitty || command -v alacritty || command -v wezterm); " +
            "BIN=$(command -v nilastia || echo \"$HOME/.local/bin/nilastia\"); " +
            "if [ -n \"$TERM_BIN\" ]; then exec \"$TERM_BIN\" -e \"$BIN\" install --extras; fi"
        ]);
    }

    Loader {
        active: root.showPrompt

        sourceComponent: PanelWindow {
            id: win

            screen: Quickshell.screens[0] ?? null
            visible: root.showPrompt
            color: "transparent"

            WlrLayershell.namespace: "nilastia-onboarding"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore

            anchors.top: true
            anchors.right: true
            margins.top: card.Tokens.padding.large + (Config.border.enabled ? Config.border.clampedThickness : 0)
            margins.right: card.Tokens.padding.large + (Config.border.enabled ? Config.border.clampedThickness : 0)

            implicitWidth: card.implicitWidth
            implicitHeight: card.implicitHeight

            StyledRect {
                id: card

                implicitWidth: 360
                implicitHeight: col.implicitHeight + Tokens.padding.large * 2
                radius: Tokens.rounding.large
                color: Colours.palette.m3surfaceContainerHigh
                border.width: 1
                border.color: Colours.palette.m3outlineVariant

                ColumnLayout {
                    id: col
                    anchors.fill: parent
                    anchors.margins: card.Tokens.padding.large
                    spacing: card.Tokens.spacing.normal

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: card.Tokens.spacing.normal

                        StyledRect {
                            implicitWidth: 40
                            implicitHeight: 40
                            radius: card.Tokens.rounding.full
                            color: Colours.palette.m3primaryContainer

                            MaterialIcon {
                                anchors.centerIn: parent
                                text: "download"
                                color: Colours.palette.m3onPrimaryContainer
                                fontStyle: Tokens.font.icon.normal
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            StyledText {
                                Layout.fillWidth: true
                                text: qsTr("Finish Nilastia Setup")
                                font: Tokens.font.title.medium
                                color: Colours.palette.m3onSurface
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: qsTr("Core desktop is ready. Install optional tools (screenshots, visualiser, Bluetooth, IME)?")
                                font: Tokens.font.body.small
                                color: Colours.palette.m3onSurfaceVariant
                                wrapMode: Text.WordWrap
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spacing.small

                        Item { Layout.fillWidth: true }

                        TextButton {
                            text: qsTr("Dismiss")
                            onClicked: root.dismissMarker()
                        }

                        TextButton {
                            text: qsTr("Install Extras")
                            type: TextButton.Filled
                            onClicked: root.launchExtras()
                        }
                    }
                }
            }
        }
    }
}
