pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Nilastia
import Nilastia.Config
import Nilastia.Services
import qs.components
import qs.components.controls
import qs.services
import qs.utils

Column {
    id: root

    required property ScreenState screenState

    property string pendingActionId: ""
    property string pendingLabel: ""
    property var pendingCommand: []

    function runNow(cmd): void {
        pendingActionId = "";
        pendingLabel = "";
        pendingCommand = [];
        root.screenState.session = false;
        if (!SessionManager.exec(cmd))
            Quickshell.execDetached(cmd);
    }

    Timer {
        id: confirmResetTimer
        interval: 5000
        repeat: false
        onTriggered: {
            root.pendingActionId = "";
            root.pendingLabel = "";
            root.pendingCommand = [];
        }
    }

    onVisibleChanged: {
        if (!visible) {
            pendingActionId = "";
            pendingLabel = "";
            pendingCommand = [];
            confirmResetTimer.stop();
        }
    }

    padding: Tokens.padding.large
    rightPadding: CUtils.clamp(padding - Config.border.thickness, 0, padding)
    spacing: Tokens.spacing.large

    SessionButton {
        id: logout

        actionId: "logout"
        confirmPrompt: qsTr("Click again to log out")
        icon: Config.session.icons.logout
        command: Config.session.commands.logout

        KeyNavigation.down: shutdown

        Component.onCompleted: forceActiveFocus()

        Connections {
            function onLauncherChanged(): void {
                if (!root.screenState.launcher)
                    logout.forceActiveFocus();
            }

            target: root.screenState
        }
    }

    SessionButton {
        id: shutdown

        actionId: "shutdown"
        confirmPrompt: qsTr("Click again to shut down")
        icon: Config.session.icons.shutdown
        command: Config.session.commands.shutdown

        KeyNavigation.up: logout
        KeyNavigation.down: sleep
    }

    AnimatedImage {
        width: Tokens.sizes.session.button
        height: Tokens.sizes.session.button
        sourceSize.width: width * ((QsWindow.window as QsWindow)?.devicePixelRatio ?? 1)

        playing: visible
        asynchronous: true
        speed: Config.general.sessionGifSpeed
        source: Paths.absolutePath(Config.paths.sessionGif)
        fillMode: AnimatedImage.PreserveAspectFit
    }

    SessionButton {
        id: sleep

        actionId: "sleep"
        confirmPrompt: qsTr("Click again to sleep")
        requiresConfirm: false
        icon: "bedtime"
        command: ["suspend"]

        KeyNavigation.up: shutdown
        KeyNavigation.down: hibernate
    }

    SessionButton {
        id: hibernate

        actionId: "hibernate"
        confirmPrompt: qsTr("Click again to hibernate")
        icon: Config.session.icons.hibernate
        command: Config.session.commands.hibernate

        KeyNavigation.up: sleep
        KeyNavigation.down: reboot
    }

    SessionButton {
        id: reboot

        actionId: "reboot"
        confirmPrompt: qsTr("Click again to reboot")
        icon: Config.session.icons.reboot
        command: Config.session.commands.reboot

        KeyNavigation.up: hibernate
        KeyNavigation.down: reloadShell
    }

    IconButton {
        id: reloadShell

        implicitWidth: Tokens.sizes.session.button
        implicitHeight: Tokens.sizes.session.button

        inactiveColour: activeFocus ? Colours.palette.m3secondaryContainer : Colours.tPalette.m3surfaceContainer
        inactiveOnColour: activeFocus ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
        radius: pressed ? Tokens.rounding.medium : activeFocus ? Tokens.rounding.extraLarge : Tokens.rounding.largeIncreased
        font: Tokens.font.icon.builders.large.scale(1.3).build()
        icon: "refresh"

        KeyNavigation.up: reboot

        onClicked: {
            root.screenState.session = false;
            Quickshell.reload(true);
        }

        Keys.onEnterPressed: onClicked()
        Keys.onReturnPressed: onClicked()
        Keys.onEscapePressed: root.screenState.session = false
    }

    StyledRect {
        visible: root.pendingActionId !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        implicitWidth: confirmTxt.implicitWidth + Tokens.padding.medium * 2
        implicitHeight: confirmTxt.implicitHeight + Tokens.padding.small * 2
        radius: Tokens.rounding.full
        color: Colours.palette.m3errorContainer

        StyledText {
            id: confirmTxt
            anchors.centerIn: parent
            text: root.pendingLabel
            font: Tokens.font.label.small
            color: Colours.palette.m3onErrorContainer
        }
    }

    component SessionButton: IconButton {
        id: button

        required property list<string> command
        property string actionId: ""
        property string confirmPrompt: qsTr("Confirm?")
        property bool requiresConfirm: true
        readonly property bool isConfirming: root.pendingActionId !== "" && root.pendingActionId === actionId

        function exec(): void {
            if (requiresConfirm && Config.session.confirmActions) {
                if (isConfirming) {
                    confirmResetTimer.stop();
                    root.runNow(command);
                } else {
                    root.pendingActionId = actionId;
                    root.pendingLabel = confirmPrompt;
                    root.pendingCommand = command;
                    confirmResetTimer.restart();
                }
                return;
            }
            root.runNow(command);
        }

        implicitWidth: Tokens.sizes.session.button
        implicitHeight: Tokens.sizes.session.button

        inactiveColour: isConfirming
            ? Colours.palette.m3errorContainer
            : (activeFocus ? Colours.palette.m3secondaryContainer : Colours.tPalette.m3surfaceContainer)
        inactiveOnColour: isConfirming
            ? Colours.palette.m3onErrorContainer
            : (activeFocus ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface)
        radius: pressed ? Tokens.rounding.medium : activeFocus ? Tokens.rounding.extraLarge : Tokens.rounding.largeIncreased
        font: Tokens.font.icon.builders.large.scale(1.3).build()
        onClicked: exec()

        Keys.onEnterPressed: exec()
        Keys.onReturnPressed: exec()
        Keys.onEscapePressed: root.screenState.session = false
        Keys.onPressed: event => {
            if (!Config.session.vimKeybinds)
                return;

            if (event.modifiers & Qt.ControlModifier) {
                if ((event.key === Qt.Key_J || event.key === Qt.Key_N) && KeyNavigation.down) {
                    KeyNavigation.down.focus = true;
                    event.accepted = true;
                } else if ((event.key === Qt.Key_K || event.key === Qt.Key_P) && KeyNavigation.up) {
                    KeyNavigation.up.focus = true;
                    event.accepted = true;
                }
            } else if (event.key === Qt.Key_Tab && KeyNavigation.down) {
                KeyNavigation.down.focus = true;
                event.accepted = true;
            } else if (event.key === Qt.Key_Backtab || (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier))) {
                if (KeyNavigation.up) {
                    KeyNavigation.up.focus = true;
                    event.accepted = true;
                }
            }
        }
    }
}
