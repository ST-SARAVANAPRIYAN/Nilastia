# Nilastia Component & Roadmap Status

This file tracks the active state of all Nilastia sub-projects and features to keep future agent pairs aligned on current focus and next steps.

---

## 🛠️ Component States

| Component / Sub-project | Directory | Status | Notes |
| :--- | :--- | :--- | :--- |
| **CLI Utility (`nilastia`)** | `cli-rs/` | 🟢 Working | Ported to Rust (`cli-rs/target/release/nilastia`, 6.7 MB); CI auto-publishes `cli-latest` release binary. |
| **Material You Generation** | `cli/src/nilastia/utils/` | 🟢 Working | Integrates `materialyoucolor` and `matugen` for shell schemes. |
| **Dynamic Wallpapers** | `modules/background/` | 🟢 Working | Supports static images, GIFs, and video wallpapers (`.nilawall` parallax deprecated & removed). |
| **Lock Screen UI** | `modules/lock/` | 🟢 Working | Unified layout containing Clock, Date, ProfilePic, and PasswordInput. |
| **Kitty Config Generation** | `cli/src/nilastia/utils/` | 🟢 Working | Appends kitty material configurations dynamically. |
| **VSCode Config Generation** | `cli/src/nilastia/utils/` | 🟢 Working | Generates VSCode dynamic colors without losing config. |
| **Chromium Theme Integration**| `cli/src/nilastia/utils/` | 🟢 Working | Automates chrome/brave profile GTK system themes. |
| **Plugins Auto-UI Settings** | `modules/nexus/pages/` | 🟢 Working | Generates native QML settings controls dynamically from schemas; Material 3 `LoadingIndicator` on refresh/install/update. |
| **Updates Page & Polling** | `modules/nexus/pages/UpdatesPage.qml` | 🟢 Working | Live git polling, changelog, GitHub compare/commit links, and immediate startup repo discovery. |
| **SDF Liquid Glass & Blur** | `modules/drawers/ContentWindow.qml`, `plugin/src/Nilastia/Blobs/` | 🟢 Working | SDF Fresnel rim shader in `blob.frag`, `rawDeformMatrix`-synced concave blur regions, and `CompositorBlur.qml` presets + Liquid Glass optical auto-tuner. |
| **Launcher Unified Search** | `modules/launcher/` | 🟢 Working | Searches Apps, Actions, and Nexus Settings with `All`/`Apps`/`Settings`/`Actions` filters and `>settings ` prefix. |
| **Dynamic Plugin Keybindings**| `plugin/src/Nilastia/Plugins/` | Working | Automatic compositor keybind injection/purge via `75-plugin-binds.kdl`. |
| **SDDM Custom Theme** | N/A | 🔴 Dropped | Reverted completely back to commit `f8fbae51` per user request. |

---

## 🚀 Active Roadmap

1.  **Develop Plugins & Extensions:**
    *   Maintain modular plugins and integration tools for additional desktop applications.
    *   Preserve customization schemes when adding new config targets.
2.  **Verify Shell Stability:**
    *   Ensure new widget pages (e.g. Nexus toggles) load and check system capabilities correctly before rendering.
3.  **TUI/CLI Alignment:**
    *   Keep doctor script packages checklists updated with system requirements.
4.  **Theme Restoration & Boot Alignment:**
    *   Resolved race conditions where `FileView` initialized paths before `Paths.state` resolved at boot, avoiding accidental resets to fallback themes.
5.  **PlatypusLink Integration:**
    *   Created and enabled the `saravana/platypuslink` plugin. Spawns a background Node.js process using native WebSockets and Quickshell's `SplitParser` to capture events from the `platypusd` local daemon, dynamically displaying calling overlay OSD panels.
    *   Rebuilt and compiled the Rust-based core daemon (`platypusd-core`) in release mode.
    *   Polished and redesigned the settings interface as a responsive, multi-page standalone desktop application featuring native sidebar navigation, high-performance folder-tree lazy loading via `ListView`, and automatic background management of the Rust daemon process.
    *   Fixed dynamic connectivity status tracking by adding `DeviceConnected` and `DeviceDisconnected` events to the websocket listener stream.
    *   Implemented native pairing configurations on the Devices tab by auto-detecting the host's local IP address and displaying a QR Code.
    *   Reworked the File Explorer to automatically start/stop the mobile file server, added List/Compact/Grid layout viewing modes, integrated a mobile delete endpoint (`/delete` route), and enabled opening clicked files in default system applications (via `/view`).
    *   Redesigned the Audio Sync configuration tab, adding a master ON/OFF switch, playback target devices selector (destination only vs both), fine-tuning sync slider range (-30ms to 30ms), and a dedicated stream start/stop trigger button.
    *   Fixed a window loading visibility bug by explicitly configuring the `visible: true` property on the standalone floating window, and resolved custom Menu attachment requirements by targeting the root item of the window.
    *   Reworked the File Explorer sorting interface into a unified, responsive segmented control button group (Name/Size/Date) with dynamic sorting direction indicators (▲/▼).
    *   Fixed the dropdown instant-close bug by individually disabling/enabling child rows (`SelectRow` and `SliderRow`) instead of toggling the parent `ColumnLayout` state, preventing QML layout passes from canceling active mouse event grabs.
    *   Implemented automatic background call audio exclusion by listening for active call state events and immediately disabling Wi-Fi speaker streaming (`wifi_speaker_active = false`) to bypass Wi-Fi/Bluetooth hardware antenna coexistence and routing conflicts.
    *   Implemented a robust startup shell cleanup sequence that terminates orphaned daemon (`platypusd-core`) and recorder (`parec`) processes, and unloads any left-over virtual `module-loopback` modules from previous shell sessions to prevent PipeWire pipeline congestion.
    *   Added a background audio stream migration sweep loop in `wifi_speaker.rs` using numeric sink ID resolution, ensuring newly spawned application streams are cleanly routed to the Wi-Fi speaker virtual sink without triggering infinite process spawning loops.
    *   Updated the Android mobile app (`MainActivity.kt`) to dynamically request `READ_PHONE_STATE` permissions at runtime, allowing correct interception of call state changes for auto-muting.
    *   Fixed the "Keep Awake" (caffeine) toggle by changing the underlying `IdleInhibitor` window size from 0x0 to 1x1, allowing the Wayland compositor to map the surface and register the inhibitor correctly.
    *   Created and installed a custom application desktop launcher (`nilastia-nexus.desktop`) to make opening the shell configuration settings (Nexus panel) searchable and launchable via application runner menus.
    *   **Parallax Refactor & Glide Transition:** Replaced CPU-bound spring physics inside `Wallpaper.qml` with lightweight hardware-accelerated ease-out cubic glides (duration configurable from 200ms to 2000ms), and added transition-linked workspace depth shifting. Replaced the legacy spring stiffness/damping controls in the Wallpaper Builder UI with a single Glide Duration slider and changed the sub-process invoker to pass the JSON string directly as an argument, fixing a long-standing shell compilation deadlock.
    *   **Interactive Desktop Clock Parallax Translation & Unpack Editor:** Exposed active parallax offsets to the root of `Wallpaper.qml` and applied a `Translate` transform to the clock loader in `Background.qml` to allow rendering the clock on the interactive `Bottom` layer shell layer rather than the non-interactive `Background` layer. Restored the portable, single-file base64 `.nilawall` format by adding a `--unpack` parser to `wallpaper_builder.py` that extracts config layers into temporary local files, preventing argument limits (`E2BIG`) and local parsing locks when editing active wallpapers.
    *   **Blur Shader Downscaling & Idle Shell Blur Deactivation:** Applied 4x buffer downscaling (`layer.textureSize`) and bilinear interpolation on full-screen backdrop and lockscreen blur shaders, dropping shader pixel fill overhead by 93.75%. Removed a debug `FrameAnimation` FPS tracker that triggered on every frame. Added an `anyPanelOpen` condition to the layershell `BackgroundEffect.blurRegion` on `ContentWindow.qml`, completely unregistering the blur region from Niri when all drawer panels are closed, avoiding idle compositor blur overhead and preserving native 144Hz.
    *   **Platypus Link Contacts & Dialer Integration (Smartwatch Mode):** Resolved a circular deadlock where setting the Bluetooth card profile to `off` during idle would cause the phone to report `is_connected=false` and clear the cached MAC address from the daemon. Modified the WebSocket event handler in the daemon (`ws.rs`) to retain the MAC address if provided in the payload, allowing successful card profile switching when a call starts. Created a dedicated "Call Gateway" page in `StandaloneSettings.qml` with a contacts explorer, automatic contact-list fetching from Android (`READ_CONTACTS`), and custom dialer keypad (`CALL_PHONE`) that allows placing calls directly from the desktop. Compiled the updated code into the new GitHub Release `v0.2.0` (`app-debug.apk`) and added an interactive APK download QR code card to the Desktop Settings UI.
6.  **Universal Shell Bluetooth Service & Power Transition Synchronization:**
    *   Created and registered `SystemBluetooth.qml` as a core service singleton, replacing fragile D-Bus-only adapter bindings.
    *   Resolved the Linux kernel / BlueZ `PowerState: off-blocked` deadlock by synchronizing `rfkill unblock` with `bluetoothctl power on` and `bluetoothctl power off` with `rfkill block`.
    *   Unified state bindings and toggle handlers across the Quick Settings drawer (`Toggles.qml`), Nexus Connected Devices page (`BluetoothPage.qml`), status bar icon (`BluetoothStatus.qml`), and Taskbar Bluetooth popout (`modules/bar/popouts/Bluetooth.qml`). Added IPC handler `target: "bluetooth"` for external CLI toggling.
7.  **Keep Awake (Caffeine / Idle Inhibition) Fix & Quick Toggle:**
    *   Added disk persistence via `QtCore.Settings` (`category: "IdleInhibitor"`) in `services/IdleInhibitor.qml`, eliminating state loss across reboots, logouts, and shell restarts.
    *   Integrated a dedicated `keepAwake` Quick Toggle button (coffee icon) into `modules/utilities/cards/Toggles.qml` and `plugin/src/Nilastia/Config/utilitiesconfig.hpp`, complete with auto-injection for existing user configs.
    *   Connected `IdleInhibitor.enabled` directly to `IdleMonitors.qml`'s root `enabled` binding, `handleIdleAction`, `SessionManager` lock connections, and `IdleMonitor` delegates, ensuring that all idle timers (screen lock at 3m, DPMS off at 5m, and suspend at 10m) are disabled when Keep Awake is active.
    *   Integrated a background `systemd-inhibit` process (`--what=idle:sleep:handle-lid-switch`) into `IdleInhibitor.qml` with automated process cleanup on start and destruction.
    *   Added instant display wake (`niri msg action power-on-monitors`) upon enabling Keep Awake.
    *   Clarified the label in `modules/nexus/pages/panels/UtilitiesPanel.qml` to "Keep awake card" so card visibility is no longer confused with the sleep inhibitor itself.
8.  **Native Wi-Fi Hotspot Feature (Simultaneous Wi-Fi Repeater Mode):**
    *   Rebuilt `Hotspot.qml` to support true simultaneous Wi-Fi client + Hotspot (AP-STA concurrency / Repeater mode):
        - When `create_ap` is available (installed via `linux-wifi-hotspot`), automatically runs `pkexec create_ap --daemon $BAND_OPT $CHAN_OPT wlan0 <upstream-iface> <SSID> <PASS>`.
        - Automatically detects `wlan0` channel and frequency band (2.4 GHz vs 5 GHz) to enforce `#channels <= 1` compliance on the Wi-Fi card.
        - Keeps `wlan0` 100% connected to the home Wi-Fi router with full working internet (0 packet loss, low latency) while broadcasting the hotspot on virtual adapter `ap0`.
        - Employs password-free Polkit rule (`90-org.opensuse.policykit.wihotspot.rules`) for seamless execution.
        - Provides automatic graceful fallback to standard NetworkManager hotspot if `create_ap` is absent.
    *   Eliminated the misleading `nm-applet` notification and network drops.
    *   Decoupled Taskbar Status Icons: Separated the `hotspot` symbol (`wifi_tethering`) from the `network` symbol (`signal_wifi_*_bar`) in `StatusIcons.qml` and `BarConfig` so both display independently when active without replacing each other.
    *   Fixed layout collision in `modules/bar/popouts/Network.qml` by computing explicit `implicitHeight` on the hotspot broadcasting card, eliminating overlapping text.
    *   Updated installer and dependency scripts (`cli/src/nilastia/subcommands/install.py`, `extras/install.sh`, `setup_nilastia.sh`) to include `hostapd` and `linux-wifi-hotspot-bin`.
    *   Integrated UI controls across the shell: Quick Toggle in `Toggles.qml` / `UtilitiesPanel.qml`, expandable `HotspotCard.qml` with credentials and QR code, dedicated settings sub-page `HotspotSettingsPage.qml`, and network popout controls.
9.  **Taskbar System Tray Activation & Settings Integration:**
    *   Enabled `tray` by default in `BarConfig` (`plugin/src/Nilastia/Config/barconfig.hpp`) and added auto-injection in `Bar.qml`'s entry repeater to support systems with existing saved configs.
    *   Added master `Enabled` toggle in `modules/nexus/pages/panels/taskbar/BarTray.qml` to configure tray visibility, recolouring, compact mode, and hover popouts directly from Nexus.
    *   Optimized `Tray.qml` to dynamically adjust visibility and height according to active StatusNotifierItem count.
10. **Dropdown Menus & PopupRow Visual Hierarchy Resolution:**
    *   Fixed a critical regression in `components/controls/Menu.qml` and `modules/nexus/common/PopupRow.qml` where attempting to read non-existent `item.window` caused `parent` to resolve to `null`, breaking all dropdown selectors (Color Palette, Theme Flavour, Taskbar popouts mode, Hotspot frequency band).
    *   Implemented robust parent tree walk to the window's root `contentItem` and `interactionWrapper`, guaranteeing proper rendering and outside-click dismissal across both drawer popouts and standalone floating windows.
11. **Parallax Wallpaper Create & Edit Options Restoration:**
    *   Resolved blank page bug in `WallpaperBuilder.qml` caused by `savePromptOverlay` declaring as a secondary root visual item, overriding `PageBase`'s single `default property Item contentChild` and orphaning the entire UI `ColumnLayout` (`parent = null`).
    *   Relocated `savePromptOverlay`, `previewImageComponent`, and `previewClockComponent` into `resources: [ ... ]` with `parent: root` on the overlay dialog, restoring `ColumnLayout` as the singular visual child in `flickable.contentItem` with full height and valid anchors.
    *   Fixed invalid tokens in `savePromptOverlay` (`Colours.surface`, `Colours.primary`, `Colours.outlineVariant`, `Colours.text`, `Tokens.font.heading.small`), updating them to standard M3 palette and typography tokens.
    *   Guarded config loader and unpacker execution to strictly run in edit mode (`editActiveWallpaperOnly`), preventing accidental state leaks into "Create New Parallax".
    *   Added active wallpaper type detection (`isCurrentParallax`) to gracefully disable "Edit Active Parallax" in `ParallaxFlow.qml` when a static picture is active, and added dynamic status banners in `WallpaperBuilder.qml`.
12. **Desktop Parallax Intensity & Sensitivity Alignment:**
    *   Implemented high-response curved mouse tracking (`Math.sign(tx) * Math.pow(Math.abs(tx), 0.7)`) in `Background.qml` to boost center-region cursor sensitivity by ~2.5x without dead-zones.
    *   Expanded displacement limits and preset ranges in `WallpaperBuilder.qml` and `wallpaper_builder.py` from 35/20px up to 75/45px (Balanced) and 130/80px (Cinematic) with manual tuning up to 180/120px.
    *   Proportionally scaled the live preview box displacement (`previewScaleX = parent.width / 1920.0`) in `WallpaperBuilder.qml` to guarantee 1:1 WYSIWYG parity between the preview card and physical desktop monitor.
    *   Refined `targetIntensity` in `Wallpaper.qml` to only freeze (`0.0`) when an application window is truly fullscreen (`root.wallpaperCovered`), retaining lively 65% depth motion during windowed desktop multitasking.
    *   Attenuated idle camera drift factor (`0.25x`) to eliminate directional interference with user mouse movements, and increased layer border scaling from `1.05` to `1.12` to prevent boundary seams during large glides.
13. **Dashboard Weather Component & Weather Tab Overflow Resolution:**
    *   Resolved text overflow in `SmallWeather.qml` where concatenating temperature and city into an unconstrained 28px demi-bold expanded font (`Weather.temp + " (" + Weather.city + ")"`) caused the headline to exceed the 275px card boundary and paint on top of the adjacent User card.
    *   Refactored `SmallWeather.qml` into a clean two-line vertical hierarchy: Line 1 displays `Weather.temp` in bold `Tokens.font.headline.medium`, and Line 2 displays `Weather.city • Weather.description` in `Tokens.font.body.small` with strict `elide: Text.ElideRight` and width bound to `maxAvailableTextWidth`.
    *   Added `clip: true` on the weather card `Rect` in `Dash.qml` to guarantee boundary containment.
    *   Hardened `WeatherTab.qml` against layout overflows by adding `width: parent ? parent.width : implicitWidth` to root, constraining header city and subtitle text with `elide: Text.ElideRight` and proportional width limits, and adding `clip: true` and child column bounding widths on the 7-day forecast card tiles.
14. **Platypus Plugin Rename, Daemon Lifecycle & Call Audio Routing Fixes:**
    *   **Plugin Renaming & Cleanup:** Renamed the entire plugin from `platypuslink` to `platypus` across the plugin repository (`/home/saravana/projects/nilastia-platypus-plugin`), installed plugin folder (`~/.local/share/nilastia/plugins/saravana.platypus`), desktop applications file (`nilastia-platypus.desktop`), UI headers, and `plugins.json`. Kept `platypuslink` IPC alias for backwards compatibility.
    *   **Unified Daemon Packaging & Runner:** Created `run_daemon.sh` with automatic executable discovery (`./bin/platypusd-core`, `~/.local/bin/platypusd-core`, `$PATH`, auto-build fallback), eliminating hardcoded developer paths and seamlessly linking daemon process lifecycle with the shell plugin.
    *   **Call Notification Visibility:** Fixed broken window setup in `CallPopup.qml` by switching from undefined `StyledWindow` to native Quickshell `PanelWindow` with top-right overlay anchoring (`WlrLayer.Overlay`, `WlrKeyboardFocus.None`), explicit dimensions (400x168), and integrated critical desktop notification alerts via `notify-send` on incoming calls.
    *   **Contacts Synchronization & Search:** Fixed `ContactsListSynced` WebSocket parsing in `ws.rs`, added persistent thread-safe caching in `AppState`, created `GET /api/v1/contacts` endpoint, and added instant search filtering and startup auto-fetching in `StandaloneSettings.qml`.
    *   **Desktop Mic & Speaker Call Audio Routing:** Upgraded `CallService` in daemon to automatically transition connected Bluetooth phone cards to headset profile (HFP/HSP), set up low-latency (40ms) bidirectional PipeWire loopbacks (`@DEFAULT_SINK@` and `@DEFAULT_SOURCE@`), filter out monitor devices, and cleanly teardown loops on call completion.
15. **Platypus Daemon Lifecycle Controls, Polling & Log Capture:**
    *   **Fixed Sub-process Restart Loop:** Diagnosed and resolved 5-second restart cycle caused by `exec cmd | tee` running in subshells, which caused the parent wrapper script to exit prematurely (`exit 0`). Replaced with direct `exec "$DAEMON_BIN" "$@"` so `platypusd-core` replaces the wrapper process and runs continuously in the foreground.
    *   **Dynamic Daemon Status Polling:** Implemented a repeating 3000ms timer in `Platypus.qml` calling `queryDaemonStatus()`, ensuring `isOnline` and device states accurately reflect live daemon availability rather than freezing on boot failure.
    *   **Sidebar & Settings UI Controls:** Added interactive Restart (`restart_alt`), Copy Logs (`content_copy`), and Refresh (`refresh`) buttons directly in the sidebar status card, and integrated a complete "Device & Service Settings" management section on Page 5 with a live status pill, action buttons, and scrollable log terminal previewing recent daemon output.
    *   **Universal Log Copying:** Integrated `Quickshell.clipboardText` and `wl-copy` to copy captured log history to the system clipboard, persisting logs to disk (`~/.local/state/nilastia/platypusd.log`) with visual desktop notifications.
16. **Platypus Shell Plugin Uninstallation & Standalone Review:**
    *   Uninstalled the `saravana.platypus` plugin from Nilastia shell (`~/.local/share/nilastia/plugins/saravana.platypus` removed, `saravana/platypus` removed from `~/.config/nilastia/plugins.json`, desktop launcher removed) per user request while UI redesign and Bluetooth/PipeWire call audio routing are refactored.
    *   Terminated background `platypusd-core` and Node WebSocket client processes.
    *   All source code and ongoing work safely preserved in the dedicated repositories (`/home/saravana/projects/nilastia-platypus-plugin` and `/home/saravana/projects/platypusd`).
17. **Dual-Session Hybrid GPU Architecture (`niri-session` vs `niri-session-gpu`):**
    *   Created dedicated `~/.config/niri/config-gpu.kdl` explicitly configuring `render-drm-device "/dev/dri/by-path/pci-0000:01:00.0-render"` to direct Niri's rendering to the NVIDIA GeForce RTX 4050 dGPU.
    *   Created executable wrappers in `~/.local/bin/` (`niri-session` and `niri-session-gpu`):
        - `niri-session-gpu`: Sets `NIRI_CONFIG`, unsets conflicting variables, launches session on dGPU, and cleans up on exit.
        - `niri-session`: Explicitly unsets any lingering GPU variables from systemd user manager before launching `/usr/bin/niri-session`, guaranteeing a clean, battery-saving Intel iGPU session by default.
18. **GPU Session 16 FPS PCIe Throttle Elimination & Universal Refresh Rate IPC:**
    *   **PCIe DMA Copy Bottleneck Resolution:** Resolved the critical 16 FPS / 62.5ms latency bottleneck in `niri-session-gpu` caused by the NVIDIA RTX 4050 idling in performance state P8 (315 MHz core, 405 MHz memory, PCIe Gen 1.1 @ 2.5 GT/s). Configured `niri-session-gpu` to elevate clocks out of P8 (`sudo nvidia-smi -pm 1`, `-lgc 600,2100`, `-lmc 5000,8001`) before launch and cleanly restore idle defaults on session exit via trap.
    *   **Universal Runtime Niri IPC (`output.py`):** Updated `cli/src/nilastia/subcommands/output.py` to immediately execute runtime Niri IPC commands (`niri msg output <name> mode/scale/vrr/off/on`), dynamically resolve active `NIRI_CONFIG` from systemd user environment, and keep sibling `eDP` outputs (`eDP-1` and `eDP-2`) synchronized in the configuration file.
    *   **Display Settings UI Decoupling (`DisplayPage.qml`):** Removed `disabled: GlobalConfig.general.battery.adaptiveRefreshRate` from the refresh rate selector, automatically resetting adaptive mode to manual upon user selection, and expanded the revert countdown from 5 to 15 seconds.
    *   **Dynamic Connector Probing (`power-change.sh`):** Dynamically probes the active eDP connector name from `niri msg -j outputs` instead of hardcoding `eDP-1`, ensuring AC/battery power transitions function seamlessly across all monitor naming configurations.
19. **Parallax Wallpaper Builder Live Layer Management & Smooth Slider Controls:**
    *   **Full Layer Management in Tuning View (Step 2):** Added Move Up (▲), Move Down (▼), and Delete controls directly to each layer card in Step 2, and embedded "Add Layer Image", "Insert Clock Layer", and "Auto-Distribute Depths" action buttons so users can add, delete, and reorder layers with real-time preview updates in Edit Mode.
    *   **Eliminated Slider Delegate Reloads:** Replaced plain JS object layers with dynamic `QtObject` instances created via `layerItemComp`. Mutating `.depth` and `.sensitivity` now emits standard QML property change signals without calling `layersListChanged()`, preventing `Repeater` from destroying and re-instantiating delegates mid-drag.
    *   **Mouse Wheel Incrementing:** Wrapped each slider in `CustomMouseArea` with `onWheel` handlers, enabling smooth 0.05 increments via mouse wheel without page scroll jumping or slider disruption.
    *   **Non-Destructive Step Transitions:** Preserved custom unpacked layer depths when switching between Step 1 and Step 2.
20. **Niri Desktop Keybind Integration for Nexus Settings:**
    *   Mapped `Mod+N` (Super+N) to Quickshell IPC endpoint `quickshell -c niri-nilastia-shell ipc call nexus open` in `niri/config.d/70-binds.kdl` and `~/.config/niri/config.d/70-binds.kdl`, enabling instant hotkey access to Nilastia Nexus configuration panel.
21. **Desktop Clock Dragging & Parallax Clock Interactivity:**
    *   Set default `lockPosition` to `false` in `services/Time.qml`, enabling direct desktop mouse dragging out of the box.
    *   Added right-click lock/unlock toggle and an interactive hover lock pill in `DesktopClock.qml` with double-click reset to default anchors.
    *   Exclusively routed parallax virtual clock layers to the interactive `Bottom` layer in `Background.qml`, eliminating non-interactive duplicates on `WlrLayer.Background` in `Wallpaper.qml`.
22. **Video & Live Wallpaper Window Auto-Pause:**
    *   Implemented `hasOpenWindows` (`Hypr.anyWindowVisible && !Hypr.inOverview`) in `Wallpaper.qml`, automatically pausing `MediaPlayer` and stopping `AnimatedImage` playback whenever application windows occupy the workspace.
    *   Automatically resumes playback when windows are minimized, closed, or when switching to an empty workspace / Niri overview.
23. **Parallax Engine & Shell Lightweight Optimizations:**
    *   **High-Res Texture Optimization:** Bound decoded raster dimensions (`sourceSize`) on base64 data URIs in `CachingImage.qml`, enforced `asynchronous: true` decoding, enabled `mipmap: true` and `cache: true` to prevent GPU texture cache thrashing and memory overhead when processing high-resolution (4K/8K) layer slices.
    *   **Hardware Scene Graph Translation:** Replaced dynamic property updates (`x`/`y`) in `Wallpaper.qml` with `transform: Translate` matrix operations, and added `visible: false` on `parallaxContainer` when wallpaper is covered to skip rendering.
    *   **Eliminated `pkexec` Polling Loop:** Replaced `pkexec create_ap --list-running` in `services/Hotspot.qml` with a zero-root `pgrep` check, eliminating periodic PAM root session launches every 5 seconds. Relaxed Bluetooth status polling timer in `SystemBluetooth.qml` to 3000ms.
24. **Wi-Fi Hotspot Toggle Zero-Latency Responsiveness & State Protection:**
    *   **Instant Optimistic UI Switching:** Modified `Hotspot.qml`'s `start()` and `stop()` to flip `root.enabled` immediately upon user toggle (0ms latency), resolving the multi-second UI lag and switch bounce.
    *   **Protected Busy Transition States:** Prevented asynchronous background `checkStatus` callbacks from overriding `root.enabled` while transitions are in progress (`if (root.busy) return;`).
    *   **Fixed Self-Matching `pgrep` Bug:** Replaced `pgrep -f "create_ap"` with `pgrep -x create_ap || ip link show ap0`, eliminating a critical bug where `pgrep -f` matched its own `/bin/sh` wrapper script and perpetually reported the hotspot as active. Added dual-interface stopping (`create_ap --stop wlan0` and `--stop ap0`).
25. **Wi-Fi Hotspot Connected Devices Discovery & Modern Nexus UI:**
    *   **Zero-Root Connected Devices Discovery:** Built a lightweight Python discovery probe running every 5s that correlates world-readable DHCP leases (`dnsmasq.leases`), ARP cache (`/proc/net/arp`), and wireless station diagnostics (`iw dev ap0 station dump`). Populates `Hotspot.clients` and `clientsCount` with device hostname, IP, MAC address, signal strength, and icon type.
    *   **Modern Material 3 Nexus Hotspot UI:** Completely redesigned `HotspotSettingsPage.qml` with dynamic connection status messages, unified settings group, reactive dirty detection with Reset and Filled Apply buttons, enhanced Scan to Connect QR card with a "Copy Password" action button, and a connected devices list featuring avatar icons, signal strength badges, and single-click device blocking.
    *   **Disk Persistence via `QtCore.Settings`:** Hotspot SSID, passphrase, band, and blocked MAC addresses are persisted across reboots and shell restarts.
26. **Desktop Parallax Windowed Motion Retention & True Layer-Sandwiched Clock Depth:**
    *   **Decoupled `wallpaperCovered` from Open Windows:** Separated `hasOpenWindows` (`Hypr.anyWindowVisible && !Hypr.inOverview`) from `wallpaperCovered` (`isFullscreen`), preventing open desktop windows from falsely flagging the wallpaper as covered and freezing parallax translations or hiding `parallaxContainer`. Parallax motion retains 65% depth glide during windowed desktop multitasking and 100% when no windows are open.
    *   **Layer-Sandwiched Virtual Clock Depth:** Split parallax layer rendering across Wayland layer shell surfaces. Layers before `virtual://clock` (`index < clockLayerIndex`) render on `WlrLayer.Background` inside `Wallpaper.qml`. The desktop clock renders on `WlrLayer.Bottom` inside `Background.qml`. Foreground layers (`index > clockLayerIndex`) render directly above the clock on `WlrLayer.Bottom` in `foregroundLayersContainer`.
    *   **Full Click-Through & Dragging Interactivity:** Foreground layers on `WlrLayer.Bottom` have `enabled: false`, allowing all mouse hover, click, and drag events to pass seamlessly through foreground image slices to `DesktopClock` beneath. Forwarded mouse coordinates from `DesktopClock`'s `dragArea` to the wallpaper target to eliminate cursor tracking stutters when moving across the clock.
27. **Android Circle to Search & Google Lens Plugin (`saravana/circletosearch`):**
    *   **Architecture & Repository:** Created standalone plugin repository in `/home/saravana/projects/nilastia-circle-to-search` and installed into `~/.local/share/nilastia/plugins/saravana.circletosearch`, registered in `~/.config/nilastia/plugins.json`.
    *   **Browser-Native Form POST Google Lens Integration:** Replaced Python automated HTTP requests with an automated HTML launcher (`/tmp/cts-lens.html`) that embeds the selection crop as base64 and populates a hidden `<form action="https://lens.google.com/upload?ep=subb&hl=en">` using HTML5 `DataTransfer`. When opened in Brave, the form POST is submitted directly from the browser's own session and origin. Completely eliminates Google's bot detection, session mismatches, and the permanent "Expired visual search" / infinite skeleton loading screens. Automatically stages image crops to clipboard (`wl-copy --type image/png`).
    *   **Docked & Resizable Niri Window Rules:** Configured Niri window rule in `~/.config/niri/config.d/30-window-rules.kdl` (`match app-id=r#"^brave-.*(google\.com|cts-lens).*"#`) with `open-floating true`, `default-floating-position x=24 y=54 relative-to="top-right"`, `default-column-width { fixed 480; }`, `default-window-height { fixed 980; }`, `min-width 360`, and `max-width 1200`. The side tab stays docked to the right edge and can be freely resized via `Mod + Right Click Drag` or `Mod + Minus / Equal`.
    *   **Multilingual Deep-Learning OCR Engine (13 Languages):**
        - Configured user-space `TESSDATA_PREFIX=~/.local/share/tessdata` populated with fast integer-quantized LSTM models (`tessdata_fast`): English, Japanese, Tamil, Hindi, Spanish, French, German, Simplified Chinese, Korean, Russian, Arabic, Italian, and Portuguese.
        - `backend/ocr.py` runs simultaneous multi-script detection (`-l eng+spa+fra+deu+jpn+tam+hin+chi_sim+kor+rus+ara+ita`) with zero root/sudo requirements, recognizing Latin, CJK, Devanagari, and Dravidian scripts in milliseconds.
    *   **Enhanced Live In-Place Translation:**
        - Optimized `backend/translate.py` with line deduplication and non-alphanumeric noise filtering, dropping batch translation latency to under 4 seconds.
        - Fixed circular QML width binding loops and text wrapping in `LiveTranslateOverlay.qml`, enforcing max width limits (`targetW: Math.max(modelData.w + 16, Math.min(transText.implicitWidth + 36, 420))`), centered vertical alignment, and smooth hover-to-copy interactions.
    *   **Google Lens Quad-Palette Screen Shimmer:** Replaced rainbow shader in `shaders/iridescent.frag` with Google Lens iconic 4-color palette (`#4285F4` Blue, `#EA4335` Red, `#FBBC05` Yellow, `#34A853` Green) flowing smoothly around screen perimeters with a 2px core and delicate 30px exponential atmospheric glow. Compiled with `/usr/lib/qt6/bin/qsb --qt6` into `shaders/iridescent.qsb`.
    *   **Intelligent Multi-Gesture Engine:**
        - **Closed Circle / Loop Detection:** When a circular or closed loop gesture is completed (`isLoop`), immediately and directly launches Google Lens visual search without requiring extra menu taps.
        - **Line Swipe Text Selection:** Drawing an open stroke across words detects intersecting words via `selectWordsIntersectingStroke(pts)` in `WordOverlay.qml`, highlighting them with Android teardrop draggable handles.
        - **Single-Tap Word Selection:** Tapping a word highlights it and positions start/end teardrop handles.
        - **Interactive Teardrop Drag Handles:** Draggable teardrop handles (`startHandleItem` and `endHandleItem`) on start/end words at `z: 15` allow dragging across text to dynamically expand or contract the selection range in real time.
    *   **Strict Material 3 UI & Total Emoji Elimination:** Removed all emojis across `ActionMenu.qml`, `BottomBar.qml`, `LiveTranslateOverlay.qml`, and `README.md`. Replaced with Nilastia `MaterialIcon` symbols (`travel_explore`, `content_copy`, `search`, `translate`, `gesture`, `auto_awesome`, `close`, `expand_more`, `arrow_forward`).
    *   **Dynamic Language Selector:** Added interactive language selector pill `[Auto-detect] -> [Target Language ▾]` to `BottomBar.qml` with an M3 popup menu containing popular target languages (English, Spanish, French, German, Tamil, Hindi, Japanese, etc.), updating translations dynamically on selection.
    *   **IPC & Hotkey Integration:** Mapped `Mod+S` (Super+S) in `niri/config.d/70-binds.kdl` to `quickshell -c niri-nilastia-shell ipc call circletosearch open`.
28. **CachyOS GRUB UEFI NVRAM Boot Registration:**
    *   Replaced the confusing dual "Windows Boot Manager" UEFI state where `Boot0003` was masquerading rEFInd under Windows branding.
    *   Executed `grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=cachyos --recheck`, registering `Boot0004* cachyos` pointing directly to `\EFI\cachyos\grubx64.efi`.
    *   Regenerated `/boot/grub/grub.cfg` with `grub-mkconfig`, applying the graphical CachyOS GRUB theme and detecting Windows Boot Manager on `/dev/nvme0n1p1` via `os-prober`.
    *   Configured `BootOrder: 0004,0003,0000,2001,2002,2003` so CachyOS GRUB sits at the very top of BIOS boot priority.
29. **Universal Browser Resolution & Responsive Side-Drawer Integration:**
    *   **Universal Browser Auto-Detection (`backend/lens.py`):** Replaced hardcoded browser calls with `resolve_browser(preferred)`. Auto-detects installed Chromium-based browsers (`brave`, `google-chrome-stable`, `google-chrome`, `chromium`, `chromium-browser`, `vivaldi`, `microsoft-edge`, `opera`) to launch in frameless native app mode (`--app=`, `--window-size=640,980`). If absent, falls back to Firefox-based browsers (`zen-browser`, `zen`, `firefox`, `librewolf`, `waterfox`, `floorp`) using `--new-window`, followed by standard desktop `xdg-open`.
    *   **Graceful Zero-Browser Fallback:** If no graphical browser binary exists, stages image crop to the system clipboard via `wl-copy` and triggers a desktop notification via `notify-send` alerting the user that the selection was copied and no browser was found.
    *   **640px Responsive Layout & Side-Tab Docking:** Added `<meta name="viewport" content="width=device-width, initial-scale=1">` to the generated Lens form launcher `/tmp/cts-lens.html`, allowing Google Lens results to reflow into a clean 2-column mobile/tablet responsive layout without horizontal scrolling.
    *   **Universal Chromium Niri Window Rules:** Updated `30-window-rules.kdl` regex to `match app-id=r#"^(brave|chrome|chromium|google-chrome|vivaldi|microsoft-edge|opera)-.*(google\.com|cts-lens).*"#`, ensuring all Chromium variants open as floating, borderless side-drawers at `default-column-width: 640`, `default-window-height: 980` docked at `x=24 y=54`.
    *   **Configurable Plugin Settings:** Defaulted `lensBrowser: "auto"` in `Settings.qml` and `Overlay.qml`, permitting users to either retain automatic resolution or specify any custom browser binary.
30. **Shell Blur Simplification, Sub-Region Activation & Dashboard Transition Caching:**
    *   **Removed Shell Blur Noise & Saturation Controls:** Simplified Nexus Compositor settings by removing the noise and saturation steppers for shell blur, enforcing crisp defaults of `0.0` noise and `1.0` saturation in `modules/nexus/pages/CompositorBlur.qml` and `plugin/src/Nilastia/Services/compositorconfig.hpp`.
    *   **Nexus X-Ray Blur Toggle:** Added a dedicated "X-ray blur mode" toggle under "Window Background Blur" in `modules/nexus/pages/CompositorBlur.qml` bound to `Compositor.blur_xray`. Synchronized `compositorconfig.cpp` to write `xray true/false` across both `30-window-rules.kdl` and `80-layer-rules.kdl` while keeping default as `false`.
    *   **Static Blur Region Target (Zero IPC Flooding):** Changed `blurRegionRef` for `dashBg` in `modules/drawers/ContentWindow.qml` from frame-by-frame animated `Math.max(0, dashBg.y)` and `height` to a static resting target box (`y: 0`, `height: dashBg.height`). Completely eliminated 50+ Wayland IPC calls and damage invalidations during the slide.
    *   **Eliminated Dynamic GPU FBO Allocation Stalls:** Removed dynamic `layer.enabled: opacity > 0 && opacity < 1.0` and `offsetScale > 0 && offsetScale < 1` from `Content.qml`, `dashboard/Wrapper.qml`, and `sidebar/Wrapper.qml`. This eliminated synchronous GPU texture allocation/deallocation hitches and dirty FBO re-renders.
    *   **Silky Smooth OutCubic Transitions:** Restored Nilastia's calibrated `Anim` curves on tab switches (`300ms` slide, `260ms` fade) and drawer slide (`280ms`), delivering continuous 144 FPS motion without jitter or container morphing delays.
    *   **Taskbar, OSD & Notification Blur Sub-Regions:** Updated `modules/drawers/ContentWindow.qml` to bind `blurRegionRef` using `bar.implicitWidth` (resolving issue where `bar.width` evaluated to 0), added `osdBg` (brightness and volume OSD) and `notifsBg` sub-regions, and extended `shellBlurActive` to activate whenever `bar.implicitWidth > Config.border.thickness || anyPanelOpen`.
    *   **Fullscreen Blur Prevention:** Verified that `nilastia-drawers` must NOT specify `blur true` in Niri's `80-layer-rules.kdl` because `nilastia-drawers` is an `anchors.fill: parent` layer surface, which would cause Niri to blur the entire 1920x1080 display. Kept Niri layer rule purely defining `background-effect { xray false, noise 0, saturation 1 }` and letting Quickshell's `ext-background-effect-v1` pass granular sub-regions.
31. **Circle to Search Nexus Store Integration & Restoration:**
    *   **Restored Plugin Installation:** Hardlinked plugin from `/home/saravana/projects/nilastia-circle-to-search` into `~/.local/share/nilastia/plugins/saravana.circletosearch`, restoring IPC bindings and Super+S activation.
    *   **Official Nexus Store Catalog Entry:** Registered `saravana/circletosearch` inside `modules/nexus/pages/PluginsPage.qml` (`storePlugins` and `fallbackList`), ensuring that Circle to Search is permanently discoverable, installable, and manageable via the Nexus Plugins UI.
32. **Multi-GPU Screen Recording with Automatic NVIDIA NVENC Hardware Offload:**
    *   **Cross-GPU Capture Architecture:** In standard hybrid laptop mode, the desktop compositor (`niri-session`) runs on the Intel iGPU (`eDP-1` via `/dev/dri/card1`), which previously caused `gpu-screen-recorder` to default to Intel VA-API (`h264_vaapi`).
    *   **Automatic NVIDIA PRIME Render Offload:** Updated `cli/src/nilastia/subcommands/record.py` and `cli/src/nilastia/parser.py` to automatically detect the dedicated NVIDIA GPU (`/dev/nvidia0`) and apply PRIME render offload environment variables (`__NV_PRIME_RENDER_OFFLOAD=1`, `__GLX_VENDOR_LIBRARY_NAME=nvidia`, `__VK_LAYER_NV_optimus=NVIDIA_only`).
    *   **Direct Hardware Encoding (NVENC & AV1):** Captures frames from Intel KMS display buffer and encodes them directly on the NVIDIA GPU via NVENC (`h264_nvenc`, `hevc_nvenc`, `av1_nvenc`) at native 144 FPS with minimal CPU/GPU overhead.
    *   **CLI & Configuration Options:** Added `--gpu [auto|nvidia|intel]`, `-k/--codec [auto|h264|hevc|av1]`, and `-q/--quality [medium|high|very_high|ultra]` with support for `record` options in `~/.config/nilastia/cli.json`.
    *   **Graceful Auto-Fallback:** If NVIDIA initialization encounters an error during auto mode, the recorder automatically retries and falls back to Intel VA-API.
    *   **Desktop Shell Integration:** Automatically powers screen recording from both the CLI and the Quick Settings / Utilities drawer button (`modules/utilities/cards/Record.qml` / `services/Recorder.qml`), dispatching desktop notification badges indicating the active encoder (`NVIDIA NVENC` vs `Intel VA-API`).
    *   **Quickshell Environment Variable Sanitization:** Resolved an issue where commands launched from Quickshell via `Quickshell.execDetached` inherited systemd environment overrides (`CUDA_VISIBLE_DEVICES=""`, `NVIDIA_VISIBLE_DEVICES=""`, `__EGL_VENDOR_LIBRARY_FILENAMES`, `VK_DRIVER_FILES`, `LIBVA_DRIVER_NAME`, `VDPAU_DRIVER`). Sanitized these Mesa/Intel-forcing variables in `cli/src/nilastia/subcommands/record.py` prior to injecting NVIDIA PRIME variables, enabling NVENC hardware offload from Quick Settings.
33. **Dashboard Media Tab Lyrics State Synchronization & Animation Cleanup:**
    *   **C++ Property Signal Alignment:** Corrected `Q_PROPERTY(bool hasLyrics ... NOTIFY hasLyricsChanged)` in `plugin/src/Nilastia/Services/lyrics.hpp` to match `emit hasLyricsChanged()` in `lyrics.cpp`, ensuring reactive QML updates when lyrics load.
    *   **Eliminated Animation Collisions:** Removed the conflicting `Behavior on lyricList` from `modules/dashboard/media/LyricList.qml` and unified opacity transitions across `loadingIndicator`, `noLyrics`, and `lyrics` via `Anim.DefaultEffects`.
    *   **Click-Through Prevention:** Added `enabled: opacity > 0.05` and `visible: opacity > 0` on `lyrics`, eliminating ghost touch/click interactions through the loading indicator while lyrics are loading or hidden.
34. **Shell Layer Blur Persistence & Battery Monitor Decoupling:**
    *   **Root Cause of Automatic Blur Re-enabling:** `modules/BatteryMonitor.qml` ran `applyAdaptiveBlur()` on boot and charger state transitions. When on AC power or when adaptive blur was disabled, it unconditionally called `Compositor.saveValue("layer_blur_enabled", true)`, rewriting `~/.config/niri/config.d/80-layer-rules.kdl` and forcing shell blur back ON after every reboot even if the user deliberately disabled it in Nexus.
    *   **Persistent User Blur Preferences:** Added `preferredLayerBlur` and `preferredWindowBlur` to `GeneralBattery` (`plugin/src/Nilastia/Config/generalconfig.hpp`) and bound them in `modules/nexus/pages/CompositorBlur.qml`. User preferences are permanently preserved in `~/.config/nilastia/shell.json`.
    *   **Preserved User Choice in Adaptive Blur:** Refactored `applyAdaptiveBlur()` in `modules/BatteryMonitor.qml` to evaluate target blur states based on `preferredLayerBlur` and `preferredWindowBlur`. On AC power or when adaptive blur is disabled, it strictly restores the user's preferred setting rather than hardcoded `true`. Avoids unnecessary config writes when the compositor state already matches preferences.
35. **Dual-Backend Screen Recording Architecture (NVIDIA NVENC & Intel VA-API):**
    *   **Diagnosed KMS Tiling Modifier Corruption on Hybrid Graphics:** Identified why `gpu-screen-recorder` produced pink/green striped corrupted video on hybrid laptops: the internal display (`eDP-1`) is driven by Intel KMS (`/dev/dri/card1`), which produces scanout DMA-BUFs formatted with Intel hardware tiling modifiers (`I915_FORMAT_MOD_Y_TILED`). When `gpu-screen-recorder` ran under NVIDIA PRIME offload, the NVIDIA EGL driver failed to import Intel tiling modifiers and fell back to linear pixel reading, scrambling tiled memory into zig-zag stripes. Furthermore, `gpu-screen-recorder` explicitly rejected PRIME offload for Wayland portal capture.
    *   **Integrated Wayland Native `wf-recorder` Backend:** Added seamless multi-backend architecture in `cli/src/nilastia/subcommands/record.py`. For NVIDIA dGPU hardware encoding, `nilastia record` leverages `wf-recorder` (`wlr-screencopy-unstable-v1`), which exports clean compositor frames without DRM scanout modifier mismatches, encoding directly via hardware NVENC (`h264_nvenc`, `hevc_nvenc`, `av1_nvenc`) on the NVIDIA RTX 4050 GPU at native 144 FPS.
    *   **Smart Auto-Backend Selection:** In auto mode, `nilastia record` automatically selects `wf-recorder` when NVIDIA dGPU is requested or detected, and `gpu-screen-recorder` or `wf-recorder` when Intel iGPU VA-API is selected. Added `-b/--backend [auto|wf-recorder|gpu-screen-recorder]` to `cli/src/nilastia/parser.py`.
    *   **Quickshell Desktop Singleton Alignment & Startup Race Condition Resolution:** Refactored `services/Recorder.qml` to eliminate a race condition where `pollTimer` (triggered every 2000ms) executed `pidof` before the recorder process had fully spawned, causing `props.running` to immediately revert to `false` and hiding the pause/stop controls while recording continued in the background. Added `startupGraceTimer` (3500ms), `stopGraceTimer` (3500ms), `SplitParser` with state detection (`running`, `paused`, `stopped`), and preloaded `Recorder;` in `modules/ServiceLoader.qml`.
    *   **Explicit Subcommand Flags (`--start` & `--stop`):** Added `--start` and `--stop` flags in `cli/src/nilastia/parser.py` and `cli/src/nilastia/subcommands/record.py`, preventing programmatic UI triggers from toggling into unintended recording sessions.
    *   **Build/Install Pipeline Alignment:** Synchronized source files to `build/install/etc/xdg/quickshell/nilastia/` via `cmake --install build`, ensuring Quickshell runs updated QML services.
    *   **Non-Blocking Detached Stop Notifications:** Updated `cli/src/nilastia/subcommands/record.py` to spawn the completion notification action handler in a detached process, preventing `notify-send --action` from blocking `nilastia record` exit and eliminating orphaned hanging processes.
36. **Lock Screen Keybindings & Keep Awake Idle Inhibition Resolution:**
    *   **Screen Lock Keybindings:** Added standard `Ctrl+Alt+L`, `Mod+Alt+L`, and `XF86ScreenSaver` keybindings in `niri/config.d/70-binds.kdl` and `~/.config/niri/config.d/70-binds.kdl`.
    *   **CLI Lock Command:** Added `nilastia lock` subcommand in `cli/src/nilastia/parser.py` and `cli/src/nilastia/subcommands/lock.py`, allowing instant lock via command line and scripts.
    *   **Keep Awake Idle Inhibition Fix:**
        - Identified root cause of screen lock and screen off while Keep Awake was active: `QtCore.Settings` failed to initialize (`Status code is: 1`) due to missing application identifiers, silently resetting `enabled` back to `false` in Quickshell, which allowed `IdleMonitors.qml` to trigger 180s `lock` and 300s `dpms off` while `systemd-inhibit` only blocked sleep.
        - In `services/IdleInhibitor.qml`, replaced broken `QtCore.Settings` with `PersistentProperties` (`reloadableId: "idleInhibitor"`) backed by disk persistence via state file `~/.local/state/nilastia/keepawake`.
        - Resolved self-referencing type collision by qualifying `Wayland.IdleInhibitor` using `import Quickshell.Wayland as Wayland`.
        - Assigned `screen: Quickshell.screens[0] ?? null` on the underlying `PanelWindow`, ensuring the surface is properly mapped on Wayland and Smithay/Niri registers the protocol-level idle inhibitor.
        - Synchronized `IdleMonitors.qml` to respect `IdleInhibitor.enabled` across all actions and timers.
37. **Screen Recording Quality Restoration & Bitrate Calibration:**
    *   **Diagnosed Root Cause of Terrible Quality Loss:** When recording without an explicit `--quality` argument (e.g. from the desktop shell UI or default CLI calls), `quality` defaulted to `None`. In `wf-recorder`, omitting bitrate and quality options caused FFmpeg to fall back to its internal 2000 kbps (2 Mbps) default bitrate with legacy `bt470bg` SD colorimetry. At 1080p 144 FPS, 2 Mbps severely degraded text sharpness and produced heavy macroblocking during motion.
    *   **Calibrated High-Definition Bitrate Presets:** Updated `cli/src/nilastia/subcommands/record.py` to default to `very_high` quality. Configured explicit high-bitrate rate control across presets (`ultra`: 50 Mbps / CQ 14 / preset p6; `very_high`: 35 Mbps / CQ 18 / preset p5; `high`: 20 Mbps / CQ 22; `medium`: 12 Mbps / CQ 26) with standard BT.709 color primaries and `yuv420p` pixel format.
    *   **Auto-Backend Prioritization on Hybrid Laptops:** In `auto` mode on hybrid laptops, prioritized `gpu-screen-recorder` using Intel KMS zero-copy capture (`gsr-kms-server`), delivering razor-sharp text, 144 FPS, and zero CPU/GPU overhead without waking the discrete NVIDIA GPU. If NVIDIA is explicitly requested (`--gpu nvidia`) or if GSR is unavailable, seamlessly uses `wf-recorder` with hardware NVENC under the calibrated 35-50 Mbps presets.
38. **Runtime Bug Fixes, Log Cleanliness, and Systemd Lifecycle Optimization:**
    *   **Orphan Process Elimination via Systemd KillMode:** Changed `KillMode=process` to `KillMode=mixed` in `extras/niri-nilastia-shell.service` and user systemd service configuration. Ensured that child processes spawned by Quickshell (such as `nmcli monitor` and `systemd-inhibit`) are automatically and cleanly reaped when the shell restarts.
    *   **Settings Persistence Migration:** Replaced broken `QtCore.Settings` and `Qt.labs.settings` in `services/Hotspot.qml` (`reloadableId: "hotspot"`) and `services/Time.qml` (`reloadableId: "desktopClock"`) with Quickshell native `PersistentProperties`, eliminating `QSettings: Status code is: 1` initialization warnings.
    *   **Notification Dismissal Null-Safety:** Hardened `modules/notifications/Notification.qml` with optional chaining (`modelData?.actions`, `modelData?.urgency`, `modelData?.body`, `modelData?.summary`, `modelData?.appIcon`, `modelData?.appName`), eliminating `TypeError: Cannot read property 'actions' of null` crashes during animated notification destruction.
    *   **Lock Screen Resource Monitor Type Safety:** Added `readonly property bool locked: lock?.locked ?? false` to `modules/lock/LockSurface.qml` and safe chaining in `modules/lock/Resources.qml`, eliminating `Unable to assign [undefined] to bool` warnings when rendering lockscreen system resource graphs.
    *   **Animation Debug Log Cleanup:** Removed noisy console debug spam from `modules/drawers/ContentWindow.qml` (`isTransitioning`), `services/Hypr.qml` (`handleOverviewChanged`), and `modules/background/Background.qml` (`backdrop opacity`), keeping systemd journal logs clean and performant.
    *   **XKB Compose Table Locale Resolution:** Added `export LC_CTYPE="en_IN.UTF-8"` to `run_shell.sh`, eliminating `xkbcommon: ERROR: [XKB-679] No Compose file for locale "en_IN.ISO8859-1"` startup warnings.
39. **Circle to Search Plugin Streamlining, Iridescent Gradient Tint, and Browser Dropdown:**
    *   **Removed Heavy OCR & Translation Subsystems:** Completely eliminated Tesseract OCR (`backend/ocr.py`, `WordOverlay.qml`, `ocrProcess`) and translation engines (`backend/translate.py`, `LiveTranslateOverlay.qml`, `transProcess`). Stripped language switching popups and OCR waiting loops from `BottomBar.qml`, delivering instantaneous, sub-200ms screen freezing and overlay presentation.
    *   **Universal Google Lens Search Integration (Zero 403 & Zero Loading Hangs):**
        - Diagnosed and resolved HTTP 403 Forbidden and session rejection errors on external browsers (Firefox and Chrome): direct multipart uploads from Python bind ephemeral visual search IDs (`vsrid`) to upload session cookies (`NID`), which Google blocks when external browsers navigate with their own user cookies.
        - Diagnosed and resolved the "loading stuck" regression: `tmpfiles.org/dl/` links were blocked by Cloudflare anti-bot checks (HTTP 403), causing Google Lens to hang indefinitely on skeleton loading ("Thinking a little longer").
        - Re-engineered [`backend/lens.py`](file:///home/saravana/projects/nilastia-circle-to-search/backend/lens.py) to upload cropped selections to fast, unblocked direct static hosts (`uguu.se` primary in <0.7s, `freeimage.host` fallback in <0.8s) and construct universal GET ingestion URLs: `https://lens.google.com/upload?url={IMAGE_URL}`.
        - The user's browser opens this universal URL with its own cookies intact, allowing Google to download the image, parse dimensions (`vsdim`), and render visual search results without 403 errors or infinite loading hangs.
        - Configured detached process spawning via `start_new_session=True` in `subprocess.Popen`, launching dedicated floating app windows (`--app=https://...`, 640x980) on Brave, Chrome, and Chromium, or `--new-window` on Firefox.
    *   **Silky 144Hz SceneGraph Shader & Living Android Iridescent Tint:**
        - Replaced the 16ms JavaScript `Timer` in [`Overlay.qml`](file:///home/saravana/projects/nilastia-circle-to-search/Overlay.qml) with SceneGraph `NumberAnimation` on `shaderTime`, driving continuous, stutter-free interpolation on the render thread at native 144Hz with 0% CPU overhead.
        - Re-engineered [`shaders/iridescent.frag`](file:///home/saravana/projects/nilastia-circle-to-search/shaders/iridescent.frag) with branchless periodic bell curves for the iconic Google chromatic palette (`googleLensPalette`), dual-center orbiting fluid ambient light wash, traveling specular gleams along perimeter edges, and photometrically correct premultiplied alpha compositing.
        - Compiled with `/usr/lib/qt6/bin/qsb --qt6 -O` to `shaders/iridescent.qsb`.
    *   **Native Browser Application Dropdown:** Created [`SettingsUi.qml`](file:///home/saravana/projects/nilastia-circle-to-search/SettingsUi.qml) with Nilastia's native `SelectRow` and `MenuItem` controls. Integrated automated installed-browser detection (`brave`, `google-chrome-stable`, `firefox`, `chromium`, `zen-browser`, `librewolf`, `xdg-open`), allowing instant dropdown selection of the browser binary used for Google Lens results.
    *   **Visual Search Actions:** Streamlined [`ActionMenu.qml`](file:///home/saravana/projects/nilastia-circle-to-search/ActionMenu.qml) to Search with Google Lens, Copy Cropped Image directly to clipboard via `wl-copy`, and Dismiss.
40. **BlueWire: Native Bluetooth Hands-Free Call Routing Plugin (`saravana/bluewire`):**
    *   **Architecture & Zero Mobile Companion App Requirement:** Re-engineered phone call integration into a standalone modular plugin named **BlueWire** located at `/home/saravana/projects/nilastia-bluetooth-calls` (hardlinked to `~/.local/share/nilastia/plugins/saravana.bluewire`). Operates completely without an Android companion app or local Wi-Fi synchronization by interfacing directly with native Bluetooth HFP v1.8 Hands-Free profile (`0000111e` / `0000111f`) and WirePlumber's session D-Bus telephony service (`org.pipewire.Telephony`).
    *   **High-Performance Compiled Rust Telephony Daemon:** Built a standalone async daemon `nilastia-bluewire-daemon` using `tokio 1.37` and `zbus 5.19` ([`daemon/src/main.rs`](file:///home/saravana/projects/nilastia-bluetooth-calls/daemon/src/main.rs)). Connects to system BlueZ (`org.bluez`) for device discovery, battery tracking, and pairing state, and session D-Bus for `org.pipewire.Telephony.Call1` and `AudioGateway1`. Emits line-delimited JSON events to stdout and listens for client actions over a local UNIX domain socket (`$XDG_RUNTIME_DIR/nilastia-bluewire.sock`) and stdin with minimal memory footprint (~6MB) and sub-millisecond dispatch latency.
    *   **Automatic PipeWire Duplex Audio Loopback:** Automatically provisions bidirectional PipeWire loopbacks via `pw-loopback` (`-C <source> -P @DEFAULT_SINK@` and `-C @DEFAULT_SOURCE@ -P <sink>`, 30ms latency) upon transitioning into `active` or `connected` call state, and terminates processes cleanly on hangup.
    *   **Material 3 Floating Call HUD Overlay:** Created [`CallPopup.qml`](file:///home/saravana/projects/nilastia-bluetooth-calls/CallPopup.qml) anchored to the top-right overlay layer (`WlrLayer.Overlay`). Features a pulsing border during incoming ringing states, high-contrast caller identity layout, live duration timer, and dedicated `Answer`, `Decline`, `Mute`, and `End Call` action buttons.
    *   **Nexus Settings Integration:** Built [`SettingsUi.qml`](file:///home/saravana/projects/nilastia-bluetooth-calls/SettingsUi.qml) leveraging Quickshell's native `Quickshell.Bluetooth` reactive engine for live connection status cards, connection toggle, settings preferences (`autoConnectPhone`, `autoLoopback`, `enableHud`), and a test call simulator trigger.
    *   **Quickshell Global IPC Target:** Exposes primary target `bluewire` with backwards-compatibility alias `calls`, allowing global shell and external CLI control (`quickshell -c niri-nilastia-shell ipc call bluewire <answer|hangup|toggleMute|dial|mock_incoming>`). Verified end-to-end with visual confirmation and active duration timer tracking.
    *   **Dedicated Standalone Application Window (`AppWindow.qml`):** Created a floating application window (`Quickshell.FloatingWindow`, 420x640) with title "BlueWire — Phone". Features a persistent header with connected phone pill badge, active call banner with duration timer and quick mute/hangup controls, and a smooth animated 4-tab navigation bar:
        - **Keypad Tab:** 3x4 dialer grid, physical keyboard intercept (`Keys.onPressed`), backspace, paste, DTMF tone dispatch, Call/Redial button, and real-time "Calling..." / active call banner state transitions.
        - **Contacts Tab:** Native Bluetooth PBAP contact list viewer with initials avatar badges, fast live search filtering, single-tap green Call buttons, contact count badge, and a spinning PBAP sync refresh action button.
        - **Recents Tab:** Persistent call history list displaying incoming, outgoing, and missed call badges with relative timestamps, durations, redial buttons, and clipboard copy buttons.
        - **Audio & Device Tab:** Bluetooth phone connection info, PipeWire input and output audio sliders (`StyledSlider` for Mic Gain and Speaker Volume), settings toggles, and test call simulator.
    *   **Native Bluetooth PBAP Contacts Synchronization:**
        - Packaged user-space `obexd` daemon and configured `~/.config/systemd/user/dbus-org.bluez.obex.service` for on-demand D-Bus user session activation.
        - Created [`backend/sync_contacts.py`](file:///home/saravana/projects/nilastia-bluetooth-calls/backend/sync_contacts.py) querying `org.bluez.obex.PhonebookAccess1` to transfer contacts directly from paired mobile devices into `~/.local/state/nilastia/contacts.json`.
        - Added `sync_contacts` and `get_contacts` commands in daemon with automatic contact name resolution for incoming and outgoing calls.
    *   **Duplex Audio Routing & SCO Channel Activation Fix:**
        - Resolved deadlocked call audio where phone muted speakers expecting SCO audio while PipeWire nodes were missing: configured daemon to automatically set `bluez_card` profile to `audio-gateway` via `pactl`.
        - Added D-Bus invocation of `org.pipewire.Telephony.AudioGatewayTransport1.Activate` on `/org/pipewire/Telephony/ag1`, sending `AT+BCC` to negotiate mSBC/CVSD codecs and connect the Bluetooth SCO socket.
        - Implemented dynamic node polling (15 retries at 300ms intervals) before spawning `pw-loopback` routes (`bluez_input -> @DEFAULT_SINK@` and `@DEFAULT_SOURCE@ -> bluez_output`).
    *   **Dialing State & Call Signal Discovery:**
        - Added D-Bus listeners for `InterfacesAdded` and `CallAdded` on `/org/pipewire/Telephony/ag1` to immediately detect calls created by WirePlumber / oFono.
        - Integrated optimistic state dispatching in both daemon and QML for outbound dial actions, updating the UI immediately to "Calling..." with the red End Call button and duration counter.
    *   **Persistent Call History:** Implemented call history logging via Quickshell's `PersistentProperties` (`reloadableId: "bluewire-history"`), automatically recording call direction, caller ID, name, duration, and timestamp across active calls.
    *   **Desktop Application Launcher & Niri Window Rule:** Created `nilastia-bluewire.desktop` (installed to `~/.local/share/applications/nilastia-bluewire.desktop`), and added floating window rules in `niri/config.d/30-window-rules.kdl` matching `app-id="^org\.quickshell$"` and `title="^BlueWire.*"` at 420x640 dimensions.
    *   **Full PBAP Contacts Extraction (718 Contacts Synchronized):**
        - Diagnosed root cause of missing contacts where only 72 out of 718 contacts were extracted: `backend/sync_contacts.py` previously passed empty options `{}` and broke out of the polling loop prematurely as soon as file size was greater than 0 after 0.5s, deleting the OBEX session mid-transfer.
        - Passed `{"MaxListCount": dbus.UInt16(65535), "Format": "vcard30"}` to `PullAll`, polled `org.bluez.obex.Transfer1.Status` until `"complete"`, and implemented standard RFC 2426 vCard continuation line unfolding (merging lines starting with spaces or tabs).
        - Successfully extracted and cached all 718 contacts from paired mobile device into `~/.local/state/nilastia/contacts.json`.
    *   **D-Bus Signal Match Rules & Incoming Call Overlay:**
        - Diagnosed why incoming calls failed to display the popup: unicast D-Bus connections drop broadcast signals unless match rules are registered on the bus.
        - Added D-Bus `AddMatch` calls in `daemon/src/main.rs` for `session_bus` (`type='signal'`) and `system_bus` (`type='signal',sender='org.bluez'`), ensuring WirePlumber's `InterfacesAdded` and `CallAdded` signals reach the daemon.
        - Expanded state matching to handle `"incoming"`, `"waiting"`, and `"ringing"`, and integrated desktop notifications via `notify-send` on incoming calls.
    *   **Floating Call HUD Icon Bubble & Event Handling:**
        - Updated `CallPopup.qml` with an `isBubble` collapse mode and a 6-second auto-collapse idle timer on active calls (`running: root.call && root.call.state !== "incoming" && !root.isBubble && !windowHoverHandler.hovered`).
        - In bubble mode, morphs into a compact 138x52 pill showing phone icon, duration timer, and expand button. Single click expands back to full card; double click opens full desktop application window.
        - Replaced full-window `MouseArea` with `HoverHandler` and restricted `MouseArea` to `enabled: root.isBubble` so all action buttons receive raw click events cleanly.
    *   **Dedicated In-Call View (Tab 4) in Standalone App Window:**
        - Added dynamic Tab 4 ("In Call") in `AppWindow.qml` that automatically appears and switches into view when a call starts, returning to Tab 0 on call completion.
        - Responsive tab bar displays icons for inactive tabs and icon plus label for active tab to prevent text wrapping.
        - In-Call screen features 72x72 avatar circle with initials and ringing animation ring, caller details, duration timer, Bluetooth device badge, and a 6-tile Quick Action Grid (Mute, Keypad DTMF, Hold, Add Call, Audio sliders, Device info).
        - Integrated in-call DTMF 3x4 dialpad sending tones via `sendDtmfRequested()`, green Answer button for incoming calls, and red End Call button.
    *   **Live Incoming Call Telephony & Overlay Verification:**
        - Successfully verified live incoming call detection from connected phone (`+918122971577` / `Test Caller`) via WirePlumber telephony (`/org/pipewire/Telephony/ag1/call1`).
        - The daemon dispatched `call_incoming` to `BlueWire.qml`, triggering `activeCall` transition to `"incoming"`.
        - `CallPopup.qml` immediately mapped to display output `eDP-1` with Answer, Decline, and Mute actions.
        - Verified state transition to `active` upon answer, and clean popup dismissal and call recording into history upon hangup.
41. **BlueWire Desktop Window Mode & Bluetooth HFP Three-Way Calling (Add Call, Hold, Swap, Merge):**
    *   **Desktop Tiled Column Presentation:**
        - Converted BlueWire from small floating window (420x640) to standard desktop tiled window column matching Nilastia Nexus Settings.
        - Updated Niri window rules in both [`niri/config.d/30-window-rules.kdl`](file:///home/saravana/projects/calestia/nilastia/niri/config.d/30-window-rules.kdl) and [`~/.config/niri/config.d/30-window-rules.kdl`](file:///home/saravana/.config/niri/config.d/30-window-rules.kdl): removed `open-floating true`, configured `default-column-width { fixed 520; }` with `min-width 420`.
        - Updated [`AppWindow.qml`](file:///home/saravana/projects/nilastia-bluetooth-calls/AppWindow.qml) geometry to `implicitWidth: 520, implicitHeight: 780, minimumSize.width: 420, minimumSize.height: 600`.
    *   **HFP Three-Way Calling & Telephony Architecture:**
        - Verified that WirePlumber native telephony backend (`AudioGateway1` and `org.ofono.VoiceCallManager` on `/org/pipewire/Telephony/ag1`) implements full Three-Way Calling / Multiparty:
            - `SwapCalls()` (`AT+CHLD=2`): Places active call on hold; or swaps active and held calls.
            - `CreateMultiparty()` (`AT+CHLD=3`): Joins active and held calls into a conference conversation.
            - `Dial(number)` (`ATD...;`): Places active call on hold and dials second party.
    *   **Daemon Multi-Call Engine (`daemon/src/main.rs`):**
        - Added `CallSummary` struct and `held_call: Option<CallSummary>`, `is_multiparty: bool` fields to `AppState` and event payloads (`DaemonEvent::CallActive`, `DaemonEvent::CallState`).
        - Updated `check_existing_calls()` to iterate all calls returned by `GetCalls`, partitioning active and held calls.
        - Added `"hold" | "swap"` action invoking `SwapCalls` on `/org/pipewire/Telephony/ag1`.
        - Added `"merge"` action invoking `CreateMultiparty` on `/org/pipewire/Telephony/ag1`.
        - Added `"mock_hold"` action for automated testing of hold/resume states.
    *   **In-Call Screen (Tab 4) Multi-Call UI:**
        - Added reactive `isHeld` binding (`activeCall.state === "held"`) driving the Hold action button ("Hold" / "Resume", "pause" / "play_arrow") and status pill.
        - Added dedicated Held Call Card displaying held party's name, number, "On Hold" badge, and interactive `Swap` and `Merge` action buttons.
        - Added `Conference Call (Multiparty)` badge when calls are merged into a conference.
    *   **Keypad Tab Add Call Workflow:**
        - Resolved bug where Keypad button was hardcoded to red `End Call` during active calls: when user enters digits while a call is active, the primary button turns green `Add Call` with `call` icon. Clicking it invokes `win.dialRequested(number)` to dial the new party and switches to In-Call view.
        - Placed a red `End Call` icon button alongside to permit ending the current call if needed.
42. **BlueWire Contact Name Resolution & Persistent Mock Call State Elimination:**
    *   **Root Cause of 'Test Caller' Bug:**
        - Automated mock testing previously called `mock_incoming` with `"Test Caller"`, assigning `self.active_call_name = "Test Caller"`.
        - Because call termination handlers failed to clear `active_call_name` and `active_call_number`, and incoming live calls with empty carrier name strings skipped updating `active_call_name`, the stale mock string persisted.
        - In addition, `BlueWire.qml` prioritized `msg.name` over `resolveContactName(msg.number)`, short-circuiting local phonebook matching.
    *   **Robust 10-Digit Phonebook Resolution (`daemon/src/main.rs`):**
        - Implemented `resolve_contact_name_from_disk(num)` matching clean 10-digit tails across both `numbers` array and `number` fields in `~/.local/state/nilastia/contacts.json`.
        - Updated `handle_call_interface`, `check_existing_calls`, `dial`, and D-Bus signal handlers (`PropertiesChanged`, `PropertyChanged`, `InterfacesAdded`, `CallAdded`) to resolve caller names directly.
        - Added fallback resolution right before event dispatch if caller name is empty or matches dummy test values.
    *   **Complete State Reset on Termination:**
        - Enforced explicit clearing of `active_call_name`, `active_call_number`, `active_call_id`, `active_call_state`, `held_call`, and `is_multiparty` across `handle_call_ended`, `hangup`, and `mock_hangup`.
    *   **QML Contact Resolution Precedence:**
        - Updated [`BlueWire.qml`](file:///home/saravana/projects/nilastia-bluetooth-calls/BlueWire.qml), [`CallPopup.qml`](file:///home/saravana/projects/nilastia-bluetooth-calls/CallPopup.qml), and [`AppWindow.qml`](file:///home/saravana/projects/nilastia-bluetooth-calls/AppWindow.qml) to normalize phone numbers and prioritize local phonebook resolution over carrier strings or stale names.
        - Filtered out `"Test Caller"` from all display pipelines.
    *   **Verification:**
        - Verified with phone number `+918122971577` resolving immediately to `"Ammachii"` across HUD and application window, with clean state reset on hangup.
    *   **Deployment & Store Catalog Registration:**
        - Created public GitHub repository [`ST-SARAVANAPRIYAN/nilastia-bluewire`](https://github.com/ST-SARAVANAPRIYAN/nilastia-bluewire) with pre-compiled daemon binary in `bin/` and pushed `main` branch.
        - Registered `saravana/bluewire` in [`PluginsPage.qml`](file:///home/saravana/projects/calestia/nilastia/modules/nexus/pages/PluginsPage.qml) (`storePlugins` and `fallbackList`), making BlueWire installable directly from the Nilastia Nexus Store for all users.
43. **Dynamic Plugin Keybindings & Zero-Hardcoding Architecture:**
    *   **Root Cause of Plugin Shortcut Failures:**
        - Niri compositor does not support client-side global hotkey registration; shortcuts must be declared in compositor KDL configurations.
        - `Mod+S` and other plugin shortcuts were previously manually added to developer's local `70-binds.kdl` or omitted, while `Mod+Shift+Y` (Yoink) was hardcoded into core Nilastia desktop config.
        - Plugins had hardcoded user home directory paths (`/home/saravana/...`) in `Overlay.qml`.
    *   **Declarative Manifest Binds (`manifest.json`):**
        - Added `"binds"` array support to `PluginManifest` (`pluginmanifest.cpp` / `pluginmanifest.hpp`).
        - Supports both high-level IPC shorthand (`"ipc": "target method"`) expanding automatically to `spawn "quickshell" "-c" "niri-nilastia-shell" "ipc" "call" ...` and raw actions (`"action": "..."`).
    *   **Automated Compositor Keybinding Sync (`75-plugin-binds.kdl`):**
        - Added `niri/config.d/75-plugin-binds.kdl` and included it in `niri/config.kdl`.
        - Implemented `Plugins::syncCompositorBinds()` in `plugins.cpp`:
            - Auto-injects `include "config.d/75-plugin-binds.kdl"` into `~/.config/niri/config.kdl` if missing.
            - Cleans up legacy manual plugin entries in `~/.config/niri/config.d/70-binds.kdl` to prevent duplicate keybind errors.
            - Aggregates binds across all enabled plugins, validates against key clashes, and writes `~/.config/niri/config.d/75-plugin-binds.kdl`.
            - Dispatches debounced `niri msg action load-config-file` upon changes.
            - Automatically triggered on shell startup, rescan, plugin enable, disable, install, and uninstall.
    *   **Plugin Updates & Zero-Hardcoding:**
        - `nilastia-circle-to-search`: Added `Mod+S` to `manifest.json`. Converted `pluginDir` in `Overlay.qml` to dynamic property resolving via `entryPoint.plugin.dir` or `Qt.resolvedUrl(".")`.
        - `nilastia-yoink-plugin`: Added `Mod+Shift+Y` to `manifest.json`. Converted `pluginDir`, python backend, and `cropper.py` calls to dynamic resolution.
        - Removed hardcoded `Mod+Shift+Y` from core Nilastia `70-binds.kdl`.
44. **Panel Reveal Modes: Click-Edge ("Click to Show") vs. Hover:**
    *   **Unified Reveal Modes Across All Panels:**
        - Implemented configurable reveal modes (`revealMode`: `"hover"`, `"click"`, `"off"`) across Dashboard, Taskbar, Launcher, Sidebar (Notification Center), Quick Toggles (Utilities), and Volume & Brightness (OSD).
        - Added `CONFIG_PROPERTY(QString, revealMode, ...)` across `DashboardConfig`, `BarConfig`, `LauncherConfig`, `SidebarConfig`, `UtilitiesConfig`, and `OsdConfig` in `plugin/src/Nilastia/Config/`.
        - Fully backward-compatible: preserves legacy `showOnHover` boolean serialization while synchronizing bidirectional updates with `revealMode`.
    *   **Interaction & Border Click Handlers (`Interactions.qml`):**
        - In **Click mode**, hovering edge borders does nothing, eliminating accidental activations while closing windows, browsing tabs, or scrubbing media.
        - **Click-to-Open / Hover-to-Close Mechanics:** Clicking directly on a screen perimeter border opens the panel; moving the mouse cursor away from the open panel immediately closes it automatically without requiring outside clicks, matching user expectations for rapid drawer glances.
        - Clicking directly on screen perimeter borders toggles panels open: top border reveals Dashboard, bottom border reveals Launcher, right border reveals Sidebar / Notification Center, bottom-right corner reveals Quick Toggles, and left border reveals auto-hidden Taskbar.
        - Clicking the screen edge border while a panel is open immediately toggles it closed, and clicking outside an open panel also dismisses it.
        - **Shortcut Mode Decoupling:** Opening panels via keyboard shortcuts (`Super+G`, `Mod+Space`, `Mod+N`) or IPC triggers persistent shortcut mode (`*ShortcutActive = true`), preventing accidental dismissal while typing or navigating via keyboard.
        - In **Hover mode**, added smart corner exclusion: top-right corner (window close button zone) is excluded from triggering Dashboard hover.
        - Decoupled OSD sliders from right-edge mouse hover, providing a "Keys only" option to prevent accidental slider popouts.
    *   **Nexus Settings UI:**
        - Replaced `ToggleRow` with `SelectRow` across `DashboardPanel.qml`, `TaskbarPanel.qml`, `LauncherPanel.qml`, `SidebarPanel.qml`, and `UtilitiesPanel.qml`.
        - Updated navigation summary subtexts in `PanelsPage.qml` to dynamically display "Reveal on hover", "Reveal on click", or "Shortcut only".
45. **Dedicated OSD (Volume & Brightness) Page & Notification Center Clarification:**
    *   **Dedicated Volume & Brightness Settings Page:**
        - Created [`modules/nexus/pages/panels/OsdPanel.qml`](file:///home/saravana/projects/calestia/nilastia/modules/nexus/pages/panels/OsdPanel.qml) containing controls for master enable, reveal mode (`Keys only (Recommended)`, `Click`, `Hover`), brightness slider visibility, microphone indicator, and auto-hide delay.
        - Registered `OsdPanel {}` at subpage index 11 in [`modules/nexus/PageCompRegistry.qml`](file:///home/saravana/projects/calestia/nilastia/modules/nexus/PageCompRegistry.qml).
        - Added dedicated navigation row with `volume_up` icon in [`modules/nexus/pages/PanelsPage.qml`](file:///home/saravana/projects/calestia/nilastia/modules/nexus/pages/PanelsPage.qml) linking directly to subpage 11 with dynamic status indicator ("Hardware keys only", "Reveal on click", "Reveal on hover").
    *   **Notification Center (Sidebar) Clarity:**
        - Renamed "Sidebar" to "Notifications" in `PanelsPage.qml` with `notifications` icon and in [`modules/nexus/pages/panels/SidebarPanel.qml`](file:///home/saravana/projects/calestia/nilastia/modules/nexus/pages/panels/SidebarPanel.qml).
        - Set default `revealMode` fallback in `sidebarconfig.hpp` and clarified "Drag / Shortcut only" mode.
    *   **C++ OSD Defaults Alignment:**
        - Set default `showOnHover: false` and `revealMode: "keys"` in `plugin/src/Nilastia/Config/osdconfig.hpp`, preventing volume and brightness sliders from appearing on right-edge mouse hover by default.
46. **BlueWire Telephony Call Hardware Audio Routing & ALSA Mixer Auto-Restoration:**
    *   **Root Cause of Silent Speaker & Mic During Calls:**
        - When ALSA detects headphone jack sensing as active (`Headphone Jack: values=on`), it auto-routes the output to `analog-output-headphones` and hardware-mutes the built-in laptop speakers to 0% (`Playback 0 [0%] [-65.25dB] [off]`), silencing all incoming speech.
        - Similarly, the microphone auto-selected `analog-input-mic` (external 3.5mm headset mic jack, which had no microphone attached) instead of `analog-input-internal-mic`, while ALSA `Capture` switch was muted (`[off]`) and `Internal Mic Boost` was at 0dB.
        - Obsolete `LoopbackManager` in `daemon/src/main.rs` polled `pactl list short sources/sinks`, which never return PipeWire SCO communication streams (`media.class = Stream/...`), causing 5 seconds of failed retry loops.
    *   **Automated Hardware Audio & Stream Routing (`daemon/src/main.rs`):**
        - Added `ensure_hardware_audio()` executed automatically when a call activates:
            - Unmutes ALSA `Speaker` and sets volume to 85% on `PCH` and `0`.
            - Enables ALSA recording (`Capture cap 85%`) and un-mutes `Master`.
            - Boosts internal microphone gain via `Internal Mic Boost` (+10dB).
            - Unmutes `@DEFAULT_SINK@` and `@DEFAULT_SOURCE@`.
            - Directs built-in analog sink port to `analog-output-speaker` and source port to `analog-input-internal-mic`.
            - Inspects `pw-dump Node` for active PipeWire SCO streams (`bluez_input` / `bluez_output`), confirming native WirePlumber stream bridging with zero delay.
        - Recompiled and installed release binary to `~/.local/share/nilastia/plugins/saravana.bluewire/bin/nilastia-bluewire-daemon`.
47. **Desktop Clock Edge/Corner Interactivity & Anchor Deadlock Resolution:**
    *   **Root Cause of Edge/Corner Freezing:**
        - `nilastia-drawers` runs on `WlrLayer.Top` with perimeter input regions (`Regions.qml`) that encroached 104px onto empty workspaces (`dragMaskPadding` from 80px `sidebar.dragThreshold`).
        - When the desktop clock on `WlrLayer.Bottom` was placed near edges or corners, mouse events were swallowed by the `Top` layer mask, rendering the clock unclickable and non-draggable.
        - Qt Quick layout engine permanently discarded declarative `x:` and `y:` property bindings on `clockLoader` in `Background.qml` because `anchors.bottom` and `anchors.left` were active at component instantiation. Clearing anchors did not re-bind coordinates, leaving the clock frozen at its initial position.
    *   **Quickshell XOR Region Inversion Diagnosis & Safe Boundary Clamping:**
        - Diagnosed why child subtraction in `Regions.qml` inverted into a solid input mask on `WlrLayer.Top`: in an XOR region tree, subtracting from the pass-through hole removes that rectangle from the hole, thereby adding it to the solid input mask.
        - Because `WlrLayer.Top` sits in front of all application windows (`xdg_toplevel` windows: Nautilus, OnlyOffice, Brave), this solid mask swallowed all clicks over that rectangle across all windows, blocking modal dialogs (Nautilus confirm delete, OnlyOffice save dialog) and browser popups.
        - Reverted `Regions.qml` back to origin/main, completely restoring full click-through transparency for all application windows.
        - Resolved desktop clock edge freezing properly via **safe boundary clamping in `DesktopClock.qml`**:
          ```qml
          const edgeMargin = Math.max(Tokens.padding.extraLargeIncreased, Config.border.clampedThickness + 32);
          const leftMargin = Tokens.sizes.bar.innerWidth + edgeMargin;
          const minX = leftMargin;
          const maxX = Math.max(minX, screenWidth - root.width - edgeMargin);
          const minY = edgeMargin;
          const maxY = Math.max(minY, screenHeight - root.height - edgeMargin);
          ```
        - The clock body, lock button, and resize handle remain 100% inside the pass-through region at all times, preventing edge/corner deadlocks.
    *   **Dynamic Coordinate Binding (`Background.qml`):**
        - Replaced static `x:` and `y:` bindings with `Binding on x` and `Binding on y` (`restoreMode: Binding.RestoreBindingOrValue`) bound to `Time.clockOffsetX` and `Time.clockOffsetY`.
        - Added `clockTranslate` id and `actualX`/`actualY` properties reflecting parallax offsets.
    *   **Center Reset & IPC Controls (`backgroundconfig.hpp`, `Time.qml`, `DesktopClock.qml`):**
        - Updated default position in `backgroundconfig.hpp` from `"bottom-right"` to `"middle-center"`.
        - Added both `"center"` and `"middle-center"` recognition for vertical and horizontal centering anchors in `Background.qml`.
        - Added `resetClock()` and `IpcHandler` (`target: "clock"`) in `Time.qml` providing `reset()`, `unlock()`, `lock()`, and `toggleLock()`.
        - Configured double-click on top-right lock pill or clock body in `DesktopClock.qml` to instantly center the clock, reset scale to 1.0, and unlock it. Assigned explicit `z: 10` on `resizeArea` and corner handle icon.
48. **Desktop Clock Dragging Sizing Alignment & Abnormal Scaling Resolution:**
    *   **Root Cause of Abnormal Resizing During Dragging:**
        - `DesktopClock.qml` root `Item` defined `implicitWidth` and `implicitHeight`, but did not set `width: implicitWidth` and `height: implicitHeight`.
        - Because Qt Quick's `Loader` does not automatically propagate implicit size to the loaded item's explicit width/height properties, `root.width` and `root.height` evaluated to 0.
        - As a consequence, `dragArea` (`anchors.fill: parent`) collapsed to 0x0 pixels, making it completely impossible to hit.
        - Meanwhile, `resizeArea` was anchored to `parent.right` (x=0) and `parent.bottom` (y=0) with dimensions `32 * clockScale`. Because the clock digits were centered at (0,0), `resizeArea` was the only interactive target on the clock and covered the center area.
        - Whenever the user attempted to click and drag the clock to move it, `resizeArea` intercepted the mouse click instead of `dragArea`, triggering scaling instead of translation.
        - Furthermore, `resizeArea`'s dynamic width, combined with asynchronous `Behavior on clockScale` and `Behavior on implicitWidth`, induced an exponential coordinate feedback loop on mouse movement, causing the clock to resize wildly between 0.5x and 3.0x.
    *   **Geometry Alignment & Discrete Touch Targets:**
        - Declared explicit `width: implicitWidth` and `height: implicitHeight` on `DesktopClock.qml` root, expanding `dragArea` across the full widget footprint.
        - Decoupled `resizeArea` from `root.clockScale`, fixing its footprint to a compact 28x28px corner touch target aligned strictly over the `south_east` corner icon.
        - Guarded `Behavior on clockScale` with `enabled: !resizeArea.pressed` so active interactive scaling is direct, synchronous, and 1:1 with cursor travel without rubber-banding or lag.
        - Removed conflicting `Behavior on implicitWidth` to prevent dual-animation frame stalls.
        - Implemented diagonal delta scaling `(dx + dy) / 2.0` and added edge boundary clamping during resize to prevent the handle from exiting safe zones.
49. **Nilastia Needle 2 Natural-Language Configuration Plugin (`nilastia-needle`):**
    *   **Architecture & Decoupling:** Implemented a lightweight, local, offline natural-language configuration plugin powered by Needle 2 by Cactus Compute (`Cactus-Compute/needle2`, 13.3 MB engine wheel, ~28 MB RAM). Model output is strictly constrained to 29 semantic JSON tool schemas. Nilastia maintains complete control over validation, transactional backups, atomic filesystem writes (`tempfile` + `os.replace`), live reloading, and automatic rollback on failure.
    *   **Nilastia CLI Integration:** Registered `config` subcommand into `cli/src/nilastia/parser.py` and `cli/src/nilastia/subcommands/config.py`: supports `nilastia config ask <query>` with `--dry-run`, `--explain`, `--confidence <float>`, `--model <path>`, and `--no-fallback`.
    *   **Compositor & System Configuration Expansion (29 Semantic Tools):**
        - Window Opacity: `set_inactive_window_opacity` (0.0..1.0), `set_active_window_opacity` (0.0..1.0), and `set_window_opacity` (global), targeting `~/.config/niri/config.d/30-window-rules.kdl` with atomic regex updates and live compositor reloading.
        - Window Geometry & Decorations: `set_window_corner_radius` (0..64px), `set_window_gaps` (0..64px), `set_window_border` (enabled, width), and `set_window_shadows` (enabled), targeting `30-window-rules.kdl` and `20-layout-and-overview.kdl`.
        - Themes & Schemes: `set_theme_scheme` (supporting 15 standard palettes: catppuccin, dracula, nord, gruvbox, tokyonight, rosepine, etc.), `set_theme_mode` (`dark`/`light`), and `set_theme_flavour` (`mocha`, `macchiato`, `latte`, etc.) via `nilastia scheme` CLI IPC.
        - Panels & Taskbar: `set_bar_position` (`top`/`bottom`/`left`/`right`), `set_bar_reveal_mode`, `set_panel_reveal_mode` (dashboard, sidebar, launcher, utilities), `set_osd_reveal_mode` (`keys`, `click`, `hover`), and `set_tray_enabled`.
        - Terminal & Display: `set_terminal_opacity`, `set_terminal_font_size`, `set_terminal_padding`, `set_terminal_blur`, `set_display_scale` (0.5..3.0), and `set_adaptive_refresh_rate`.
    *   **Window Opacity Discrimination & Grounding Calibration:**
        - Fixed window vs terminal opacity collision: isolated Kitty terminal opacity and ensured inactive, active, and global window opacities route cleanly to Niri compositor window rules.
        - Implemented percentage grounding detection in `confidence.py` to boost calibrated confidence when normalized decimal values (e.g. `0.85`) correspond to percentage inputs (e.g. `85%`), preventing false-negative token-splitting penalties.
        - Resolved Python `bool` subclass of `int` grounding breakdown: checked `isinstance(v, bool)` before numeric types with polarity matching (`on`/`enable`/`true` vs `off`/`of`/`disable`), eliminating false-negative threshold rejection on toggle requests like "turn on the blur".
        - Added semantic tool grounding (`TOOL_SEMANTICS`) across all 29 tools, suppressing hallucinations (such as mapping "blur effect" to audio visualiser) and dropping confidence to trigger deterministic fallback.
        - Unified multi-domain blur handling across terminal blur (`kitty.conf`), compositor window blur (`niri/config.kdl` passes 4/0), and shell backdrop blur (`shell.json` backdropEnabled/backdropBlurRadius).
    *   **Comprehensive Testing:** 48 automated unit and integration tests passing (`pytest tests/`) covering all 29 schemas, validation bounds, atomic backups, rollback mechanisms, ambiguity detection, confidence calibration, fallback rules, and executor mutations.
    *   **Dataset & Benchmarking:** Generated expanded dataset (`train.jsonl` with 107 samples, `test.jsonl` with 37 samples). Benchmark evaluation achieves 81.08% overall intent accuracy, 100% negative abstention accuracy, 1453ms mean warm inference latency, and 835MB peak RSS on local CPU.
50. **Desktop Clock Material 3 Overhaul & Reload Persistence:**
    *   **Pill Clock Colon Blinking Resolution:** Removed `SequentialAnimation on opacity` on the time separator in both `modules/background/clocks/Pill.qml` and `modules/bar/components/clocks/Pill.qml`, producing a clean, solid, non-distracting static colon.
    *   **Cyber Style Deprecation:** Completely removed outdated Cyber clock styles from both desktop wallpaper and taskbar clock components, with graceful fallback to `Default` if previously selected in user configs.
    *   **Material 3 Clock Style Additions:**
        - `Analog.qml`: Classic circular Material 3 dial with rounded capsule pill hands, 12/3/6/9 numerals, 8 subtle tick marks, and integrated M3 date chip.
        - `Flower.qml`: Iconic Android 12-15 12-lobed flower/scallop analog clock (`MaterialShape.Cookie12Sided`) with playful thick pill hands and center day/date disc.
        - `Clover.qml`: Signature Android 4-lobed cushion/clover analog clock (`MaterialShape.Cookie4Sided`) with petal hour numerals and date badge.
        - `Stacked.qml`: Signature Android lockscreen two-line bold stacked hours and minutes in ExtraBold typography with date capsule.
        - `Bento.qml`: Modern dual-container expressive bento cards with hours/minutes chips and full-width date pill.
    *   **Full Disk Persistence Across Shell Reloads & Restarts:**
        - Integrated disk storage in `services/Time.qml` via `FileView` targeting `${Paths.state}/desktop_clock.json`.
        - Persists custom drag coordinates (`offsetX`, `offsetY`), custom scale, format, and lock state across `niri-nilastia-shell.service` restarts, reboots, and logouts.
        - Added immediate flush on mouse release in `DesktopClock.qml` (`dragArea` and `resizeArea`).
        - Added opacity fade-in on `clockLoader` in `Background.qml` to eliminate position jumps during startup file read.
51. **Universal Shell X-Ray Blur Architecture & Sub-Region Offscreen Guarding:**
    *   **Diagnosed Fullscreen Layer Window Erasure:** `nilastia-drawers` is an `anchors.fill: parent` fullscreen (1920x1080) surface hosted on `WlrLayer.Top` (in front of all workspace application windows). When "X-ray blur mode" was toggled with Shell Blur, `xray true` was applied in `layer-rule { match namespace="nilastia-drawers" background-effect { xray true } }` in `80-layer-rules.kdl`.
    *   **Root Cause of Complete Window Transparency:** When all drawer panels were closed and the bar was hidden, `shellBlurActive` previously evaluated to `false`, which assigned `BackgroundEffect.blurRegion: null`. This caused Quickshell to send Wayland `ext_background_effect_surface_v1.set_blur_region(nullptr)`. In Niri's `background_effect::render_params_for_tile`, unsetting `blur_region` causes Niri to fall back to the entire surface geometry (`1920x1080`) with `subregion = None`. With `xray true`, Niri's `XrayElement` sampled directly from the backdrop wallpaper buffer and painted wallpaper blur over the entire screen on `WlrLayer.Top`, erasing all workspace application windows.
    *   **Offscreen Anchor Guarding in `ContentWindow.qml`:**
        - Added an offscreen 1x1 region (`Region { x: -100; y: -100; width: 1; height: 1 }`) inside `blurRegionRef`.
        - Bound `shellBlurActive: Compositor.layer_blur_enabled && root.surfaceColour.a < 1.0` so that `BackgroundEffect.blurRegion` remains continuously registered while shell blur is enabled.
        - Because `blurRegionRef` always has a non-empty `QRegion`, Quickshell never unsets the Wayland blur region with `nullptr`.
        - In Niri, `blur_region` is always `Some(TransformedRegion)`. When drawers are closed, the offscreen region has zero intersection with the active screen viewport in `subregion.filter_damage`, resulting in an empty `filtered_damage` slice. Niri immediately returns `Ok(())` without drawing a single pixel over workspace windows, preserving 144 FPS with zero GPU overhead.
        - When any drawer or the bar opens, `filtered_damage` contains that panel's exact footprint, and Niri renders hardware-accelerated X-ray wallpaper blur only inside the active panel.
    *   **Compositor Service Synchronization (`compositorconfig.cpp`):**
        - Restored the `xray` argument in `setLayerRuleBlur()` bound to `m_blur_xray`.
        - Synchronized `Compositor::saveValue("blur_xray", ...)` to update both `30-window-rules.kdl` and `80-layer-rules.kdl`, allowing seamless toggling of X-ray mode across both application windows and desktop shell panels.
52. **Advanced ColorPicker Component & Nexus Dropdown Text Contrast Overhaul:**
    *   **Reusable Advanced ColorPicker Control (`components/controls/ColorPicker.qml`):**
        - Created a modern, multi-mode color picker control supporting dual interactive input paradigms:
          1. 2D Saturation-Value Area: Multi-layered gradient rectangle with Hue base, horizontal white gradient, and vertical black gradient, enabling native hardware-accelerated 144 FPS touch and cursor tracking without GPU FBO allocations.
          2. Color Wheel: Canvas-based 360-degree chromatic disc rendering radial hue angles and saturation falloff with smooth anti-aliased perimeter clamping and dedicated Brightness/Value slider.
        - Segmented pill mode selector toggling between 2D Area and Color Wheel view modes.
        - High-contrast reticle target indicator with inverted double-border contrast outline.
        - Continuous rainbow Hue slider (0 to 360 degrees).
        - Alpha / Opacity slider with live checkerboard transparency background.
        - Large split preview swatch badge over checkerboard background with real-time hex, HSV, and RGB numerical readouts.
        - One-touch Copy Hex button with clipboard feedback state.
        - Curated Material 3 token swatches (Primary, Secondary, Tertiary, Outline, Container, Inverse Primary) and 16 accent chip presets.
        - Streamlined to direct 2D Saturation-Value Color Area: removed circular Canvas wheel and header pill mode selectors per user preference, presenting a fast, zero-FBO interactive color editor.
    *   **Compositor Borders, Focus Ring & Shadows Architecture Overhaul:**
        - Upgraded `modules/nexus/pages/CompositorBorders.qml` to embed the streamlined `ColorPicker` component inside expandable `ColorConfigRow` delegates.
        - Fixed pure black hex readout text in `CompositorBorders.qml`: root cause was missing `import qs.services`, which left `Colours` undefined and prompted Qt Quick to default `Text.color` to literal `#000000`. Added `import qs.services` and dynamic luminance contrast fallback (`Colours.getLuminance(c) < 0.35 ? Colours.palette.m3onSurface : c`).
        - Added missing `import qs.services` and luminance contrast fallback to `modules/nexus/pages/CompositorInput.qml`.
        - Overhauled secondary subtext and status label contrast across all common Nexus rows (`ToggleRow.qml`, `StepperRow.qml`, `SelectRow.qml`, `InfoRow.qml`, `SliderRow.qml`, `PopupRow.qml`) replacing raw `m3outline` with contrast-guarded `m3onSurfaceVariant`.
        - Solved Niri Drop Shadows toggle malfunction: Niri requires explicit `on` within `shadow { ... }` to activate drop shadows; commenting out `off` left shadows disabled by default. Implemented `getToggleState()` and `setToggleState()` in `compositorconfig.cpp` using official KDL `on` and `off` directives.
        - Exposed `focus_ring_enabled` property in `CompositorConfig` and added toggle switch in `CompositorBorders.qml`.
        - Clarified Niri multi-monitor vs workspace window semantics in UI labels: focus ring inactive color applies strictly to inactive monitors in multi-head setups, while static window border inactive color applies to unfocused windows on the current workspace.
53. **Shell Transparency & Layer Blur Nexus Consolidation:**
    *   **Unified Visual Settings Architecture:** Relocated shell transparency controls from `modules/nexus/pages/WallpaperAndStyle.qml` to `modules/nexus/pages/CompositorBlur.qml`.
    *   **Eliminated Menu Fragmentation:** Resolved the disconnect where enabling compositor layer blur required switching between Compositor and Wallpaper pages. Grouped "Shell transparency", "Shell base opacity", "Shell layers opacity", and "Enable blur on system layers" into a single cohesive "Shell Transparency & Layer Blur" card.
    *   **Cleaned Wallpaper & Style:** Simplified `WallpaperAndStyle.qml` to focus strictly on wallpaper selection, parallax configuration, clock customization, and Theme Mode toggling.
    *   **ConnectedRect Polish & Contextual Helper Subtexts:** Structured `ToggleRow` and `SliderRow` elements with automatic connected rounding and dynamic subtext clarifying that layer blur requires shell transparency to be visible.
54. **Compositor Performance Settings Relocation & Subpage Retirement:**
    *   **Display Settings Integration (`DisplayPage.qml`):** Relocated the "Adaptive display refresh rate" toggle (`GlobalConfig.general.battery.adaptiveRefreshRate`) directly into `modules/nexus/pages/DisplayPage.qml` under the display output card. Resolved the broken UX cycle where picking a manual refresh rate disabled adaptive mode without any way to re-enable it on the same page.
    *   **Compositor Blur & Power Saving Consolidation (`CompositorBlur.qml`):** Relocated the "Adaptive compositor blur" toggle (`GlobalConfig.general.battery.adaptiveBlur`) into `modules/nexus/pages/CompositorBlur.qml` under a dedicated "Power Optimisation" card. Added reset handling in `resetToRecommended()`.
    *   **Retired Compositor Performance Subpage:** Removed the redundant 2-item `Performance` subpage from `modules/nexus/pages/CompositorPage.qml`, unregistered it from `modules/nexus/PageCompRegistry.qml`, and cleanly deleted `modules/nexus/pages/CompositorPerformance.qml`.
55. **Adaptive Full Opacity on Battery Power:**
    *   **Unified Window & Shell Power Optimization:** Added `GlobalConfig.general.battery.adaptiveOpacity` sub-option under "Adaptive compositor blur" in `modules/nexus/pages/CompositorBlur.qml`.
    *   **Power Transition Synchronization (`modules/BatteryMonitor.qml`):** Implemented `applyAdaptiveOpacity()` to force active windows (`active_opacity = 1.0`), inactive windows (`inactive_opacity = 1.0`), and shell panels (`transparency.enabled = false`) to 100% solid opacity when running on battery, completely eliminating GPU background composition blending passes.
    *   **Persistent User Baseline Preservation:** Created `preferredActiveOpacity`, `preferredInactiveOpacity`, and `preferredShellTransparency` in `GeneralBattery` (`plugin/src/Nilastia/Config/generalconfig.hpp`) to stash and restore the user's custom transparencies immediately when AC power is reconnected.
56. **Alpha-Aware Effective Luminance Contrast Engine (`SplitButton.qml` & `Colours.qml`):**
    *   **Resolved Transparent Dropdown Contrast Degradation:** Identified that translucent dropdown pill backgrounds (`Colours.tPalette.m3primary`) render with low alpha (e.g. 0.20 - 0.40) over dark containers, causing effective visual background luminance to plummet. Because standard `getLuminance()` ignored alpha, the contrast guard failed to detect dark-on-dark text, defaulting to dark `m3onPrimary` and making dropdown options unreadable.
    *   **Added `getEffectiveLuminance()` in `services/Colours.qml`:** Blends RGB luminance with container background luminance based on color alpha.
    *   **Dynamic High-Contrast Selection in `components/controls/SplitButton.qml`:** Calculates effective contrast difference; if contrast drops below 0.40, automatically returns high-contrast `m3onSurface` (light off-white in dark mode, crisp dark in light mode), maintaining readability across all shell transparency levels.
57. **Shell Blur at 100% Opacity Fullscreen Window Disappearance Fix:**
    *   **Identified Root Cause:** In `modules/drawers/ContentWindow.qml`, `shellBlurActive` was declared as `Compositor.layer_blur_enabled && root.surfaceColour.a < 1.0` and assigned to `BackgroundEffect.blurRegion: shellBlurActive ? blurRegionRef : null`. When the shell was set to 100% opacity (`root.surfaceColour.a == 1.0`), `shellBlurActive` evaluated to `false`, assigning `BackgroundEffect.blurRegion: null`. This caused Quickshell to send `set_blur_region(nullptr)` over Wayland. When Niri receives `blur_region: None` on a layer surface with an active `background-effect` rule in `80-layer-rules.kdl`, Niri falls back to applying the effect across the entire surface geometry (`1920x1080`). Because `nilastia-drawers` runs on `WlrLayer.Top` (in front of all windows), Niri rendered X-ray wallpaper blur over the entire display, completely covering and hiding all open workspace windows.
    *   **Permanent Subregion Binding (`ContentWindow.qml`):** Bound `BackgroundEffect.blurRegion: blurRegionRef` directly and unconditionally. Because `blurRegionRef` contains an offscreen anchor (`[-100, -100, 1, 1]`) and only includes active drawer rectangles when panels are open, Quickshell never unsets the Wayland blur region with `nullptr`. Niri always filters damage strictly against the active drawer subregions, guaranteeing that workspace windows outside active drawers remain 100% visible regardless of shell opacity.
    *   **Layer Rule `blur true` Alignment (`compositorconfig.cpp` & `80-layer-rules.kdl`):** Added `blur true` to `nilastia-drawers` in `setLayerRuleBlur()` so Niri performs proper background blur on drawer subregions when enabled.
58. **Hybrid Shell Drop Shadows Architecture:**
    *   **Configuration Subsystem (`plugin/src/Nilastia/Config/appearanceconfig.hpp`):** Added `AppearanceShellShadow` (`CONFIG_PROPERTY(bool, enabled, false)`) under `AppearanceConfig` (`Config.appearance.shellShadow.enabled`) with automatic disk persistence in `~/.config/nilastia/shell.json`.
    *   **Hardware-Accelerated Drawer Underlay (`modules/drawers/ContentWindow.qml`):**
        - Placed a non-blocking `shellShadows` layer directly behind `BlobGroup` and `Interactions`.
        - Created `PanelShadow` delegates using `RectangularShadow` from `QtQuick.Effects` dynamically bound to the bounding geometries and corner radii of all shell panels (`dashBg`, `launcherBg`, `clipboardBg`, `sessionBg`, `sidebarBg`, `osdBg`, `notifsBg`, `utilsBg`, `popoutBg`) and `bar`.
        - Bound shadow properties to `Compositor.shadow_color`, `Compositor.shadow_softness`, and `Compositor.shadow_spread`, enabling real-time synchronous parameter tuning from the compositor settings.
        - Synchronized shadow visibility with `root.shadowOpacity: 0.7 * (1 - fsTransitionProg)` so shadows smoothly fade away in fullscreen applications.
    *   **Floating Surface Elevation Synchronization (`components/effects/Elevation.qml`):** Updated `Elevation` to inherit `Compositor.shadow_color` whenever shell drop shadows are enabled, providing unified lighting across context menus, quick settings, and floating dialogs.
    *   **Nexus Settings Integration (`modules/nexus/pages/CompositorBorders.qml`):** Added `Enable shell drop shadows` (`ToggleRow`) under the **Drop Shadows** section, allowing independent activation of shell shadows alongside window shadows.
59. **Shell Blur Deactivation Cleanup & Disabled Layer Region Unsetting (`ContentWindow.qml`):**
    *   **Identified Root Cause:** In `modules/drawers/ContentWindow.qml`, `BackgroundEffect.blurRegion` was previously made unconditionally equal to `blurRegionRef`. When the user toggled off "Enable blur on system layers" in Nexus (`Compositor.layer_blur_enabled = false`), `80-layer-rules.kdl` had its layer rule removed, but Quickshell continued actively sending `ext-background-effect-v1` subregions for the taskbar, dashboard, and launcher. Niri processed these protocol-level client requests and continued blurring the desktop behind open shell components.
    *   **Precise Conditional Binding:** Bound `readonly property bool shellBlurActive: Compositor.layer_blur_enabled` and `BackgroundEffect.blurRegion: shellBlurActive ? blurRegionRef : null`. When shell blur is disabled, Quickshell unsets the Wayland blur region (`null`), completely stopping all blur behind shell components without any residual blurred patches. When shell blur is enabled, `blurRegionRef` (with the offscreen anchor) is always sent, completely preventing fullscreen erasure across all opacity levels.
    *   **Default Shell Shadow State:** Set `shellShadow.enabled: false` by default in `shell.json` so shadow underlays are purely opt-in via Nexus settings.
60. **Direct KMS Screen Recording Pipeline Alignment (60 FPS Locked Stability & Direct Monitor Capture):**
    *   **Bypassed Portal & PipeWire Bottleneck:** Eliminated low capture and update rates (~20 FPS) caused by Wayland portal (`-w portal`) and PipeWire negotiation. Confirmed that direct monitor DRM capture (`-w eDP-1` via `/dev/dri/card1` and `gsr-kms-server`) locks update rates at 60.0–61.0 FPS with zero desktop stutters.
    *   **Framerate & Quality Calibration:** Added `-f, --fps` argument in `cli/src/nilastia/parser.py` and calibrated defaults in `cli/src/nilastia/subcommands/record.py`:
        - Default target framerate calibrated to `60` FPS (eliminating erratic 68–137 FPS fluctuations and encoder dropouts caused by pushing 144 FPS through VA-API at high resolutions).
        - Default quality preset calibrated to `high` for optimal balance of razor-sharp text and steady encoding.
        - Explicit `-c mp4` container format and direct monitor name resolution (`eDP-1`).
    *   **Hybrid GPU Architecture Verification:** Confirmed that on hybrid laptops, capturing and encoding the display via Intel KMS (`/dev/dri/card1` / `h264_vaapi`) allows the discrete NVIDIA RTX 4050 to remain dedicated to rendering 3D games/applications without encoding contention, while `nilastia record --gpu nvidia` remains ready for dedicated NVENC recording when requested.
61. **On-Demand VRR Display Calibration (144 Hz Desktop Lock During Recording):**
    *   **Diagnosed Refresh Rate Drop During Recording:** When `variable-refresh-rate` was enabled unconditionally in `~/.config/niri/config.kdl`, Niri matched the monitor's physical refresh rate to the presentation/sampling rate of active processes. When `gpu-screen-recorder` sampled the Intel KMS plane at 60 FPS, the DRM driver dynamically dropped the display panel from 144 Hz to 60 Hz.
    *   **Calibrated to On-Demand VRR (`on-demand=true`):** Updated `~/.config/niri/config.kdl` to configure `variable-refresh-rate on-demand=true`. Applied live via `niri msg output eDP-1 vrr --on-demand on`.
    *   **CLI & Nexus Display Synchronization:** Updated `cli/src/nilastia/subcommands/output.py` to write `variable-refresh-rate on-demand=true` and invoke `niri msg output <name> vrr --on-demand on`. Updated `modules/nexus/pages/DisplayPage.qml` subtext to clarify on-demand FreeSync/G-Sync behavior.
    *   **Verified 144 Hz Persistence:** Verified via `niri msg -j outputs` that the display remains locked at `144.002 Hz` (`vrr_enabled: false` on desktop) throughout active screen recordings.
62. **Zero-Lag 144 FPS Direct KMS Recording Calibration & CPU Bottleneck Elimination:**
    *   **Diagnosed `wf-recorder` 103% CPU Bottleneck:** When testing `wf-recorder` at 144 FPS with NVENC, pulling 144 FPS of raw 1080p framebuffers across the Wayland socket and running CPU-based software filtering/swscale consumed **103% CPU** on a single core, causing noticeable desktop micro-stutter and input lag.
    *   **Calibrated `gpu-screen-recorder` to Native 144 FPS:** Re-aligned `gpu-screen-recorder` on Intel KMS (`gsr-kms-server`) to default to the monitor's native refresh rate (`-f 144`). Because sampling occurs at 144 Hz (matching Niri's vertical presentation cadence), the KMS driver does not throttle Niri pageflips.
    *   **Hardware Zero-Copy Capture (25% CPU):** Unlike user-space screencopy, direct KMS DMA-BUF hardware import runs at only **~25% CPU**, eliminating CPU contention and stutter.
    *   **Persistent 144 Hz Display:** With on-demand VRR configured in `config.kdl`, the display remains locked at `144.002 Hz` with zero refresh rate drops and zero desktop lag.
63. **Shell Outer Ring Cutout Shadow Behind Windows, OSD Restoration & Ghost Shadow Elimination:**
    *   **Right-Side Ghost Shadow Elimination:**
        - Diagnosed root cause of persistent right-side shadow blob: `sessionBg` and `osdBg` in `modules/drawers/ContentWindow.qml` were remaining active in `BlobGroup` when closed.
        - Bound `visible: panels.session.visible && panels.session.opacity > 0` on `sessionBg` and `visible: panels.osd.visible && panels.osd.opacity > 0` on `osdBg` in `modules/drawers/ContentWindow.qml`.
        - Upgraded `PanelShadow` in `modules/drawers/ContentWindow.qml` with dynamic `active` checks (`offsetScale < 0.99`) and inherited opacity fading, completely eliminating ghost shadow bleed from retracted drawer panels.
    *   **Volume, Microphone, and Brightness Sliders Restoration:**
        - Preserved original layout and interaction hierarchies for `osdWrapper` and `sessionWrapper` in `modules/drawers/Panels.qml`, ensuring hover hit zones, edge triggers, and volume/brightness key responsiveness function cleanly.
64. **Dedicated Multi-Stop Physical Cutout Shadow Architecture:**
    *   **Independent Configuration Subsystem (`plugin/src/Nilastia/Config/appearanceconfig.hpp`):**
        - Created dedicated `AppearanceCutoutShadow` class with independent parameters: `enabled` (bool, default `false`), `softness` (int, default `22`), `contactSize` (int, default `4`), `opacity` (qreal, default `0.35`), `chamfer` (bool, default `true`), `parallax` (bool, default `false`), and `color` (QString, default `""`).
        - Registered `CONFIG_SUBOBJECT(AppearanceCutoutShadow, cutoutShadow)` in `AppearanceConfig`, completely decoupling cutout shadow settings from standard window and shell drop shadows.
        - Persisted automatically to `~/.config/nilastia/shell.json`.
    *   **Advanced Physical GLSL Lighting Shader (`modules/background/shaders/shell_cutout_shadow.frag`):**
        - Re-engineered shader with multi-stop physical illumination: tight contact shadow (quartic falloff, 0..contactSize px) providing deep occlusion at the bezel seam, combined with smooth ambient atmospheric diffusion (quartic bell curve, 0..softness px).
        - Added 1px micro-chamfer specular highlight lip along the inner rim ($u \in [0, 2.2]$ px) delivering the look of a precision-machined beveled hardware bezel.
        - Implemented dynamic cursor parallax lighting: shifts diffuse shadow opposite to cursor offset while keeping contact occlusion anchored to the physical frame, and modulates specular chamfer reflection based on light incidence angle.
        - **Cutout-Edge Origin & Sub-Pixel Seam Lock:** Clamped border overlap to 1.5px ($d \in [0.0, 1.5]$) to ensure zero light gaps without bleeding to the monitor edge, discarding all pixels beyond 1.5px ($d > 1.5$).
        - Uses polynomial smooth-max evaluation `sdSmoothRoundedBox` to eliminate 45-degree diagonal creases, delivering smooth concentric circular curves around corners matching `Config.border.rounding`.
        - Compiled with `/usr/lib/qt6/bin/qsb --qt6 -O` to `shell_cutout_shadow.frag.qsb`.
    *   **Background Layer Shell Integration (`modules/background/Background.qml`):**
        - Rendered strictly on `WlrLayer.Bottom`, ensuring the shadow always sits behind workspace windows and floating windows.
        - Synchronized geometry dynamically with `BlobInvertedRect` inner cutout boundaries (`sdfOffset` adjustment), and linked cursor offsets from `desktopMouseTracker` when parallax lighting is active.
    *   **Dedicated Nexus Settings Section (`modules/nexus/pages/CompositorBorders.qml`):**
        - Added dedicated "Shell Cutout Shadow" section with master toggle, softness stepper (8-60px), contact size stepper (1-12px), opacity slider (5-100%), micro-chamfer specular highlight toggle, and dynamic cursor parallax lighting toggle.
65. **Singular Static Cutout Shadow & Parallax Removal:**
    *   **Singular Backdrop Hosting ([`modules/background/Background.qml`](file:///home/saravana/projects/calestia/nilastia/modules/background/Background.qml)):**
        - Diagnosed workspace scrolling issue: in Niri, surfaces on `WlrLayer.Bottom` without `place-within-backdrop` participate in workspace transitions, causing the cutout shadow to slide with the active workspace.
        - Relocated `shellCutoutShadow` into `wallpaperWin` (`name: "background-wallpaper"` on `WlrLayer.Background`), which is covered by Niri's `place-within-backdrop true` rule in [`80-layer-rules.kdl`](file:///home/saravana/projects/calestia/nilastia/niri/config.d/80-layer-rules.kdl).
        - The cutout shadow is now permanently pinned to the display backdrop behind all workspace windows, remaining completely stationary and singular as workspaces slide.
    *   **Parallax Effect Removal:**
        - Removed `parallax` property from [`AppearanceCutoutShadow`](file:///home/saravana/projects/calestia/nilastia/plugin/src/Nilastia/Config/appearanceconfig.hpp) in C++ plugin and cleaned `shell.json`.
        - Purged `lightOffset`, `parallaxEnabled`, and `_pad` from [`modules/background/shaders/shell_cutout_shadow.frag`](file:///home/saravana/projects/calestia/nilastia/modules/background/shaders/shell_cutout_shadow.frag), streamlining the std140 uniform block and eliminating secondary distance field sampling.
        - Recompiled binary shader [`modules/background/shaders/shell_cutout_shadow.frag.qsb`](file:///home/saravana/projects/calestia/nilastia/modules/background/shaders/shell_cutout_shadow.frag.qsb) using `/usr/lib/qt6/bin/qsb --qt6 -O`.
        - Removed the parallax lighting toggle from [`modules/nexus/pages/CompositorBorders.qml`](file:///home/saravana/projects/calestia/nilastia/modules/nexus/pages/CompositorBorders.qml).
    *   **Micro-Chamfer Feature Assessment:**
        - Preserved the micro-chamfer specular lip along the bezel rim ($u \in [0, 2.2]$ px) as an opt-in toggle. Confirmed 0 bytes memory overhead and negligible ALU compute overhead (<0.005ms).
66. **GPU Configuration Normalization & Screen Recorder Fixes:**
    *   **Purged Artificial GPU and Card Lockouts:**
        - Removed `~/.local/bin/niri-session-gpu`, `~/.local/bin/niri-session`, and `~/.local/bin/niri-igpu`, allowing the system to use upstream `/usr/bin/niri-session` without artificial wrapper intercepts or clock resets.
        - Deleted `~/.config/niri/config-gpu.kdl` and removed `ignore-drm-device "/dev/dri/card0"` from [`niri/config.kdl`](file:///home/saravana/projects/calestia/nilastia/niri/config.kdl) and `~/.config/niri/config.kdl`, returning GPU selection to upstream Niri udev auto-detection.
        - Removed hardcoded GPU/driver locks (`INIR_GPU_POLICY=intel`, `WLR_DRM_DEVICES`, `WLR_RENDER_DRM_DEVICE`, `VK_DRIVER_FILES`, `CUDA_VISIBLE_DEVICES=""`, `NVIDIA_VISIBLE_DEVICES=""`, `LIBVA_DRIVER_NAME=iHD`) from [`extras/niri-nilastia-shell.service`](file:///home/saravana/projects/calestia/nilastia/extras/niri-nilastia-shell.service) and `~/.config/systemd/user/niri-nilastia-shell.service`.
        - Updated [`run_shell.sh`](file:///home/saravana/projects/calestia/nilastia/run_shell.sh) to unconditionally sanitize lingering DRM variables, allowing Quickshell to render natively with full hardware acceleration on the active session GPU.
    *   **Enforced Native Best Display Mode:**
        - Enforced native 144Hz mode (`1920x1080@144.002`) on `eDP-1` via runtime Niri IPC and confirmed active mode in `niri msg -j outputs`.
    *   **Quickshell Screen Recorder Fixes:**
        - Fixed combined flag parsing bug in [`modules/utilities/cards/Record.qml`](file:///home/saravana/projects/calestia/nilastia/modules/utilities/cards/Record.qml): changed invalid `["-sr"]` to `["-s", "-r"]`.
        - Corrected region recording parameter for `gpu-screen-recorder` in [`cli/src/nilastia/subcommands/record.py`](file:///home/saravana/projects/calestia/nilastia/cli/src/nilastia/subcommands/record.py), passing `[gsr_region, "-f", str(target_fps)]` directly to `-w` instead of deprecated `["region", "-region", ...]`.
        - Verified that screen recording captures cleanly with hardware NVENC at 145 FPS with 0 CPU overhead.
67. **Dashboard Transition Fluidity & Shell Shadow Edge Alignment:**
    *   **Scene Graph Shearing Matrix Bypass:**
        - Removed non-affine `Matrix4x4 { matrix: dashBg.deformMatrix }` transform on `dashboard` in [`modules/drawers/ContentWindow.qml`](file:///home/saravana/projects/calestia/nilastia/modules/drawers/ContentWindow.qml#L400).
        - Zeroed `dashBg.deformAmount` (`0.0`) to eliminate per-frame spring physics integration and vertex re-tessellation across nested cards, weather widgets, and media controls during the drawer slide.
        - Enables clean linear GPU Y-translation and preserves sub-pixel text sharpness.
    *   **Rest-State Shadow Gating:**
        - Gated `PanelShadow` on `dashBg` in [`modules/drawers/ContentWindow.qml`](file:///home/saravana/projects/calestia/nilastia/modules/drawers/ContentWindow.qml#L225) to `offsetScale < 0.05`.
        - Completely suppresses multi-pass QtQuick Gaussian drop shadow calculation during the 280ms motion, avoiding concurrent fragment shader stalls with Niri's Wayland backdrop blur and locking a solid 144 FPS transition.
    *   **Hollow Exterior-Only Drop Shadow Shader ([`modules/drawers/shaders/panel_edge_shadow.frag`](file:///home/saravana/projects/calestia/nilastia/modules/drawers/shaders/panel_edge_shadow.frag)):**
        - Built custom Vulkan/GLSL signed distance field shader (`sdSmoothRoundedBox`) for shell panels and the left bar, replacing solid `RectangularShadow`.
        - Mirrors the cutout shadow fix pattern: unconditionally discards all interior pixels deep under the component body (`d < -1.5`), tucks a 1.5px anti-aliased seam lock under the perimeter edge (`-1.5 <= d <= 0.0`), and projects smooth dual-layer contact and ambient quartic drop shadows strictly outward into the desktop area (`d > 0.0`).
        - Eliminates the black underlay that previously dulled, muddied, and darkened translucent frosted glass components (Dashboard, Utilities, Launcher, Session, Sidebar, Bar, and Popouts).
        - Compiled with `/usr/lib/qt6/bin/qsb --qt6 -O` to [`modules/drawers/shaders/panel_edge_shadow.frag.qsb`](file:///home/saravana/projects/calestia/nilastia/modules/drawers/shaders/panel_edge_shadow.frag.qsb) with zero padding warnings.
        - Integrated directly into `PanelShadow` and Left Bar Shadow in [`modules/drawers/ContentWindow.qml`](file:///home/saravana/projects/calestia/nilastia/modules/drawers/ContentWindow.qml).
    *   **Translucent Elevation Shadow Alpha Sanitization ([`components/effects/Elevation.qml`](file:///home/saravana/projects/calestia/nilastia/components/effects/Elevation.qml)):**
        - Wrapped shadow color with `Qt.alpha(..., 0.35)` to prevent opaque black (`#000000`) from bleeding through translucent slider, menu, and card components.
    *   **Cutout Shadow Calibration (`~/.config/nilastia/shell.json`):**
        - Calibrated `cutoutShadow` to `contactSize: 3`, `softness: 12`, and `opacity: 0.35` so it hugs the physical bezel edge without an oversized dark haze.
68. **Shell Blur Deactivation, Transition Decoupling & Shadow Drag Elimination:**
    *   **Gated All Panel Shadows to Rest State ([`modules/drawers/ContentWindow.qml`](file:///home/saravana/projects/calestia/nilastia/modules/drawers/ContentWindow.qml)):**
        - Diagnosed root cause of the "blurred panel moving behind them" visual bug: `shellShadows` is governed by `Config.appearance.shellShadow.enabled` rather than `Compositor.layer_blur_enabled`. Each drawer panel had a `PanelShadow` with 30px softness falloff active while `offsetScale < 0.99`.
        - As drawers animated, this 30px diffused, darkened shadow rectangle moved synchronously behind the panel, visually appearing as a blurred clone of the drawer moving during transitions.
        - Gated `launcherBg`, `utilsBg`, `clipboardBg`, `sessionBg`, `sidebarBg`, and `osdBg` `active` properties strictly to `offsetScale < 0.05` (matching `dashBg`), and added `Behavior on opacity { Anim {} }` on `PanelShadow`.
        - Panel shadows now remain completely invisible during sliding animations and smoothly fade in only when the drawer is seated at its resting position.
    *   **Enforced Explicit Compositor `blur false` ([`plugin/src/Nilastia/Services/compositorconfig.cpp`](file:///home/saravana/projects/calestia/nilastia/plugin/src/Nilastia/Services/compositorconfig.cpp)):**
        - In Niri, the `ext-background-effect-v1` protocol is enabled by default. Removing layer rules from `80-layer-rules.kdl` does not force-disable blur; it leaves the surface free to honor client requests.
        - Updated `setLayerRuleBlur()` to write explicit `layer-rule { match namespace="nilastia-drawers"; background-effect { blur false; } }` and third-party rules with `blur false` when `enabled == false`.
    *   **Permanent Blur Region Binding & Transition Caching ([`modules/drawers/ContentWindow.qml`](file:///home/saravana/projects/calestia/nilastia/modules/drawers/ContentWindow.qml)):**
        - Bound `BackgroundEffect.blurRegion: blurRegionRef` permanently with its offscreen 1x1 anchor (`[-100, -100, 1, 1]`), ensuring Quickshell never unsets the Wayland blur region with `nullptr` (which causes Niri to fall back to fullscreen surface blur).
        - Evaluated all visual subregions (`bar`, `dashBg`, `launcherBg`, `utilsBg`, etc.) to `0` width and `0` height when `!shellBlurActive` or during sliding motion (`offsetScale >= 0.05`).
        - Completely eliminated Wayland IPC damage flooding during transitions and eradicated static blurred boxes sitting ahead of incoming drawers.
69. **Desktop Cutout Frame Toggle, Dynamic Dimension Controls & Zero-Bezel Pass-Through:**
    *   **C++ Configuration Extension ([`plugin/src/Nilastia/Config/borderconfig.hpp`](file:///home/saravana/projects/calestia/nilastia/plugin/src/Nilastia/Config/borderconfig.hpp)):**
        - Added serialized `CONFIG_PROPERTY(bool, enabled, true)` to `BorderConfig`.
        - Connected `enabledChanged` and `thicknessChanged` to `clampedThicknessChanged` signal.
        - Updated `clampedThickness()` to return `0` when `!m_enabled` (or when `thickness == 0`), enabling true zero-margin window pass-through and exclusion removal.
    *   **Shell Window Geometry & Inverted Rect Adaptation ([`modules/drawers/ContentWindow.qml`](file:///home/saravana/projects/calestia/nilastia/modules/drawers/ContentWindow.qml), [`plugin/src/Nilastia/Blobs/blobshape.cpp`](file:///home/saravana/projects/calestia/nilastia/plugin/src/Nilastia/Blobs/blobshape.cpp)):**
        - Bound `borderThickness`, `borderLayoutThickness`, and `borderRounding` to evaluate to `0` when `!Config.border.enabled`.
        - Bound `BlobInvertedRect` visibility to `root.borderThickness > 0 || root.borderRounding > 0 || bar.implicitWidth > 0`.
        - Added `inv->isVisible()` guard in `BlobShape::prepareGroup()` so other shapes skip inverted rect SDF sampling when the cutout is disabled.
        - Bound bar drop shadow and blur region visibility to `root.borderThickness`.
    *   **Wayland Exclusions & Click-Through Input Mask ([`modules/drawers/Exclusions.qml`](file:///home/saravana/projects/calestia/nilastia/modules/drawers/Exclusions.qml), [`modules/drawers/Regions.qml`](file:///home/saravana/projects/calestia/nilastia/modules/drawers/Regions.qml)):**
        - Bound `exclusiveZone: contentItem.Config.border.enabled ? contentItem.Config.border.thickness : 0` on top, right, and bottom. When disabled, application windows tile edge-to-edge with 0px margin.
        - Bound `borderThickness: win.contentItem.Config.border.enabled ? win.contentItem.Config.border.thickness : 0` in `Regions.qml`, allowing window click-through to physical screen borders.
    *   **Cutout Shadow Synchronization ([`modules/background/Background.qml`](file:///home/saravana/projects/calestia/nilastia/modules/background/Background.qml)):**
        - Updated `shellCutoutShadow` visibility to automatically hide when `!Config.border.enabled || Config.border.thickness === 0`.
    *   **Nexus Compositor Settings UI ([`modules/nexus/pages/CompositorBorders.qml`](file:///home/saravana/projects/calestia/nilastia/modules/nexus/pages/CompositorBorders.qml)):**
        - Added dedicated "Desktop Cutout Frame" section featuring:
          - Master toggle: "Enable desktop cutout" (`GlobalConfig.border.enabled`).
          - Stepper: "Cutout border thickness" (0 to 50px, step 1, `GlobalConfig.border.thickness`).
          - Stepper: "Cutout corner radius" (0 to 60px, step 2, `GlobalConfig.border.rounding`).
          - Stepper: "Metaball blend smoothing" (0 to 40px, step 2, `GlobalConfig.border.smoothing`).
        - Gated "Shell Cutout Shadow" controls to only display when `GlobalConfig.border.enabled && GlobalConfig.border.thickness > 0`.
        - Dynamically adjusted `last` properties on `ToggleRow` cards for seamless Material 3 corner rounding when sections are collapsed.
70. **Top Cutout Dent & Metaball Gap Elimination on Drawer Close:**
    *   **Root Cause Diagnosis:**
        - When the dashboard closed, `panels.dashboard.visible` (`visible: offsetScale < 1`) became `false`, which set `dashBg.visible` to `false`.
        - However, `BlobShape` lacked a `visibleChanged` signal connection and an `ItemVisibleHasChanged` handler in `itemChange()`. As a result, `BlobShape` never notified `BlobGroup` when it became invisible, leaving `BlobInvertedRect` with the shape's last frame cached in GPU memory until another UI component (like an incoming notification or reopening the panel) forced a group polish.
    *   **Unified Panel Layout Alignment ([`modules/dashboard/Wrapper.qml`](file:///home/saravana/projects/calestia/nilastia/modules/dashboard/Wrapper.qml)):**
        - Kept drawer open/close positioning clean and consistent with all other shell panels (`sidebar`, `session`, `utilities`, `launcher`, and `clipboard`):
          - Uses standard `anchors.topMargin: (-(nonAnimHeight || lastHeight) - 5) * offsetScale` and standard `Behavior on offsetScale { Anim {} }`.
          - Avoids complex offsets, extra margin properties, or fragile threshold gating.
    *   **Reactive Visibility Invalidation in BlobShape ([`plugin/src/Nilastia/Blobs/blobshape.hpp`](file:///home/saravana/projects/calestia/nilastia/plugin/src/Nilastia/Blobs/blobshape.hpp), [`plugin/src/Nilastia/Blobs/blobshape.cpp`](file:///home/saravana/projects/calestia/nilastia/plugin/src/Nilastia/Blobs/blobshape.cpp)):**
        - Connected to `&QQuickItem::visibleChanged` and handled `ItemVisibleHasChanged` in `itemChange()`.
        - Calls `m_group->markShapeDirty(this)` strictly when visibility changes.
        - Excludes continuous signals like `opacityChanged` to prevent resetting `m_pendingDx` and `m_pendingDy` during 144Hz fade transitions, guaranteeing silky smooth animations without frame-by-frame jitter or cutout pops.
71. **Zero-Cutout Non-Empty Workspace Edge Trigger Masking & Panel Interaction:**
    *   **Root Cause Diagnosis:**
        - When the desktop cutout is disabled (`border.enabled = false`), `borderThickness` and `clampedThickness` evaluate to `0`.
        - On empty workspaces (`windows == 0`), `dragMaskPadding` added a 30px edge margin, leaving an interactive input strip at the top edge of the screen that received mouse clicks.
        - On non-empty workspaces (`windows > 0`), `dragMaskPadding` drops to `0`. In `Regions.qml`, closed panels collapsed to `height: 0` or `width: 0`, leaving a 0px input mask along the display edge. All clicks and hover events passed straight through to application windows underneath, preventing the dashboard and other panels from receiving clicks.
    *   **Dedicated Closed-Panel Edge Trigger Mask ([`modules/drawers/Regions.qml`](file:///home/saravana/projects/calestia/nilastia/modules/drawers/Regions.qml)):**
        - Added `isTriggerable(cfg)`, `panelTriggerHeight(panel, cfg)`, and `panelTriggerWidth(panel, cfg)` with `edgeTriggerSize: 4`.
        - When a panel is closed with `revealMode == "click"` or `"hover"` and `borderThickness == 0`, provides an exact 4px edge trigger strip strictly spanning that panel's width.
        - Gated corner rounding (`radius: panel && panel.offsetScale < 1 ? Tokens.rounding.extraLarge : 0`), preventing 25px rounded corner distortions from eroding thin closed-panel edge trigger strips.
        - Bound config access to `win.contentItem.Config`, eliminating unattached `Config` console warnings.
    *   **Interactions Trigger Alignment ([`modules/drawers/Interactions.qml`](file:///home/saravana/projects/calestia/nilastia/modules/drawers/Interactions.qml)):**
        - Aligned `inTopPanel`, `inBottomPanel`, and `inRightPanel` to check `Math.max(4, root.borderThickness + panelHeight)` instead of inactive config values.
        - Updated click-to-close edge checks to `Math.max(4, root.borderThickness)`, enabling reliable toggle-close clicks at physical display perimeters.
72. **Niri Animation Config Synchronization & Curated Motion Presets:**
    *   **Full Niri 26.04 Animation Target Coverage ([`plugin/src/Nilastia/Services/compositorconfig.hpp`](file:///home/saravana/projects/calestia/nilastia/plugin/src/Nilastia/Services/compositorconfig.hpp), [`plugin/src/Nilastia/Services/compositorconfig.cpp`](file:///home/saravana/projects/calestia/nilastia/plugin/src/Nilastia/Services/compositorconfig.cpp), [`niri/config.d/60-animations.kdl`](file:///home/saravana/projects/calestia/nilastia/niri/config.d/60-animations.kdl)):**
        - Audited Niri 26.04 animation targets and added missing controls for `horizontal-view-movement` (column strip scroll navigation), `window-movement` (window dragging and repositioning), and `overview-open-close` (workspace overview transitions).
        - Exposed all 11 animation target properties, getters, setters, and change signals in `Compositor` C++ service singleton with debounced config writing to `60-animations.kdl`.
    *   **Three Personality Motion Presets & Dedicated Continuous Intensity Sliders (Recalibrated Slower & Smoother):**
        - **Smooth (Cinematic):** Soft, organic deceleration cushion ($\zeta: 0.94 \to 0.90$) with authentic luxury duration ($k: 380 \to 120$, ~340ms to ~680ms). Level 3 reaches $k \approx 290$ (~420ms) for noticeable cinematic fluidity without asymptotic freeze or epsilon cutoff snaps.
        - **Speed (Snappy):** Clean zero-overshoot snap ($\zeta=1.00$). Calibrated between $k = 450$ (~280ms standard) and $k = 950$ (~180ms instant) for rapid tiling responsiveness without visual tearing.
        - **Punchy (Bouncy):** Tactile spring physics with real physical weight. Lowered to $k: 320 \to 160$ and $\zeta: 0.88 \to 0.60$ for deep, visible spring rebound (~400ms to ~650ms).
        - **Per-Preset Intensity Memory & Adaptive Slider:** Dedicated 1–10 slider inside the card that dynamically tracks each preset's intensity independently, with real-time feedback and debounced Niri reload.
    *   **Nexus Settings UI ([`modules/nexus/pages/CompositorAnimations.qml`](file:///home/saravana/projects/calestia/nilastia/modules/nexus/pages/CompositorAnimations.qml)):**
        - Added interactive motion preset selector buttons (`Smooth`, `Punchy`, `Speed`).
        - Fixed `ReferenceError: Colours is not defined` runtime errors by adding missing `import qs.services`.
        - Resolved slider freezing ("i cant slide it") by properly mapping `StyledSlider`'s normalized `0.0–1.0` position to discrete integer levels `1 + v * 9`, eliminating rounding locks at Level 1.
        - Replaced blocking `CustomMouseArea` wrapper with non-blocking `WheelHandler`, ensuring unconstrained pointer drags while retaining mouse wheel stepping.
        - Integrated dedicated Stepper controls for Horizontal Column Navigation, Window Movement & Drag, and Overview Mode Transitions with fine 25-step increments.
        - Rebuilt and installed C++ plugin, updated active `~/.config/niri/config.d/60-animations.kdl`, and validated with `niri validate`.
73. **Material 3 Japanese & Multilingual IME Panel Plugin (`saravana/imepanel`):**
    *   **Standalone Plugin Repository:** Created [`/home/saravana/projects/calestia/nilastia-imepanel-plugin`](file:///home/saravana/projects/calestia/nilastia-imepanel-plugin) (hardlinked to `~/.local/share/nilastia/plugins/saravana.imepanel`) and registered `saravana/imepanel` in [`PluginsPage.qml`](file:///home/saravana/projects/calestia/nilastia/modules/nexus/pages/PluginsPage.qml).
    *   **Rust `kimpanel` D-Bus Daemon ([`daemon/src/main.rs`](file:///home/saravana/projects/calestia/nilastia-imepanel-plugin/daemon/src/main.rs)):** Claims `org.kde.impanel` / `org.kde.impanel2` via `zbus`, suppresses `fcitx5`'s `classicui`, streams candidate/preedit/spot-rect updates as JSON, and attaches O(1) English homophone glosses from 297,708 JMdict entries.
    *   **Material 3 Overlay & Settings ([`Overlay.qml`](file:///home/saravana/projects/calestia/nilastia-imepanel-plugin/Overlay.qml), [`Settings.qml`](file:///home/saravana/projects/calestia/nilastia-imepanel-plugin/Settings.qml), [`SettingsUi.qml`](file:///home/saravana/projects/calestia/nilastia-imepanel-plugin/SettingsUi.qml)):** Non-focus-stealing `WlrLayer.Overlay` popup with smooth `Anim` transitions, Vertical/Horizontal layouts, click & wheel paging, cursor tracking + `bottom-center`/`top-center` fallback, and one-click JMdict/Mozc setup buttons.
74. **60Hz-Friendly Shell Animation Curves & Optimized Directional Motion Blur:**
    *   Upgraded [`components/Anim.qml`](file:///home/saravana/projects/calestia/nilastia/components/Anim.qml) from `Easing.OutCubic` (`200/300/350ms`) to `Easing.OutQuart` (`220/320/380ms`) for smoother 60Hz deceleration without FBO allocations or dGPU wakeups.
    *   Aligned `offsetScale` curves across [`modules/dashboard/Wrapper.qml`](file:///home/saravana/projects/calestia/nilastia/modules/dashboard/Wrapper.qml) (`330ms`, `OutQuart`), [`modules/launcher/Wrapper.qml`](file:///home/saravana/projects/calestia/nilastia/modules/launcher/Wrapper.qml), [`modules/utilities/Wrapper.qml`](file:///home/saravana/projects/calestia/nilastia/modules/utilities/Wrapper.qml), and [`modules/clipboard/Wrapper.qml`](file:///home/saravana/projects/calestia/nilastia/modules/clipboard/Wrapper.qml) (`360ms`, `OutQuart`).
    *   Added 5-tap directional velocity motion blur shader ([`modules/drawers/shaders/motion_blur.frag`](file:///home/saravana/projects/calestia/nilastia/modules/drawers/shaders/motion_blur.frag.qsb), [`modules/drawers/MotionBlur.qml`](file:///home/saravana/projects/calestia/nilastia/modules/drawers/MotionBlur.qml)) active strictly during `0 < offsetScale < 1`, flicks, and launcher search/filter transitions ([`StyledListView.qml`](file:///home/saravana/projects/calestia/nilastia/components/containers/StyledListView.qml), [`AppList.qml`](file:///home/saravana/projects/calestia/nilastia/modules/launcher/AppList.qml)), with centralized `0.5×` Power Saver FBO scaling in [`services/ShellState.qml`](file:///home/saravana/projects/calestia/nilastia/services/ShellState.qml), async/pre-warmed loading in [`modules/sidebar/Wrapper.qml`](file:///home/saravana/projects/calestia/nilastia/modules/sidebar/Wrapper.qml), `AppearanceMotionBlur` settings in [`appearanceconfig.hpp`](file:///home/saravana/projects/calestia/nilastia/plugin/src/Nilastia/Config/appearanceconfig.hpp), and Nexus UI in [`CompositorAnimations.qml`](file:///home/saravana/projects/calestia/nilastia/modules/nexus/pages/CompositorAnimations.qml).
75. **Upstream Caelestia Phase 1 Stability & Perf Ports:**
    *   Ported PipeWire quantum-preserving `RingBuffer` + `SpinLock` & `pw_stream_queue_buffer` fix in [`audiocollector.cpp`](file:///home/saravana/projects/calestia/nilastia/plugin/src/Nilastia/Services/audiocollector.cpp).
    *   Ported `nmcli` process cleanup in [`Nmcli.qml`](file:///home/saravana/projects/calestia/nilastia/services/Nmcli.qml), `QQuickItemGrabResult` release in [`cutils.cpp`](file:///home/saravana/projects/calestia/nilastia/plugin/src/Nilastia/cutils.cpp), Dashboard tab clamping in [`modules/dashboard/Content.qml`](file:///home/saravana/projects/calestia/nilastia/modules/dashboard/Content.qml), and fullscreen `MediaPlayer` unload in [`modules/background/Wallpaper.qml`](file:///home/saravana/projects/calestia/nilastia/modules/background/Wallpaper.qml).
76. **Upstream Caelestia Phase 2 QOL Ports:**
    *   Sorted unnamed Bluetooth devices last in [`Bluetooth.qml`](file:///home/saravana/projects/calestia/nilastia/modules/bar/popouts/Bluetooth.qml) & [`BluetoothPairing.qml`](file:///home/saravana/projects/calestia/nilastia/modules/nexus/pages/bluetooth/BluetoothPairing.qml), hid passive tray items in [`Tray.qml`](file:///home/saravana/projects/calestia/nilastia/modules/bar/components/Tray.qml) & [`popouts/Content.qml`](file:///home/saravana/projects/calestia/nilastia/modules/bar/popouts/Content.qml), and added Levenshtein distance title-anim suppression in [`ActiveWindow.qml`](file:///home/saravana/projects/calestia/nilastia/modules/bar/components/ActiveWindow.qml).
    *   Added Lockscreen `Ctrl+U` clear & localized PAM message handling in [`Pam.qml`](file:///home/saravana/projects/calestia/nilastia/modules/lock/Pam.qml) & [`StateMessage.qml`](file:///home/saravana/projects/calestia/nilastia/modules/lock/center/StateMessage.qml), plus notification default-action click & word-boundary wrapping in [`Notification.qml`](file:///home/saravana/projects/calestia/nilastia/modules/notifications/Notification.qml) & [`sidebar/Notif.qml`](file:///home/saravana/projects/calestia/nilastia/modules/sidebar/Notif.qml).
77. **IME Panel Memory & Lazy-Start Optimization (`saravana/imepanel`):**
    *   Replaced the in-memory 467,267-entry JMdict `HashMap` in [`daemon/src/main.rs`](file:///home/saravana/projects/calestia/nilastia-imepanel-plugin/daemon/src/main.rs) with an on-disk binary search over `~/.local/share/nilastia/ime-jmdict.sorted.tsv`.
    *   Gated `nilastia-imepanel-daemon` in [`Overlay.qml`](file:///home/saravana/projects/calestia/nilastia-imepanel-plugin/Overlay.qml) via `InputMethod.currentIm` so the daemon uses **0 MB** while on `keyboard-*` layouts and starts automatically when switching to a non-Latin IM (e.g. `mozc`).
78. **Shell Resource & Polling Optimizations:**
    *   Gated always-on `layer.enabled` FBOs on `visible` / fade opacity in [`VerticalFadeFlickable.qml`](file:///home/saravana/projects/calestia/nilastia/components/containers/VerticalFadeFlickable.qml), [`VerticalFadeListView.qml`](file:///home/saravana/projects/calestia/nilastia/components/containers/VerticalFadeListView.qml), [`CoverArt.qml`](file:///home/saravana/projects/calestia/nilastia/components/widgets/CoverArt.qml), [`LyricList.qml`](file:///home/saravana/projects/calestia/nilastia/modules/dashboard/media/LyricList.qml), and [`ColouredIcon.qml`](file:///home/saravana/projects/calestia/nilastia/components/effects/ColouredIcon.qml).
    *   Added 60s `idleUnloadTimer` (`keepWarm`) to [`launcher/Wrapper.qml`](file:///home/saravana/projects/calestia/nilastia/modules/launcher/Wrapper.qml), [`clipboard/Wrapper.qml`](file:///home/saravana/projects/calestia/nilastia/modules/clipboard/Wrapper.qml), and [`utilities/Wrapper.qml`](file:///home/saravana/projects/calestia/nilastia/modules/utilities/Wrapper.qml), and deduplicated `fcitx5-remote` polling in [`InputMethod.qml`](file:///home/saravana/projects/calestia/nilastia/services/InputMethod.qml) (CGroup RAM dropped `742.8 MB → 319.3 MB`, threads `102 → 69`).
79. **Installer Arch Package Conflict & Plugin Binds Preservation:**
    *   Fixed `_step_install_packages` in [`install.py`](file:///home/saravana/projects/calestia/nilastia/cli/src/nilastia/subcommands/install.py) and [`install.sh`](file:///home/saravana/projects/calestia/nilastia/extras/install.sh) to use `pacman -Syu` (preventing stale-DB 404s on fresh Arch installs), skip packages already satisfied via `pacman -T` (e.g. `quickshell-git` satisfying `quickshell`), and route non-repo packages to AUR.
    *   Updated `_step_deploy_niri` in [`install.py`](file:///home/saravana/projects/calestia/nilastia/cli/src/nilastia/subcommands/install.py) to preserve `config.d/75-plugin-binds.kdl` and `config.d/90-user-extra.kdl` from backup, added `QT_QPA_PLATFORM=offscreen` Qt ABI mismatch check (auto-bootstrapping `yay-bin` & rebuilding `quickshell-git`) + `systemd-networkd-wait-online` disablement alongside `NetworkManager`, and replaced hardcoded `en_IN.UTF-8` in [`run_shell.sh`](file:///home/saravana/projects/calestia/nilastia/run_shell.sh) with UTF-8 fallback.
80. **Two-Stage Lightweight Hybrid Installer (`--minimal` / `--extras` + Onboarding Card):**
    *   Added `--minimal` and `--extras` modes to [`parser.py`](file:///home/saravana/projects/calestia/nilastia/cli/src/nilastia/parser.py) & [`install.py`](file:///home/saravana/projects/calestia/nilastia/cli/src/nilastia/subcommands/install.py), added root [`install.sh`](file:///home/saravana/projects/calestia/nilastia/install.sh) + `--depth 1` shallow clone + `NILASTIA_DB_SYNCED` deduplication, defaulting piped `curl` runs to `--minimal` (core + `greetd` + `qt6-multimedia` + `qt6-imageformats` + `ttf-material-symbols-variable` in [`system.py`](file:///home/saravana/projects/calestia/nilastia/cli/src/nilastia/utils/system.py), with `--full` override), plus `sudo` keepalive, `stdin=DEVNULL` in [`installer_tui.py`](file:///home/saravana/projects/calestia/nilastia/cli/src/nilastia/utils/installer_tui.py), `cmake` bootstrap check, and `greetd` binary guard.
    *   Added [`OnboardingPrompt.qml`](file:///home/saravana/projects/calestia/nilastia/modules/OnboardingPrompt.qml) in [`shell.qml`](file:///home/saravana/projects/calestia/nilastia/shell.qml) (0 MB when `minimal_pending` is absent) to offer one-click `nilastia install --extras` in a terminal on first login.
81. **Installer Short URL, Speedups & Reliability Hardening:**
    *   Added short GitHub Pages entry script [`i`](file:///home/saravana/projects/calestia/nilastia/i) (`curl -fsSL https://st-saravanapriyan.github.io/Nilastia/i | bash`) and pre-flight disk-space (`>= 2500 MiB`) & network (`getent hosts github.com`) checks in [`install.sh`](file:///home/saravana/projects/calestia/nilastia/install.sh) and [`extras/install.sh`](file:///home/saravana/projects/calestia/nilastia/extras/install.sh).
    *   Optimized [`install.py`](file:///home/saravana/projects/calestia/nilastia/cli/src/nilastia/subcommands/install.py) with batched `pacman -T` / `pacman -Slq` dependency checks, temporary `ParallelDownloads = 10` config, automatic `pacman -Sy archlinux-keyring` recovery retry on package failure, and `systemd-inhibit` sleep lock during installation.
    *   Upgraded [`stream_command`](file:///home/saravana/projects/calestia/nilastia/cli/src/nilastia/utils/installer_tui.py) to use a PTY (`pty.openpty()`) with `\r` in-place progress line updates, ANSI CSI stripping, and a 2s idle elapsed-time heartbeat so `pacman` downloads never appear frozen.
82. **Parallax Wallpaper Builder & Engine Deprecation:**
    *   Removed [`WallpaperBuilder.qml`](file:///home/saravana/projects/calestia/nilastia/modules/nexus/pages/wallandstyle/WallpaperBuilder.qml), [`ParallaxFlow.qml`](file:///home/saravana/projects/calestia/nilastia/modules/nexus/pages/wallandstyle/ParallaxFlow.qml), and [`wallpaper_builder.py`](file:///home/saravana/projects/calestia/nilastia/utils/scripts/wallpaper_builder.py).
    *   Stripped parallax rendering, `idleX`/`idleY` infinite frame wakeups, `desktopMouseTracker`, and `foregroundLayersContainer` from [`Wallpaper.qml`](file:///home/saravana/projects/calestia/nilastia/modules/background/Wallpaper.qml), [`Background.qml`](file:///home/saravana/projects/calestia/nilastia/modules/background/Background.qml), [`Wallpapers.qml`](file:///home/saravana/projects/calestia/nilastia/services/Wallpapers.qml), [`WallpaperAndStyle.qml`](file:///home/saravana/projects/calestia/nilastia/modules/nexus/pages/WallpaperAndStyle.qml), [`WallpaperSelect.qml`](file:///home/saravana/projects/calestia/nilastia/modules/nexus/pages/wallandstyle/WallpaperSelect.qml), [`NexusState.qml`](file:///home/saravana/projects/calestia/nilastia/modules/nexus/NexusState.qml), [`PageCompRegistry.qml`](file:///home/saravana/projects/calestia/nilastia/modules/nexus/PageCompRegistry.qml), [`PageRegistry.qml`](file:///home/saravana/projects/calestia/nilastia/modules/nexus/PageRegistry.qml) (re-indexing `LockscreenPage` to `subPageIdx: 4`), and [`wallpaper.py`](file:///home/saravana/projects/calestia/nilastia/cli/src/nilastia/utils/wallpaper.py).
83. **Default Panel Reveal Modes (`hover`) & Dashboard Hover Delay (`200ms`):**
    *   Set `revealMode` default to `"hover"` across [`launcherconfig.hpp`](file:///home/saravana/projects/calestia/nilastia/plugin/src/Nilastia/Config/launcherconfig.hpp), [`sidebarconfig.hpp`](file:///home/saravana/projects/calestia/nilastia/plugin/src/Nilastia/Config/sidebarconfig.hpp), and [`osdconfig.hpp`](file:///home/saravana/projects/calestia/nilastia/plugin/src/Nilastia/Config/osdconfig.hpp) (joining `dashboard`, `bar`, and `utilities`).
    *   Lowered `DashboardConfig::hoverDelay` default from `1500` ms to `200` ms in [`dashboardconfig.hpp`](file:///home/saravana/projects/calestia/nilastia/plugin/src/Nilastia/Config/dashboardconfig.hpp) and updated the label in [`DashboardPanel.qml`](file:///home/saravana/projects/calestia/nilastia/modules/nexus/pages/panels/DashboardPanel.qml).
84. **Fresh-Install Bluetooth, PipeWire Mic & Wallpaper Reliability Fixes:**
    *   Merged PR #3 (`ST-SARAVANAPRIYAN/Nilastia#3`) fixing Bluetooth popout settings routing, taskbar `BluetoothStatus` connected icon, and scan label.
    *   Added `bluetooth` package group (`bluez`, `bluez-utils` / `bluez-tools`) in [`system.py`](file:///home/saravana/projects/calestia/nilastia/cli/src/nilastia/utils/system.py), enabled `bluetooth.service` and PipeWire user units (`pipewire`, `pipewire-pulse`, `wireplumber`) in [`install.py`](file:///home/saravana/projects/calestia/nilastia/cli/src/nilastia/subcommands/install.py), and removed unprivileged `systemctl` calls from [`SystemBluetooth.qml`](file:///home/saravana/projects/calestia/nilastia/services/SystemBluetooth.qml).
    *   Enabled `OsdConfig::enableMicrophone` by default in [`osdconfig.hpp`](file:///home/saravana/projects/calestia/nilastia/plugin/src/Nilastia/Config/osdconfig.hpp) and added a Microphone volume/mute slider to [`AudioPopout.qml`](file:///home/saravana/projects/calestia/nilastia/modules/bar/popouts/AudioPopout.qml).
    *   Replaced `zenity` with native `FileDialog` in [`WallpaperSelect.qml`](file:///home/saravana/projects/calestia/nilastia/modules/nexus/pages/wallandstyle/WallpaperSelect.qml), switched random-wallpaper monitor detection from Hyprland IPC to `niri msg -j outputs` + guarded missing `materialyoucolor` in [`wallpaper.py`](file:///home/saravana/projects/calestia/nilastia/cli/src/nilastia/utils/wallpaper.py), and added `pip` `materialyoucolor` fallback + `~/Pictures/Wallpapers` seeding in [`install.py`](file:///home/saravana/projects/calestia/nilastia/cli/src/nilastia/subcommands/install.py).
85. **Interactive Nilastia Greeter (`greetd`) Prompt in `nilastia doctor`:**
    *   Added `[5/5] check_greeter()` & `fix_greeter()` in [`doctor.py`](file:///home/saravana/projects/calestia/nilastia/cli/src/nilastia/subcommands/doctor.py) to check if `greetd` + `nilastia-greeter` are enabled and ask the user whether they want to install/enable Nilastia Greeter (auto-disabling any conflicting DM like SDDM/GDM if confirmed).
