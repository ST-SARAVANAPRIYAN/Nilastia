pragma Singleton

import QtQuick
import Quickshell
import Nilastia.Config
import qs.components
import qs.modules.nexus

Singleton {
    id: root

    readonly property var allEntries: {
        const out = [];
        const pages = PageRegistry.pages;
        for (let i = 0; i < pages.length; i++) {
            const p = pages[i];
            out.push({
                isSetting: true,
                title: p.label,
                subtitle: p.description || qsTr("Settings page"),
                icon: p.icon || "settings",
                pageIdx: i,
                subPageIdx: 0,
                target: "",
                keywords: p.keywords || []
            });
        }
        const settings = PageRegistry.settings;
        for (let j = 0; j < settings.length; j++) {
            const s = settings[j];
            out.push({
                isSetting: true,
                title: s.title,
                subtitle: s.path || "",
                icon: s.icon || "tune",
                pageIdx: s.pageIdx,
                subPageIdx: s.subPageIdx ?? 0,
                target: s.target || "",
                keywords: s.keywords || []
            });
        }
        return out;
    }

    function stripPrefix(rawText: string): string {
        const prefix = GlobalConfig.launcher.actionPrefix;
        const fullPrefix = `${prefix}settings`;
        if (rawText.startsWith(`${fullPrefix} `))
            return rawText.slice(fullPrefix.length + 1);
        if (rawText === fullPrefix)
            return "";
        return rawText;
    }

    function query(rawText: string, maxResults: int): var {
        const q = stripPrefix(rawText || "").trim().toLowerCase();
        const entries = root.allEntries;
        if (q === "")
            return maxResults > 0 ? entries.slice(0, maxResults) : entries;

        const tokens = q.split(/\s+/).filter(t => t.length > 0);
        const scored = [];

        for (let i = 0; i < entries.length; i++) {
            const e = entries[i];
            const titleL = (e.title || "").toLowerCase();
            const subL = (e.subtitle || "").toLowerCase();
            const kwStr = (e.keywords || []).join(" ").toLowerCase();

            let matched = true;
            let score = 0;

            for (let t = 0; t < tokens.length; t++) {
                const tok = tokens[t];
                if (titleL.startsWith(tok)) {
                    score += 100;
                } else if (titleL.indexOf(tok) !== -1) {
                    score += 60;
                } else if (subL.indexOf(tok) !== -1) {
                    score += 35;
                } else if (kwStr.indexOf(tok) !== -1) {
                    score += 20;
                } else {
                    matched = false;
                    break;
                }
            }

            if (matched)
                scored.push({ entry: e, score: score });
        }

        scored.sort((a, b) => b.score - a.score);
        const result = scored.map(s => s.entry);
        return maxResults > 0 ? result.slice(0, maxResults) : result;
    }

    function openSetting(item: var, screenState: var): void {
        if (!item)
            return;
        if (screenState)
            screenState.launcher = false;
        WindowFactory.create(null, {
            initialPageIdx: item.pageIdx ?? 0,
            initialSubPageIdx: item.subPageIdx ?? 0,
            initialScrollTarget: item.target ?? ""
        });
    }
}
