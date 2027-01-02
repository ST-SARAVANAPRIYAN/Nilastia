pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Nilastia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.nexus.common
import "../../dashboard/media"

PageBase {
    id: root

    title: qsTr("Updates")

    property string appliedRev: ""
    property var enabledComponents: []
    property int deployedCount: 0
    property bool showLogs: false
    property double nowTick: Date.now()

    resources: [
        Timer {
            interval: 30000
            repeat: true
            running: root.visible
            onTriggered: root.nowTick = Date.now()
        },
        FileView {
            id: dotsStateFile

            path: `${Paths.state}/dots-state.json`
            printErrors: false
            onLoaded: {
                try {
                    const data = JSON.parse(text());
                    root.appliedRev = data.applied_rev || "";
                    root.enabledComponents = data.enabled_components || [];
                    root.deployedCount = Object.keys(data.deployed_files || {}).length;
                } catch (e) {
                    console.warn("Failed to parse dots state:", e);
                }
            }
        }
    ]

    onVisibleChanged: {
        if (visible) {
            root.nowTick = Date.now();
            dotsStateFile.reload();
            if (!Updates.repoDir) {
                Updates.discoverRepo();
            }
            if (!Updates.checking && !Updates.updating && Updates.lastCheckedMs === 0) {
                Updates.checkForUpdates();
            }
        }
    }

    Component.onCompleted: {
        dotsStateFile.reload();
        if (!Updates.checking && !Updates.updating && Updates.lastCheckedMs === 0) {
            Updates.checkForUpdates();
        }
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        height: implicitHeight
        spacing: Tokens.spacing.small

        // Hero Status Card (Material 3)
        StyledRect {
            id: heroCard

            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.small
            implicitHeight: heroCol.implicitHeight + Tokens.padding.large * 2
            radius: Tokens.rounding.extraLarge
            clip: true

            readonly property bool isError: Updates.errorMessage.length > 0 && !Updates.checking && !Updates.updating
            color: isError
                ? Colours.palette.m3errorContainer
                : (Updates.updateAvailable ? Colours.palette.m3primaryContainer : Colours.palette.m3surfaceContainer)

            Behavior on color { CAnim {} }

            readonly property color fgColor: isError
                ? Colours.palette.m3onErrorContainer
                : (Updates.updateAvailable ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface)
            readonly property color subColor: isError
                ? Colours.palette.m3onErrorContainer
                : (Updates.updateAvailable ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant)

            // Floating Material 3 shapes matching Media dashboard (active only while visible)
            BackgroundShapes {
                anchors.fill: parent
                count: 10
                minSize: 28
                maxSize: 78
                minSpeed: 5
                maxSpeed: 16
                animate: root.visible
            }

            ColumnLayout {
                id: heroCol

                anchors.fill: parent
                anchors.margins: Tokens.padding.large
                spacing: Tokens.spacing.medium

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.medium

                    StyledRect {
                        implicitWidth: 48
                        implicitHeight: 48
                        radius: Tokens.rounding.full
                        color: heroCard.isError
                            ? Colours.palette.m3error
                            : (Updates.updateAvailable ? Colours.palette.m3primary : Colours.palette.m3secondaryContainer)

                        Behavior on color { CAnim {} }

                        MaterialIcon {
                            id: heroIcon
                            anchors.centerIn: parent
                            text: heroCard.isError
                                ? "error"
                                : ((Updates.checking || Updates.updating)
                                    ? "sync"
                                    : (Updates.updateAvailable ? "system_update" : "check_circle"))
                            color: heroCard.isError
                                ? Colours.palette.m3onError
                                : (Updates.updateAvailable ? Colours.palette.m3onPrimary : Colours.palette.m3onSecondaryContainer)
                            fontStyle: Tokens.font.icon.medium

                            RotationAnimation on rotation {
                                from: 0
                                to: 360
                                duration: 1100
                                loops: Animation.Infinite
                                running: Updates.checking || Updates.updating
                                onStopped: heroIcon.rotation = 0
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        StyledText {
                            Layout.fillWidth: true
                            text: Updates.statusMessage
                            font: Tokens.font.title.medium
                            color: heroCard.fgColor
                            elide: Text.ElideRight
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: {
                                if (heroCard.isError)
                                    return Updates.errorMessage;
                                const revInfo = Updates.localRev
                                    ? (Updates.updateAvailable && Updates.remoteRev
                                        ? qsTr("%1 • %2 → %3").arg(Updates.branch || "main").arg(Updates.localRev).arg(Updates.remoteRev)
                                        : qsTr("%1 @ %2").arg(Updates.branch || "main").arg(Updates.localRev))
                                    : qsTr("Repository not detected");
                                return `${revInfo}  •  ${Updates.formatLastChecked(root.nowTick)}`;
                            }
                            font: Tokens.font.body.small
                            color: heroCard.subColor
                            opacity: 0.85
                            elide: Text.ElideRight
                        }
                    }
                }

                // Action Buttons Row
                Flow {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    IconTextButton {
                        icon: Updates.updateAvailable ? "download" : "build"
                        text: Updates.updating
                            ? qsTr("Updating...")
                            : (Updates.updateAvailable ? qsTr("Install Update") : qsTr("Rebuild"))
                        type: Updates.updateAvailable ? IconTextButton.Filled : IconTextButton.Tonal
                        isRound: true
                        shapeMorph: true
                        disabled: Updates.checking || Updates.updating || !Updates.repoDir
                        onClicked: {
                            root.showLogs = true;
                            Updates.runUpdate();
                        }
                    }

                    IconTextButton {
                        icon: "refresh"
                        text: Updates.checking ? qsTr("Checking...") : qsTr("Check Now")
                        type: IconTextButton.Tonal
                        isRound: true
                        shapeMorph: true
                        disabled: Updates.checking || Updates.updating
                        onClicked: Updates.checkForUpdates()
                    }

                    IconTextButton {
                        icon: "terminal"
                        text: qsTr("Terminal")
                        type: IconTextButton.Tonal
                        isRound: true
                        shapeMorph: true
                        disabled: Updates.updating
                        onClicked: Updates.openInteractiveUpdate()
                    }

                    IconTextButton {
                        visible: Updates.githubUrl.length > 0
                        icon: "open_in_new"
                        text: qsTr("Check on GitHub")
                        type: IconTextButton.Tonal
                        isRound: true
                        shapeMorph: true
                        onClicked: Updates.openOnGithub(Updates.githubCommitsUrl())
                    }
                }

                // Material 3 Wavy Loading Bar
                RowLayout {
                    visible: Updates.checking || Updates.updating
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    Canvas {
                        id: wavyBar
                        Layout.fillWidth: true
                        implicitHeight: 14

                        property real phase: 0
                        property real progress: Updates.updating && Updates.buildProgress >= 0
                            ? Updates.buildProgress / 100.0
                            : -1

                        onPhaseChanged: requestPaint()
                        onProgressChanged: requestPaint()
                        onWidthChanged: requestPaint()

                        NumberAnimation on phase {
                            from: 0
                            to: Math.PI * 2
                            duration: 900
                            loops: Animation.Infinite
                            running: root.visible && (Updates.checking || Updates.updating)
                        }

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const cy = height / 2;
                            const amp = 3.2;
                            const freq = 0.16;

                            // Background track
                            ctx.strokeStyle = Qt.alpha(heroCard.fgColor, 0.22);
                            ctx.lineWidth = 3;
                            ctx.lineCap = "round";
                            ctx.beginPath();
                            ctx.moveTo(4, cy);
                            ctx.lineTo(width - 4, cy);
                            ctx.stroke();

                            // Active one-directional left-to-right wavy progress
                            const segW = width * 0.38;
                            const t = phase / (Math.PI * 2); // 0 -> 1 monotonically
                            const rawStart = progress >= 0 ? 4 : (-segW + t * (width + segW));
                            const rawEnd = progress >= 0
                                ? Math.max(8, 4 + (width - 8) * Math.max(0.05, progress))
                                : rawStart + segW;
                            const startX = Math.max(4, rawStart);
                            const endX = Math.min(width - 4, rawEnd);

                            if (endX > startX) {
                                ctx.strokeStyle = heroCard.fgColor;
                                ctx.lineWidth = 3.5;
                                ctx.lineCap = "round";
                                ctx.beginPath();
                                for (let x = startX; x <= endX; x += 2) {
                                    const y = cy + Math.sin(x * freq - phase) * amp;
                                    if (x === startX)
                                        ctx.moveTo(x, y);
                                    else
                                        ctx.lineTo(x, y);
                                }
                                ctx.stroke();
                            }
                        }
                    }

                    StyledText {
                        visible: Updates.updating && Updates.buildProgress >= 0
                        text: `${Updates.buildProgress}%`
                        font: Tokens.font.mono.small
                        color: heroCard.fgColor
                    }
                }
            }
        }

        // Expandable Live Update Log Card
        StyledRect {
            visible: Updates.updating || Updates.updateLogs.length > 0
            Layout.fillWidth: true
            implicitHeight: logCol.implicitHeight + Tokens.padding.medium * 2
            radius: Tokens.rounding.large
            color: Colours.palette.m3surfaceContainerHigh

            ColumnLayout {
                id: logCol
                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                spacing: Tokens.spacing.small

                RowLayout {
                    Layout.fillWidth: true

                    StyledText {
                        Layout.fillWidth: true
                        text: Updates.updating ? qsTr("Update Progress Log") : qsTr("Last Update Log")
                        font: Tokens.font.label.large
                        color: Colours.palette.m3onSurface
                    }

                    TextButton {
                        text: root.showLogs ? qsTr("Hide") : qsTr("Show")
                        onClicked: root.showLogs = !root.showLogs
                    }
                }

                StyledRect {
                    visible: implicitHeight > 0
                    Layout.fillWidth: true
                    implicitHeight: root.showLogs ? Math.min(220, logText.implicitHeight + Tokens.padding.medium * 2) : 0
                    opacity: root.showLogs ? 1.0 : 0.0
                    radius: Tokens.rounding.medium
                    color: Colours.palette.m3surfaceContainerLowest
                    clip: true

                    Behavior on implicitHeight { Anim {} }
                    Behavior on opacity { Anim { type: Anim.DefaultEffects } }

                    Flickable {
                        id: logFlickable
                        anchors.fill: parent
                        anchors.margins: Tokens.padding.medium
                        contentHeight: logText.implicitHeight
                        clip: true
                        onContentHeightChanged: {
                            if (contentHeight > height)
                                contentY = contentHeight - height;
                        }

                        StyledText {
                            id: logText
                            width: parent.width
                            text: Updates.updateLogs.join("\n")
                            font: Tokens.font.mono.small
                            color: Colours.palette.m3onSurfaceVariant
                            wrapMode: Text.WrapAnywhere
                        }
                    }
                }
            }
        }

        // Release Notes / Changelog Details Card
        SectionHeader {
            visible: Updates.releaseNotes !== "" || Updates.diffSummary !== ""
            text: qsTr("Release Notes")
        }

        StyledRect {
            visible: Updates.releaseNotes !== "" || Updates.diffSummary !== ""
            Layout.fillWidth: true
            implicitHeight: notesCol.implicitHeight + Tokens.padding.medium * 2
            radius: Tokens.rounding.large
            color: Colours.palette.m3surfaceContainer

            ColumnLayout {
                id: notesCol
                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                spacing: Tokens.spacing.small

                StyledRect {
                    visible: Updates.diffSummary !== ""
                    implicitWidth: diffLbl.implicitWidth + Tokens.padding.medium * 2
                    implicitHeight: diffLbl.implicitHeight + Tokens.padding.extraSmall * 2
                    radius: Tokens.rounding.small
                    color: Colours.palette.m3secondaryContainer

                    StyledText {
                        id: diffLbl
                        anchors.centerIn: parent
                        text: Updates.diffSummary
                        font: Tokens.font.mono.small
                        color: Colours.palette.m3onSecondaryContainer
                    }
                }

                StyledText {
                    visible: Updates.releaseNotes !== ""
                    Layout.fillWidth: true
                    text: Updates.releaseNotes
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurfaceVariant
                    wrapMode: Text.Wrap
                }
            }
        }

        // Changelog: Incoming Updates
        SectionHeader {
            visible: Updates.pendingCommits.length > 0
            text: qsTr("Changelog (%1 new)").arg(Updates.pendingCommits.length)
        }

        Repeater {
            model: Updates.pendingCommits

            ConnectedRect {
                id: commitCard

                required property var modelData
                required property int index

                Layout.fillWidth: true
                first: index === 0
                last: index === Updates.pendingCommits.length - 1
                implicitHeight: commitRow.implicitHeight + Tokens.padding.medium * 2

                StateLayer {
                    enabled: Updates.githubUrl.length > 0
                    radius: parent.radius
                    onClicked: Updates.openOnGithub(Updates.githubCommitUrl(commitCard.modelData.hash))
                }

                RowLayout {
                    id: commitRow
                    anchors.fill: parent
                    anchors.margins: Tokens.padding.medium
                    anchors.leftMargin: Tokens.padding.largeIncreased
                    anchors.rightMargin: Tokens.padding.largeIncreased
                    spacing: Tokens.spacing.medium

                    StyledRect {
                        implicitWidth: hashLbl.implicitWidth + Tokens.padding.medium * 2
                        implicitHeight: hashLbl.implicitHeight + Tokens.padding.extraSmall * 2
                        radius: Tokens.rounding.small
                        color: Colours.palette.m3primaryContainer

                        StyledText {
                            id: hashLbl
                            anchors.centerIn: parent
                            text: commitCard.modelData.hash
                            font: Tokens.font.mono.small
                            color: Colours.palette.m3onPrimaryContainer
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        StyledText {
                            Layout.fillWidth: true
                            text: commitCard.modelData.subject
                            font: Tokens.font.body.medium
                            color: Colours.palette.m3onSurface
                            elide: Text.ElideRight
                        }

                        StyledText {
                            visible: (commitCard.modelData.body || "") !== ""
                            Layout.fillWidth: true
                            text: commitCard.modelData.body || ""
                            font: Tokens.font.body.small
                            color: Colours.palette.m3onSurfaceVariant
                            wrapMode: Text.Wrap
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: `${commitCard.modelData.author}  •  ${commitCard.modelData.relTime}`
                            font: Tokens.font.label.small
                            color: Colours.palette.m3onSurfaceVariant
                            elide: Text.ElideRight
                        }
                    }

                    MaterialIcon {
                        visible: Updates.githubUrl.length > 0
                        text: "open_in_new"
                        fontStyle: Tokens.font.icon.small
                        color: Colours.palette.m3onSurfaceVariant
                    }
                }
            }
        }

        // Recent Installed Commits
        SectionHeader {
            visible: Updates.recentCommits.length > 0
            text: qsTr("Recent Commits")
        }

        Repeater {
            model: Updates.recentCommits

            ConnectedRect {
                id: recentCard

                required property var modelData
                required property int index

                Layout.fillWidth: true
                first: index === 0
                last: index === Updates.recentCommits.length - 1
                implicitHeight: recentRow.implicitHeight + Tokens.padding.medium * 2

                StateLayer {
                    enabled: Updates.githubUrl.length > 0
                    radius: parent.radius
                    onClicked: Updates.openOnGithub(Updates.githubCommitUrl(recentCard.modelData.hash))
                }

                RowLayout {
                    id: recentRow
                    anchors.fill: parent
                    anchors.margins: Tokens.padding.medium
                    anchors.leftMargin: Tokens.padding.largeIncreased
                    anchors.rightMargin: Tokens.padding.largeIncreased
                    spacing: Tokens.spacing.medium

                    StyledRect {
                        implicitWidth: rHashLbl.implicitWidth + Tokens.padding.medium * 2
                        implicitHeight: rHashLbl.implicitHeight + Tokens.padding.extraSmall * 2
                        radius: Tokens.rounding.small
                        color: Colours.palette.m3secondaryContainer

                        StyledText {
                            id: rHashLbl
                            anchors.centerIn: parent
                            text: recentCard.modelData.hash
                            font: Tokens.font.mono.small
                            color: Colours.palette.m3onSecondaryContainer
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        StyledText {
                            Layout.fillWidth: true
                            text: recentCard.modelData.subject
                            font: Tokens.font.body.small
                            color: Colours.palette.m3onSurface
                            elide: Text.ElideRight
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: `${recentCard.modelData.author}  •  ${recentCard.modelData.relTime}`
                            font: Tokens.font.label.small
                            color: Colours.palette.m3onSurfaceVariant
                            elide: Text.ElideRight
                        }
                    }

                    MaterialIcon {
                        visible: Updates.githubUrl.length > 0
                        text: "open_in_new"
                        fontStyle: Tokens.font.icon.small
                        color: Colours.palette.m3onSurfaceVariant
                    }
                }
            }
        }

        // Update Preferences
        SectionHeader {
            text: qsTr("Update Preferences")
        }

        ToggleRow {
            first: true
            text: qsTr("Automatic update checks")
            subtext: qsTr("Periodically poll git remote in the background for new Nilastia updates")
            checked: Updates.autoCheckEnabled
            onToggled: Updates.autoCheckEnabled = checked
        }

        ToggleRow {
            visible: Updates.autoCheckEnabled
            text: qsTr("Update notifications")
            subtext: qsTr("Show a desktop notification when new commits are available")
            checked: Updates.notificationsEnabled
            onToggled: Updates.notificationsEnabled = checked
        }

        StepperRow {
            last: true
            visible: Updates.autoCheckEnabled
            label: qsTr("Check interval (minutes)")
            subtext: qsTr("How often background update checks run")
            value: Updates.pollIntervalMinutes
            from: 15
            to: 180
            stepSize: 15
            onMoved: v => Updates.pollIntervalMinutes = Math.round(v)
        }

        // Local Installation Summary
        SectionHeader {
            text: qsTr("Installation Details")
        }

        ConnectedRect {
            Layout.fillWidth: true
            first: true
            implicitHeight: repoRow.implicitHeight + Tokens.padding.medium * 2

            RowLayout {
                id: repoRow
                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                anchors.leftMargin: Tokens.padding.largeIncreased
                anchors.rightMargin: Tokens.padding.largeIncreased

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    StyledText {
                        text: qsTr("Repository Path")
                        font: Tokens.font.body.small
                    }
                    StyledText {
                        Layout.fillWidth: true
                        text: Updates.repoDir ? Paths.shortenHome(Updates.repoDir) : qsTr("Not detected")
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.label.small
                        elide: Text.ElideMiddle
                    }
                }
            }
        }

        ConnectedRect {
            Layout.fillWidth: true
            last: true
            implicitHeight: compRow.implicitHeight + Tokens.padding.medium * 2

            RowLayout {
                id: compRow
                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                anchors.leftMargin: Tokens.padding.largeIncreased
                anchors.rightMargin: Tokens.padding.largeIncreased

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    StyledText {
                        text: qsTr("Enabled Components")
                        font: Tokens.font.body.small
                    }
                    StyledText {
                        Layout.fillWidth: true
                        text: root.enabledComponents.join(", ") || qsTr("Default")
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.label.small
                        wrapMode: Text.WordWrap
                    }
                }
            }
        }
    }
}
