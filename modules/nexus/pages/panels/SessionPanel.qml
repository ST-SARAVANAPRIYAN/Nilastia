pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Nilastia.Config
import qs.modules.nexus.common

PageBase {
    id: root

    title: qsTr("Session")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        height: implicitHeight
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader {
            first: true
            text: qsTr("General")
        }

        ToggleRow {
            first: true
            text: qsTr("Enabled")
            subtext: qsTr("Enable the session power & logout drawer")
            checked: Config.session.enabled
            onToggled: Config.session.enabled = checked
        }

        ToggleRow {
            text: qsTr("Confirm session actions")
            subtext: qsTr("Ask for confirmation before logging out, rebooting, hibernating, or shutting down")
            checked: Config.session.confirmActions
            onToggled: Config.session.confirmActions = checked
        }

        ToggleRow {
            last: true
            text: qsTr("Vim keybinds")
            subtext: qsTr("Navigate session buttons with Ctrl+J / Ctrl+K")
            checked: Config.session.vimKeybinds
            onToggled: Config.session.vimKeybinds = checked
        }
    }
}
