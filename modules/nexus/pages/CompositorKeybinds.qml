pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Nilastia.Config
import Nilastia.Services
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    title: qsTr("Keybinds")
    isSubPage: true

    property var allBinds: []
    property string searchQuery: ""
    property bool editorOpen: false
    property string editingOldKey: ""
    property bool capturingKey: false
    property string errorMsg: ""
    property string liveConflict: ""
    property string liveSafetyWarn: ""
    property bool hasBackup: false
    property var pendingDeleteBind: null

    function reloadBinds(): void {
        root.allBinds = Compositor.getKeybinds();
        root.hasBackup = Compositor.hasKeybindsBackup();
    }

    function normalizeCombo(combo: string): string {
        const parts = combo.trim().split("+").filter(p => p.trim().length > 0);
        let hasMod = false, hasCtrl = false, hasAlt = false, hasShift = false;
        const rest = [];
        for (let i = 0; i < parts.length; i++) {
            const p = parts[i].trim().toLowerCase();
            if (p === "mod" || p === "super") hasMod = true;
            else if (p === "ctrl" || p === "control") hasCtrl = true;
            else if (p === "alt") hasAlt = true;
            else if (p === "shift") hasShift = true;
            else rest.push(p);
        }
        const norm = [];
        if (hasMod) norm.push("mod");
        if (hasCtrl) norm.push("ctrl");
        if (hasAlt) norm.push("alt");
        if (hasShift) norm.push("shift");
        return norm.concat(rest).join("+");
    }

    function checkKeySafety(combo: string): void {
        const k = combo.trim();
        root.liveConflict = "";
        root.liveSafetyWarn = "";
        if (k === "")
            return;

        if (!/^[A-Za-z0-9_+]+$/.test(k)) {
            root.liveConflict = qsTr("Invalid shortcut format. Use Mod+Shift+T without spaces.");
            return;
        }

        const normNew = root.normalizeCombo(k);
        const normOld = root.normalizeCombo(root.editingOldKey);

        for (let i = 0; i < root.allBinds.length; i++) {
            const b = root.allBinds[i];
            if (root.normalizeCombo(b.key) === normNew && (b.readonly || root.normalizeCombo(b.key) !== normOld)) {
                root.liveConflict = b.readonly
                    ? qsTr("Conflicts with plugin keybind '%1' (%2).").arg(b.key).arg(b.action)
                    : qsTr("Duplicate shortcut: '%1' is already bound to %2.").arg(b.key).arg(b.action);
                return;
            }
        }

        const parts = k.split("+");
        const hasMod = parts.some(p => /^(mod|super|ctrl|control|alt)$/i.test(p.trim()));
        const lastKey = parts[parts.length - 1].trim();
        const isSafeBare = /^(XF86.*|Print|F([1-9]|1[0-2]))$/i.test(lastKey);
        if (!hasMod && !isSafeBare) {
            root.liveSafetyWarn = qsTr("No modifier (Mod/Ctrl/Alt) detected — this may intercept normal typing.");
        }
    }

    function isCriticalAction(act: string): bool {
        const a = (act || "").toLowerCase();
        return a === "quit" || a === "close-window" || a === "power-off-monitors" || a.indexOf("launcher") !== -1;
    }

    function openNewEditor(): void {
        root.editingOldKey = "";
        keyField.text = "";
        actionField.text = "";
        descField.text = "";
        repeatSwitch.checked = true;
        lockedSwitch.checked = false;
        root.errorMsg = "";
        root.liveConflict = "";
        root.liveSafetyWarn = "";
        root.capturingKey = false;
        root.pendingDeleteBind = null;
        root.editorOpen = true;
    }

    function openDuplicateEditor(bindObj): void {
        root.editingOldKey = "";
        keyField.text = "";
        actionField.text = bindObj.action;
        descField.text = bindObj.description ? qsTr("%1 (Copy)").arg(bindObj.description) : "";
        repeatSwitch.checked = bindObj.repeat !== false;
        lockedSwitch.checked = bindObj.allowWhenLocked === true;
        root.errorMsg = "";
        root.liveConflict = "";
        root.liveSafetyWarn = "";
        root.capturingKey = false;
        root.pendingDeleteBind = null;
        root.editorOpen = true;
        keyField.forceActiveFocus();
    }

    function openEditEditor(bindObj): void {
        root.editingOldKey = bindObj.key;
        keyField.text = bindObj.key;
        actionField.text = bindObj.action;
        descField.text = bindObj.description || "";
        repeatSwitch.checked = bindObj.repeat !== false;
        lockedSwitch.checked = bindObj.allowWhenLocked === true;
        root.errorMsg = "";
        root.capturingKey = false;
        root.pendingDeleteBind = null;
        root.editorOpen = true;
        root.checkKeySafety(bindObj.key);
    }

    function qtKeyToNiri(key: int, text: string, modifiers: int): string {
        if (key === Qt.Key_Control || key === Qt.Key_Shift || key === Qt.Key_Alt || key === Qt.Key_Meta || key === Qt.Key_Super_L || key === Qt.Key_Super_R)
            return "";

        const mods = [];
        if (modifiers & Qt.MetaModifier) mods.push("Mod");
        if (modifiers & Qt.ControlModifier) mods.push("Ctrl");
        if (modifiers & Qt.AltModifier) mods.push("Alt");
        if (modifiers & Qt.ShiftModifier) mods.push("Shift");

        const keyMap = {
            [Qt.Key_Return]: "Return",
            [Qt.Key_Enter]: "Return",
            [Qt.Key_Space]: "Space",
            [Qt.Key_Tab]: "Tab",
            [Qt.Key_Backtab]: "Tab",
            [Qt.Key_Escape]: "Escape",
            [Qt.Key_Backspace]: "BackSpace",
            [Qt.Key_Delete]: "Delete",
            [Qt.Key_Left]: "Left",
            [Qt.Key_Right]: "Right",
            [Qt.Key_Up]: "Up",
            [Qt.Key_Down]: "Down",
            [Qt.Key_Home]: "Home",
            [Qt.Key_End]: "End",
            [Qt.Key_PageUp]: "Page_Up",
            [Qt.Key_PageDown]: "Page_Down",
            [Qt.Key_Print]: "Print",
            [Qt.Key_VolumeUp]: "XF86AudioRaiseVolume",
            [Qt.Key_VolumeDown]: "XF86AudioLowerVolume",
            [Qt.Key_VolumeMute]: "XF86AudioMute",
            [Qt.Key_MonBrightnessUp]: "XF86MonBrightnessUp",
            [Qt.Key_MonBrightnessDown]: "XF86MonBrightnessDown",
            [Qt.Key_MediaPlay]: "XF86AudioPlay",
            [Qt.Key_MediaNext]: "XF86AudioNext",
            [Qt.Key_MediaPrevious]: "XF86AudioPrev",
            [Qt.Key_Minus]: "Minus",
            [Qt.Key_Equal]: "Equal",
            [Qt.Key_Plus]: "Plus",
            [Qt.Key_BracketLeft]: "BracketLeft",
            [Qt.Key_BracketRight]: "BracketRight",
            [Qt.Key_Slash]: "Slash",
            [Qt.Key_Period]: "Period",
            [Qt.Key_Comma]: "Comma"
        };

        let keyName = keyMap[key] || "";
        if (!keyName && key >= Qt.Key_F1 && key <= Qt.Key_F12)
            keyName = `F${key - Qt.Key_F1 + 1}`;
        if (!keyName && key >= Qt.Key_A && key <= Qt.Key_Z)
            keyName = String.fromCharCode(key);
        if (!keyName && key >= Qt.Key_0 && key <= Qt.Key_9)
            keyName = String.fromCharCode(key);
        if (!keyName && text && text.trim().length === 1)
            keyName = text.trim().toUpperCase();

        if (!keyName)
            return "";
        mods.push(keyName);
        return mods.join("+");
    }

    readonly property var categoryGroups: {
        const q = root.searchQuery.trim().toLowerCase();
        const groups = {};
        const order = [];
        for (let i = 0; i < root.allBinds.length; i++) {
            const b = root.allBinds[i];
            if (q.length > 0) {
                const hay = `${b.key} ${b.action} ${b.description} ${b.category}`.toLowerCase();
                if (hay.indexOf(q) === -1)
                    continue;
            }
            const cat = b.category || "General";
            if (!groups[cat]) {
                groups[cat] = [];
                order.push(cat);
            }
            groups[cat].push(b);
        }
        return order.map(cat => ({ category: cat, items: groups[cat] }));
    }

    Component.onCompleted: reloadBinds()
    onVisibleChanged: {
        if (visible)
            reloadBinds();
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.small

        // Top Search & Add Bar
        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            SearchBar {
                Layout.fillWidth: true
                placeholderText: qsTr("Filter keybinds by shortcut or action...")
                onTextChanged: root.searchQuery = text
            }

            IconTextButton {
                icon: "add"
                text: qsTr("New Keybind")
                type: IconTextButton.Filled
                isRound: true
                shapeMorph: true
                onClicked: root.openNewEditor()
            }

            IconButton {
                visible: root.hasBackup
                icon: "undo"
                type: IconButton.Tonal
                isRound: true
                onClicked: {
                    const err = Compositor.restoreKeybindsBackup();
                    if (err !== "") {
                        root.errorMsg = err;
                        root.editorOpen = true;
                    } else {
                        root.pendingDeleteBind = null;
                        root.reloadBinds();
                        if (typeof Toaster !== "undefined" && Toaster) {
                            Toaster.toast(qsTr("Keybinds Restored"), qsTr("Reverted to previous 70-binds.kdl backup"), "undo");
                        }
                    }
                }
            }

            IconButton {
                icon: "refresh"
                type: IconButton.Tonal
                isRound: true
                onClicked: root.reloadBinds()
            }
        }

        // Inline Add / Edit Keybind Card
        StyledRect {
            visible: root.editorOpen
            Layout.fillWidth: true
            implicitHeight: editorCol.implicitHeight + Tokens.padding.large * 2
            radius: Tokens.rounding.large
            color: Colours.palette.m3surfaceContainerHigh

            ColumnLayout {
                id: editorCol
                anchors.fill: parent
                anchors.margins: Tokens.padding.large
                spacing: Tokens.spacing.small

                StyledText {
                    text: root.editingOldKey ? qsTr("Edit Keybind (%1)").arg(root.editingOldKey) : qsTr("Create New Keybind")
                    font: Tokens.font.title.medium
                }

                // Shortcut Input + Press-to-Capture
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    StyledTextField {
                        id: keyField
                        Layout.fillWidth: true
                        placeholderText: qsTr("Shortcut (e.g. Mod+Shift+T)")
                        onTextChanged: root.checkKeySafety(text)
                    }

                    IconTextButton {
                        id: captureBtn
                        icon: root.capturingKey ? "radio_button_checked" : "keyboard"
                        text: root.capturingKey ? qsTr("Press keys...") : qsTr("Capture")
                        type: root.capturingKey ? IconTextButton.Filled : IconTextButton.Tonal
                        isRound: true
                        onClicked: {
                            root.capturingKey = !root.capturingKey;
                            if (root.capturingKey)
                                captureBtn.forceActiveFocus();
                        }
                        Keys.onPressed: event => {
                            if (!root.capturingKey)
                                return;
                            event.accepted = true;
                            if (event.key === Qt.Key_Escape && event.modifiers === Qt.NoModifier) {
                                root.capturingKey = false;
                                return;
                            }
                            const combo = root.qtKeyToNiri(event.key, event.text, event.modifiers);
                            if (combo !== "") {
                                keyField.text = combo;
                                root.capturingKey = false;
                            }
                        }
                    }
                }

                // Action Input + Preset Quick-Fill
                StyledTextField {
                    id: actionField
                    Layout.fillWidth: true
                    placeholderText: qsTr("Niri action (e.g. close-window, toggle-overview, spawn \"foot\")")
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.extraSmall

                    Repeater {
                        model: [
                            { label: "Close Window", act: "close-window" },
                            { label: "Overview", act: "toggle-overview" },
                            { label: "Fullscreen", act: "fullscreen-window" },
                            { label: "Float", act: "toggle-window-floating" },
                            { label: "Spawn App", act: "spawn \"foot\"" },
                            { label: "Shell IPC", act: "spawn \"quickshell\" \"-c\" \"niri-nilastia-shell\" \"ipc\" \"call\" \"drawers\" \"toggle\" \"launcher\"" }
                        ]

                        delegate: TextButton {
                            required property var modelData
                            text: modelData.label
                            type: TextButton.Tonal
                            isRound: true
                            onClicked: actionField.text = modelData.act
                        }
                    }
                }

                StyledTextField {
                    id: descField
                    Layout.fillWidth: true
                    placeholderText: qsTr("Optional description comment")
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.large

                    RowLayout {
                        spacing: Tokens.spacing.small
                        StyledSwitch { id: repeatSwitch; checked: true }
                        StyledText { text: qsTr("Repeat"); font: Tokens.font.body.small }
                    }

                    RowLayout {
                        spacing: Tokens.spacing.small
                        StyledSwitch { id: lockedSwitch; checked: false }
                        StyledText { text: qsTr("Allow when locked"); font: Tokens.font.body.small }
                    }

                    Item { Layout.fillWidth: true }
                }

                StyledRect {
                    visible: root.liveConflict !== "" || root.errorMsg !== ""
                    Layout.fillWidth: true
                    implicitHeight: errTxt.implicitHeight + Tokens.padding.small * 2
                    radius: Tokens.rounding.small
                    color: Colours.palette.m3errorContainer

                    StyledText {
                        id: errTxt
                        anchors.fill: parent
                        anchors.margins: Tokens.padding.small
                        text: root.liveConflict !== "" ? root.liveConflict : root.errorMsg
                        font: Tokens.font.body.small
                        color: Colours.palette.m3onErrorContainer
                        wrapMode: Text.Wrap
                    }
                }

                StyledRect {
                    visible: root.liveConflict === "" && root.liveSafetyWarn !== ""
                    Layout.fillWidth: true
                    implicitHeight: warnTxt.implicitHeight + Tokens.padding.small * 2
                    radius: Tokens.rounding.small
                    color: Colours.palette.m3tertiaryContainer

                    StyledText {
                        id: warnTxt
                        anchors.fill: parent
                        anchors.margins: Tokens.padding.small
                        text: root.liveSafetyWarn
                        font: Tokens.font.body.small
                        color: Colours.palette.m3onTertiaryContainer
                        wrapMode: Text.Wrap
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    Item { Layout.fillWidth: true }

                    TextButton {
                        text: qsTr("Cancel")
                        type: TextButton.Tonal
                        isRound: true
                        onClicked: {
                            root.capturingKey = false;
                            root.editorOpen = false;
                        }
                    }

                    IconTextButton {
                        icon: "save"
                        text: qsTr("Save Keybind")
                        type: IconTextButton.Filled
                        isRound: true
                        enabled: root.liveConflict === ""
                        onClicked: {
                            const err = Compositor.saveKeybind(
                                root.editingOldKey,
                                keyField.text,
                                actionField.text,
                                descField.text,
                                repeatSwitch.checked,
                                lockedSwitch.checked,
                                ""
                            );
                            if (err !== "") {
                                root.errorMsg = err;
                            } else {
                                root.editorOpen = false;
                                root.reloadBinds();
                                if (typeof Toaster !== "undefined" && Toaster) {
                                    Toaster.toast(qsTr("Keybind Saved"), qsTr("Updated %1").arg(keyField.text), "keyboard");
                                }
                            }
                        }
                    }
                }
            }
        }

        // Two-Step Delete Confirmation Banner
        StyledRect {
            visible: root.pendingDeleteBind !== null
            Layout.fillWidth: true
            implicitHeight: delCol.implicitHeight + Tokens.padding.medium * 2
            radius: Tokens.rounding.large
            color: Colours.palette.m3errorContainer

            ColumnLayout {
                id: delCol
                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                spacing: Tokens.spacing.small

                StyledText {
                    Layout.fillWidth: true
                    text: root.pendingDeleteBind
                        ? qsTr("Delete keybind '%1' (%2)?").arg(root.pendingDeleteBind.key).arg(root.pendingDeleteBind.action)
                        : ""
                    font: Tokens.font.title.small
                    color: Colours.palette.m3onErrorContainer
                    wrapMode: Text.Wrap
                }

                StyledText {
                    Layout.fillWidth: true
                    visible: root.pendingDeleteBind !== null && root.isCriticalAction(root.pendingDeleteBind.action)
                    text: qsTr("Caution: this looks like an essential compositor or shell action.")
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onErrorContainer
                    wrapMode: Text.Wrap
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    Item { Layout.fillWidth: true }

                    TextButton {
                        text: qsTr("Cancel")
                        type: TextButton.Tonal
                        isRound: true
                        onClicked: root.pendingDeleteBind = null
                    }

                    IconTextButton {
                        icon: "delete"
                        text: qsTr("Confirm Delete")
                        type: IconTextButton.Filled
                        isRound: true
                        onClicked: {
                            if (!root.pendingDeleteBind)
                                return;
                            const deletedKey = root.pendingDeleteBind.key;
                            const err = Compositor.deleteKeybind(deletedKey);
                            root.pendingDeleteBind = null;
                            if (err !== "") {
                                root.errorMsg = err;
                                root.editorOpen = true;
                            } else {
                                root.reloadBinds();
                                if (typeof Toaster !== "undefined" && Toaster) {
                                    Toaster.toast(qsTr("Keybind Deleted"), qsTr("Removed %1 (Undo available)").arg(deletedKey), "delete");
                                }
                            }
                        }
                    }
                }
            }
        }

        // Grouped Keybinds List
        Repeater {
            model: root.categoryGroups

            delegate: ColumnLayout {
                id: catCol
                required property var modelData

                Layout.fillWidth: true
                spacing: Tokens.spacing.extraSmall / 2

                SectionHeader {
                    text: catCol.modelData.category
                }

                Repeater {
                    model: catCol.modelData.items

                    delegate: ConnectedRect {
                        id: bindRow
                        required property var modelData
                        required property int index

                        Layout.fillWidth: true
                        first: index === 0
                        last: index === catCol.modelData.items.length - 1
                        implicitHeight: rowContent.implicitHeight + Tokens.padding.medium * 2

                        RowLayout {
                            id: rowContent
                            anchors.fill: parent
                            anchors.margins: Tokens.padding.medium
                            anchors.leftMargin: Tokens.padding.largeIncreased
                            anchors.rightMargin: Tokens.padding.largeIncreased
                            spacing: Tokens.spacing.medium

                            StyledRect {
                                implicitWidth: keyTxt.implicitWidth + Tokens.padding.medium * 2
                                implicitHeight: keyTxt.implicitHeight + Tokens.padding.extraSmall * 2
                                radius: Tokens.rounding.small
                                color: bindRow.modelData.readonly ? Colours.palette.m3secondaryContainer : Colours.palette.m3primaryContainer

                                StyledText {
                                    id: keyTxt
                                    anchors.centerIn: parent
                                    text: bindRow.modelData.key
                                    font: Tokens.font.mono.small
                                    color: bindRow.modelData.readonly ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onPrimaryContainer
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                StyledText {
                                    Layout.fillWidth: true
                                    text: bindRow.modelData.description || bindRow.modelData.action
                                    font: Tokens.font.body.small
                                    elide: Text.ElideRight
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    visible: (bindRow.modelData.description || "") !== ""
                                    text: bindRow.modelData.action
                                    font: Tokens.font.mono.small
                                    color: Colours.palette.m3onSurfaceVariant
                                    elide: Text.ElideRight
                                }
                            }

                            IconButton {
                                icon: "content_copy"
                                type: IconButton.Tonal
                                isRound: true
                                onClicked: root.openDuplicateEditor(bindRow.modelData)
                            }

                            IconButton {
                                visible: !bindRow.modelData.readonly
                                icon: "edit"
                                type: IconButton.Tonal
                                isRound: true
                                onClicked: root.openEditEditor(bindRow.modelData)
                            }

                            IconButton {
                                visible: !bindRow.modelData.readonly
                                icon: "delete"
                                type: IconButton.Tonal
                                isRound: true
                                onClicked: root.pendingDeleteBind = bindRow.modelData
                            }
                        }
                    }
                }
            }
        }
    }
}
