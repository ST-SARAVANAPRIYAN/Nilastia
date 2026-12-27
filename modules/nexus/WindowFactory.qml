pragma Singleton

import QtQuick
import Quickshell
import Nilastia.Config
import qs.components
import qs.services
import qs.modules.nexus

Singleton {
    id: root

    function create(parent: Item, props: var): void {
        nexusComp.createObject(parent ?? dummy, props);
    }

    QtObject {
        id: dummy
    }

    Component {
        id: nexusComp

        FloatingWindow {
            id: win

            property int initialPageIdx: 0
            property int initialSubPageIdx: 0
            property string initialScrollTarget: ""

            color: Colours.palette.m3surface
            surfaceFormat.opaque: false

            Component.onCompleted: {
                if (initialPageIdx !== 0 || initialSubPageIdx > 0 || initialScrollTarget !== "") {
                    Qt.callLater(() => nexus.nState.navigateTo(win.initialPageIdx, win.initialSubPageIdx, win.initialScrollTarget));
                }
            }

            onVisibleChanged: {
                if (!visible)
                    destroy();
            }

            implicitWidth: nexus.implicitWidth
            implicitHeight: nexus.implicitHeight

            minimumSize.width: contentItem.Tokens.sizes.nexus.minWidth
            minimumSize.height: contentItem.Tokens.sizes.nexus.minHeight

            contentItem.Config.screen: screen.name
            contentItem.Tokens.screen: screen.name

            title: qsTr("Nexus — %1").arg(PageRegistry.pages[nexus.nState.currentPageIdx].label)

            Nexus {
                id: nexus

                anchors.fill: parent
                nState.screen: win.screen
                nState.isWindow: true
                onClose: win.destroy()
            }

            Behavior on color {
                CAnim {}
            }
        }
    }
}
