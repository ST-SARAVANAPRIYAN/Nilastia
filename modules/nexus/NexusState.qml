import QtQuick
import Quickshell
import Quickshell.Bluetooth

QtObject {
    property ShellScreen screen
    property bool isWindow
    property bool animatingContainer
    property int currentPageIdx
    property list<int> subPageIdxStack
    property bool searchOpen
    property string pendingScrollTarget: ""

    signal scrollRequested

    property string selectedWallpaperCategory
    property BluetoothDevice selectedBtDevice
    property DesktopEntry selectedApp
    property int editingVpnIndex: -1
    property string selectedNetworkSsid
    property string selectedEthernetInterface
    property bool networkDetailsFromSaved
    property bool editActiveWallpaperOnly: false

    signal close
    signal subPageOpened(idx: int)
    signal subPageClosed

    function openSubPage(idx: int): void {
        subPageIdxStack.push(idx);
        subPageOpened(idx);
    }

    function closeSubPage(): void {
        subPageClosed();
        subPageIdxStack.pop();
    }

    function navigateTo(pageIdx: int, subPageIdx: int, scrollTarget: string): void {
        pendingScrollTarget = scrollTarget || "";
        if (currentPageIdx !== pageIdx) {
            currentPageIdx = pageIdx;
            if (subPageIdx > 0) {
                Qt.callLater(() => openSubPage(subPageIdx));
            }
        } else {
            while (subPageIdxStack.length > 0) {
                closeSubPage();
            }
            if (subPageIdx > 0) {
                openSubPage(subPageIdx);
            } else if (pendingScrollTarget !== "") {
                scrollRequested();
            }
        }
    }

    onCurrentPageIdxChanged: subPageIdxStack.length = 0
}
