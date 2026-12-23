pragma ComponentBehavior: Bound

import "../drawers" as Drawers
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Widgets
import Nilastia
import Nilastia.Config
import Nilastia.Plugins
import qs.components
import qs.components.filedialog
import qs.services

Item {
    id: root

    required property ScreenState screenState
    required property FileDialog facePicker

    readonly property var dashboardTabs: {
        const allTabs = [
            {
                component: dashComponent,
                iconName: "dashboard",
                text: qsTr("Dashboard"),
                enabled: Config.dashboard.showDashboard
            },
            {
                component: mediaComponent,
                iconName: "queue_music",
                text: qsTr("Media"),
                enabled: Config.dashboard.showMedia
            },
            {
                component: performanceComponent,
                iconName: "speed",
                text: qsTr("Performance"),
                enabled: Config.dashboard.showPerformance
            },
            {
                component: weatherComponent,
                iconName: "cloud",
                text: qsTr("Weather"),
                enabled: Config.dashboard.showWeather
            }
        ];

        // Add plugin dashboard tabs
        const pluginTabs = Plugins.entryPoints(EntryPointType.DashboardTab);
        for (let i = 0; i < pluginTabs.length; i++) {
            const ep = pluginTabs[i];
            if (ep && ep.plugin && ep.plugin.enabled) {
                allTabs.push({
                    sourceUrl: ep.plugin.sourceUrl(ep.source),
                    iconName: (ep.properties && ep.properties.iconName) || ep.plugin.icon || "extension",
                    text: (ep.properties && ep.properties.text) || ep.plugin.name,
                    enabled: true
                });
            }
        }

        return allTabs.filter(tab => tab.enabled);
    }

    readonly property real nonAnimWidth: dashboardTabs.length > 0 ? view.implicitWidth + viewWrapper.anchors.margins * 2 : 0
    readonly property real nonAnimHeight: dashboardTabs.length > 0 ? tabs.implicitHeight + tabs.anchors.topMargin + view.implicitHeight + viewWrapper.anchors.margins * 2 : 0

    implicitWidth: nonAnimWidth
    implicitHeight: nonAnimHeight

    Tabs {
        id: tabs

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: CUtils.clamp(anchors.margins - Config.border.thickness, 0, anchors.margins)
        anchors.margins: Tokens.padding.large

        nonAnimWidth: root.nonAnimWidth - anchors.margins * 2
        screenState: root.screenState
        tabs: root.dashboardTabs
    }

    ClippingRectangle {
        id: viewWrapper

        anchors.top: tabs.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Tokens.padding.large

        radius: Tokens.rounding.large
        color: "transparent"

        Item {
            id: view

            readonly property int currentIndex: Math.max(0, Math.min(root.screenState.dashboardTab, root.dashboardTabs.length - 1))
            readonly property Item currentItem: {
                repeater.count; // Trigger update on count change
                return repeater.itemAt(currentIndex);
            }

            anchors.fill: parent

            implicitWidth: currentItem?.implicitWidth ?? 0
            implicitHeight: currentItem?.implicitHeight ?? 0

            Repeater {
                id: repeater

                model: ScriptModel {
                    values: root.dashboardTabs
                }

                onCountChanged: {
                    if (root.screenState.dashboardTab >= count)
                        root.screenState.dashboardTab = Math.max(0, count - 1);
                }

                delegate: PaneLoader {}
            }
        }
    }

    component PaneLoader: Loader {
        id: pane

        required property int index
        required property var modelData

        readonly property bool shouldBeActive: pane.index === view.currentIndex
        readonly property real slideProgress: parent && parent.width > 0 ? Math.min(1, Math.abs(x) / parent.width) : 0

        active: true
        asynchronous: false
        visible: opacity > 0

        layer.enabled: visible && slideProgress > 0.01 && slideProgress < 0.99
            && ShellState.motionBlurAllowed
        layer.smooth: true
        layer.textureSize: Qt.size(Math.max(1, Math.ceil(width * ShellState.motionBlurFboScale)), Math.max(1, Math.ceil(height * ShellState.motionBlurFboScale)))
        layer.effect: Drawers.MotionBlur {
            progress: pane.slideProgress
            axis: Qt.point(1, 0)
        }

        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: parent.width

        x: {
            if (shouldBeActive)
                return 0;
            return index < view.currentIndex ? -parent.width : parent.width;
        }

        opacity: shouldBeActive ? 1 : 0

        sourceComponent: modelData.component ?? null
        source: modelData.sourceUrl ?? ""

        Behavior on x {
            Anim {
                duration: 330
                easing.type: Easing.OutQuart
            }
        }

        Behavior on opacity {
            Anim {
                duration: 280
                easing.type: Easing.OutQuart
            }
        }
    }

    Component {
        id: dashComponent

        Dash {
            screenState: root.screenState
            facePicker: root.facePicker
        }
    }

    Component {
        id: mediaComponent

        Media {
            screenState: root.screenState
        }
    }

    Component {
        id: performanceComponent

        Performance {}
    }

    Component {
        id: weatherComponent

        WeatherTab {}
    }

    Behavior on implicitWidth {
        Anim {}
    }

    Behavior on implicitHeight {
        Anim {}
    }
}
