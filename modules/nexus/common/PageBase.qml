pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Nilastia.Config
import qs.components
import qs.components.containers
import qs.components.controls
import qs.services
import qs.modules.nexus

Item {
    id: root

    required property string title
    required property NexusState nState
    property bool isSubPage
    property int maxWidth: Tokens.sizes.nexus.maxContentWidth
    property int horizontalPadding: 0
    readonly property int cappedWidth: Math.min(maxWidth, width - horizontalPadding * 2)
    readonly property alias flickable: flickable

    default property Item contentChild

    MouseArea { // Prevent clicks from reaching flickable
        id: headerMouseArea
        z: 1
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: header.implicitHeight
        onClicked: focus = true

        RowLayout {
            id: header
            anchors.fill: parent
            spacing: Tokens.spacing.largeIncreased

            Loader {
                visible: active
                active: root.isSubPage
                asynchronous: true
                sourceComponent: IconButton {
                    icon: "arrow_back"
                    font: Tokens.font.icon.medium
                    type: IconButton.Tonal
                    isRound: true
                    inactiveColour: Colours.tPalette.m3surfaceContainerHigh
                    inactiveOnColour: Colours.palette.m3onSurfaceVariant
                    onClicked: root.nState.closeSubPage()
                }
            }

            StyledText {
                Layout.fillWidth: true
                text: root.title
                font: Tokens.font.title.large
                elide: Text.ElideRight
            }
        }
    }

    VerticalFadeFlickable {
        id: flickable

        anchors.top: headerMouseArea.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        
        anchors.topMargin: Tokens.spacing.extraLargeIncreased
        contentWidth: width

        topMargin: Tokens.padding.large
        bottomMargin: Tokens.padding.extraLarge

        contentHeight: root.contentChild?.implicitHeight ?? 0
        contentItem.children: [root.contentChild]

        TapHandler {
            onTapped: flickable.focus = true
        }
    }

    function findTargetItem(item: Item, query: string): Item {
        if (!item || !item.visible)
            return null;
        const t = (item.text !== undefined ? String(item.text) : "") + " " + (item.label !== undefined ? String(item.label) : "");
        if (t.toLowerCase().indexOf(query) !== -1)
            return item;
        const kids = item.children;
        for (let i = 0; i < kids.length; i++) {
            const found = findTargetItem(kids[i], query);
            if (found)
                return found;
        }
        return null;
    }

    function scrollToPendingTarget(): void {
        if (!root.nState || root.nState.pendingScrollTarget === "" || !root.contentChild)
            return;
        const q = root.nState.pendingScrollTarget.toLowerCase();
        const found = findTargetItem(root.contentChild, q);
        if (found) {
            const pos = found.mapToItem(flickable.contentItem, 0, 0).y;
            const maxY = Math.max(0, flickable.contentHeight - flickable.height);
            flickable.contentY = Math.max(0, Math.min(maxY, pos - 48));
            root.nState.pendingScrollTarget = "";
        }
    }

    Timer {
        id: scrollTimer

        interval: 160
        repeat: false
        onTriggered: root.scrollToPendingTarget()
    }

    Connections {
        target: root.nState
        function onScrollRequested(): void {
            scrollTimer.restart();
        }
    }

    Component.onCompleted: {
        if (root.nState && root.nState.pendingScrollTarget !== "")
            scrollTimer.restart();
    }
}
