pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Nilastia
import Nilastia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.launcher.services

Item {
    id: root

    required property ScreenState screenState
    required property var panels
    required property real maxHeight

    readonly property int padding: Tokens.padding.large
    readonly property int rounding: Tokens.rounding.extraLarge
    property string searchFilter: "all"
    readonly property bool isPrefixMode: search.text.startsWith(GlobalConfig.launcher.actionPrefix)

    implicitWidth: listWrapper.width + padding * 2
    implicitHeight: search.height + (filterBar.visible ? filterBar.height + Tokens.spacing.small : 0) + listWrapper.height + padding + search.anchors.bottomMargin

    Item {
        id: listWrapper

        implicitWidth: list.width
        implicitHeight: list.height + root.padding

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: filterBar.visible ? filterBar.top : search.top
        anchors.bottomMargin: filterBar.visible ? Tokens.spacing.small : root.padding

        ContentList {
            id: list

            content: root
            screenState: root.screenState
            panels: root.panels
            maxHeight: root.maxHeight - search.implicitHeight - (filterBar.visible ? filterBar.implicitHeight + Tokens.spacing.small : 0) - root.padding * 3
            search: search
            padding: root.padding
            rounding: root.rounding
            searchFilter: root.searchFilter
        }
    }

    RowLayout {
        id: filterBar

        visible: !root.isPrefixMode
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: search.top
        anchors.leftMargin: root.padding
        anchors.rightMargin: root.padding
        anchors.bottomMargin: Tokens.spacing.small
        spacing: Tokens.spacing.small

        Repeater {
            model: [
                { id: "all", label: qsTr("All"), icon: "apps" },
                { id: "apps", label: qsTr("Apps"), icon: "grid_view" },
                { id: "settings", label: qsTr("Settings"), icon: "settings" },
                { id: "actions", label: qsTr("Actions"), icon: "bolt" }
            ]

            delegate: StyledRect {
                id: filterChip

                required property var modelData
                readonly property bool selected: root.searchFilter === modelData.id

                implicitWidth: chipRow.implicitWidth + Tokens.padding.medium * 2
                implicitHeight: chipRow.implicitHeight + Tokens.padding.extraSmall * 2
                radius: Tokens.rounding.full
                color: selected ? Colours.palette.m3secondaryContainer : Colours.tPalette.m3surfaceContainerHigh

                Behavior on color { CAnim {} }

                StateLayer {
                    radius: parent.radius
                    onClicked: {
                        root.searchFilter = filterChip.modelData.id;
                        search.forceActiveFocus();
                    }
                }

                RowLayout {
                    id: chipRow
                    anchors.centerIn: parent
                    spacing: Tokens.spacing.extraSmall

                    MaterialIcon {
                        text: filterChip.modelData.icon
                        fontStyle: Tokens.font.icon.small
                        color: filterChip.selected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                    }

                    StyledText {
                        text: filterChip.modelData.label
                        font: Tokens.font.label.small
                        color: filterChip.selected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                    }
                }
            }
        }

        Item { Layout.fillWidth: true }
    }

    SearchBar {
        id: search

        objectName: "launcherSearch"

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: root.padding
        anchors.bottomMargin: CUtils.clamp(root.padding - Config.border.thickness, 0, root.padding)

        topPadding: Math.round((Tokens.padding.medium + Tokens.padding.large) / 2)
        bottomPadding: Math.round((Tokens.padding.medium + Tokens.padding.large) / 2)

        placeholderText: qsTr("Type \"%1\" for commands").arg(GlobalConfig.launcher.actionPrefix)

        onAccepted: {
            const currentItem = list.currentList?.currentItem;
            if (currentItem) {
                if (list.showWallpapers) {
                    if (Colours.scheme === "dynamic" && currentItem.modelData.path !== Wallpapers.actualCurrent)
                        Wallpapers.previewColourLock = true;
                    Wallpapers.setWallpaper(currentItem.modelData.path);
                    root.screenState.launcher = false;
                } else if (text.startsWith(GlobalConfig.launcher.actionPrefix)) {
                    if (text.startsWith(`${GlobalConfig.launcher.actionPrefix}calc `))
                        currentItem.onClicked();
                    else if (text.startsWith(`${GlobalConfig.launcher.actionPrefix}settings `) || text === `${GlobalConfig.launcher.actionPrefix}settings`)
                        SettingsSearch.openSetting(currentItem.modelData, root.screenState);
                    else
                        currentItem.modelData.onClicked(list.currentList);
                } else if (currentItem.modelData?.isSetting) {
                    SettingsSearch.openSetting(currentItem.modelData, root.screenState);
                } else if (currentItem.modelData?.isAction) {
                    currentItem.modelData.onClicked(list.currentList);
                } else {
                    Apps.launch(currentItem.modelData);
                    root.screenState.launcher = false;
                }
            }
        }

        Keys.onUpPressed: list.currentList?.decrementCurrentIndex()
        Keys.onDownPressed: list.currentList?.incrementCurrentIndex()

        Keys.onEscapePressed: root.screenState.launcher = false

        Keys.onPressed: event => {
            if (!GlobalConfig.launcher.vimKeybinds)
                return;

            if (event.modifiers & Qt.ControlModifier) {
                if (event.key === Qt.Key_J || event.key === Qt.Key_N) {
                    list.currentList?.incrementCurrentIndex();
                    event.accepted = true;
                } else if (event.key === Qt.Key_K || event.key === Qt.Key_P) {
                    list.currentList?.decrementCurrentIndex();
                    event.accepted = true;
                }
            } else if (event.key === Qt.Key_Tab) {
                list.currentList?.incrementCurrentIndex();
                event.accepted = true;
            } else if (event.key === Qt.Key_Backtab || (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier))) {
                list.currentList?.decrementCurrentIndex();
                event.accepted = true;
            }
        }

        Component.onCompleted: forceActiveFocus()

        Connections {
            function onLauncherChanged(): void {
                if (root.screenState.launcher) {
                    search.forceActiveFocus();
                } else {
                    search.text = "";
                }
            }

            function onSessionChanged(): void {
                if (!root.screenState.session)
                    search.forceActiveFocus();
            }

            target: root.screenState
        }
    }
}
