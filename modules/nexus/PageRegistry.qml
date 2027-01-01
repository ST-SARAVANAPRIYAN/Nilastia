pragma Singleton

import QtQuick

QtObject {
    id: root

    readonly property list<var> pages: [
        // Appearance
        {
            label: qsTr("Wallpaper & lockscreen"),
            icon: "palette",
            description: qsTr("Wallpaper, lockscreen, colours"),
            category: "appearance",
            keywords: [
                "wallpaper", "lockscreen", "idle", "dpms", "timeout", "suspend", "hibernate",
                "style", "font", "colour", "color", "theme", "dark", "light", "mode",
                "transparency", "opacity", "scheme", "matugen", "dynamic", "palette",
                "backdrop", "blur", "vignette", "dim", "live wallpaper", "video",
                "desktop clock", "clock", "24h", "am/pm", "audio visualiser", "visualizer",
                "visualiser style", "gradient bars", "mirror wave", "cava"
            ]
        },

        // Connectivity
        {
            label: qsTr("Display"),
            icon: "monitor",
            description: qsTr("Output configuration"),
            category: "connectivity",
            keywords: [
                "display", "resolution", "refresh", "refresh rate", "monitor", "scale",
                "fps", "hz", "144hz", "60hz", "adaptive", "vrr", "freesync", "transform",
                "rotation", "position", "brightness", "night light", "edp", "hdmi"
            ]
        },
        {
            label: qsTr("Network"),
            icon: "wifi",
            description: qsTr("Wi-Fi, ethernet, VPN"),
            category: "connectivity",
            keywords: [
                "network", "wifi", "wi-fi", "wireless", "ethernet", "vpn", "wireguard",
                "openvpn", "hotspot", "ap", "internet", "ssid", "connection", "ip", "dns"
            ]
        },
        {
            label: qsTr("Connected devices"),
            icon: "devices_other",
            description: qsTr("Bluetooth, pairing"),
            category: "connectivity",
            noFill: true,
            keywords: [
                "connected devices", "bluetooth", "pairing", "pair", "device",
                "headset", "headphones", "speaker", "audio sink"
            ]
        },
        {
            label: qsTr("Audio"),
            icon: "volume_up",
            description: qsTr("App volumes, sound devices"),
            category: "connectivity",
            keywords: [
                "audio", "volume", "sound", "microphone", "mic", "headphone", "speaker",
                "pipewire", "wireplumber", "sink", "source", "mute", "output", "input"
            ]
        },

        // System
        {
            label: qsTr("Updates"),
            icon: "update",
            description: qsTr("System updates"),
            category: "system",
            keywords: ["updates", "system", "upgrade", "pacman", "git", "update", "check", "packages"]
        },
        {
            label: qsTr("Plugins"),
            icon: "extension",
            description: qsTr("Manage plugins"),
            category: "system",
            keywords: ["plugins", "extension", "manage", "addon", "plugin", "circle to search", "yoink", "ripple"]
        },
        {
            label: qsTr("Compositor"),
            icon: "grid_view",
            description: qsTr("Niri layout, animations, input settings"),
            category: "system",
            keywords: [
                "compositor", "niri", "tiling", "layout", "gaps", "struts", "center",
                "border", "cutout", "thickness", "rounding", "corner", "radius", "metaball",
                "smoothing", "shadow", "cutout shadow", "shell shadow", "drop shadow",
                "chamfer", "softness", "contact", "focus ring", "window rule", "blur",
                "xray", "x-ray", "keyboard", "mouse", "touchpad", "tap", "natural scroll",
                "scroll", "accel", "gestures", "springs", "animations", "easing", "speed"
            ]
        },

        // Shell
        {
            label: qsTr("Panels"),
            icon: "dock_to_bottom",
            description: qsTr("Dashboard, taskbar, launcher, sidebar"),
            category: "shell",
            keywords: [
                "panels", "dashboard", "taskbar", "bar", "launcher", "sidebar", "dock",
                "osd", "notification", "notifications", "dnd", "session", "utilities",
                "workspaces", "tray", "clock", "battery", "power", "popout", "deform"
            ]
        },
        {
            label: qsTr("Apps"),
            icon: "apps",
            description: qsTr("Default apps, favourites, hidden apps"),
            category: "shell",
            keywords: [
                "apps", "default", "favourites", "hidden", "favorites", "preferred",
                "terminal", "browser", "file manager", "editor", "pinned"
            ]
        },
        {
            label: qsTr("Services"),
            icon: "build",
            description: qsTr("Poll intervals, lyrics backend"),
            category: "shell",
            keywords: [
                "services", "poll", "interval", "lyrics", "backend", "decrement", "increment",
                "visualiser bars", "cava", "resource", "network usage", "weather", "recorder"
            ]
        },
        {
            label: qsTr("Language & region"),
            icon: "globe",
            description: qsTr("UI language, weather location, display units"),
            category: "shell",
            keywords: [
                "language", "region", "locale", "weather", "location", "city",
                "unit", "celsius", "fahrenheit", "twelve hour", "24 hour", "time", "clock", "date"
            ]
        },

        // About
        {
            label: qsTr("About"),
            icon: "info",
            description: qsTr("System information, credits"),
            category: "about",
            keywords: ["about", "info", "system", "credits", "version", "quickshell", "nilastia", "hardware"]
        }
    ]

    readonly property list<var> settings: [
        // Wallpaper & lockscreen (pageIdx: 0)
        { title: qsTr("Audio visualiser"), path: qsTr("Wallpaper & lockscreen"), icon: "equalizer", pageIdx: 0, subPageIdx: 0, target: "Audio visualiser", keywords: ["visualiser", "visualizer", "cava", "music", "audio"] },
        { title: qsTr("Visualiser style"), path: qsTr("Wallpaper & lockscreen"), icon: "waves", pageIdx: 0, subPageIdx: 0, target: "Visualiser style", keywords: ["gradient bars", "mirror wave", "visualiser style", "wave", "bars"] },
        { title: qsTr("Desktop clock"), path: qsTr("Wallpaper & lockscreen"), icon: "schedule", pageIdx: 0, subPageIdx: 0, target: "Desktop clock", keywords: ["clock", "24h", "am/pm", "clock style", "lock clock"] },
        { title: qsTr("Wallpaper & backdrop"), path: qsTr("Wallpaper & lockscreen"), icon: "wallpaper", pageIdx: 0, subPageIdx: 0, target: "Backdrop", keywords: ["wallpaper", "backdrop", "vignette", "dim", "blur", "live wallpaper"] },
        { title: qsTr("Theme & colours"), path: qsTr("Wallpaper & lockscreen"), icon: "palette", pageIdx: 0, subPageIdx: 0, target: "Colour", keywords: ["theme", "dark", "light", "scheme", "matugen", "palette", "transparency", "opacity", "font"] },
        { title: qsTr("Lockscreen & Idle Settings"), path: qsTr("Wallpaper & lockscreen › Lockscreen"), icon: "lock", pageIdx: 0, subPageIdx: 4, target: "Lockscreen", keywords: ["lockscreen", "idle", "dpms", "suspend", "hibernate", "timeout", "lock"] },
        { title: qsTr("System suspend timeout"), path: qsTr("Wallpaper & lockscreen › Lockscreen"), icon: "bedtime", pageIdx: 0, subPageIdx: 4, target: "System suspend timeout", keywords: ["suspend", "sleep", "timeout", "idle"] },

        // Display (pageIdx: 1)
        { title: qsTr("Resolution & refresh rate"), path: qsTr("Display"), icon: "monitor", pageIdx: 1, subPageIdx: 0, target: "Refresh", keywords: ["resolution", "refresh rate", "144hz", "60hz", "hz", "fps", "adaptive", "vrr", "scale"] },

        // Network (pageIdx: 2)
        { title: qsTr("Wi-Fi networks"), path: qsTr("Network"), icon: "wifi", pageIdx: 2, subPageIdx: 0, target: "Wi-Fi", keywords: ["wifi", "wi-fi", "ssid", "wireless", "connect"] },
        { title: qsTr("Hotspot settings"), path: qsTr("Network › Hotspot"), icon: "wifi_tethering", pageIdx: 2, subPageIdx: 7, target: "Hotspot", keywords: ["hotspot", "ap", "share wifi", "tethering"] },

        // Bluetooth & Audio (pageIdx: 3, 4)
        { title: qsTr("Bluetooth devices"), path: qsTr("Connected devices"), icon: "bluetooth", pageIdx: 3, subPageIdx: 0, target: "Bluetooth", keywords: ["bluetooth", "pair", "headphones", "device"] },
        { title: qsTr("Volume & audio devices"), path: qsTr("Audio"), icon: "volume_up", pageIdx: 4, subPageIdx: 0, target: "Output", keywords: ["volume", "audio", "speaker", "microphone", "mic", "mute", "pipewire"] },

        // Updates & Plugins (pageIdx: 5, 6)
        { title: qsTr("Check for updates & changelog"), path: qsTr("Updates"), icon: "system_update", pageIdx: 5, subPageIdx: 0, target: "Check Now", keywords: ["updates", "check", "install update", "rebuild", "changelog", "github", "commit", "version"] },
        { title: qsTr("Automatic update checks & notifications"), path: qsTr("Updates › Update Preferences"), icon: "update", pageIdx: 5, subPageIdx: 0, target: "Automatic update checks", keywords: ["auto update", "polling", "poll interval", "update notifications", "background update"] },
        { title: qsTr("Installed & store plugins"), path: qsTr("Plugins"), icon: "extension", pageIdx: 6, subPageIdx: 0, target: "Installed plugins", keywords: ["plugins", "install", "uninstall", "update plugin", "circle to search", "yoink", "charging ripple", "bluewire", "ime", "f1"] },

        // Compositor (pageIdx: 7)
        { title: qsTr("Layout & Tiling"), path: qsTr("Compositor › Layout & Tiling"), icon: "grid_view", pageIdx: 7, subPageIdx: 1, target: "gaps", keywords: ["gaps", "inner", "outer", "tiling", "center", "column", "struts"] },
        { title: qsTr("Cutout border thickness & radius"), path: qsTr("Compositor › Borders & Focus Ring"), icon: "border_outer", pageIdx: 7, subPageIdx: 2, target: "Cutout border thickness", keywords: ["cutout", "border", "thickness", "corner", "radius", "rounding", "metaball", "smoothing"] },
        { title: qsTr("Enable cutout shadow"), path: qsTr("Compositor › Borders & Focus Ring"), icon: "shadow", pageIdx: 7, subPageIdx: 2, target: "Enable cutout shadow", keywords: ["cutout shadow", "shadow", "softness", "contact", "chamfer", "specular"] },
        { title: qsTr("Window borders & focus ring"), path: qsTr("Compositor › Borders & Focus Ring"), icon: "crop_square", pageIdx: 7, subPageIdx: 2, target: "focus ring", keywords: ["focus ring", "active border", "window shadow", "drop shadow", "clip"] },
        { title: qsTr("Touchpad & mouse input"), path: qsTr("Compositor › Input Devices"), icon: "touchpad_mouse", pageIdx: 7, subPageIdx: 3, target: "Touchpad", keywords: ["touchpad", "mouse", "natural scroll", "tap", "accel", "sensitivity"] },
        { title: qsTr("Keyboard repeat & layout"), path: qsTr("Compositor › Input Devices"), icon: "keyboard", pageIdx: 7, subPageIdx: 3, target: "Keyboard", keywords: ["keyboard", "repeat", "delay", "rate", "caps lock"] },
        { title: qsTr("Compositor animations"), path: qsTr("Compositor › Animations"), icon: "motion_photos_on", pageIdx: 7, subPageIdx: 4, target: "Animations", keywords: ["animations", "spring", "damping", "speed", "workspace", "open", "close", "motion blur"] },
        { title: qsTr("Shell motion blur"), path: qsTr("Compositor › Animations"), icon: "blur_on", pageIdx: 7, subPageIdx: 4, target: "Shell Motion Blur", keywords: ["motion blur", "blur", "directional blur", "velocity", "drawer", "battery"] },
        { title: qsTr("Blur, X-Ray & opacity"), path: qsTr("Compositor › Blur & Transparency"), icon: "blur_on", pageIdx: 7, subPageIdx: 5, target: "Blur", keywords: ["blur", "xray", "x-ray", "opacity", "transparency", "window rules"] },
        { title: qsTr("Keybinds & shortcuts"), path: qsTr("Compositor › Keybinds"), icon: "keyboard_command_key", pageIdx: 7, subPageIdx: 6, target: "New Keybind", keywords: ["keybinds", "shortcuts", "hotkeys", "bindings", "remap", "70-binds"] },

        // Panels (pageIdx: 8)
        { title: qsTr("Dashboard panel"), path: qsTr("Panels › Dashboard"), icon: "dashboard", pageIdx: 8, subPageIdx: 1, target: "Dashboard", keywords: ["dashboard", "reveal", "hover"] },
        { title: qsTr("Taskbar"), path: qsTr("Panels › Taskbar"), icon: "dock_to_bottom", pageIdx: 8, subPageIdx: 2, target: "Taskbar", keywords: ["taskbar", "bar", "persistent", "workspaces", "tray"] },
        { title: qsTr("App Launcher"), path: qsTr("Panels › Launcher"), icon: "apps", pageIdx: 8, subPageIdx: 3, target: "Launcher", keywords: ["launcher", "app launcher", "search"] },
        { title: qsTr("Notifications & DND"), path: qsTr("Panels › Notifications"), icon: "notifications", pageIdx: 8, subPageIdx: 4, target: "Notifications", keywords: ["notifications", "sidebar", "dnd", "do not disturb"] },
        { title: qsTr("Volume & Brightness OSD"), path: qsTr("Panels › Volume & Brightness"), icon: "volume_up", pageIdx: 8, subPageIdx: 11, target: "OSD", keywords: ["osd", "volume", "brightness", "overlay"] },
        { title: qsTr("Utilities panel"), path: qsTr("Panels › Utilities"), icon: "construction", pageIdx: 8, subPageIdx: 5, target: "Utilities", keywords: ["utilities", "recorder", "screenshot"] },
        { title: qsTr("Confirm session actions"), path: qsTr("Panels › Session"), icon: "power_settings_new", pageIdx: 8, subPageIdx: 12, target: "Confirm session actions", keywords: ["session", "logout", "sign out", "shutdown", "reboot", "confirm", "confirmation"] },

        // Apps, Services, Language (pageIdx: 9, 10, 11)
        { title: qsTr("Default apps & favourites"), path: qsTr("Apps"), icon: "apps", pageIdx: 9, subPageIdx: 0, target: "Default", keywords: ["default apps", "terminal", "browser", "favourites", "hidden"] },
        { title: qsTr("Visualiser bars & poll intervals"), path: qsTr("Services"), icon: "build", pageIdx: 10, subPageIdx: 0, target: "Visualiser bars", keywords: ["visualiser bars", "bars", "poll", "interval", "lyrics", "cava"] },
        { title: qsTr("Weather location & units"), path: qsTr("Language & region"), icon: "globe", pageIdx: 11, subPageIdx: 0, target: "Weather", keywords: ["weather", "location", "celsius", "fahrenheit", "language", "locale", "12h", "24h"] }
    ]
}
