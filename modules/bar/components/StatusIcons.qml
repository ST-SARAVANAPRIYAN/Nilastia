pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Nilastia.Config
import Nilastia.Plugins
import qs.components
import qs.services
import qs.utils
import qs.modules.bar.components.status

StyledRect {
    id: root

    property color colour: Colours.palette.m3secondary
    readonly property alias items: iconColumn

    readonly property int spacing: Tokens.spacing.medium / 2

    color: Colours.tPalette.m3surfaceContainer
    radius: Tokens.rounding.full

    clip: true
    implicitWidth: Tokens.sizes.bar.innerWidth
    implicitHeight: iconColumn.implicitHeight + Tokens.padding.medium * 2

    ColumnLayout {
        id: iconColumn

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Tokens.padding.medium

        spacing: 0

        Repeater {
            id: repeater

            model: ScriptModel {
                values: {
                    const configured = root.Config.bar.statusIcons;
                    const list = [...configured];
                    if (!list.some(item => item.id === "hotspot")) {
                        const netIdx = list.findIndex(item => item.id === "network");
                        if (netIdx !== -1) {
                            list.splice(netIdx, 0, { id: "hotspot", enabled: true });
                        } else {
                            list.push({ id: "hotspot", enabled: true });
                        }
                    }
                    if (!list.some(item => item.id === "inputMethod")) {
                        const netIdx = list.findIndex(item => item.id === "network");
                        if (netIdx !== -1) {
                            list.splice(netIdx, 0, { id: "inputMethod", enabled: true });
                        } else {
                            list.push({ id: "inputMethod", enabled: true });
                        }
                    }
                    return list.filter(e => (e.enabled ?? true) && (e.id !== "hotspot" || Hotspot.enabled) && (e.id !== "inputMethod" || InputMethod.available));
                }
            }

            DelegateChooser {
                role: "id"

                DelegateChoice {
                    roleValue: "lockStatus"
                    delegate: EntryWrapper {
                        margin: Hypr.capsLock || Hypr.numLock ? root.spacing / 2 : 0
                        Layout.bottomMargin: margin

                        Behavior on margin {
                            Anim {
                                type: Anim.SlowEffects
                            }
                        }

                        LockStatus {
                            id: lockStatus

                            colour: root.colour
                            parentSpacing: root.spacing
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "audio"
                    delegate: EntryWrapper {
                        margin: Tokens.spacing.extraSmall / 2

                        MaterialIcon {
                            animate: true
                            text: Icons.getVolumeIcon(Audio.volume, Audio.muted)
                            color: root.colour
                            fontStyle: Tokens.font.icon.medium
                            fill: 1
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "microphone"
                    delegate: EntryWrapper {
                        margin: Tokens.spacing.extraSmall / 2

                        MaterialIcon {
                            animate: true
                            text: Icons.getMicVolumeIcon(Audio.sourceVolume, Audio.sourceMuted)
                            color: root.colour
                            fontStyle: Tokens.font.icon.medium
                            fill: 1
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "kbLayout"
                    delegate: EntryWrapper {
                        StyledText {
                            animate: true
                            text: Hypr.kbLayout
                            color: root.colour
                            font: Tokens.font.mono.medium
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "inputMethod"
                    delegate: EntryWrapper {
                        StyledRect {
                            implicitWidth: imText.implicitWidth + 8
                            implicitHeight: imText.implicitHeight + 4
                            radius: Tokens.rounding.small
                            color: InputMethod.isJapanese ? Colours.palette.m3primaryContainer : "transparent"

                            StyledText {
                                id: imText
                                anchors.centerIn: parent
                                animate: true
                                text: InputMethod.shortLabel
                                color: InputMethod.isJapanese ? Colours.palette.m3onPrimaryContainer : root.colour
                                font: Tokens.font.mono.small
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onClicked: mouse => {
                                    if (mouse.button === Qt.RightButton)
                                        InputMethod.openConfig();
                                    else
                                        InputMethod.toggle();
                                }
                            }
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "hotspot"
                    delegate: EntryWrapper {
                        MaterialIcon {
                            animate: true
                            text: "wifi_tethering"
                            color: Colours.palette.m3primary
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "network"
                    delegate: EntryWrapper {
                        MaterialIcon {
                            animate: true
                            text: Nmcli.activeEthernet ? "cable" : (Nmcli.active ? Icons.getNetworkIcon(Nmcli.active.strength ?? 0) : (Nmcli.wifiEnabled ? "wifi" : "wifi_off"))
                            color: root.colour
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "bluetooth"
                    delegate: EntryWrapper {
                        BluetoothStatus {
                            colour: root.colour
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "battery"
                    delegate: EntryWrapper {
                        BatteryStatus {
                            colour: root.colour
                        }
                    }
                }
                DelegateChoice {
                    delegate: EntryWrapper {
                        id: pluginEntryWrapper

                        EntryPointLoader {
                            entryPoint: {
                                const id = pluginEntryWrapper.modelData.id;
                                const entry = Plugins.entryPoints(EntryPointType.StatusIcon).find(e => e.properties.name === id);
                                if (!entry)
                                    console.warn(logCat, "No plugin entry point found for", id);
                                return entry;
                            }
                        }
                    }
                }
            }
        }
    }

    LoggingCategory {
        id: logCat

        name: "nilastia.bar.statusIcons"
        defaultLogLevel: LoggingCategory.Info
    }

    component EntryWrapper: Item {
        required property var modelData
        required property int index
        property int margin: root.spacing / 2
        default property Item item
        readonly property string name: modelData.id.toLowerCase()

        Layout.topMargin: index === 0 ? 0 : ((repeater.itemAt(index - 1) as EntryWrapper)?.margin ?? 0)
        Layout.bottomMargin: index === repeater.count - 1 ? 0 : ((repeater.itemAt(index + 1) as EntryWrapper)?.margin ?? 0)
        Layout.alignment: Qt.AlignHCenter

        implicitWidth: item?.implicitWidth ?? 0
        implicitHeight: item?.implicitHeight ?? 0

        children: item
    }
}
