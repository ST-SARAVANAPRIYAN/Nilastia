pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import Nilastia.Config
import qs.components
import qs.components.controls
import qs.services

Item {
    id: root

    required property PopoutState popouts

    implicitWidth: layout.implicitWidth + Tokens.padding.medium * 2
    implicitHeight: layout.implicitHeight + Tokens.padding.medium * 2

    ButtonGroup {
        id: sinks
    }

    ButtonGroup {
        id: sources
    }

    ColumnLayout {
        id: layout

        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        spacing: Tokens.spacing.medium

        StyledText {
            text: qsTr("Output device")
            font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
        }

        Repeater {
            model: Audio.sinks

            StyledRadioButton {
                id: control

                required property PwNode modelData

                ButtonGroup.group: sinks
                checked: Audio.sink?.id === modelData.id
                onClicked: Audio.setAudioSink(modelData)
                text: modelData.description
            }
        }

        StyledText {
            Layout.topMargin: Tokens.spacing.medium
            text: qsTr("Input device")
            font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
        }

        Repeater {
            model: Audio.sources

            StyledRadioButton {
                required property PwNode modelData

                ButtonGroup.group: sources
                checked: Audio.source?.id === modelData.id
                onClicked: Audio.setAudioSource(modelData)
                text: modelData.description
            }
        }

        StyledText {
            Layout.topMargin: Tokens.spacing.medium
            text: qsTr("Volume (%1)").arg(Audio.muted ? qsTr("Muted") : `${Math.round(Audio.volume * 100)}%`)
            font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
        }

        CustomMouseArea {
            Layout.fillWidth: true
            implicitHeight: Tokens.padding.medium * 3

            onWheel: event => {
                if (event.angleDelta.y > 0)
                    Audio.incrementVolume();
                else if (event.angleDelta.y < 0)
                    Audio.decrementVolume();
            }

            StyledSlider {
                anchors.left: parent.left
                anchors.right: parent.right
                implicitHeight: parent.implicitHeight

                value: Audio.volume
                onInteraction: value => Audio.setVolume(value)
            }
        }

        RowLayout {
            visible: Audio.source !== null
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.medium
            spacing: Tokens.spacing.small

            StyledRect {
                implicitWidth: 24
                implicitHeight: 24
                radius: Tokens.rounding.full
                color: Audio.sourceMuted ? Colours.palette.m3errorContainer : Colours.layer(Colours.palette.m3surfaceContainer, 2)

                MaterialIcon {
                    anchors.centerIn: parent
                    text: Audio.sourceMuted ? "mic_off" : "mic"
                    fontStyle: Tokens.font.icon.small
                    color: Audio.sourceMuted ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurface
                }

                StateLayer {
                    radius: parent.radius
                    color: Audio.sourceMuted ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurface
                    onClicked: Audio.setStreamMuted(Audio.source, !Audio.sourceMuted)
                }
            }

            StyledText {
                text: qsTr("Microphone (%1)").arg(Audio.sourceMuted ? qsTr("Muted") : `${Math.round(Audio.sourceVolume * 100)}%`)
                font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
            }
        }

        CustomMouseArea {
            visible: Audio.source !== null
            Layout.fillWidth: true
            implicitHeight: Tokens.padding.medium * 3

            onWheel: event => {
                if (event.angleDelta.y > 0)
                    Audio.incrementSourceVolume();
                else if (event.angleDelta.y < 0)
                    Audio.decrementSourceVolume();
            }

            StyledSlider {
                anchors.left: parent.left
                anchors.right: parent.right
                implicitHeight: parent.implicitHeight

                value: Audio.sourceVolume
                onInteraction: value => Audio.setSourceVolume(value)
            }
        }

        StyledText {
            visible: Audio.streams.length > 0
            Layout.topMargin: Tokens.spacing.medium
            text: qsTr("App volumes")
            font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
        }

        Repeater {
            model: Audio.streams

            ColumnLayout {
                id: streamRow

                required property PwNode modelData
                readonly property real appVol: Audio.getStreamVolume(modelData)
                readonly property bool appMuted: Audio.getStreamMuted(modelData)

                Layout.fillWidth: true
                spacing: Tokens.spacing.extraSmall

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    StyledRect {
                        implicitWidth: 24
                        implicitHeight: 24
                        radius: Tokens.rounding.full
                        color: streamRow.appMuted ? Colours.palette.m3errorContainer : Colours.layer(Colours.palette.m3surfaceContainer, 2)

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: Audio.getStreamIcon(streamRow.modelData)
                            fontStyle: Tokens.font.icon.small
                            color: streamRow.appMuted ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurface
                        }

                        StateLayer {
                            radius: parent.radius
                            color: streamRow.appMuted ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurface
                            onClicked: Audio.toggleStreamMuted(streamRow.modelData)
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: Audio.getStreamName(streamRow.modelData)
                        elide: Text.ElideRight
                        font: Tokens.font.body.small
                    }

                    StyledText {
                        text: streamRow.appMuted ? qsTr("Muted") : `${Math.round(streamRow.appVol * 100)}%`
                        color: streamRow.appMuted ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.small
                    }
                }

                CustomMouseArea {
                    Layout.fillWidth: true
                    implicitHeight: Tokens.padding.medium * 2.5

                    onWheel: event => {
                        if (event.angleDelta.y > 0)
                            Audio.incrementStreamVolume(streamRow.modelData);
                        else if (event.angleDelta.y < 0)
                            Audio.decrementStreamVolume(streamRow.modelData);
                    }

                    StyledSlider {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        implicitHeight: parent.implicitHeight
                        opacity: streamRow.appMuted ? 0.55 : 1.0

                        value: streamRow.appVol
                        onInteraction: value => Audio.setStreamVolume(streamRow.modelData, value)
                    }
                }
            }
        }

        IconTextButton {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.medium
            inactiveColour: Colours.tPalette.m3primaryContainer
            inactiveOnColour: Colours.tPalette.m3onPrimaryContainer
            verticalPadding: Tokens.padding.extraSmall
            text: qsTr("Open settings")
            icon: "settings"

            onClicked: root.popouts.detachRequested("audio")
        }
    }
}
