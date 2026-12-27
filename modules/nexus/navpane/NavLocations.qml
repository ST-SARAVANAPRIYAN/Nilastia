pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Nilastia.Config
import qs.components
import qs.components.containers
import qs.services
import qs.modules.nexus

VerticalFadeFlickable {
    id: root

    required property NexusState nState

    property string searchQuery: ""

    function openResult(itemData): void {
        root.nState.navigateTo(itemData.originalIndex, itemData.subPageIdx ?? 0, itemData.scrollTarget ?? "");
    }

    function selectFirst(): void {
        if (filteredPages.length > 0) {
            openResult(filteredPages[0]);
        }
    }

    readonly property var filteredPages: {
        const query = searchQuery.trim().toLowerCase();
        const mapped = [];
        for (let i = 0; i < PageRegistry.pages.length; i++) {
            mapped.push({
                page: PageRegistry.pages[i],
                originalIndex: i,
                subPageIdx: 0,
                scrollTarget: "",
                isDeep: false,
                score: 0
            });
        }

        if (query === "") {
            return mapped;
        }

        const tokens = query.split(/\s+/).filter(t => t.length > 0);
        const results = [];

        // 1. Deep exact setting matches first
        for (let i = 0; i < PageRegistry.settings.length; i++) {
            const s = PageRegistry.settings[i];
            const title = s.title.toLowerCase();
            const path = s.path.toLowerCase();
            const kwStr = s.keywords ? s.keywords.join(" ").toLowerCase() : "";
            const haystack = title + " " + path + " " + kwStr;

            let allMatch = true;
            for (let t = 0; t < tokens.length; t++) {
                if (haystack.indexOf(tokens[t]) === -1) {
                    allMatch = false;
                    break;
                }
            }
            if (!allMatch)
                continue;

            let score = 30; // Deep setting priority bonus
            if (title === query) score += 120;
            else if (title.startsWith(query)) score += 80;
            else if (title.indexOf(query) !== -1) score += 50;
            if (kwStr.indexOf(query) !== -1) score += 25;
            for (let t = 0; t < tokens.length; t++) {
                if (title.indexOf(tokens[t]) !== -1) score += 12;
            }

            results.push({
                page: {
                    label: s.title,
                    icon: s.icon,
                    description: s.path,
                    category: "search_deep",
                    noFill: false
                },
                originalIndex: s.pageIdx,
                subPageIdx: s.subPageIdx,
                scrollTarget: s.target,
                isDeep: true,
                score: score
            });
        }

        // 2. Top-level section matches
        for (let i = 0; i < mapped.length; i++) {
            const p = mapped[i].page;
            const lbl = p.label.toLowerCase();
            const desc = p.description.toLowerCase();
            const cat = p.category.toLowerCase();
            const kwStr = p.keywords ? p.keywords.join(" ").toLowerCase() : "";
            const haystack = lbl + " " + desc + " " + cat + " " + kwStr;

            let allMatch = true;
            for (let t = 0; t < tokens.length; t++) {
                if (haystack.indexOf(tokens[t]) === -1) {
                    allMatch = false;
                    break;
                }
            }
            if (!allMatch)
                continue;

            let score = 0;
            if (lbl === query) score += 90;
            else if (lbl.startsWith(query)) score += 55;
            else if (lbl.indexOf(query) !== -1) score += 35;
            if (desc.indexOf(query) !== -1) score += 15;
            for (let t = 0; t < tokens.length; t++) {
                if (lbl.indexOf(tokens[t]) !== -1) score += 8;
            }

            results.push({
                page: p,
                originalIndex: mapped[i].originalIndex,
                subPageIdx: 0,
                scrollTarget: "",
                isDeep: false,
                score: score
            });
        }

        results.sort((a, b) => b.score - a.score || a.originalIndex - b.originalIndex);
        return results;
    }

    topMargin: Tokens.padding.large
    bottomMargin: Tokens.padding.large
    contentHeight: content.implicitHeight

    TapHandler {
        onTapped: root.focus = true
    }

    ColumnLayout {
        id: content

        width: root.width
        spacing: Tokens.spacing.extraSmall

        Repeater {
            id: list

            model: root.filteredPages

            StyledRect {
                id: item

                required property var modelData
                required property int index

                readonly property bool isCurrentPage: !modelData.isDeep && modelData.originalIndex === root.nState.currentPageIdx
                readonly property bool isCategoryStart: index === 0 || root.filteredPages[index - 1]?.page?.category !== modelData.page.category
                readonly property bool isCategoryEnd: index >= root.filteredPages.length - 1 || root.filteredPages[index + 1]?.page?.category !== modelData.page.category

                Layout.fillWidth: true
                Layout.topMargin: index !== 0 && isCategoryStart ? Tokens.spacing.medium : 0
                implicitHeight: {
                    const h = layout.implicitHeight + layout.anchors.margins * 2;
                    return h % 2 === 0 ? h : h + 1;
                }

                color: isCurrentPage ? Colours.palette.m3secondaryContainer : Colours.layer(Colours.palette.m3surfaceContainerHigh, 2)

                topLeftRadius: stateLayer.pressed ? Tokens.rounding.medium : isCurrentPage ? Tokens.rounding.extraLargeIncreased : isCategoryStart ? Tokens.rounding.extraLarge : Tokens.rounding.extraSmall
                topRightRadius: stateLayer.pressed ? Tokens.rounding.medium : isCurrentPage ? Tokens.rounding.extraLargeIncreased : isCategoryStart ? Tokens.rounding.extraLarge : Tokens.rounding.extraSmall
                bottomLeftRadius: stateLayer.pressed ? Tokens.rounding.medium : isCurrentPage ? Tokens.rounding.extraLargeIncreased : isCategoryEnd ? Tokens.rounding.extraLarge : Tokens.rounding.extraSmall
                bottomRightRadius: stateLayer.pressed ? Tokens.rounding.medium : isCurrentPage ? Tokens.rounding.extraLargeIncreased : isCategoryEnd ? Tokens.rounding.extraLarge : Tokens.rounding.extraSmall

                RadiusBehavior on topLeftRadius {}
                RadiusBehavior on topRightRadius {}
                RadiusBehavior on bottomLeftRadius {}
                RadiusBehavior on bottomRightRadius {}

                StateLayer {
                    id: stateLayer

                    anchors.fill: parent
                    topLeftRadius: parent.topLeftRadius
                    topRightRadius: parent.topRightRadius
                    bottomLeftRadius: parent.bottomLeftRadius
                    bottomRightRadius: parent.bottomRightRadius

                    onClicked: root.openResult(item.modelData)
                }

                RowLayout {
                    id: layout

                    anchors.fill: parent
                    anchors.margins: Tokens.padding.large
                    spacing: Tokens.spacing.medium

                    StyledRect {
                        Layout.fillHeight: true
                        Layout.topMargin: -1
                        Layout.bottomMargin: -1
                        implicitWidth: height

                        radius: Tokens.rounding.full
                        color: item.isCurrentPage ? Colours.palette.m3primary : Colours.palette.m3secondaryContainer

                        MaterialIcon {
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: 1

                            text: item.modelData.page.icon
                            color: item.isCurrentPage ? Colours.palette.m3onPrimary : Colours.palette.m3onSecondaryContainer
                            fontStyle: Tokens.font.icon.builders.medium.weight(Font.Medium).build()
                            grade: 25
                            fill: item.modelData.page.noFill ? 0 : 1
                        }

                        StyledRect {
                            visible: item.modelData.page.icon === "update" && Updates.updateAvailable
                            width: 9
                            height: 9
                            radius: Tokens.rounding.full
                            color: Colours.palette.m3error
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: -1
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        StyledText {
                            Layout.fillWidth: true
                            text: item.modelData.page.label
                            font: Tokens.font.body.medium
                            elide: Text.ElideRight
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: item.modelData.page.description
                            color: Colours.palette.m3onSurfaceVariant
                            font: Tokens.font.label.small
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }

    component RadiusBehavior: Behavior {
        Anim {
            type: Anim.DefaultEffects
        }
    }
}
