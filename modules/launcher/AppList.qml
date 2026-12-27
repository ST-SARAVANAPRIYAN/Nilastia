pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Nilastia.Config
import qs.components
import qs.components.containers
import qs.components.controls
import qs.services
import qs.modules.launcher.items
import qs.modules.launcher.services

StyledListView {
    id: root

    required property SearchBar search
    required property ScreenState screenState
    property string searchFilter: "all"

    property string displayText

    onSearchFilterChanged: {
        if (visible && screenState.launcher)
            filterBlurAnim.restart();
    }

    onDisplayTextChanged: {
        if (visible && screenState.launcher)
            filterBlurAnim.restart();
    }

    NumberAnimation {
        id: filterBlurAnim
        target: root
        property: "extraBlurProgress"
        from: 0
        to: 1
        duration: 320
        easing.type: Easing.Linear
    }

    readonly property string requestedState: stateForText(search.text)
    readonly property string displayState: stateForText(displayText)

    function syncDisplayText(): void {
        if (screenState.launcher && requestedState === displayState)
            displayText = search.text;
    }

    function stateForText(text: string): string {
        const prefix = GlobalConfig.launcher.actionPrefix;
        if (text.startsWith(prefix)) {
            for (const action of ["calc", "scheme", "variant", "settings"])
                if (text.startsWith(`${prefix}${action} `) || text === `${prefix}${action}`)
                    return action;

            return "actions";
        }

        return "apps";
    }

    function resultsForText(text: string): var {
        switch (stateForText(text)) {
        case "actions":
            return Actions.query(text);
        case "calc":
            return [0];
        case "scheme":
            return Schemes.query(text);
        case "variant":
            return M3Variants.query(text);
        case "settings":
            return SettingsSearch.query(text, 0);
        default: {
            if (root.searchFilter === "apps")
                return Apps.search(text);
            if (root.searchFilter === "settings")
                return SettingsSearch.query(text, 0);
            if (root.searchFilter === "actions")
                return Actions.query(text);
            const appRes = Apps.search(text);
            const q = text.trim();
            if (q.length < 2)
                return appRes;
            const actionRes = Actions.query(q);
            const settingRes = SettingsSearch.query(q, 5);
            if (actionRes.length === 0 && settingRes.length === 0)
                return appRes;
            const merged = [];
            for (let i = 0; i < appRes.length; i++)
                merged.push(appRes[i]);
            for (let k = 0; k < Math.min(4, actionRes.length); k++)
                merged.push(actionRes[k]);
            for (let j = 0; j < settingRes.length; j++)
                merged.push(settingRes[j]);
            return merged;
        }
        }
    }

    model: ScriptModel {
        values: root.resultsForText(root.displayText)
        onValuesChanged: root.currentIndex = 0
    }

    spacing: Tokens.spacing.small
    orientation: Qt.Vertical
    implicitHeight: (Tokens.sizes.launcher.itemHeight + spacing) * Math.min(Config.launcher.maxShown, count) - spacing

    preferredHighlightBegin: 0
    preferredHighlightEnd: height
    highlightRangeMode: ListView.ApplyRange

    highlightFollowsCurrentItem: false
    highlight: StyledRect {
        radius: Tokens.rounding.large
        color: Colours.palette.m3onSurface
        opacity: 0.08

        y: root.currentItem?.y ?? 0
        implicitWidth: root.width
        implicitHeight: root.currentItem?.implicitHeight ?? 0

        Behavior on y {
            Anim {}
        }
    }

    state: screenState.launcher ? requestedState : displayState

    onStateChanged: {
        if (state === "scheme" || state === "variant")
            Schemes.reload();
    }

    Component.onCompleted: displayText = search.text

    states: [
        State {
            name: "apps"

            PropertyChanges {
                root.delegate: appItem
            }
        },
        State {
            name: "actions"

            PropertyChanges {
                root.delegate: actionItem
            }
        },
        State {
            name: "calc"

            PropertyChanges {
                root.delegate: calcItem
            }
        },
        State {
            name: "scheme"

            PropertyChanges {
                root.delegate: schemeItem
            }
        },
        State {
            name: "variant"

            PropertyChanges {
                root.delegate: variantItem
            }
        },
        State {
            name: "settings"

            PropertyChanges {
                root.delegate: settingItem
            }
        }
    ]

    transitions: Transition {
        SequentialAnimation {
            ParallelAnimation {
                Anim {
                    target: root
                    property: "opacity"
                    from: 1
                    to: 0
                    duration: Tokens.anim.durations.small
                    easing: Tokens.anim.standardAccel
                }
                Anim {
                    target: root
                    property: "scale"
                    from: 1
                    to: 0.9
                    duration: Tokens.anim.durations.small
                    easing: Tokens.anim.standardAccel
                }
            }
            PropertyAction {
                target: root
                property: "delegate"
                value: null
            }
            ScriptAction {
                script: root.displayText = root.search.text
            }
            PropertyAction {
                target: root
                property: "delegate"
            }
            ParallelAnimation {
                Anim {
                    target: root
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: Tokens.anim.durations.small
                    easing: Tokens.anim.standardDecel
                }
                Anim {
                    target: root
                    property: "scale"
                    from: 0.9
                    to: 1
                    duration: Tokens.anim.durations.small
                    easing: Tokens.anim.standardDecel
                }
            }
            PropertyAction {
                targets: [root.add, root.remove]
                property: "enabled"
                value: true
            }
        }
    }

    StyledScrollBar.vertical: StyledScrollBar {
        flickable: root
    }

    add: Transition {
        enabled: !root.state

        Anim {
            type: Anim.DefaultEffects
            property: "opacity"
            from: 0
            to: 1
        }
    }

    remove: Transition {
        enabled: !root.state

        Anim {
            type: Anim.DefaultEffects
            property: "opacity"
            from: 1
            to: 0
        }
    }

    move: Transition {
        Anim {
            property: "y"
        }
        Anim {
            type: Anim.DefaultEffects
            property: "opacity"
            to: 1
        }
    }

    addDisplaced: Transition {
        Anim {
            property: "y"
            type: Anim.StandardSmall
        }
        Anim {
            type: Anim.DefaultEffects
            property: "opacity"
            to: 1
        }
    }

    displaced: Transition {
        Anim {
            property: "y"
        }
        Anim {
            type: Anim.DefaultEffects
            property: "opacity"
            to: 1
        }
    }

    Component {
        id: appItem

        Loader {
            id: mixedLoader

            required property var modelData
            required property int index

            readonly property bool isSettingItem: modelData?.isSetting === true
            readonly property bool isActionItem: modelData?.isAction === true

            width: root.width
            height: Tokens.sizes.launcher.itemHeight
            sourceComponent: isSettingItem ? settingDelegate : (isActionItem ? actionDelegate : appDelegate)

            Component {
                id: appDelegate

                AppItem {
                    anchors.fill: parent
                    modelData: mixedLoader.modelData
                    screenState: root.screenState
                }
            }

            Component {
                id: actionDelegate

                ActionItem {
                    anchors.fill: parent
                    modelData: mixedLoader.modelData
                    list: root
                }
            }

            Component {
                id: settingDelegate

                SettingItem {
                    anchors.fill: parent
                    modelData: mixedLoader.modelData
                    screenState: root.screenState
                }
            }
        }
    }

    Component {
        id: settingItem

        SettingItem {
            screenState: root.screenState
        }
    }

    Component {
        id: actionItem

        ActionItem {
            list: root
        }
    }

    Component {
        id: calcItem

        CalcItem {
            list: root
        }
    }

    Component {
        id: schemeItem

        SchemeItem {
            list: root
        }
    }

    Component {
        id: variantItem

        VariantItem {
            list: root
        }
    }

    Connections {
        function onTextChanged() {
            root.syncDisplayText();
        }

        target: root.search
    }

    Connections {
        function onLauncherChanged() {
            root.syncDisplayText();
        }

        target: root.screenState
    }
}
