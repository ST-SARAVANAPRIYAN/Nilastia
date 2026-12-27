pragma Singleton

import QtQuick
import QtCore
import Quickshell
import Quickshell.Io
import Nilastia
import qs.services

Singleton {
    id: root

    property string repoDir: ""
    property string branch: ""
    property string remoteUrl: ""
    property string githubUrl: ""
    property string localRev: ""
    property string remoteRev: ""
    property int behindCount: 0
    readonly property bool updateAvailable: behindCount > 0
    property bool checking: false
    property bool updating: false
    property bool _pendingFetch: false
    property string statusMessage: qsTr("Ready to check for updates")
    property string errorMessage: ""
    property var pendingCommits: []
    property var recentCommits: []
    property var updateLogs: []

    property alias autoCheckEnabled: settings.autoCheckEnabled
    property alias notificationsEnabled: settings.notificationsEnabled
    property alias pollIntervalMinutes: settings.pollIntervalMinutes
    property alias lastCheckedMs: settings.lastCheckedMs

    Settings {
        id: settings
        category: "Updates"

        property bool autoCheckEnabled: true
        property bool notificationsEnabled: true
        property int pollIntervalMinutes: 60
        property string lastNotifiedRev: ""
        property double lastCheckedMs: 0
    }

    function toGithubWebUrl(rawRemote: string): string {
        if (!rawRemote)
            return "";
        let u = rawRemote.trim();
        if (u.startsWith("git@github.com:")) {
            u = "https://github.com/" + u.slice("git@github.com:".length);
        } else if (u.startsWith("ssh://git@github.com/")) {
            u = "https://github.com/" + u.slice("ssh://git@github.com/".length);
        }
        u = u.replace(/\.git$/, "");
        if (u.startsWith("https://github.com/") || u.startsWith("http://github.com/"))
            return u;
        return "";
    }

    function githubCommitsUrl(): string {
        if (!githubUrl)
            return "";
        if (updateAvailable && localRev && remoteRev)
            return `${githubUrl}/compare/${localRev}...${remoteRev}`;
        return branch ? `${githubUrl}/commits/${branch}` : githubUrl;
    }

    function githubCommitUrl(hash: string): string {
        if (!githubUrl || !hash)
            return "";
        return `${githubUrl}/commit/${hash}`;
    }

    function openOnGithub(url: string): void {
        if (!url)
            return;
        Quickshell.execDetached(["xdg-open", url]);
    }

    function discoverRepo(): void {
        if (!discoverProc.running && !repoDir)
            discoverProc.running = true;
    }

    function checkForUpdates(): void {
        if (checking || updating)
            return;
        checking = true;
        errorMessage = "";
        statusMessage = qsTr("Checking for updates...");
        if (!repoDir) {
            _pendingFetch = true;
            if (!discoverProc.running)
                discoverProc.running = true;
        } else {
            fetchProc.running = true;
        }
    }

    Component.onCompleted: discoverRepo()

    function runUpdate(): void {
        if (updating || checking)
            return;
        updating = true;
        errorMessage = "";
        updateLogs = [qsTr("$ nilastia update --noconfirm")];
        statusMessage = qsTr("Installing updates...");
        updateProc.running = true;
    }

    function openInteractiveUpdate(): void {
        Quickshell.execDetached([
            "sh", "-c",
            "TERM_BIN=$(command -v foot || command -v kitty || command -v alacritty || command -v wezterm); " +
            "BIN=$(command -v nilastia || echo \"$HOME/.local/bin/nilastia\"); " +
            "if [ -n \"$TERM_BIN\" ]; then exec \"$TERM_BIN\" -e \"$BIN\" update; fi"
        ]);
    }

    function parseCommitLines(block: string): var {
        const out = [];
        if (!block)
            return out;
        const lines = block.split("\n");
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim();
            if (!line)
                continue;
            const parts = line.split("\x1f");
            if (parts.length >= 4) {
                out.push({
                    hash: parts[0],
                    subject: parts[1],
                    author: parts[2],
                    relTime: parts[3]
                });
            }
        }
        return out;
    }

    function formatLastChecked(nowMs: double): string {
        if (!lastCheckedMs || lastCheckedMs <= 0)
            return qsTr("Never checked");
        const diffSec = Math.max(0, Math.floor((nowMs - lastCheckedMs) / 1000));
        if (diffSec < 60)
            return qsTr("Checked just now");
        const diffMin = Math.floor(diffSec / 60);
        if (diffMin < 60)
            return qsTr("Checked %1m ago").arg(diffMin);
        const diffHr = Math.floor(diffMin / 60);
        if (diffHr < 24)
            return qsTr("Checked %1h ago").arg(diffHr);
        return qsTr("Checked %1d ago").arg(Math.floor(diffHr / 24));
    }

    Timer {
        id: startupCheckTimer
        interval: 15000
        repeat: false
        running: settings.autoCheckEnabled
        onTriggered: root.checkForUpdates()
    }

    Timer {
        id: pollTimer
        interval: Math.max(5, settings.pollIntervalMinutes) * 60000
        repeat: true
        running: settings.autoCheckEnabled
        onTriggered: root.checkForUpdates()
    }

    Process {
        id: discoverProc
        command: [
            "sh", "-c",
            "BIN=$(command -v nilastia 2>/dev/null || echo \"$HOME/.local/bin/nilastia\"); " +
            "REAL=$(readlink -f \"$BIN\" 2>/dev/null || true); " +
            "REPO=\"\"; " +
            "if [ -n \"$REAL\" ]; then D=$(dirname \"$REAL\"); while [ \"$D\" != \"/\" ]; do if [ -d \"$D/.git\" ]; then REPO=\"$D\"; break; fi; D=$(dirname \"$D\"); done; fi; " +
            "if [ -z \"$REPO\" ] && [ -n \"${NILASTIA_DIR:-}\" ] && [ -d \"$NILASTIA_DIR/.git\" ]; then REPO=\"$NILASTIA_DIR\"; fi; " +
            "if [ -z \"$REPO\" ] && [ -d \"$HOME/.local/share/nilastia-repo/.git\" ]; then REPO=\"$HOME/.local/share/nilastia-repo\"; fi; " +
            "if [ -z \"$REPO\" ]; then exit 2; fi; " +
            "BRANCH=$(git -C \"$REPO\" rev-parse --abbrev-ref HEAD 2>/dev/null || echo main); " +
            "[ \"$BRANCH\" = \"HEAD\" ] && BRANCH=main; " +
            "REMOTE=$(git -C \"$REPO\" remote get-url origin 2>/dev/null || true); " +
            "LOCAL=$(git -C \"$REPO\" rev-parse --short HEAD 2>/dev/null || true); " +
            "printf 'REPO=%s\\nBRANCH=%s\\nREMOTE=%s\\nLOCAL=%s\\n' \"$REPO\" \"$BRANCH\" \"$REMOTE\" \"$LOCAL\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const l = lines[i];
                    if (l.startsWith("REPO=")) root.repoDir = l.slice(5).trim();
                    else if (l.startsWith("BRANCH=")) root.branch = l.slice(7).trim();
                    else if (l.startsWith("REMOTE=")) {
                        root.remoteUrl = l.slice(7).trim();
                        root.githubUrl = root.toGithubWebUrl(root.remoteUrl);
                    } else if (l.startsWith("LOCAL=")) {
                        root.localRev = l.slice(6).trim();
                    }
                }
            }
        }
        onExited: code => {
            const shouldFetch = root._pendingFetch;
            root._pendingFetch = false;
            if (code === 0 && root.repoDir) {
                if (shouldFetch) {
                    fetchProc.running = true;
                } else {
                    root.checking = false;
                }
            } else {
                root.checking = false;
                root.errorMessage = qsTr("Could not locate local Nilastia git repository.");
                root.statusMessage = qsTr("Repository not found");
            }
        }
    }

    Process {
        id: fetchProc
        command: [
            "sh", "-c",
            "git -C \"$1\" fetch --quiet origin \"$2\" && " +
            "LOCAL=$(git -C \"$1\" rev-parse --short HEAD 2>/dev/null || true) && " +
            "REMOTE=$(git -C \"$1\" rev-parse --short \"origin/$2\" 2>/dev/null || true) && " +
            "COUNT=$(git -C \"$1\" rev-list --count \"HEAD..origin/$2\" 2>/dev/null || echo 0) && " +
            "printf 'LOCAL=%s\\nREMOTE=%s\\nCOUNT=%s\\n' \"$LOCAL\" \"$REMOTE\" \"$COUNT\" && " +
            "echo '__PENDING__' && " +
            "git -C \"$1\" log -n 20 --format='%h\x1f%s\x1f%an\x1f%ar' \"HEAD..origin/$2\" 2>/dev/null || true && " +
            "echo '__RECENT__' && " +
            "git -C \"$1\" log -n 8 --format='%h\x1f%s\x1f%an\x1f%ar' HEAD 2>/dev/null || true",
            "_", root.repoDir, root.branch || "main"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const pendingMarker = "__PENDING__\n";
                const recentMarker = "__RECENT__\n";
                const pIdx = text.indexOf(pendingMarker);
                const rIdx = text.indexOf(recentMarker);

                const headerText = pIdx >= 0 ? text.slice(0, pIdx) : text;
                for (const l of headerText.split("\n")) {
                    if (l.startsWith("LOCAL=")) root.localRev = l.slice(6).trim();
                    else if (l.startsWith("REMOTE=")) root.remoteRev = l.slice(7).trim();
                    else if (l.startsWith("COUNT=")) root.behindCount = parseInt(l.slice(6).trim(), 10) || 0;
                }

                if (pIdx >= 0 && rIdx > pIdx) {
                    const pBlock = text.slice(pIdx + pendingMarker.length, rIdx);
                    root.pendingCommits = root.parseCommitLines(pBlock);
                } else {
                    root.pendingCommits = [];
                }

                if (rIdx >= 0) {
                    const rBlock = text.slice(rIdx + recentMarker.length);
                    root.recentCommits = root.parseCommitLines(rBlock);
                }
            }
        }
        onExited: code => {
            root.checking = false;
            if (code !== 0) {
                root.errorMessage = qsTr("Failed to fetch updates from origin.");
                root.statusMessage = qsTr("Update check failed");
                return;
            }

            settings.lastCheckedMs = Date.now();
            if (root.behindCount > 0) {
                root.statusMessage = qsTr("%1 update(s) available").arg(root.behindCount);
                if (settings.notificationsEnabled && root.remoteRev && settings.lastNotifiedRev !== root.remoteRev) {
                    settings.lastNotifiedRev = root.remoteRev;
                    const topSubject = root.pendingCommits.length > 0 ? root.pendingCommits[0].subject : "";
                    const body = topSubject
                        ? qsTr("%1 new commit(s) (%2): %3").arg(root.behindCount).arg(root.remoteRev).arg(topSubject)
                        : qsTr("%1 new commit(s) available (%2)").arg(root.behindCount).arg(root.remoteRev);
                    if (typeof Toaster !== "undefined" && Toaster) {
                        Toaster.toast(qsTr("Nilastia Update Available"), body, "system_update");
                    }
                    Quickshell.execDetached([
                        "sh", "-c",
                        "command -v notify-send >/dev/null 2>&1 && notify-send -a 'Nilastia Updates' -i system-software-update \"$1\" \"$2\" || true",
                        "_", qsTr("Nilastia Update Available"), body
                    ]);
                }
            } else {
                root.statusMessage = qsTr("Up to date");
            }
        }
    }

    Process {
        id: updateProc
        command: [
            "sh", "-c",
            "BIN=$(command -v nilastia 2>/dev/null || echo \"$HOME/.local/bin/nilastia\"); exec \"$BIN\" update --noconfirm"
        ]
        stdout: SplitParser {
            onRead: line => {
                const clean = line.trim();
                if (!clean) return;
                const next = root.updateLogs.slice();
                next.push(clean);
                if (next.length > 120)
                    next.splice(0, next.length - 120);
                root.updateLogs = next;
            }
        }
        stderr: SplitParser {
            onRead: line => {
                const clean = line.trim();
                if (!clean) return;
                const next = root.updateLogs.slice();
                next.push(clean);
                if (next.length > 120)
                    next.splice(0, next.length - 120);
                root.updateLogs = next;
            }
        }
        onExited: code => {
            root.updating = false;
            if (code === 0) {
                root.statusMessage = qsTr("Update complete! Restarting shell...");
                if (typeof Toaster !== "undefined" && Toaster) {
                    Toaster.toast(qsTr("Update Complete"), qsTr("Restarting Nilastia Shell..."), "check_circle");
                }
                Quickshell.execDetached(["systemctl", "--user", "restart", "niri-nilastia-shell.service"]);
            } else {
                root.errorMessage = qsTr("Update exited with code %1. Try interactive mode in terminal.").arg(code);
                root.statusMessage = qsTr("Update failed");
            }
        }
    }
}
