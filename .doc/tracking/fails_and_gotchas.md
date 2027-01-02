# Nilastia Gotchas, Lessons Learned & Failures Log

This document lists critical technical constraints, lessons learned, and historic failures to prevent regression during future agent sessions.

---

## 🖱️ Wayland Input Mask Corner Rounding (`Regions.qml`)

### The Issue
*   Rounding the input `Region` (`radius: extraLargeRounding` when `offsetScale < 1`) on `ContentWindow`'s `Intersection.Xor` mask shaves the 1 px screen corners `(width-1, 0)` and `(width-1, height-1)` out of the Wayland input region the instant a corner/edge panel begins to open, causing an infinite `wl_pointer.leave` → close → `wl_pointer.enter` → open flicker loop.
*   **Fix:** Keep `radius: 0` on `Regions.qml`'s input `R` component (visual rounding is handled by QML rendering), and use `mouseLeaveTimer` (150 ms) in `Interactions.qml`.

---

## 🪟 Wayland Blur Regions & SDF Fillets (`ContentWindow.qml`, `blob.frag`)

### Key Constraints
*   **Never use an empty/unmapped second `blur_region` window or drop `blurRegion` to `0×0` on `nilastia-drawers`:** An empty `wl_region` falls back to blurring the entire screen; keep a permanent `1×1` anchor in `blurRegionRef`.
*   **Concave fillet `Region` geometry:** `BlobGroup` fillets use `smoothFactor` (`~0.65 × smoothing`), not `panel.radius` (`28px`). Keep the `Intersection.Subtract` outward `r×r` square strictly `r×r` and place `radius×radius` corner fills strictly inside the panel *after* subtraction (otherwise wider outward rects leave mirror-image "horns").
*   **Popout `extraWidth` & Launcher `keyboardFocus`:** Clamp `popoutBg`'s blur `Region` and left fillets to `bar.implicitWidth` (avoiding negative `popoutBg.x` carving D-shaped holes out of the bar). Keep `WlrKeyboardFocus.Exclusive` on `screenState.launcher` so keyboard arrows/typing work immediately on hover.

---

## 🔒 SDDM Greeter Constraints (Qt5 vs. Qt6)

### The Issue
*   Even on systems with Qt6 installed, the system-level `sddm-greeter` process is often compiled and linked against **Qt5 libraries** (`libQt5Quick.so` and `libQt5Qml.so`).
*   This makes it incompatible with the desktop shell's native Qt6 code.

### Critical Constraints
1.  **Strict Import Suffixes:**
    *   Do **NOT** use versionless imports (e.g., `import QtQuick`) in SDDM QML layouts. The Qt5 parser will fail with `Library import requires a version`.
    *   Use explicit versions instead:
        ```qml
        import QtQuick 2.15
        import QtQuick.Layouts 1.15
        import QtGraphicalEffects 1.15
        ```
2.  **Required Packages:**
    *   Since Qt5 does not have `QtQuick.Effects` (which was introduced in Qt6), layouts must fall back to using `QtGraphicalEffects`. This requires `qt5-graphicaleffects` to be installed on the host system.

---

## 📂 System User Permissions & Assets

### The Issue
*   The login manager (`sddm` user) runs in a separate system context before any user session is logged in.
*   Because user home directory paths (e.g. `/home/saravana/`) typically have restrictive permissions (`700` or `750`), the `sddm` user **cannot read any files** inside your home folder.

### Critical Constraints
*   Any image used for the SDDM theme background or profile face card **must be copied** to a public, world-readable folder (like `/usr/share/sddm/themes/nilastia/assets/`) and given `644` permissions.
*   Directly referencing user paths (like `~/.face` or local wallpapers in `/home/saravana/Pictures/`) will fail to render, causing a blank grey screen.

---

## 🖼️ Base64 Parallax Wallpapers (`.nilawall`)

### The Issue
*   Dynamic wallpapers in Nilastia can be formatted as `.nilawall` configurations. These are JSON files containing multiple image layers encoded directly as Base64 data strings.
*   Passing this JSON file or a raw base64 data stream directly to standard image widgets without decoding results in image rendering failures.

### Critical Constraints
*   To render dynamic wallpapers on a static lockscreen/login background, the script must parse the JSON config, locate the first image layer (`layers[0].source`), decode its Base64 byte array, and save the resulting file directly as a static image (PNG/JPEG) in the assets directory.

---

## 🔗 QML Bound Components Delegate Scoping

### The Issue
*   When using `pragma ComponentBehavior: Bound` in a QML file, the delegate items instantiated inside a `Repeater` or `ListView` cannot implicitly resolve context variables (like `modelData` or `index`) inside their root item property bindings or sub-components (such as `Loader` components).
*   This triggers `ReferenceError: modelData is not defined` or `ReferenceError: settingsObj is not defined`.

### Critical Constraints
1.  **Required Property Declarations:**
    *   Any delegate using `ComponentBehavior: Bound` **must** explicitly declare the context properties as `required` properties on its root item:
        ```qml
        required property string modelData
        required property int index
        ```
2.  **Explicit Loader Scoping Injection:**
    *   Sub-components loaded dynamically via `Loader` inside the delegate scope do not inherit the delegate's local property bindings. They must have matching target properties declared on their root components, and the `Loader`'s `onLoaded` signal handler must explicitly map/inject the properties to prevent `ReferenceError` crashes:
        ```qml
        onLoaded: {
            if (item) {
                if (item.hasOwnProperty("settingsObj")) item.settingsObj = settingsObj;
            }
        }
        ```

---

## Niri Keybinding Duplicate Clashes & Include Behavior

### The Issue
*   Niri strictly validates configuration files at parse time.
*   **Duplicate Keybinds:** If two separate files or blocks define the same key combination (e.g. `Mod+S` in both `70-binds.kdl` and `75-plugin-binds.kdl`), Niri throws `Error: duplicate keybind later defined here` and fails to load the configuration.
*   **Missing Included Files:** If `config.kdl` contains `include "config.d/foo.kdl"` and `foo.kdl` does not exist on disk, Niri fails with `Error: failed to read included config: No such file or directory`.

### Critical Constraints
1.  **Guaranteed File Existence:**
    *   `niri/config.d/75-plugin-binds.kdl` must always exist in the repository and on user systems (even if empty or only containing `binds {}`) before being referenced in `include`.
2.  **Legacy Cleanup & Deduplication:**
    *   `Plugins::syncCompositorBinds()` cleans legacy manual plugin bindings from `70-binds.kdl` and deduplicates requested keys across active plugins so duplicate definitions never reach `75-plugin-binds.kdl`.

---

## 🎨 SDF Bleeding & Offscreen Panel Rendering

### The Issue
*   When panels (such as the Dashboard and Utilities) are closed, they sit just 5px offscreen (e.g. `y = -405` or `y = screen.height + 5`).
*   Because the custom C++ shader uses a smooth minimum (`smin`) blend radius (typically 12–24px) to round panel corners, offscreen shapes within the blend radius can bleed into the screen border frame (`BlobInvertedRect`), warping or drawing a thin line/strip artifact at the top and bottom of the screen.

### Critical Constraints
1.  **QML PanelBg Visibility Binding:**
    *   All window panel shapes (`PanelBg` components) must explicitly bind their visibility to their target panel's active state to prevent offscreen rendering:
        ```qml
        visible: panel ? (panel.visible && panel.opacity > 0) : false
        ```
2.  **C++ Shape Tracker Visibility Filters:**
    *   The C++ `BlobShape` tracker loop (in `blobshape.cpp`) must explicitly check and skip shapes that are not visible or fully transparent (`!other->isVisible() || other->opacity() <= 0.0`) to avoid passing their geometry/SDF fields to the fragment shader.
3.  **BlobShape Visibility Invalidation:**
    *   When a panel finishes closing and `panel.visible` flips to `false`, `BlobShape` must listen to `visibleChanged` and `ItemVisibleHasChanged` to call `m_group->markShapeDirty(this)`. Without this notification, `BlobInvertedRect` retains the cached shape geometry from the previous frame, leaving a frozen metaball dent in the screen border until another shape triggers a polish.
    *   Never hook continuous signals like `opacityChanged` to reset `m_pendingDx` and `m_pendingDy`, as clearing sub-pixel accumulators on every frame disrupts geometry tracking and causes animation jitter.

---

## 🎨 SDF Multi-Pass Boundary Double-Drawing Seam

### The Issue
* When a panel (like the Dashboard or Utilities) is open, both its own local shader pass (`PanelBg`) and the fullscreen border shader pass (`BlobInvertedRect`) evaluate the same boundary pixels where `mergedSdf` is near `0.0`.
* In multi-pass SDF rendering, to prevent gaps due to floating-point precision, the discard condition allows a tiny overlap (typically `fw * 1.5` pixels) where both shapes are drawn.
* However, because the screen frame border (`BlobInvertedRect`) is fullscreen and does not share a visual boundary with a panel in the middle of the screen (e.g. left edge of the utilities card at `x = width - 430`), allowing this overlap causes the border shader to double-draw the panel's outer boundaries in `root.surfaceColour`.
* Since the desktop shell draws transparent backgrounds that blend with the wallpaper, double-drawing these boundary pixels yields a higher opacity, manifesting as a thin 1px vertical or horizontal line/strip artifact matching the panel's edges.

### Critical Constraints
1. **Distance-Based Discard Check (`mySdf > smoothFactor`):**
   * Before checking the shared boundary overlap condition, the shader must evaluate its own local SDF (`mySdf` which is `dFrame` for the frame or `dArr[myIndex]` for other shapes).
   * If a renderer's own distance is greater than the blend radius (`smoothFactor`), it is completely outside the shape and does not contribute to the blend. It must be discarded immediately to prevent double-drawing other shapes' boundaries:
     ```glsl
     float mySdf = (myIndex == -1) ? dFrame : dArr[myIndex];
     if (mySdf > smoothFactor)
         discard;
     ```

---

## 📶 Wi-Fi & Bluetooth Audio Coexistence & PipeWire Hijacks

### The Issue
* Wi-Fi and Bluetooth share the same 2.4 GHz physical antenna on many wireless cards. High-bandwidth audio streaming over Wi-Fi (Wi-Fi Speaker) conflicts directly with Bluetooth telephony call routing (RFCOMM SCO/HFP profile).
* When a phone call is routed, PipeWire/PulseAudio automatically overrides the system default audio sink to direct voice streams to the Bluetooth headset profile. If the Wi-Fi speaker is active, the race condition crashes/freezes the daemon's audio capture loop (`pactl` / `parec` commands).

### Critical Constraints
1. **Dynamic Active Call Exclusion:**
   * In `PlatypusLink.qml`, the background event stream listener must intercept active call state transitions (events other than `Disconnected` or null) and automatically set `wifi_speaker_active` to `false` in the daemon's audio configuration. This terminates loopbacks and captures before the Bluetooth voice profile starts.
2. **QML Parent Layout `enabled` Bindings:**
   * Avoid setting `enabled: win.audioSyncEnabled` on a parent layout container wrapping custom dropdown/menu rows (like `SelectRow` or `SliderRow`). Toggle-disabling a parent layout recursively mutates the event grab state of its children, which instantly closes active drop-down popup overlays. Assign the `enabled` properties to individual settings rows instead.

---

## 🔊 Dynamic Audio Stream Migration Loop & Numeric Sink IDs

### The Issue
* When Wi-Fi audio sync starts, WirePlumber/PipeWire may hijack newly started user-space application audio streams and route them to your hardware speakers (remembered preference) rather than the default `wifi_speaker` sink.
* Spawning a naive background monitoring thread to constantly migrate streams back to `"wifi_speaker"` can easily trigger an infinite CPU/pactl loop. `pactl list short sink-inputs` outputs the **numeric sink ID** (e.g. `280`) in the second column rather than the friendly sink name (`wifi_speaker`), so comparing `current_sink_str != "wifi_speaker"` will always evaluate to `true`, repeatedly firing `pactl move-sink-input` every cycle, flooding logs and freezing the compositor.

### Critical Constraints
1. **Dynamic Numeric ID Lookups:**
   * In the background monitoring thread (`wifi_speaker.rs`), query `pactl list short sinks` at each step to dynamically map the name `"wifi_speaker"` to its current numeric sink ID.
2. **Strict Exclusions:**
   * Prevent moving streams if the current target matches the numeric sink ID, `"wifi_speaker"`, or contains `"wifi_speaker"`.
   * Only migrate streams with a valid Client ID (checking that column 3 is not `"-"` to avoid capturing internal helper loopbacks).

---

## ☕ Wayland Idle Inhibitor Mapping Constraints

### The Issue
* Under Wayland (via `idle_inhibit_unstable_v1` protocol), the compositor only respects idle inhibitor requests if the associated surface/window is mapped and visible on an output.
* If a helper service window (like the one used for the `IdleInhibitor` in `IdleInhibitor.qml`) specifies size dimensions of `0x0` (`implicitWidth: 0`, `implicitHeight: 0`), the compositor decides that the surface has no visual layout and skips mapping it. As a result, the inhibitor remains completely inactive, and the screen continues to sleep/lock normally.

### Critical Constraints
1. **Direct In-Process Binding in `IdleMonitors.qml`:**
   * Quickshell's internal `IdleMonitor` instances listen directly to Wayland idle timer events. To ensure that "Keep Awake" prevents all timeouts reliably regardless of compositor protocol support, `IdleMonitors.qml` must explicitly check `if (IdleInhibitor.enabled) return false;` in its `root.enabled` property and `handleIdleAction` handler.
2. **System-Level Inhibit with `systemd-inhibit`:**
   * In `IdleInhibitor.qml`, spawn a background `systemd-inhibit` process (`--what=idle:sleep:handle-lid-switch`) while enabled so that systemd-logind will not suspend/sleep the hardware independently of the shell.
3. **Minimum Surface Dimensions (1x1 Pixel):**
   * The inhibitor's window must be configured with a minimum mapped size of at least `width: 1` and `height: 1`.
4. **Input Mask & Transparency:**
   * To keep the window completely invisible and click-through, set `color: "transparent"` and specify `mask: Region {}` to discard all input events on the 1x1 area, preventing it from hijacking clicks or rendering a visible pixel.
5. **Layer Shell Settings:**
   * Configure `WlrLayershell.layer: WlrLayershell.Background`, `WlrLayershell.keyboardFocus: WlrLayershell.None`, and `exclusionMode: PanelWindow.None` to keep the 1x1 surface on the lowest possible layer.

---

## 🖼️ Wayland Background Layer Input Restrictions

### The Issue
* Under Wayland layer shell protocols, many compositors (like Niri) configure the `WlrLayer.Background` layer to be completely click-through/non-interactive by default.
* If interactive widgets (like `DesktopClock.qml` which has drag and resize handles) are rendered inside the wallpaper window (which sits on `WlrLayer.Background`), mouse click and drag events will never reach the widget's MouseAreas.

### Critical Constraints
* Render interactive desktop widgets exclusively on `WlrLayer.Bottom` (e.g. inside the main widgets window `win`). 
* If a widget needs to sync its 3D depth position with a parallax wallpaper, expose the wallpaper's active parallax offsets (`globalParallaxX`/`globalParallaxY`) to the root of `Wallpaper.qml` and apply a `Translate` transform to the widget loader in `Background.qml` using the wallpaper's layers config.

---

## 🪵 Linux Command-Line Size Limit (`E2BIG`) on Base64

### The Issue
* The Linux kernel enforces a strict size limit (`ARG_MAX`, typically 2MB) on the size of arguments and environment variables passed to `execve()`.
* If a custom wallpaper has multiple base64-encoded image layers, the resulting JSON string can be 9+ MB. Passing this JSON directly to the `--layers` argument of `wallpaper_builder.py` fails with an `E2BIG` (Argument list too long) error, preventing the builder process from starting and locking the UI at "Building...".

### Critical Constraints
* Avoid passing large base64 data strings in command-line arguments.
* In the editing/loading flows, use a python subprocess (`wallpaper_builder.py --unpack <file.nilawall>`) to parse the JSON and write decoded base64 streams directly to small temporary local files (in `/tmp/`). Pass only the local file paths back to QML and command arguments.

---

## 📂 QML URL Prefix (`file://`) and Python Paths

### The Issue
* When resolving paths in QML using standard URL values (like `Wallpapers.actualCurrent`), they are prefixed with `file://`.
* Passing a path starting with `file://` to Python's `pathlib.Path` results in it treating the string as a relative path containing `file://` characters. Consequently, `.is_file()` returns `False` and operations fail.

### Critical Constraints
* Always strip the `file://` prefix using `Paths.toLocalFile(url)` in QML before passing file paths to subprocesses.

---

## ⚡ QML Fullscreen Blur Performance & Thread Exhaustion

### The Issue
* Applying a full-resolution shader effect (like `MultiEffect`) to full-screen windows (like backgrounds and lockscreens) causes the GPU to run heavy Gaussian/fragment shaders over millions of pixels on every frame when things move. This causes a massive framerate drop (e.g. down to 40Hz) and drains laptop batteries.
* Similarly, having a `FrameAnimation` component run continuously inside persistent windows (like `Background.qml` to track FPS) prevents the Qt Quick Scene Graph from ever going to sleep, locking CPU threads at 100% and spamming syslog with console outputs.

### Critical Constraints
1. **Always Downscale Fullscreen Blurs:**
   * Configure the target `layer` properties to downscale the texture before rendering the blur shader:
     ```qml
     layer.enabled: true
     layer.textureSize: Qt.size(width / 4, height / 4) // 4x downscaling
     layer.smooth: true // bilinear filtering for smooth upscaling
     ```
2. **Never Run Continuous Frame Loops:**
   * Do not keep active `FrameAnimation` or short-interval repeating timers running in global desktop components. If dynamic FPS counting or animations are needed, bind them strictly to user interaction triggers or layout visibility checks to let the renderer sleep when the screen is static.

---

## 📶 Circular Bluetooth Profile Deadlock (HFP/HSP)

### The Issue
* When there is no active call, the daemon sets the Bluetooth card profile to `off` to prevent phone media from hijacking system audio.
* Under PipeWire, setting a Bluetooth card profile to `off` tears down the profile-level Bluetooth connection completely.
* The Android OS detects this profile disconnect and sends `UpdateBluetoothStatus` with `is_connected=false`.
* If the daemon deletes/clears the cached phone MAC address on `is_connected=false`, it will have `None` stored when an incoming call starts. Consequently, the daemon cannot switch the card profile back to headset HFP, and call routing fails.

### Critical Constraints
1. **Never Clear MAC Address on Transient Disconnects:**
   * Do NOT clear the cached phone MAC address in the WebSocket handler when `is_connected` is `false` if the MAC is still provided in the payload. The daemon must retain it so it knows which bluetooth card to switch back on when a call occurs.
2. **Setup Call Loops on Connected State Too:**
   * Trigger call audio routing setup on both `Ringing` and `Connected` states to handle outgoing calls placed directly from the phone or to handle rapid state updates.

---

## 📶 BlueZ / Kernel `PowerState: off-blocked` Deadlock

### The Issue
* When Bluetooth is powered off via BlueZ / D-Bus or Blueman, the Linux kernel and BlueZ transition the adapter (`hci0`) into `PowerState: off-blocked` (which sets soft block on rfkill).
* In this `off-blocked` state, executing `bluetoothctl power on` or setting `adapter.enabled = true` via D-Bus fails with `org.bluez.Error.Failed` because the kernel rfkill radio is blocked.
* Conversely, calling only `rfkill unblock bluetooth` unblocks the physical radio, but does NOT power on the BlueZ adapter unless `bluetoothctl power on` or D-Bus power is issued.
* If a UI switch executes only one of these actions, the state snaps back to disabled or fails silently.

### Critical Constraints
1. **Always Synchronize `rfkill` with `bluetoothctl`:**
   * Powering ON must execute: `rfkill unblock bluetooth && bluetoothctl power on`
   * Powering OFF must execute: `bluetoothctl power off && rfkill block bluetooth`
2. **Accurate State Detection:**
   * Check both `rfkill list bluetooth` (for soft block) and `bluetoothctl show` (for `Powered: yes`) to determine true power state.

---

## 🪟 QML Window Resolution & Parenting in Quickshell (`item.window` Gotcha)

### The Issue
* Standard QtQuick `Item` objects **do not have a `.window` property**. Attempting to write `item.window` in JavaScript returns `undefined`.
* In Quickshell, `QsWindow.window` or attached properties like `Window.window` can evaluate to `null` on dynamically created windows (such as `FloatingWindow` created for standalone Nexus panels).
* If a popup menu (like `Menu.qml` or `PopupRow.qml`) attempts `parent: { const win = item ? item.window : null; return win.interactionWrapper ? win.interactionWrapper : win.contentItem; }`, `win` is always `null`.
* As a result, `parent` evaluates to `null`. The menu becomes completely unparented, resulting in a 0x0 size item that never displays on screen when clicked.

### Critical Constraints
1. **Always Traverse Ancestor Items (`p.parent`):**
   * To find the window's root item for overlay menus or popups, traverse up using `while (p.parent) p = p.parent;`.
   * This is guaranteed to resolve the top-most root visual item (`ProxyWindowContentItem` / `contentItem`) across both `ContentWindow` and `FloatingWindow`.
2. **Check for Interaction Wrapper along the Chain:**
   * If an ancestor has `objectName === "interactionWrapper"` or `.interactionWrapper`, attach to it so hover/gestures in drawers function seamlessly. If none is found, attach directly to the top item.

---

## 📡 NetworkManager Hotspot (AP) vs. Station (Client) Mode Collisions

### The Issue
* When NetworkManager brings up a Wi-Fi Access Point (Hotspot) on an adapter (e.g. `wlan0`), `nmcli device wifi list` scans all visible SSIDs and flags the local Hotspot AP as `ACTIVE=yes` because its SSID matches the active connection profile on `wlan0`.
* NetworkManager commands do not distinguish whether the active Wi-Fi profile is an incoming station connection or an outgoing hosted AP.
* If a Wi-Fi client manager (like `Nmcli.qml`) parses `ACTIVE=yes` without checking connection mode, it reports the hosted AP as the active Wi-Fi network, causing the desktop to falsely claim it is "connected to its own hotspot".
* Furthermore, on a single-PHY wireless card, initiating AP mode on `wlan0` forces NetworkManager to tear down any existing station connection to the user's home Wi-Fi. Stopping the hotspot leaves the interface disconnected unless an explicit reconnection command (`nmcli con up id "$PREV_WIFI"`) is issued.

### Critical Constraints
1. **Always Filter Local AP from Client Scans:**
   * In `Nmcli.qml`, exclude `Hotspot.ssid` and `Hotspot.activeProfile` from `networks` and `parseNetworkOutput`.
   * In `refreshStatus`, ignore connections matching `Hotspot` or `Hotspot.ssid` when checking `isConnectedState`.
2. **Preserve & Aggressively Restore Previous Wi-Fi:**
   * Capture the active Wi-Fi connection profile in QML state before invoking AP activation.
   * On shutdown, execute `nmcli con up id "$PREV_WIFI"` and fire an immediate rescan timer (1.2s) so the shell reconnects to home Wi-Fi without manual intervention.

---

## 📄 QML Single-Item Default Property Overwrite (`PageBase.contentChild` Gotcha)

### The Issue
* `PageBase` defines a single-item default property: `default property Item contentChild`.
* If a page component declares more than one top-level visual Item under `PageBase` (for example, declaring both the main UI `ColumnLayout` and an overlay dialog `Rectangle { id: savePromptOverlay ... }`), QML assigns the items sequentially to `contentChild`.
* The last declared Item overwrites `contentChild`, completely unparenting/orphaning the preceding items (e.g. `ColumnLayout.parent` becomes `null`).
* Because the orphaned layout has no parent, bindings like `anchors.top: parent.top` throw `TypeError: Cannot read property 'top' of null`.
* Furthermore, if the second item is an invisible overlay (`visible: false`), the `VerticalFadeFlickable` in `PageBase` receives zero implicit height and empty content, resulting in a completely blank page.

### Critical Constraints
1. **Single Direct Visual Child in `PageBase`:**
   * A `PageBase` component must only contain **one** direct visual root item (typically a `ColumnLayout` or `GridLayout`).
2. **Move Modals, Dialogs, and Components to `resources`:**
   * Any full-page overlay dialogs, prompt rectangles, or `Component` definitions must be placed in `resources: [ ... ]`.
   * For overlay items that must render visually over the whole page, specify `parent: root`, `anchors.fill: parent`, and `z: 9999` inside `resources`. Items in `resources` are excluded from default property assignment, preserving the main layout as the true `contentChild`.

---

## 🖼️ Desktop Parallax Viewport & Window Deactivation Traps

### The Issue
1. **Viewport Resolution Scale Discrepancy:**
   * A fixed pixel displacement (e.g. 35px) appears 3.5× to 7× larger in a small preview box (~560px) than across a 1080p or 4K desktop monitor.
   * If preview translations do not downscale proportionally with the preview container (`dispX * (parent.width / 1920)`), presets that appear lively in the builder become nearly imperceptible on the actual desktop.
2. **Aggressive Windowed Deactivation (`Hypr.anyWindowVisible`):**
   * Setting `targetIntensity: Hypr.anyWindowVisible ? 0.0 : root.intensity` shuts down parallax motion completely whenever *any* client window is open on the workspace (even small tiled or floating windows that only cover a fraction of the screen).
3. **Linear Center Dead-Zones on Large Screens:**
   * Linear mouse coordinate normalization `(mouse.x - cx) / cx` on 1920px+ monitors requires dragging the mouse across 960 physical pixels to reach edge displacement. Subtle everyday mouse movement in the center third generates only 10–20% of max displacement, dropping shifts below visual thresholds.

### Critical Constraints
1. **Preserve Windowed Parallax:**
   * Only drop intensity to `0.0` when windows are truly fullscreen (`root.wallpaperCovered`). Retain at least 60–70% intensity during normal windowed multitasking.
2. **Apply Center-Boosted Response Curves:**
   * Calculate mouse input using non-linear curves (`Math.sign(tx) * Math.pow(Math.abs(tx), 0.7)`) to ensure natural cursor motion in the center of the display generates lively, responsive depth.
3. **Scaled Preview WYSIWYG:**
   * Scale preview displacement by `(previewWidth / 1920.0)` so that visual percentages in the builder precisely match real desktop movement.

---

## ⛅ Dashboard Card Text Overflows & Missing Boundary Clipping

### The Issue
* In `SmallWeather.qml`, concatenating primary values and dynamic metadata into a single string (`Weather.temp + " (" + Weather.city + ")"`) using a large headline font (`Tokens.font.headline.builders.medium.width(110).weight(Font.DemiBold).build()`) without specifying `width` or `elide: Text.ElideRight` caused text to extend beyond the 275px card container.
* Because the container `Rect` in `Dash.qml` did not have `clip: true`, the overflowing text painted on top of neighboring grid items (e.g. overlapping the User card).

### Critical Constraints
1. **Separate Value and Metadata into Vertical Rows:**
   * Do not concatenate primary metrics and location strings into a single large headline. Keep the headline focused on the metric (`37°C`) and place metadata (`Karur • Overcast`) on a secondary row.
2. **Always Enforce Width & Elide on Dynamic Strings:**
   * Dynamic text (such as user-configured cities, media titles, or system strings) must always have an explicit `width: Math.min(implicitWidth, maxAvailableWidth)` and `elide: Text.ElideRight`.
3. **Set `clip: true` on Grid Container Tiles:**
   * Dashboard tiles in `GridLayout` must declare `clip: true` to prevent rendering artifacts from breaching tile bounds into adjacent columns or rows.

---

## 🎧 Bluetooth Headset/Earbud Hijacking vs. Phone Audio Gateway

### The Issue
* Bluetooth audio listening devices (like CMF Buds, AirPods, or wireless headphones) register under PipeWire as `bluez_card` with `device.form_factor = "headset"`.
* When implementing Bluetooth call gateway routing, falling back to matching an arbitrary `bluez_card` when no phone MAC is provided causes the daemon to latch onto the user's personal headphones rather than their mobile phone.
* Consequently, setting the profile to `off` during call cleanup tears down the headphones audio sink (`a2dp-sink`), muting the user's desktop audio entirely.

### Critical Constraints
1. **Explicitly Filter Out Audio Headsets & Earbuds:**
   * Any Bluetooth card lookup for phone calls must explicitly inspect `device.form_factor`, `api.bluez5.icon`, `device.icon_name`, and `device.description`.
   * Cards containing `"headset"`, `"headphone"`, `"earbud"`, `"buds"`, or `"airpod"` must be protected and never returned as the target phone gateway card.
2. **Never Touch Audio Devices Without Phone MAC Confirmation:**
   * If the phone MAC address is not provided or confirmed, do not attempt to toggle card profiles.
3. **Preserve Listening Devices as `@DEFAULT_SINK@`:**
   * The user's headphones function as the system's default audio sink (`@DEFAULT_SINK@`). Leaving them untouched allows call audio loopbacks (`source=phone, sink=@DEFAULT_SINK@`) to naturally route phone conversation directly through their headphones.

---

## 🧩 Nilastia Duplicate Plugin ID Conflict

### The Issue
* `Plugins::rescan` scans all subdirectories under `~/.local/share/nilastia/plugins/`.
* If a directory or symlink (e.g. `saravana.platypuslink` pointing to `saravana.platypus`) shares the exact same plugin ID (`saravana/platypus`) with another directory in the root, Nilastia treats it as a duplicate plugin conflict.
* As a result, Nilastia moves both manifests to `m_conflictingPlugins` and fails to load either of them.

### Critical Constraints
* Do not leave symlinks or copies with identical plugin IDs in the `~/.local/share/nilastia/plugins/` directory. Each folder in the plugins search root must have a unique ID.

---

## ⚙️ Quickshell `Process` Stopping Syntax (`running = false` vs `.terminate()`)

### The Issue
* In Quickshell QML, the `Process` item is a declarative property wrapper around a sub-process. It does not provide a `.terminate()` or `.kill()` JavaScript method.
* Attempting to call `daemonProcess.terminate()` throws `TypeError: Property 'terminate' of object Process is not a function`.

### Critical Constraints
* To stop a running process in Quickshell, set `process.running = false`.

---

## ⚙️ Quickshell Sub-process Launcher Pipeline Gotcha (`exec cmd | tee`)

### The Issue
* In wrapper shell scripts launched by Quickshell `Process` items (such as `run_daemon.sh`), using a pipeline `exec "$DAEMON_BIN" "$@" 2>&1 | tee -a "$LOG_FILE"` executes the pipeline commands inside child subshells.
* The parent bash script process immediately finishes with exit code `0` as soon as the pipeline forks.
* Quickshell tracks the parent script PID and interprets its completion as daemon termination (`onExited: 0`), immediately triggering automatic relaunch timers (e.g. `interval: 5000`).
* If the launcher script contains startup cleanup logic (e.g., `killall -9 platypusd-core`), this induces an endless 5-second restart cycle: terminating the running daemon, respawning it, exiting the wrapper script, and restarting again.

### Critical Constraints
1. **Direct Process Replacement:**
   * Always invoke background services in launcher scripts using a direct, pipeline-free `exec "$DAEMON_BIN" "$@"`.
   * This guarantees that the spawned process directly replaces the shell wrapper, keeping the tracked PID alive in the foreground for the lifetime of the service.
2. **Stream Logs Declaratively via Quickshell:**
   * Capture `stdout` and `stderr` directly in QML using Quickshell's `SplitParser` and maintain an in-memory buffer (`daemonLogs`), writing to disk or clipboard on demand.

---

## 🧩 Plugin Clean Uninstallation & Persistent Sub-process Traps

### The Issue
* If a plugin declares background `Process` items (such as `client.js` or daemons with restart timers), killing the process via `pkill` in bash while the plugin is still enabled causes Quickshell to instantly respawn the process because the QML declarative component remains instantiated in memory.

### Critical Constraints
1. **Remove from Configuration First:**
   * Always remove the plugin ID from `~/.config/nilastia/plugins.json` (both `enabled` array and `settings` map) and remove the directory from `~/.local/share/nilastia/plugins/`.
   * This triggers the C++ plugin manager file watcher to unload the QML engine's scope and destroy its `Process` items before sending termination signals.
2. **Clean Background Processes:**
   * Issue `pkill -9` on any orphaned background daemons or Node helpers and remove corresponding `.desktop` launchers and temporary state files.

---

## 🎮 Hybrid Laptop Multi-GPU EGL & GBM Allocation Traps

### The Issue
* On hybrid laptops (e.g. Intel UHD iGPU + NVIDIA RTX dGPU), the internal laptop screen (`eDP-1`) is physically wired to the Intel GPU (`card1`).
* Setting `__EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/10_nvidia.json` restricts libglvnd to only NVIDIA's driver, which strips client extensions (`EGL_EXT_device_query`, `EGL_EXT_device_enumeration`) needed by Smithay/Niri to query DRM devices.
* Similarly, setting `GBM_BACKEND=nvidia-drm` globally forces the NVIDIA GBM backend on the Intel display adapter, which causes `gbm_create_device` on `/dev/dri/card1` to fail with `no allocator available for device`.
* Consequently, Niri fails to allocate a scanout buffer for the internal screen (`no output for new layer surface`), leaving the display stuck on the TTY console even while the compositor process runs.

### Critical Constraints
1. **Never Restrict libglvnd or Force GBM_BACKEND on Hybrid Systems:**
   * Let libglvnd and Mesa's dynamic GBM loader (`/usr/lib/gbm/dri_gbm.so` and `nvidia-drm_gbm.so`) discover and allocate devices automatically.
2. **Rely on Niri's Native `render-drm-device`:**
   * To direct rendering to the dGPU on hybrid systems, configure `debug { render-drm-device "/dev/dri/by-path/pci-0000:01:00.0-render"; }` in `config-gpu.kdl` without setting invasive global EGL/GBM environment variables.

---

## ⚡ Hybrid Laptop dGPU Performance State P8 & 16 FPS PCIe Throttle

### The Issue
* On hybrid laptops where the display panel (`eDP-1`) is wired to the integrated Intel GPU, rendering the desktop on the dedicated NVIDIA GPU requires DMA-buf frame transfers over the PCIe bus to the iGPU for display scanout.
* Because 2D desktop compositors do not trigger heavy 3D compute or CUDA workloads, NVIDIA PowerMizer leaves the GPU in its deepest low-power idle state: **P8** (Core Clock = **315 MHz**, Memory Clock = **405 MHz**, PCIe Link = **Gen 1.1 @ 2.5 GT/s**).
* At PCIe Gen 1.1 with 315 MHz core and 405 MHz memory, transferring a 1080p frame buffer across PCIe takes ~60 milliseconds.
* This caps maximum desktop refresh rate at exactly **16 FPS (~62.5ms frame time)**, causing severe input lag, cursor jitter, and libinput timer expiry errors (`scheduled expiry is in the past (-342ms)`).

### Critical Constraints
1. **Elevate Clocks Upon GPU Session Start:**
   * In `niri-session-gpu`, elevate minimum graphics and memory clocks before starting Niri:
     ```bash
     sudo -n nvidia-smi -pm 1
     sudo -n nvidia-smi -lgc 600,2100
     sudo -n nvidia-smi -lmc 5000,8001
     ```
   * This forces the PCIe bus into Gen 3/4, dropping frame transfer latency below 1ms and delivering a smooth, tear-free 144 FPS desktop.
2. **Always Restore Clocks on Exit:**
   * Execute `nvidia-smi -rgc`, `-rmc`, and `-pm 0` in an automated bash trap on session exit and at the start of `niri-session` so the dGPU cleanly powers down into D3cold low-power idle when not needed.

---

## 🖥️ Niri Output Mode Switching & Inotify Config Traps

### The Issue
* Modifying `config.kdl` on disk changes the configuration file, but Niri does not immediately re-apply output modes to active display connectors solely from inotify reloads unless an explicit runtime IPC command is sent.
* If a helper tool only writes to disk, display settings appear non-functional or frozen.
* Furthermore, laptops may dynamically enumerate the internal display connector as `eDP-1` or `eDP-2` depending on initialization order. If configuration blocks only define one connector name, switching to a session that probes the other connector drops the display back to fallback 60Hz.

### Critical Constraints
1. **Always Issue Runtime IPC Commands:**
   * When changing display configuration, immediately dispatch `niri msg output <name> mode <mode>`, `scale <scale>`, and `vrr on/off`.
2. **Keep Multi-eDP Blocks Synchronized:**
   * When persisting settings to `config.kdl` or `config-gpu.kdl`, ensure sibling connector definitions (`eDP-1` and `eDP-2`) are updated with identical mode and scale definitions.
3. **Decouple Settings UI from Power Monitors:**
   * Do not disable manual UI controls based on active battery profiles. If a user manually changes refresh rate in the display settings, automatically switch the adaptive profile off so the manual setting is preserved.

---

## 🪟 QML JS Array Models in Repeater vs. In-Place Slider Mutation (`layersListChanged` Gotcha)

### The Issue
* When a `Repeater` binds its `model` to a plain JavaScript Array property (e.g. `property var layersList: []`), any assignment or call to `layersListChanged()` signals to Qt Quick that the entire model has been replaced.
* Consequently, Qt Quick destroys all instantiated delegates and re-creates them from scratch.
* If a slider inside a delegate calls a helper function that fires `layersListChanged()` on every move or scroll event, the `StyledSlider` and its `MouseArea` are destroyed mid-drag, breaking user mouse grabs, flickering, disrupting page scroll offsets, and triggering continuous image reloads in the preview.
### Critical Constraints
1. **Represent Dynamically Mutated Items as `QtObject` Instances:**
   * Instantiate array elements as `QtObject` items (using a `Component` in `resources`).
   * Because `QtObject` properties (like `depth` and `sensitivity`) have standard QML NOTIFY signals (`depthChanged`), modifying `layersList[index].depth = newDepth` triggers reactive bindings and preview translations directly without calling `layersListChanged()`.
   * This keeps the `Repeater`'s model intact and completely prevents delegate recreation.
2. **Handle Mouse Wheel Events Locally:**
   * Wrap sliders in `CustomMouseArea` with an `onWheel` handler to absorb wheel inputs and apply fractional increments (`0.05`), preventing the parent flickable view from intercepting wheel events and jittering.

---

## 🖱️ Wayland `WlrLayer.Background` Non-Interactivity & Desktop Clock Dragging

### The Issue
* In Wayland Layer Shell protocol, surfaces registered on `WlrLayer.Background` cannot receive pointer/keyboard focus or mouse button events.
* If interactive desktop widgets (like `DesktopClock`) are rendered within `Wallpaper.qml` (which runs on `WlrLayer.Background`), mouse events are rejected by the compositor, completely preventing clicking, dragging, and resizing.

### Critical Constraints
1. **Host Interactive Widgets on `WlrLayer.Bottom`:**
   * Interactive elements must be hosted on `WlrLayer.Bottom` (e.g. `Background.qml`).
   * When parallax movement is active, apply parallax displacement using a `transform: Translate` matrix on `WlrLayer.Bottom` rather than instantiating non-interactive duplicate items on `WlrLayer.Background`.
2. **Default `lockPosition` to Unlocked:**
   * Default `lockPosition` in `Time.qml` to `false` so dragging works immediately without obscure settings digging. Provide direct hover and right-click toggle controls on the widget itself.

---

## 🖼️ High-Res Base64 Data URIs in `CachingImage` (Memory & Frame Drops)

### The Issue
* By default, `Image` in QML decodes base64 data URIs (`data:image/...;base64,...`) synchronously on the main thread if `asynchronous` is disabled for `data:` schemes.
* Omitting `sourceSize` on data URIs causes Qt to decode the raw image at 100% native resolution (e.g., 4K/8K bitmaps), causing massive GPU memory allocations (hundreds of megabytes) and texture fill bottlenecks on high-refresh rate displays.

### Critical Constraints
1. **Always Enforce `asynchronous: true` and `mipmap: true`:**
   * Never bypass background thread decoding for data URIs.
   * Enable `mipmap: true` so the GPU samples pre-filtered textures during parallax translation.
2. **Bound Decoded Raster Dimensions via `sourceSize`:**
   * Set `sourceSize: Qt.size(Math.ceil(width * 1.15 * dpr), Math.ceil(height * 1.15 * dpr))` across all image formats including data URIs, letting the decoder downsample images before uploading to VRAM.

---

## 🔍 `pgrep -f` in `/bin/sh -c` Shell Commands (Self-Matching Gotcha)

### The Issue
* Running `pgrep -f "pattern"` inside a `/bin/sh -c "..."` script matches the `/bin/sh -c` process itself because the process's command line string contains the pattern text.
* In background status probes (e.g. `Hotspot.qml`), this causes `pgrep -f "create_ap"` to evaluate to `0` (true) constantly, erroneously reporting that the daemon is active even when it is completely shut down, causing toggle state flapping and failure to turn off.

### Critical Constraints
1. **Use `pgrep -x` or Network Interface / File Checks:**
   * Match exact process executable names via `pgrep -x <binary>` rather than `-f`.
   * Cross-verify with interface state (e.g. `ip link show ap0`) or PID directory files rather than arbitrary command-line strings.
2. **Apply Optimistic UI Updates & Guard Busy States:**
   * Immediately flip UI toggle state on user interaction (`root.enabled = true/false`) and guard periodic polling callbacks (`if (root.busy) return;`) so async probe results do not prematurely overwrite active state changes.

---

## 🚫 QML `PageBase` Root Items Type Mismatch & Resource Scoping

### The Issue
* `PageBase` declares a `default property Item contentChild`.
* If non-visual QML objects (such as `Connections`, `Timer`, etc.) are declared directly as root children of `PageBase`, Qt's QML engine attempts to assign the `QObject` to the default `contentChild` property (which requires a `QQuickItem*`), causing a fatal startup error:
  `Cannot assign object of type "Connections" to property of type "QQuickItem*" as the former is neither the same as the latter nor a sub-class of it.`

### Critical Constraints
1. **Enclose Non-Visual Objects in `resources: [ ... ]`:**
   * Any non-visual object at the page root must be placed inside `resources: [ Connections { ... } ]`.
2. **Or Declare Inside the Page's Visual Container:**
   * Place non-visual objects as children of the visual container (`ColumnLayout`) which natively accepts `QObject` elements without overriding the page's root `contentChild`.

---

## 🛑 Quickshell `Process` Cancellation (`.running = false` vs `.kill()`)

### The Issue
* In Quickshell, `Quickshell.Io.Process` is a custom Qt C++ wrapper, not a Node.js ChildProcess or Qt QProcess instance.
* Calling `proc.kill()` raises `TypeError: Property 'kill' of object Process(...) is not a function`, terminating JavaScript execution immediately and aborting sequential commands.

### Critical Constraints
* To terminate or cancel a running Quickshell process, assign `proc.running = false`.
* Check process liveness with `if (proc.running) proc.running = false;`.

---

## 🔤 `IconButton` Property API (`font` vs `fontStyle`)

### The Issue
* `MaterialIcon` uses `fontStyle` for specifying icon typography tokens (e.g. `Tokens.font.icon.small`).
* In contrast, `IconButton` is a `ButtonBase` derivative which exposes `property alias font: label.font`.
* Assigning `fontStyle` to `IconButton` results in `Cannot assign to non-existent property "fontStyle"`.

### Critical Constraints
* Always use `font: Tokens.font.icon.small` when customizing an `IconButton`.

---

## 🖼️ Wayland Layer Shell Z-Ordering & Sandwiched Virtual Clock Depth

### The Issue
* Wayland layer shell protocol renders `WlrLayer.Bottom` strictly in front of `WlrLayer.Background`.
* If a parallax wallpaper defines a virtual clock layer in the middle of its layers (e.g. index 2 with foreground layers at index 3 and 4), rendering the clock on `WlrLayer.Bottom` (needed for pointer click/drag interactivity) while all wallpaper image layers are rendered inside `Wallpaper.qml` on `WlrLayer.Background` causes the clock to be drawn on top of all layers, completely breaking foreground occlusion.
* Furthermore, bundling `hasOpenWindows` directly into `wallpaperCovered: isFullscreen || hasOpenWindows` causes `wallpaperCovered` to become `true` whenever any window is open on the workspace, which in turn zeros out `targetIntensity` and hides `parallaxContainer`, completely freezing and killing parallax motion during normal windowed multitasking.

### Critical Constraints
1. **Split Layer Rendering Across Layer Shell Surfaces:**
   * Layers preceding `virtual://clock` (`index < clockLayerIndex`) must be rendered in `Wallpaper.qml` on `WlrLayer.Background`.
   * The interactive `DesktopClock` must be rendered on `WlrLayer.Bottom` in `Background.qml`.
   * Foreground layers succeeding the clock (`index > clockLayerIndex`) must be rendered on `WlrLayer.Bottom` directly above `DesktopClock` in `foregroundLayersContainer`.
2. **Set `enabled: false` on Foreground Layers:**
   * Overlay image layers on `WlrLayer.Bottom` must declare `enabled: false` so they remain completely click-through, ensuring mouse clicks and drag gestures reach `DesktopClock` beneath.
3. **Decouple `hasOpenWindows` from `wallpaperCovered`:**
   * Keep `wallpaperCovered` bound solely to `isFullscreen`.
   * Retain 65% depth motion during windowed multitasking (`targetIntensity: wallpaperCovered ? 0.0 : (hasOpenWindows ? intensity * 0.65 : intensity)`), reserving windowed pause exclusively for video/GIF wallpapers (`videoPaused`).

---

## 🧩 Nilastia Plugin Development & Qt QML Quirks

### 1. Symlinked Plugin Directories & `File name case mismatch`
* **The Issue:** When a plugin directory under `~/.local/share/nilastia/plugins/author.name` is a symlink pointing to another directory (such as `/home/saravana/projects/nilastia-plugin`), Qt's `QQmlTypeLoader` verifies path casing by comparing `QFileInfo(resolvedPath).canonicalFilePath()` to `resolvedPath`. Because `canonicalFilePath()` follows symlinks, the paths differ, causing Qt to fail loading custom component types with `File name case mismatch`.
* **Critical Constraint:** Never make the installed plugin directory a symlink. Use a real directory, or use hardlink cloning (`cp -al <source-repo> ~/.local/share/nilastia/plugins/<plugin>`) so files share identical inodes and live edits reflect immediately without triggering Qt's symlink canonical path mismatch.

### 2. Quickshell `Process` Stdio & Input
* **The Issue:** `Quickshell.Io` provides `StdioCollector` for stdout/stderr, but does not provide a `StdioWriter` type. Attempting to declare `stdin: StdioWriter {}` results in `StdioWriter is not a type`.
* **Critical Constraint:** For batch data passing, pass file arguments (e.g. `--batch-file /tmp/data.json`) or CLI argument strings rather than relying on stdin QML components.

### 3. `StyledWindow` Property Bindings
* **The Issue:** `StyledWindow` extends `PanelWindow` and does not expose an `active` property. Referencing `win.active` in child items (such as `Shortcut { enabled: win.active }`) assigns `undefined`, triggering `Unable to assign [undefined] to bool`.
* **Critical Constraint:** Bind `Shortcut.enabled` directly to the plugin's state property (e.g. `root.active`).

### 4. Google Lens "Expired Visual Search" & Bot Detection vs Browser-Native Form POST
* **The Issue:** Automated uploads to `https://lens.google.com/upload` or `/v3/upload` using Python `urllib.request` or `requests` generate server-side visual search requests (`vsrid` and `gsessionid`) that Google flags with anti-bot challenge or ties to ephemeral cookies (`NID`, `__Secure-STRP`). Even if `&lns_vfs=e` is stripped, when the redirected URL is subsequently launched in an external browser (Brave), the browser's separate session lacks the upload cookies. Google rejects the request, permanently displaying "Expired visual search" and freezing on skeleton loading ("Thinking a little longer").
* **Critical Constraint:** Never execute Google Lens image uploads from standalone Python subprocesses. Instead, generate an automated local HTML launcher (`/tmp/cts-lens.html`) embedding the selection image as base64, synthesize a `File` object via standard HTML5 `DataTransfer`, and auto-submit a hidden form targeting `https://lens.google.com/upload?ep=subb&hl=en`. Launch Brave pointing to `file:///tmp/cts-lens.html`. This forces the upload POST to originate directly from Brave's own network stack and origin, using the user's real browser profile cookies. Google Lens immediately returns valid visual matches without expiration errors.

### 5. `Tokens.font.icon` Token Availability
* **The Issue:** In Nilastia, `Tokens.font.icon` only defines `small`, `medium`, `large`, and `extraLarge`. Declaring non-existent tokens like `Tokens.font.icon.extraSmall` passes JS parsing at runtime but evaluates to `undefined`, causing QML property warnings (`Unable to assign [undefined] to QFont`).
* **Critical Constraint:** Always check `Tokens.font.icon` for valid sizes (`small`, `medium`, `large`, `extraLarge`) or use the builder syntax: `Tokens.font.icon.size(12).build()`.

### 6. Qt6 QML `Font` Weight Enums (`Font.DemiBold` vs `Font.SemiBold`)
* **The Issue:** In Qt6 QML `Font`, there is no `Font.SemiBold` enum; the enum is named `Font.DemiBold` (value 63). Using `Font.SemiBold` throws `Unable to assign [undefined] to int`.
* **Critical Constraint:** Always specify `font.weight: Font.DemiBold`.

### 7. QML Anchoring to Non-Parent / Non-Sibling Descendants
* **The Issue:** In Qt Quick, `Item.anchors` can only anchor to sibling items or the direct parent item. Attempting to anchor a popup (child of `root`) to an item deeply nested inside child layout rows (`RowLayout -> RowLayout -> targetLangBtn`) produces `Cannot anchor to an item that isn't a parent or sibling`.
* **Critical Constraint:** Anchor popups to their immediate parent or sibling, or map coordinates dynamically using `mapToItem()`.

### 8. Tesseract Multilingual OCR & User-Space `TESSDATA_PREFIX`
* **The Issue:** Default Tesseract installations on Linux only include English (`eng`), `osd`, and occasionally Spanish (`spa`). Invoking `tesseract` without `-l` defaults strictly to English, producing complete gibberish or empty text when attempting to read CJK (Japanese/Chinese), Indic (Tamil/Hindi), Cyrillic (Russian), or Arabic characters. Furthermore, installing system language packs via `pacman -S` requires root privileges (`sudo`).
* **Critical Constraint:** Do not require root privileges. Store language models in user-space at `~/.local/share/tessdata/` and configure `TESSDATA_PREFIX=~/.local/share/tessdata`. Use official `tessdata_fast` 8-bit quantized integer LSTM models (identical to modern Android on-device models), and invoke Tesseract with `-l eng+spa+fra+deu+jpn+tam+hin+chi_sim+kor+rus+ara+ita` for simultaneous script detection.

### 10. Tesseract CLI Options Order & Configfile Position
* **The Issue:** In Tesseract CLI syntax, options (`-l`, `--oem`, `--psm`) must strictly precede any output configfile (`tsv`). Passing `tsv` before `--oem` or `--psm` causes Tesseract to misparse arguments or treat flags as input files, resulting in silent syntax failures and 0 detected words.
* **Critical Constraint:** Always place `tsv` as the very last argument: `["tesseract", image_path, "stdout", "-l", lang_arg, "--oem", "1", "--psm", "6", "tsv"]`.

### 10.1 Full-Screen Multi-Language OCR vs Crop-Only ROI OCR
* **The Issue:** Running Tesseract across an entire 1080p desktop with 10+ languages (`eng+spa+fra+deu+jpn+tam+hin+chi_sim+kor+rus+ara+ita`) evaluates multi-script LSTM neural models on the entire frame, locking the CPU and taking 4.5–6.0 seconds.
* **Critical Constraint:** Never run OCR on the full display screenshot. Crop strictly to the user's circled or dragged rectangle (ROI) in memory using PIL (~30ms) before passing to Tesseract (`--psm 6 tsv`). Because user ROIs are small (e.g. 300x150 px), Tesseract OCR completes in 160–180ms, delivering instant Google Lens speeds without freezing the desktop shell.
* **Coordinate Remapping:** Words parsed from TSV have coordinates relative to the crop `(0, 0, w, h)`. In QML, mapping back to screen space is simply `screenX = crop.x + word.x`, `screenY = crop.y + word.y`.

### 10.2 Wayland `wl-copy` Text Argument vs Stdin Pipe
* **The Issue:** Spawning `wl-copy` via Python subprocess piping text into `stdin` can result in empty clipboard buffers or `wl-paste: Nothing is copied` if the pipe terminates before the Wayland compositor captures the data source.
* **Critical Constraint:** Pass the text string directly as a command-line argument: `subprocess.run(["wl-copy", text], check=True)`. This allows `wl-copy` to fork into background daemon mode cleanly.

### 11. UEFI NVRAM Bootloader Aliasing (rEFInd Masquerade)
* **The Issue:** When rEFInd is installed alongside Windows, some installers create or rename the NVRAM entry to `"Windows Boot Manager"` (`\EFI\refind\refind_x64.efi`) to prevent aggressive UEFI firmware from bypassing Linux. In BIOS setup, this presents as two duplicate "Windows Boot Manager" entries with no visible CachyOS or GRUB entry.
* **Critical Constraint:** When registering direct Linux boot options into BIOS priority, run `grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=cachyos --recheck`. This creates a clean `Boot000X* cachyos` entry in UEFI NVRAM and sets it as the primary entry in `BootOrder`.

### 12. Browser-Agnostic Web App Windows & Floating Niri Side-Drawers
* **The Issue:** Hardcoding `brave` as the browser binary causes `FileNotFoundError` or silent failures on Linux installations where Brave is not installed (e.g. users running Chrome, Chromium, Firefox, Zen, Vivaldi, or minimal setups). Furthermore, Gecko/Firefox browsers do not support `--app=<URL>` (which strips URL bars and tabs to create a desktop app drawer), and WebKit2GTK standalone webviews trigger Google anti-bot verification and 403 Forbidden due to missing user profile cookies.
* **Critical Constraint:** Implement prioritized automatic browser resolution:
  1. Chromium-based browsers (`brave`, `google-chrome-stable`, `chromium`, `vivaldi`, `microsoft-edge`) support `--app=<URL> --window-size=640,980` for native floating drawer presentation.
  2. Gecko-based browsers (`zen-browser`, `firefox`, etc.) fallback to `--new-window <URL>`.
  3. Generic systems fallback to `xdg-open <URL>`.
  4. Systems with zero browsers must gracefully copy the image crop to the system clipboard via `wl-copy` and dispatch a desktop alert via `notify-send` without crashing.
  5. In Niri compositor rules, expand the `app-id` matching regex to cover all Chromium variants (`r#"^(brave|chrome|chromium|google-chrome|vivaldi|microsoft-edge|opera)-.*(google\.com|cts-lens).*"#`) so any installed Chromium browser automatically floats at 640px docked to the screen edge.

---

## Niri Layer Blur vs Fullscreen Drawers Surface (ext-background-effect-v1)

### The Issue
* The desktop shell drawer window (`modules/drawers/ContentWindow.qml`) is a fullscreen layer-shell surface with `anchors.fill: parent` (1920x1080).
* In Niri's configuration (`80-layer-rules.kdl`), adding `blur true` to `match namespace="nilastia-drawers"` instructs Niri to blur the entire surface rectangle. As a consequence, whenever any drawer or shell element activates, Niri applies blur across the entire 1920x1080 screen, making the entire desktop, wallpaper, and application windows completely blurry.
* In addition, `bar` in `ContentWindow.qml` (`BarWrapper`) only defines `implicitWidth` (not `width`). Referencing `bar.width` in `blurRegionRef` evaluates to 0, which previously prevented blur from being applied behind the taskbar.

### Critical Constraints
1. **Never Specify `blur true` on Fullscreen Shell Layers in Niri Rules:**
   * In `80-layer-rules.kdl`, the rule for `match namespace="nilastia-drawers"` must ONLY define color/sampling parameters:
     ```kdl
     layer-rule {
         match namespace="nilastia-drawers"
         background-effect {
             xray false
             noise 0
             saturation 1
         }
     }
     ```
   * Do NOT put `blur true` in this rule.
2. **Rely on Client Blur Regions (`ext-background-effect-v1`):**
   * Quickshell passes exact component sub-rectangles to Niri via `BackgroundEffect.blurRegion`.
   * Niri automatically applies blur to the sub-regions specified in the region list (taskbar, open drawer panel, OSD card, notifications).
3. **Use `bar.implicitWidth`:**
   * Always reference `bar.implicitWidth` when sizing the taskbar blur region.
4. **Avoid Dynamic `layer.enabled` Toggling During Transitions:**
   * Toggling `layer.enabled: opacity > 0 && opacity < 1.0` or `offsetScale > 0 && offsetScale < 1` forces Qt Quick to synchronously allocate new GPU Framebuffer Objects (FBOs) on frame 1 and destroy them when the transition finishes. Furthermore, active background children (media progress, timers, system graphs) mark the layer dirty, triggering expensive mid-animation re-renders.
   * Rely on direct GPU scene graph node translation and opacity fades. Direct rendering has zero allocation overhead and eliminates transition hitches.
5. **Never Bind Blur Regions to Animated Frame-by-Frame Geometry:**
   * Binding `blurRegionRef` properties (`y`, `height`) to animating scales (e.g. `offsetScale` or `Math.max(0, dashBg.y)`) dispatches `set_blur_region` Wayland IPC calls on every frame (~50 calls at 144Hz). This causes compositor damage thrashing and frame drops.
   * Bind the blur region to a static target resting rectangle when the panel is active (`y: 0`, `height: panel ? panel.height : 0`) so the region is committed only once on open and once on close.
6. **Avoid Animating Outer Container `implicitWidth` / `implicitHeight` on Tab Views:**
   * Putting `Behavior on implicitWidth` / `implicitHeight` on dynamic tab view containers causes the entire parent card to resize continuously across the animation duration. Because `Wrapper.qml` anchors to `nonAnimHeight`, this causes visible morphing lag and triggers layout passes across the shell. Tab changes should switch child views with fast translation and opacity fades without animating the outer container boundaries.

---

## Hybrid Laptop Multi-GPU Screen Recording (Intel KMS vs NVIDIA NVENC)

### The Issue
* On hybrid graphics laptops, the internal display panel (`eDP-1`) is physically wired to the integrated GPU (`/dev/dri/card1`).
* In the power-saving `niri-session`, the desktop compositor runs on the Intel iGPU.
* Launching `gpu-screen-recorder -w eDP-1` queries the KMS display device for `eDP-1` and defaults to Intel VA-API (`h264_vaapi`). The dedicated NVIDIA GPU (RTX 4050) remains in low-power idle (D3cold).
* Without PRIME render offload variables, `gpu-screen-recorder` never creates an NVIDIA EGL context and fails to engage NVENC.

### Critical Constraints
1. **Inject NVIDIA PRIME Offload Variables:**
   * To encode with NVIDIA NVENC while capturing an Intel KMS display buffer, the recorder process must be launched with:
     ```bash
     __NV_PRIME_RENDER_OFFLOAD=1
     __GLX_VENDOR_LIBRARY_NAME=nvidia
     __VK_LAYER_NV_optimus=NVIDIA_only
     ```
   * `gsr-kms-server` imports the Intel KMS DMA-BUF frame buffer into NVIDIA's EGL context as an external texture and encodes directly via `h264_nvenc` or `av1_nvenc`.
2. **Implement Graceful Fallback:**
   * If NVIDIA offload fails to initialize in auto mode (e.g. driver suspend/resume glitch or device unavailable), `nilastia record` must automatically retry with a clean environment without offload variables to fall back to Intel VA-API rather than failing the user recording request.
3. **Strip Quickshell / Systemd Mesa & Intel Isolation Variables:**
   * When Quickshell runs under systemd (`niri-nilastia-shell.service`), it inherits Mesa/Intel-forcing environment variables intended to keep the compositor on the iGPU:
     ```bash
     CUDA_VISIBLE_DEVICES=""
     NVIDIA_VISIBLE_DEVICES=""
     __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json
     VK_DRIVER_FILES=/usr/share/vulkan/icd.d/intel_icd.json
     LIBVA_DRIVER_NAME=iHD
     VDPAU_DRIVER=va_gl
     WLR_RENDER_DRM_DEVICE=/dev/dri/renderD128
     INIR_GPU_POLICY=intel
     ```
   * Child commands executed via `Quickshell.execDetached` inherit this exact environment. Specifically, `CUDA_VISIBLE_DEVICES=""` causes CUDA initialization to fail (`cuInit failed, error: no CUDA-capable device is detected (result: 100)`), preventing `gpu-screen-recorder` from detecting NVENC capabilities.
   * Any CLI wrapper intended to access NVIDIA hardware offload must actively pop all of these variables from the process environment before applying NVIDIA PRIME variables.

---

## QML Animation Collisions & Click-Through on Transparent Elements

### The Issue
* In `modules/dashboard/media/LyricList.qml`, loading lyrics displayed a continuous spinner even after lyrics were fetched. The underlying lyrics list was interactive and clickable through the spinner.
* This was caused by three architectural issues:
  1. **Q_PROPERTY Signal Mismatch:** `plugin/src/Nilastia/Services/lyrics.hpp` declared `Q_PROPERTY(bool hasLyrics ... NOTIFY lyricsChanged)` while `lyrics.cpp` emitted `hasLyricsChanged()`. As a result, QML property bindings on `Lyrics.hasLyrics` did not re-evaluate when lyrics loaded.
  2. **Animation Collision:** Combining `Transition`, `Behavior on opacity`, and `Behavior on lyricList` on the same property (`lyrics.opacity`) caused state transitions to be interrupted mid-flight, leaving `loadingIndicator` at opacity 1 and `lyrics` at opacity 0.
  3. **Event Interception at Zero Opacity:** In Qt Quick, items with `opacity: 0` remain fully interactive and receive mouse clicks unless explicitly disabled (`enabled: false`) or hidden (`visible: false`).

### Critical Constraints
1. **Never Combine `Transition` and `Behavior` on the Same Property:**
   * In Qt Quick, a `Behavior` overrides and cancels an active `Transition` on that property. Use one or the other, preferably uniform `Behavior on opacity { Anim { type: Anim.DefaultEffects } }` for simple state-driven fades.
2. **Never Place Behaviors on Array/Var Properties to Animate Child Properties:**
   * Declaring `Behavior on lyricList { SequentialAnimation { Anim { target: lyrics; property: "opacity" } } }` interrupts state-driven transitions whenever data updates.
3. **Enforce Click-Through Protection on Hidden Elements:**
   * Always bind `visible: opacity > 0` and `enabled: opacity > 0.05` on interactive elements (like `ListView` delegates) so that zero-opacity elements do not intercept mouse events or steal clicks from overlays.
4. **Synchronize Q_PROPERTY Notification Signals:**
   * Always verify that the signal name in `Q_PROPERTY(... NOTIFY <signal>)` exactly matches the signal emitted in C++ setters.

---

## Battery Monitor Automation Overriding User Compositor Preferences

### The Issue
* When "Adaptive compositor blur" was enabled, `BatteryMonitor.qml` ran `applyAdaptiveBlur()` on boot (`UPower.displayDevice.onReadyChanged`) and on power events (`UPower.onOnBatteryChanged`).
* `applyAdaptiveBlur()` unconditionally evaluated `enable = !UPower.onBattery` and called `Compositor.saveValue("layer_blur_enabled", enable)`. When running on AC power, `enable` evaluated to `true`, rewriting `~/.config/niri/config.d/80-layer-rules.kdl` with `blur true` and reloading Niri.
* Furthermore, if the user toggled off "Adaptive compositor blur", the `else` branch in `applyAdaptiveBlur()` also called `Compositor.saveValue("layer_blur_enabled", true)`.
* As a result, anytime the user turned off shell blur in Nexus -> Compositor -> Blur & Transparency, on the next reboot or charger event, `BatteryMonitor.qml` forcefully turned blur back on.

### Critical Constraints
1. **Never Assume Blur Should Default to True on AC:**
   * Blur is a user aesthetic preference, not a compulsory hardware state. Users may deliberately choose to keep window blur or layer blur disabled at all times.
2. **Track User Preferences Separately from Temporary Power States:**
   * Store user preferences in `GlobalConfig` (`preferredLayerBlur` and `preferredWindowBlur`).
   * When on AC power or when adaptive blur is disabled, restore the user's preferred values (`GlobalConfig.general.battery.preferredLayerBlur`), never hardcoded `true`.
3. **Guard Against Redundant File Writes:**
   * Always verify `if (Compositor.layer_blur_enabled !== targetState)` before calling `Compositor.saveValue()`. This avoids rewriting Niri config files and triggering debounced compositor reloads on every system startup.

---

## Intel DRM KMS Tiling Modifiers vs NVIDIA EGL Import (Glitched Screen Recording)

### The Issue
* On hybrid graphics laptops (Intel iGPU + NVIDIA dGPU), using `gpu-screen-recorder` with NVIDIA offload (`__NV_PRIME_RENDER_OFFLOAD=1`) produces heavily corrupted video filled with horizontal pink/green zig-zag striping artifacts.
* **Mechanism:**
  1. The internal display (`eDP-1`) is wired to the integrated Intel GPU (`/dev/dri/card1`).
  2. Direct display capture tools (`gpu-screen-recorder`) use KMS scanout capture (`gsr-kms-server`), acquiring the DRM framebuffer directly from the Intel display hardware.
  3. Intel Mesa formats scanout buffers with Intel hardware tiling modifiers (`I915_FORMAT_MOD_Y_TILED` or `4_TILED`).
  4. When `gpu-screen-recorder` creates an EGLImage on the NVIDIA driver from this DMA-BUF, the NVIDIA EGL driver fails to import the Intel tiling modifier (`gsr error: failed to create egl image with modifiers, trying without modifiers`).
  5. The recorder falls back to reading the buffer linearly without modifiers. Reading Y-tiled memory as linear pixels scrambles the pixel coordinates, producing horizontal striped pink/green glitching across the entire frame.
  6. Furthermore, `gpu-screen-recorder` explicitly rejects PRIME offload with Wayland portal capture (`use of prime-run with -w portal option is currently not supported. Disabling prime-run`).

### Critical Constraints
1. **Never Use Direct KMS Scanout Capture Across Heterogeneous GPUs:**
   * Do not pass Intel DRM framebuffers directly to NVIDIA EGL for zero-copy texture binding; the NVIDIA driver will never support Intel hardware tiling modifiers.
2. **Use Wayland `wlr-screencopy` with Hardware NVENC (`wf-recorder`):**
   * Use `wf-recorder` (`wlr-screencopy-unstable-v1`) for NVIDIA dGPU recording. Niri exports compositor frames, and FFmpeg safely maps the buffers to NV12/RGB before uploading to NVIDIA NVENC (`h264_nvenc`, `hevc_nvenc`, `av1_nvenc`).
   * This yields 100% clean, uncorrupted video with zero modifier errors and full hardware GPU encoding on the RTX 4050.
3. **Check Both Recorder Process Names in Shell Singletons:**
   * Use `pidof gpu-screen-recorder wf-recorder` in shell process-checkers (`services/Recorder.qml`) rather than hardcoding a single recorder executable.

---

## Screen Recorder UI State Desynchronization & Notification Blocking

### The Issue
* When initiating recording from the Quick Settings / Utilities drawer (`modules/utilities/cards/Record.qml`), the UI temporarily displayed the pause and stop buttons, but within 2 seconds the buttons vanished and reverted to showing the "Record fullscreen" SplitButton while recording continued in the background.
* **Mechanism:**
  1. `Recorder.qml` used a `pollTimer` that ran every 2000ms. If the timer triggered before `nilastia record` had fully initialized and spawned `wf-recorder` (especially during region selection with `slurp` or process launch), `pidof` returned exit code 1.
  2. `checkProc.onExited` executed `props.running = code === 0;`, flipping `props.running` back to `false` and hiding the pause/stop controls while the recorder was actively launching.
  3. `pollTimer` had `running: props.running`. Once `props.running` became `false`, polling stopped entirely, permanently desynchronizing the UI from the background process.
  4. In `record.py`, `notify-send --action=...` blocked the Python process until the user interacted with the notification or it timed out, leading to hanging CLI processes.

### Critical Constraints
1. **Always Implement a Startup Grace Period for Asynchronous Recorders:**
   * Provide a grace period timer (`startupGraceTimer` for 4000ms) during which `onExited` does not flip `props.running` to `false` if `pidof` has not yet detected the newly spawned recorder.
2. **Keep Polling Active Continuously:**
   * Do not tie the polling timer's running state exclusively to `props.running`. Polling should run periodically (`running: true`) so that external recordings (started via terminal) or background recordings are always detected and synchronized.
3. **Execute Process Start and Stop Directly:**
   * Never defer process execution to `onExited` callbacks of state-checking processes. Call `Quickshell.execDetached` immediately in `start()`, `stop()`, and `togglePause()`.
4. **Never Block on Action Notifications:**
   * When using `notify-send --action`, spawn the action handler in a detached process (`start_new_session=True`) so that the parent script returns immediately without blocking.
5. **Always Run `cmake --install build` After Modifying Shell QML Files:**
   * `~/.config/quickshell/niri-nilastia-shell` is symlinked to `build/install/etc/xdg/quickshell/nilastia`, not the source repo root.
   * Editing files in `services/` or `modules/` does not affect runtime Quickshell until `cmake --install build` is run and `niri-nilastia-shell.service` is restarted.
6. **Provide Explicit `--start` and `--stop` Subcommand Flags:**
   * Do not rely solely on toggle behavior (`nilastia record`) for programmatic UI buttons. If the process state is temporarily out of sync, a toggle call could accidentally start a recording when the user intended to stop it. Always use explicit `nilastia record --start` and `nilastia record --stop`.

---

## Quickshell QSettings Failures & Wayland Idle Inhibitor Surface Mapping

### The Issue
* When activating "Keep Awake" (caffeine toggle), the laptop did not go to sleep, but the screen still locked after 180 seconds and the display powered off (`dpms off`) after 300 seconds.
* **Mechanism:**
  1. `QtCore.Settings` and `Qt.labs.settings` require application metadata (`organizationName` and `applicationName`). Quickshell does not initialize these properties on its internal `QCoreApplication`, causing `Settings` instantiation in QML singletons to fail with `AccessError (Status code is: 1)`.
  2. Because of this error, `Settings` failed to write to disk and silently reset `enabled` back to `false` in Quickshell memory upon reload or reboot.
  3. Meanwhile, `systemd-inhibit` remained running in the background from previous executions.
  4. In `modules/IdleMonitors.qml`, timeout handlers checked `IdleInhibitor.enabled`. Because Quickshell believed `enabled` was `false`, `IdleMonitors` permitted the 180s `lock` and 300s `dpms off` timers to fire. Meanwhile, `systemd-inhibit` only blocked logind sleep (600s).
  5. Furthermore, in `services/IdleInhibitor.qml`, the component defined `IdleInhibitor { ... }` inside a file named `IdleInhibitor.qml`. This caused a QML type shadowing collision where the component shadowed Quickshell's Wayland `IdleInhibitor` type with its own component name.
  6. The underlying `PanelWindow` had `screen: null`. Under Wayland layer-shell specifications, an unmapped layer surface with no assigned `wl_output` is never presented, causing compositors (Niri/Smithay) to ignore `zwp_idle_inhibit_manager_v1`.

### Critical Constraints
1. **Never Use Unqualified `Settings` in Quickshell:**
   * Do not use `QtCore.Settings` or `Qt.labs.settings` without an explicit custom file path.
   * Use Quickshell's native `PersistentProperties` (`reloadableId: ...`) or direct state file watchers (`~/.local/state/nilastia/...`) for reliable disk persistence.
2. **Always Namespace Wayland Types in Colliding File Names:**
   * If a QML singleton file is named `IdleInhibitor.qml`, import Quickshell's Wayland types using a namespace: `import Quickshell.Wayland as Wayland`, and reference `Wayland.IdleInhibitor`.
3. **Always Bind Layer Surfaces to a Screen for Protocol Inhibitors:**
   * Protocol-level inhibitors (`zwp_idle_inhibit_manager_v1`) require the window surface to be mapped to an active output. Always set `screen: Quickshell.screens[0] ?? null` on the inhibitor `PanelWindow`.
4. **Synchronize All Idle Timers and Sleep Inhibitors:**
   * Both Wayland compositor idle monitors (`IdleMonitors.qml`) and OS sleep inhibitors (`systemd-inhibit`) must be controlled synchronously by the same state.

---

## Screen Recording Bitrate Caps, Default Quality Fallback, and Color Space Degradation

### The Issue
* Screen recordings made without passing `-q` or `--quality` suffered from severe quality loss, pixelation, motion blur, and washed-out colors.
* **Mechanism:**
  1. `cli/src/nilastia/subcommands/record.py` previously resolved `quality` as `getattr(self.args, "quality", None) or record_cfg.get("quality")`. When neither was set, `quality` was `None`.
  2. Because `quality` was `None`, the conditional block configuring encoder quality was skipped entirely.
  3. In `wf-recorder`, when no bitrate (`-p b=...`), rate-control (`-p rc=...`), or constant quality (`-p cq=...`) parameter is provided, FFmpeg defaults to a fixed **2000 kbps (2 Mbps)** bitrate ceiling.
  4. For a 1920x1080 resolution display running at 144 FPS, 2 Mbps allocates less than 1.4 KB per frame, causing massive macroblocking, pixelation, and motion blur during any window animation or scrolling.
  5. Furthermore, without explicit color metadata, encoders defaulted to legacy standard-definition `bt470bg` color space with limited TV color range (16-235), making deep blacks and vibrant colors appear washed out and muddy.

### Critical Constraints
1. **Always Enforce a High-Quality Default:**
   * Never permit `quality` to resolve to `None`. Default to `very_high` in code (`record_cfg.get("quality", "very_high")`).
2. **Explicitly Configure High Bitrates for High-FPS Encoders:**
   * For 1080p 144 FPS, target 35 to 50 Mbps variable bitrates (`-p b=35M -p maxrate=50M -p bufsize=60M`) with hardware encoder presets (`preset=p5`, `tune=hq`, `rc=vbr`, `cq=18`).
3. **Always Force BT.709 High Definition Colorimetry:**
   * Always pass `-x yuv420p -p color_primaries=bt709 -p color_trc=bt709 -p colorspace=bt709` so output video reproduces desktop RGB colors with 100% fidelity across all media players and web browsers.
4. **Leverage Native KMS Zero-Copy Capture on Hybrid Laptops:**
   * On hybrid Optimus systems where `eDP-1` is wired to the Intel display hardware, `gpu-screen-recorder` using Intel KMS zero-copy (`gsr-kms-server`) provides the lowest latency, 144 FPS smoothness, and crystal-clear text without waking the dedicated NVIDIA GPU.

---

## Systemd KillMode, QML Teardown Race Conditions, and Lock Surface Hierarchy

### The Issue
* Several recurring runtime issues were discovered in user journal logs:
  1. **Orphan Process Accumulation:** Multiple `nmcli monitor` processes remained running in systemd user cgroups across shell restarts. With `KillMode=process`, systemd only stopped the main quickshell PID, leaving background subprocesses running forever and accumulating over time.
  2. **Notification Delegate Teardown Crashes:** When notifications were closed or dismissed, QML nullified `modelData` while the exit animation ran, causing `TypeError: Cannot read property 'actions' of null` and `property 'urgency' of null`.
  3. **WlSessionLockSurface Property Mismatch:** `LockSurface.qml` passed itself (`lock: root`) to child components. `WlSessionLockSurface` does not expose `locked: bool`, which is instead defined on the parent `WlSessionLock` (`root.lock.locked`). This led to `Unable to assign [undefined] to bool` in `Resources.qml`.
  4. **XKB Compose File Missing Error:** Systems configured with `LC_CTYPE=en_IN` caused xkbcommon to fail loading compose tables because `/usr/share/X11/locale/locale.dir` mapped `en_IN` to non-existent `en_IN.ISO8859-1`.

### Critical Constraints
1. **Always Use `KillMode=mixed` in Desktop Shell Services:**
   * Desktop shells spawn various long-running child daemons (`nmcli monitor`, `systemd-inhibit`, etc.). Using `KillMode=mixed` sends `SIGTERM` to the main process and clean `SIGKILL` to any surviving children, preventing resource leaks.
2. **Always Guard QML Repeater/Delegate Properties with Optional Chaining:**
   * During visual unmount animations, delegate models can transition to `null` before the visual item is destroyed. Always use optional chaining and nullish coalescing: `modelData?.prop ?? fallback`.
3. **Expose `locked` on WlSessionLockSurface:**
   * Sub-components often receive the surface item rather than the session lock object. Expose `readonly property bool locked: lock?.locked ?? false` on the surface to ensure seamless boolean binding.
4. **Enforce UTF-8 in XKB Locale Environment:**
   * When handling locales like `en_IN`, ensure `export LC_CTYPE="en_IN.UTF-8"` is set so xkbcommon maps to `en_US.UTF-8/Compose`.

---

## Qt Quick ShaderEffect Uniform Buffer Layout & Plugin Settings Dropdown Alignment

### The Issue
* When extending custom fragment shaders (`ShaderEffect`) with additional animation properties (such as `triggerWave`), mismatching uniform struct alignment in std140 layout can corrupt subsequent uniform values or prevent shader compilation.
* In std140 layout, `vec2` requires an 8-byte alignment. If scalars preceding `vec2 resolution` total an odd multiple of 4 bytes, `vec2 resolution` will have padding inserted, offsetting the property bindings passed by QML.
* Furthermore, auto-generated settings in `PluginsPage.qml` historically assumed choice options mapped to zero-indexed integer values (`currentIndex`), breaking when setting objects saved string identifiers (such as `"brave"` or `"auto"`).

### Critical Constraints
1. **Enforce 8-Byte Alignment Before Vector Types in Uniform Blocks:**
   * Group scalars (`float`) in multiples of 2 (or 4) before `vec2` or `vec4` uniforms to prevent implicit padding from desynchronizing QML property reflection.
2. **Handle Both String Identifiers and Integer Indices in Option Steppers:**
   * In option list delegates, check if `settingsObj[keyName]` is a string or number. If string, use `optionsList.indexOf(val)` to determine active index and write back the string value on stepper clicks.
3. **Use Dedicated `SettingsUi.qml` for Custom Dropdown Selectors:**
   * When rich dropdown menus (`SelectRow` with `MenuItem`) or dynamic host scans are needed, define `"settingsUi": "SettingsUi.qml"` in `manifest.json`.

---

## Google Lens HTTP Upload, Chromium Detached Spawning & 144Hz Shader Animation

### The Issue
1. **Modern Chromium Sandbox Blocks `file://` Cross-Origin POST:**
   * Programmatic form submission (`document.getElementById("form").submit()`) with multipart image data from `file:///tmp/cts-lens.html` to `https://lens.google.com/upload` is blocked by Chromium and Brave security sandboxes, leaving the browser open on a blank or error screen.
2. **Argparse Attribute Error Aborted Execution:**
   * In `backend/lens.py`, removing `--no-launch` from argument parsing while retaining `args.no_launch` in `main()` resulted in `AttributeError: 'Namespace' object has no attribute 'no_launch'`, crashing the script before any browser could be spawned.
3. **QML JavaScript Timers Cause Micro-Stutter and Lock to 60Hz:**
   * Using a QML `Timer { interval: 16; onTriggered: root.shaderTime += 0.03 }` wakes the V8 JS engine every 16ms on the main GUI thread, preventing smooth 144 FPS rendering and causing micro-stutters during screen transitions.
4. **Double Alpha Squaring in Shader Compositing:**
   * Multiplying `borderRgb = borderColor * borderAlpha` and then outputting `fragColor = vec4(finalRgb * totalAlpha, totalAlpha)` squares the alpha falloff (`alpha^2`), abruptly extinguishing the outer atmospheric glow and creating visual seams.

### Critical Constraints
1. **Google Lens URL Ingestion Protocol vs Session Cookie Mismatch:**
   * Direct multipart uploads performed from standalone Python subprocesses receive visual search session tokens (`vsrid` and `gsessionid`) tied to the upload request's ephemeral session cookies (`NID`). When an external user browser (Firefox or Chrome, logged into user accounts) attempts to load `/search?vsrid=...&lns_vfs=e`, Google detects an unauthorized cross-account session and rejects the request with HTTP 403 Forbidden ("Your client does not have permission to get URL...").
   * Furthermore, using temporary hosts behind Cloudflare anti-bot verification (such as `tmpfiles.org/dl/`) results in Cloudflare returning HTTP 403 when Google's scraper attempts to download the image. Google Lens receives no image data and hangs indefinitely on skeleton loading ("Thinking a little longer").
   * **Solution:** Upload the cropped selection to an unblocked, direct static image host (`uguu.se` primary, `freeimage.host` fallback) and pass the public URL directly to Google Lens's GET ingestion endpoint: `https://lens.google.com/upload?url={IMAGE_URL}`. The browser navigates via standard GET, sends its own user session cookies, and Google Lens fetches the image and serves visual results without 403 errors or loading hangs.
2. **Always Use `start_new_session=True` When Spawning Desktop Applications:**
   * Pass `start_new_session=True` to `subprocess.Popen` when launching browsers or external viewers so the process detaches into its own session and survives after Python exits.
3. **Drive Shader Time via SceneGraph `NumberAnimation`:**
   * Offload continuous shader parameters to Qt Quick's SceneGraph render thread using `NumberAnimation { property: "shaderTime"; loops: Animation.Infinite; duration: 314159 }`. This interpolates smoothly at native 144Hz with 0% CPU consumption.
4. **Adhere Strictly to Pre-multiplied Alpha Blending in Fragment Shaders:**
   * Compute color accumulation using standard Porter-Duff Over: `rgb = rgb * (1.0 - alpha) + srcColor * alpha` and output `vec4(rgb * qt_Opacity, alpha * qt_Opacity)`. Never re-multiply already pre-multiplied colors by `alpha`.

---

## Nilastia Plugin Architecture, Quickshell WlrLayershell & Rust zbus 5 Constraints

### The Issue
1. **Plugin Implicit Imports Disabled in QML Engine:**
   * When creating a multi-file plugin (e.g., `BlueWire.qml` instantiating `CallPopup.qml`), attempting to use `CallPopup {}` without importing the plugin namespace triggers `CallPopup is not a type` and causes the plugin loader to fail.
   * Creating a manual `qmldir` triggers `qmldirs are generated; manually specified ones are ignored`.
2. **Nilastia Plugin Rename Runtime Quirk:**
   * When renaming a plugin (e.g. from `saravana.calls` to `saravana.bluewire`) while Quickshell is running, Nilastia logs: `Plugin was renamed from 'saravana.calls' to 'saravana.bluewire'. Imports may not work as expected until next restart.`
   * Outdated QML import namespaces may fail resolution until the shell is restarted (`systemctl --user restart niri-nilastia-shell` or session reload).
3. **`PanelWindow` Width/Height Deprecation on WlrLayershell:**
   * Setting explicit `width: 380` and `height: 160` on a `PanelWindow` associated with `WlrLayershell` emits engine warnings: `Setting width is deprecated. Set implicitWidth instead`.
4. **Rust `zbus 5` Signal Body Deserialization & Async Recursion:**
   * In Rust, attempting to specify pattern types inside `if let Ok((iface, changed, _)): Result<T, _> = msg.body().deserialize()` fails compilation (`specifying the type of a pattern isn't supported`).
   * Calling an async function recursively inside its own match arms (e.g., `self.execute_action(...).await` for mock action aliases) triggers `E0733: recursion in an async fn requires boxing`.

### Critical Constraints
1. **Always Use Explicit Plugin Module Imports:**
   * Even when files reside in the same directory, import the plugin module explicitly at the top of every QML file:
     ```qml
     import saravana.bluewire 1.0
     ```
   * Do not create a manual `qmldir` file in the plugin directory; Nilastia's plugin manager synthesizes module exports automatically.
2. **Use `implicitWidth` and `implicitHeight` on Wayland Layer Windows:**
   * In `PanelWindow` components declaring `WlrLayershell.layer: WlrLayer.Overlay`, specify dimensions using `implicitWidth` and `implicitHeight` to comply with Quickshell's Wayland surface geometry requirements.
3. **Use Turbofish for `zbus` Body Deserialization:**
   * Specify deserialization types using turbofish syntax on the method call:
     ```rust
     if let Ok((iface, changed, _)) = msg.body().deserialize::<(String, HashMap<String, OwnedValue>, Vec<String>)>() { ... }
     ```
4. **Inline Mock Action State Resets to Avoid Async Boxing Overhead:**
   * Rather than re-invoking `self.execute_action(...).await` recursively, inline mock event state transitions (`self.call_start_time = Some(...)`, `self.active_call_state = Some(...)`, and `emit_event(...)`). This avoids `Box::pin` allocation and keeps event dispatch instant.
5. **Leverage `Quickshell.Bluetooth` for Native UI Reactivity:**
   * In plugin settings (`SettingsUi.qml`), directly query `Bluetooth.devices.values.find(d => d.bonded && (d.icon === "phone" || d.icon === "smartphone"))`.
   * Toggling `phone.connected = !phone.connected` uses Quickshell's internal BlueZ bindings directly, eliminating external process spawns.
6. **Quickshell `FloatingWindow` Has No `onClosing` Signal:**
   * `FloatingWindow` does not expose an `onClosing` property or signal. Declaring `onClosing: ...` results in `Cannot assign to non-existent property "onClosing"`.
   * **Solution:** Intercept window close via `onVisibleChanged: { if (!visible) root.closeRequested(); }`.
7. **`StyledText` Typography Collision & Weight Re-assignment:**
   * `StyledText` extends `Text` and does not provide a top-level `weight` property.
   * Nilastia's `Tokens.font` definitions already return fully-weighted `QFont` objects. Assigning `font: Tokens.font.body.medium` followed by `font.weight: Font.Medium` causes Qt QML to throw `Property has already been assigned a value`.
   * **Solution:** Rely directly on the token's configured weight (e.g. `Tokens.font.headline.small` or `Tokens.font.label.large`) without overriding `font.weight`.
8. **`RowLayout` and `ColumnLayout` Have No Top-Level `alignment` Property:**
   * Declaring `alignment: Qt.AlignHCenter` directly on a `RowLayout` results in `Cannot assign to non-existent property "alignment"`.
   * **Solution:** Place alignment on individual child items via `Layout.alignment: Qt.AlignHCenter`, or use spacer items (`Item { Layout.fillWidth: true }`).
9. **`FilledSlider` vs `StyledSlider`:**
   * `FilledSlider` is designed specifically for vertical sliders and requires a mandatory `required property string icon`.
   * For horizontal sliders across plugin interfaces, use `StyledSlider`.
10. **Build Directory Scanning in Plugin Directory:**
    * Do not retain cargo build artifacts (`target/`) or temporary build folders inside `~/.local/share/nilastia/plugins/<plugin>/`.
    * Nilastia's plugin scanner attempts to inspect cargo hashes as submodules and emits invalid directory warnings. Exclude `target/` and build directories from plugin installs.

---

## Bluetooth HFP Telephony Audio Routing, SCO Transport Activation & PBAP Contacts

### The Issue
1. **Bluetooth SCO Audio Channel Deadlock & Dynamic PipeWire Node Creation:**
   - On Linux/PipeWire systems, connected phones often leave the Bluetooth card profile in `off` or `a2dp-sink` when idle.
   - When a call begins, Android switches its telephony audio to Bluetooth HFP and mutes phone speakers and mic, expecting the PC to route SCO audio.
   - If the PC card profile remains in `off`, PipeWire does not expose any dynamic `bluez_input` or `bluez_output` audio nodes, causing total audio silence on both the PC and the phone.
2. **Missing `AT+BCC` Bluetooth Codec Negotiation:**
   - Even if the card profile is set to `audio-gateway`, the actual SCO bidirectional audio socket is not established until WirePlumber sends the `AT+BCC` (Bluetooth Codec Connection) command to negotiate CVSD or mSBC codecs.
3. **PipeWire WirePlumber Signal Omission during Outbound Dialing:**
   - WirePlumber creates outbound calls under `/org/pipewire/Telephony/ag1` and registers them using `org.freedesktop.DBus.ObjectManager.InterfacesAdded` and `org.ofono.VoiceCallManager.CallAdded`.
   - Listening exclusively to `org.freedesktop.DBus.Properties.PropertiesChanged` misses the creation of newly dialed calls, leaving the UI unaware that dialing has started.
4. **OBEX Daemon PBAP Synchronization without Root:**
   - Android exposes phonebook contacts via PBAP (`0000112f-0000-1000-8000-00805f9b34fb`).
   - If `obexd` is not installed system-wide or cannot run as a system service, PBAP sessions cannot be opened over D-Bus (`org.bluez.obex`).
5. **PBAP Asynchronous File Transfer & Premature Session Teardown (Missing Contacts):**
   - Android OBEX PBAP transfers stream vCards asynchronously into an ephemeral target file written by `obexd`.
   - Checking `os.path.getsize(target) > 0` after 0.5s catches only the initial buffer chunk (e.g. 72 contacts). Breaking out of the loop and tearing down the OBEX session immediately aborts the active transfer mid-stream, leaving hundreds of contacts missing.
   - Furthermore, omitting `MaxListCount` defaults to a small batch on some Android ROMs, and omitting `Format: vcard30` results in vCard 2.1 Quoted-Printable encodings.
   - Standard vCard continuation lines (lines beginning with whitespace or tabs) must be merged into preceding property lines per RFC 2426.
6. **D-Bus Broadcast Signal Drops Without Explicit Match Rules (Missing Incoming Call Alerts):**
   - In zbus 5, calling `AddMatch` manually on a connection does not populate `MessageStream::from(&conn)` with subscription channels. `MessageStream::for_match_rule` must be used to register both bus-level matches and zbus internal dispatch channels.
   - Furthermore, WirePlumber / oFono emits `PropertyChanged(s, v)` on call objects (`/org/pipewire/Telephony/ag1/voicecall*`) when call state transitions occur, which has a distinct signal signature `(String, OwnedValue)` compared to standard `org.freedesktop.DBus.Properties.PropertiesChanged` `(String, HashMap<String, OwnedValue>, Vec<String>)`. Missing this handler prevents detecting state updates.
   - Relying solely on asynchronous D-Bus signals can drop events during audio profile renegotiation. A 1000ms periodic polling ticker querying both `GetManagedObjects` on `/org/pipewire/Telephony` and `GetCalls` on `/org/pipewire/Telephony/ag1` (`org.ofono.VoiceCallManager`) provides an essential failsafe.
7. **Quickshell Layer Window MouseArea Hijacking & Surface Geometry Changes:**
   - Wrapping an entire card in a top-level `MouseArea` steals raw pointer click and hover events from nested action buttons (Answer, Decline, Mute, End Call).
   - Animating `implicitWidth` and `implicitHeight` with `Behavior` on Wayland layer surfaces (`PanelWindow`) triggers continuous surface commits per frame.

### Critical Constraints
1. **Explicit Card Profile Switching & SCO Audio Activation:**
   - Before attempting audio loopback, set the card profile to `audio-gateway` via `pactl set-card-profile bluez_card.<MAC> audio-gateway`.
   - Call `org.pipewire.Telephony.AudioGatewayTransport1.Activate` on path `/org/pipewire/Telephony/ag1` to instruct WirePlumber to send `AT+BCC` and establish the SCO hardware channel.
2. **Dynamic Node Polling with Exponential Backoff:**
   - Dynamic Bluetooth SCO nodes (`bluez_input.<MAC>.*` and `bluez_output.<MAC>.*`) take between 300ms and 1500ms to register in PipeWire after transport activation.
   - Loopback managers must poll for node availability (e.g. 15 retries at 300ms intervals) before launching `pw-loopback`.
3. **Capture Both ObjectManager and oFono Call Signals:**
   - In D-Bus telephony listeners, match both `member='InterfacesAdded'` and `member='CallAdded'` to catch call instantiation immediately.
   - Handle both `PropertyChanged(s, v)` and `PropertiesChanged(s, a{sv}, as)` for call state transitions.
   - Additionally, apply optimistic state dispatch on outbound dial commands so the UI immediately switches to "Calling..." without waiting for roundtrip D-Bus replies.
4. **User-Space OBEX Daemon with Systemd Service:**
   - Package `obexd` and `libical` into user libraries (`~/.local/lib/nilastia/`) and configure `~/.config/systemd/user/dbus-org.bluez.obex.service` with `BusName=org.bluez.obex`.
   - D-Bus automatically starts the user service on demand when contacting `org.bluez.obex.Client1`.
5. **Poll PBAP Transfer Status to Completion & Unfold RFC 2426 vCards:**
   - Pass `{"MaxListCount": dbus.UInt16(65535), "Format": "vcard30"}` to `PullAll`.
   - Poll `org.bluez.obex.Transfer1.Status` until `"complete"` or transfer object deletion before reading the file and terminating the OBEX session.
   - Unfold multi-line continuation entries before parsing vCard lines.
6. **Use Native `MessageStream::for_match_rule` & 1000ms Failsafe Ticker:**
   - Create signal streams using `MessageStream::for_match_rule` with explicit `MatchRule::builder()`, ensuring zbus internal message routers deliver signals to the subscriber channel.
   - Implement a 1000ms periodic background ticker that queries `GetManagedObjects` on `/org/pipewire/Telephony` and `GetCalls` on `/org/pipewire/Telephony/ag1`. Guard against duplicate event dispatch if state has not changed.
7. **Use HoverHandler on Layer Windows & Restrict MouseArea to Bubble:**
   - Use `HoverHandler` for card hover detection instead of an enclosing `MouseArea`.
   - Limit `MouseArea` to `enabled: root.isBubble` so action buttons receive raw click events cleanly.
8. **WirePlumber D-Bus Method Call Deadlocks & Async Loopback:**
   - WirePlumber's `AudioGateway1.HangupAll` and related telephony D-Bus methods can block indefinitely if no call is active or if the phone does not acknowledge `AT+CHUP`.
   - All D-Bus method invocations (`call_method`) in telephony daemons MUST be wrapped in strict timeouts using `tokio::time::timeout` (e.g. 800ms - 1500ms).
   - Audio loopback detection (which retries SCO nodes for several seconds) must NEVER be run synchronously while holding the application state mutex. Loopback setup and teardown must run in detached asynchronous tasks so incoming call signals, status queries, and user actions are never blocked.
9. **Linux Executable Binary Overwriting (`ETXTBUSY` / `Text file busy`):**
   - In Linux, running `cp` directly to overwrite an executing binary fails with `cp: cannot create regular file '...': Text file busy` because the kernel retains an active memory mapping on the inode.
   - Use `install -m 755` or `cp --remove-destination`, which unlinks the old file directory entry before writing the new binary.
10. **Telephony Three-Way Calling & Keypad Context Overlap:**
    - When an active call is ongoing, standard phone keypads serve dual purposes: sending in-band DTMF tones and typing a second phone number to place a 3-way conference call.
    - Unconditionally binding the action button to `End Call` locks the user out of adding calls. When digits are entered during an active call, the primary action button must turn green into `Add Call` with `call` icon, invoking `Dial(number)` on WirePlumber (which automatically places the existing call on hold). An adjacent red `End Call` button must remain accessible to hang up the ongoing call.
11. **Persistent Mock Call State Leaks & Contact Name Resolution Precedence:**
    - When running simulated or mock calls during testing (e.g. `mock_incoming` with dummy strings like `"Test Caller"`), setting mutable state fields without clearing them on hangup causes the mock name to persist across future telephony sessions.
    - WirePlumber HFP telephony (`org.ofono.VoiceCall` / `org.pipewire.Telephony.Call1`) delivers incoming caller numbers via `LineIdentification` (`AT+CLIP`), but carrier network name strings (`Name`) are frequently empty.
    - If daemon state retains a prior caller name and guards updates with `if !name.is_empty()`, the stale name remains permanently attached to new incoming calls.
    - Furthermore, in frontend clients, prioritizing `msg.name || resolveContactName(num)` causes any non-empty network or daemon name string to short-circuit phonebook matching, displaying unhelpful carrier tags or mock strings instead of user address book entries.
    - Prioritize phonebook PBAP contact resolution (`resolveContactName(number)`) over carrier or incoming message names across all event handlers and UI render passes, and match phone numbers using clean 10-digit tail comparison to handle international country code prefixes (`+91`, `0`, etc.).

---

## Panel Edge Trigger Traps & Accidental Hover Revealing

### The Issue
1. **Unconditional Quick Toggles (Utilities) Corner Triggering:**
   - In `Interactions.qml`, `screenState.utilities` was evaluated directly as `showUtilities = inBottomPanel(panels.utilities, x, y, true)` without checking if hover reveal was enabled.
   - Any mouse movement into the bottom-right corner immediately opened the Quick Toggles drawer, causing frustrating accidental popouts during desktop work.
2. **OSD Slider Hijacking on Right Screen Edge:**
   - The volume and brightness OSD sliders were configured to appear automatically when `x > width - borderThickness && y > sidebarTriggerY`.
   - Normal mouse actions (such as grabbing browser scrollbars or aiming for the right window edge) triggered the volume and brightness sliders even when no media or volume keys were pressed.
3. **Maximized Window Close Button Collision:**
   - In maximized desktop applications (browsers, editors), moving the cursor to the top-right corner to click the window close button (`X`) would hit the Dashboard top border zone, accidentally launching the dashboard instead of closing the application.

### Critical Constraints
1. **Configurable `revealMode` with Backward Compatibility:**
   - Add `revealMode` (`"hover"`, `"click"`, `"off"`) across all panel configuration classes (`DashboardConfig`, `BarConfig`, `LauncherConfig`, `SidebarConfig`, `UtilitiesConfig`, `OsdConfig`).
   - Keep bidirectional synchronization between `revealMode` and legacy `showOnHover` so existing user configurations (`shell.json`) are preserved without migration failures.
2. **Click-to-Show Gate in `onPositionChanged`:**
   - All hover timers and edge detection checks in `Interactions.qml` must strictly verify `isModeHover(Config.<panel>)`. In Click mode, hover triggers must be completely inert.
3. **Top-Right Corner Close Button Exclusion:**
   - In Dashboard hover detection, exclude the rightmost 120 pixels (`x > width - 120`) from triggering `dashboardHoverTimer`, allowing users to close maximized windows without triggering the Dashboard.
4. **OSD "Keys Only" Mode:**
   - Support `revealMode: "keys"` on `OsdConfig` so the volume and brightness sliders appear strictly upon physical hardware keypresses or media actions, bypassing mouse edge tracking entirely.
5. **Click-to-Open Shortcut Mode Locking Trap:**
   - In `Interactions.qml`, setting `*ShortcutActive = true` inside the edge click handler falsely marks panels opened by mouse click as keyboard shortcuts.
   - Because `onPositionChanged` checks `if (!*ShortcutActive)` before executing hover-to-close logic, mouse departure was ignored, forcing users to click outside to close the panel.
   - Panels opened via edge click must keep `*ShortcutActive = false` (or explicitly cleared via an `openedByClick` synchronous flag during the state change), allowing the cursor to naturally dismiss the panel upon moving away.
6. **QML Function Default Argument Type Annotations Syntax (`Type annotations are not supported (yet)`):**
   - In Qt Quick / QML QML engines without full TypeScript-style ECMAScript extensions, declaring typed default parameters such as `function inTopPanel(panel: Item, x: real, y: real, isOpen: bool = false)` causes a fatal parse error on startup: `Type annotations are not supported (yet)`.
   - Always omit type annotations when providing default parameter values in QML methods: `function inTopPanel(panel: Item, x: real, y: real, isOpen = false)`.
7. **OSD & Sidebar Discoverability & C++ Defaults Traps:**
   - In Nexus Settings, embedding OSD at the bottom of Sidebar made Volume & Brightness undiscoverable. Giving OSD a dedicated subpage (`OsdPanel.qml`) registered under Panels with a clear `volume_up` icon ensures intuitive discoverability.
   - If a user's `~/.config/nilastia/shell.json` does not contain an `"osd"` block, C++ defaults govern behavior. If `osdconfig.hpp` had `showOnHover: true` and `revealMode: "hover"`, sliders popped out on right-edge hover by default. Defaulting C++ to `showOnHover: false` and `revealMode: "keys"` ensures clean hardware-key-only behavior.
   - If `sidebarconfig.hpp` defaulted `revealMode` to `"off"` instead of empty string `u""_s`, legacy user configs with `"showOnHover": true` had hover suppressed because non-empty `revealMode` took precedence over `showOnHover`, forcing users to drag. Defaulting to `""` ensures backwards compatibility with legacy `showOnHover` booleans.

---

## Realtek ALC257 Jack Auto-Sensing & ALSA Capture Mutex Traps

### The Issue
1. **ALSA Jack Sensing Mutes Built-in Speakers & Cuts Internal Mic:**
   - On laptops with Realtek ALC257 / Intel HDA codecs, when headphone jack sensing detects a plug or phantom state (`Headphone Jack: values=on`), ALSA hardware mixer automatically sets `Speaker Playback Switch: off` and `Speaker Playback Volume: 0` (-65dB), and switches the active sink port to `analog-output-headphones`.
   - Concurrently, the input port auto-switches to `analog-input-mic` (external headset mic) and disconnects `analog-input-internal-mic`, while ALSA `Capture` switch is set to `[off]`.
   - Result: All incoming voice is directed to the headphone jack while physical speakers are muted; the microphone listens to an empty jack.
2. **ALSA Capture Switch Command Syntax (`cap` vs `unmute`):**
   - On ALSA recording devices (`cswitch`), running `amixer set Capture unmute` does NOT enable recording! `unmute` only operates on `pswitch` (playback switches).
   - To enable an ALSA capture switch, the command must explicitly be `amixer set Capture cap` (and `nocap` to mute).
3. **PipeWire Bluetooth SCO Stream Nodes vs. PulseAudio Sinks/Sources:**
   - In modern PipeWire (1.0+) with WirePlumber, Bluetooth SCO audio gateway connections are registered as client streams (`Stream/Input/Audio` and `Stream/Output/Audio`), NOT PulseAudio hardware sinks or sources.
   - Polling `pactl list short sources` or `pactl list short sinks` looking for `bluez_input` or `bluez_output` will never succeed and causes 5 seconds of failed retry delays.
   - Always query PipeWire native objects (`pw-dump Node`) to detect SCO streams.
4. **Bash `pkill -f` Self-Match Termination Trap:**
   - Running `pkill -f process_name` inside a subshell command like `bash -c "pkill -f process_name ; other_command"` matches the bash command itself, killing the subshell before subsequent commands can run. Always use `killall process_name` or `pkill -x process_name` instead.

---

## Desktop Clock Dragging, Wayland Layer Masking & Qt Quick Anchor Deadlocks

### The Issue
1. **Qt Quick Anchor vs. Declarative Binding Discard Deadlock:**
   - When an `Item` or `Loader` is declared with layout anchors (such as `anchors.bottom: parent.bottom` and `anchors.left: parent.left`), Qt Quick's internal layout engine permanently discards any declarative property bindings on `x:` and `y:` (`x: hasCustom ? offsetX : 0`) because anchors and static coordinates cannot coexist on the same item.
   - When the anchors are subsequently cleared at runtime (`anchors.bottom = undefined`), Qt Quick **does not re-evaluate or reactivate the discarded `x:` and `y:` bindings**.
   - As a result, dragging logic that updates `Time.clockOffsetX` / `Time.clockOffsetY` has zero effect; `clockLoader.x` and `clockLoader.y` remain permanently frozen at their initial anchor coordinates.
   - **Critical Constraint:** Never rely on declarative `x:` and `y:` bindings to take over from anchors. Always use explicit QML `Binding on x` and `Binding on y` with `when: Time.clockHasCustomPosition` and `restoreMode: Binding.RestoreBindingOrValue`.

2. **Wayland Layer Shell Stacking Conflict & Quickshell XOR Mask Inversion Trap:**
   - In the Wayland Layer Shell protocol, `WlrLayer.Top` (used by `nilastia-drawers` for panels) sits strictly above all workspace application windows (`xdg_toplevel` windows: Nautilus, OnlyOffice, Brave) and above `WlrLayer.Bottom` (used by `nilastia-background` for the desktop clock).
   - In `Regions.qml`, the root `Region` defines `intersection: Intersection.Xor` across the monitor, which inverts the inner rectangle to establish the transparent pass-through hole for desktop and workspace windows.
   - **Critical Mask Inversion Trap:** In an inverted XOR region tree, adding a child region with `intersection: Intersection.Subtract` does NOT punch a hole through the window mask. Instead, it subtracts that rectangle from the pass-through hole, turning that exact area into a **solid input mask** on `WlrLayer.Top`!
   - Because `nilastia-drawers` sits on `WlrLayer.Top` in front of all open applications and the desktop, any solid area in its mask intercepts and swallows all mouse pointer events via `Interactions.qml` (`acceptedButtons: Qt.AllButtons`). This caused modal dialogs in Nautilus (e.g. Confirm Delete), file choosers in OnlyOffice, browser extension popups, and the desktop clock itself to become completely unclickable!
   - **Resolution & Safe Boundary Clamping:**
     - Never add subtraction regions inside `Regions.qml` for desktop items. Keep `Regions.qml` clean so the entire center of the screen remains completely click-through to workspace windows.
     - To prevent the desktop clock from getting stuck when dragged near edges or corners, enforce strict boundary clamping inside `DesktopClock.qml`:
       ```qml
       const edgeMargin = Math.max(Tokens.padding.extraLargeIncreased, Config.border.clampedThickness + 32);
       const leftMargin = Tokens.sizes.bar.innerWidth + edgeMargin;
       const minX = leftMargin;
       const maxX = Math.max(minX, screenWidth - root.width - edgeMargin);
       const minY = edgeMargin;
       const maxY = Math.max(minY, screenHeight - root.height - edgeMargin);
       ```
     - This ensures the clock's entire body, lock button, and corner resize handle remain 100% inside the pass-through region, completely preventing `nilastia-drawers` from intercepting mouse clicks.

3. **Quickshell `Region` Has No `visible` Property:**
   - In Quickshell, the `Region` element does NOT support a `visible` property.
   - Attempting to set `visible: bool` on a `Region` throws a fatal QML runtime error: `Cannot assign to non-existent property "visible"`, causing Quickshell to abort configuration loading on startup.
   - **Critical Constraint:** To conditionally disable a `Region`, set its dimensions to zero: `width: active ? w : 0` and `height: active ? h : 0`. Do not declare `visible`.

4. **Qt Quick Loader Child Implicit Sizing & Hit-Test Interception Trap:**
   - In Qt Quick, a `Loader` does NOT propagate its implicit or explicit size to the loaded item's explicit `width` or `height` properties unless explicitly anchored or bound.
   - If a component root declares `implicitWidth` and `implicitHeight` but omits `width: implicitWidth` and `height: implicitHeight`, its `width` and `height` remain 0.
   - Any child with `anchors.fill: parent` (such as `dragArea`) collapses to 0x0 area and becomes completely unhittable.
   - Any child anchored to `parent.right` or `parent.bottom` (such as `resizeArea`) anchors to (0,0), sitting directly over the center of the component.
   - As a result, mouse clicks intended for moving the widget are swallowed by the resize handle, causing the widget to scale instead of translating.
   - **Critical Constraint:** Always declare `width: implicitWidth` and `height: implicitHeight` on loaded component root items.

5. **Interactive Drag/Resize vs Asynchronous Property Behaviors (`Behavior on clockScale` Feedback Loop):**
   - Combining interactive mouse scaling (`Time.clockCustomScale = newScale`) with asynchronous spring animations (`Behavior on clockScale { Anim {} }` or `Behavior on implicitWidth`) causes property values to lag behind mouse coordinates.
   - Because `mapToItem` maps through the item's transform matrix, this lag creates an exponential positive feedback loop where item growth artificially inflates cursor `dx`, causing uncontrollable ballooning or collapse.
   - **Critical Constraint:** Always disable interactive behaviors during mouse press (`Behavior on clockScale { enabled: !resizeArea.pressed }`), keep resize handles to a fixed compact size (e.g. 28x28), and avoid animating outer container dimensions during direct manipulation.

---

## Needle 2 Natural-Language Configuration Plugin (`nilastia-needle`)

### The Issue
1. **Needle Generation Dispatch & Token Budget Truncation:**
   - In `cactus-needle` 3.0.5, the library default generation is Needle 3 (which requires JAX and remote HuggingFace checkpoint downloads that 404). Needle 2 must be explicitly invoked via `generation=2` (`Cactus-Compute/needle2`, 13.3 MB engine wheel), which runs natively offline on Linux x86_64.
   - Needle 2's total sequence budget (prefill + decode) truncates if an oversized system prompt is passed alongside 15 tool definitions. Omitting system prompt or keeping it minimal preserves token budget, enabling simultaneous multi-tool call extraction without truncation.
2. **Confidence Calibration on Multi-Tool Extractions:**
   - Base Needle 2 computes raw sequence confidence as the joint probability of all generated tokens in the output envelope. A compound request with 3 tools yields an exponential compound decay (e.g. 0.001) despite all 3 calls being completely accurate.
   - Multi-call evaluation must apply geometric mean calibration $P^{1/n}$ across tool counts to prevent false-negative confidence rejections.
3. **Argparse Option Ordering with Subparsers:**
   - In Python `argparse`, options like `--dry-run` or `--explain` placed after positional subcommands fail unless explicitly declared on the subparser itself. Declaring `ask` as an explicit subparser with identical options guarantees arguments work in any position (`nilastia config ask --dry-run "..."` or `nilastia config ask "..." --dry-run`).
4. **Opacity Float vs. Percentage Ambiguity:**
   - When converting user inputs to normalized opacity (0.0 to 1.0), numeric values between 1.0 and 5.0 (e.g. 1.5) must not be treated as percentages; only explicit percentage strings (`80%`) or integer values in the range 5..100 should be divided by 100. Otherwise, out-of-range floats like 1.5 are erroneously converted to 0.015 instead of raising a validation error.
5. **Compositor Window vs. Terminal Opacity Collisions & Fallback Greediness:**
   - In natural language queries like "set in-active window opacity to 85%", fallback regular expressions matching `(?:terminal\s+)?opacity` greedily match the string "opacity" and route the command to `set_terminal_opacity` if compositor window opacity tools are omitted or fallback patterns make `terminal` optional.
   - Separate tools must exist for compositor window opacities (`set_inactive_window_opacity`, `set_active_window_opacity`, `set_window_opacity`) and fallback patterns must strictly require "terminal" for Kitty terminal opacity while requiring "window" or "unfocused"/"inactive"/"active" for compositor rules.
6. **Needle Decimal Token-Splitting Confidence Penalties & Grounding Rescue:**
   - Base Needle 2 tokenizes decimal floats (e.g. `0.85`) across multiple tokens (`0`, `.`, `85`), causing joint sequence confidence to drop to ~0.49 even when the extracted number is an exact mathematical translation of the user's requested percentage (`85%`).
   - Grounding validation (`is_call_grounded`) must detect percentage-to-decimal equivalence (`int(float(arg) * 100) in query`), boosting calibrated confidence to `0.90` and rescuing high-precision numeric commands from false-negative threshold rejection.
7. **Python `bool` Subclass of `int` Grounding Breakdown:**
   - In Python, `isinstance(True, int)` evaluates to `True` because `bool` is a subclass of `int`.
   - When grounding validation checked `isinstance(v, (int, float))` before `isinstance(v, bool)`, boolean arguments like `{"enabled": True}` were treated as the numeric float `1.0`. Grounding then looked for the digit `'1'` or `'100%'` in queries like `"turn on the blur"`. Since `'1'` does not appear, grounding returned `False`, withholding confidence boosts and causing valid boolean requests to fail the threshold.
   - `isinstance(v, bool)` must always be evaluated first, checking for polarity keywords (`on`, `enable`, `off`, `of`, `disable`, `hide`, etc.).
8. **Semantic Tool Grounding & Hallucination Suppression:**
   - Needle 2 can occasionally hallucinate unrelated tools (e.g. mapping `"turn on the blur effect"` to `set_audio_visualiser` due to the word "effect").
   - Confidence gating must enforce semantic keyword grounding across all 29 tools (`TOOL_SEMANTICS`). If a tool call's semantic roots do not appear in the user prompt (e.g. `audio`, `music`, `visualiser` absent for `set_audio_visualiser`), confidence is penalized to `0.0`, triggering deterministic fallback to the correct domain handler (`set_shell_blur`).
9. **Quickshell `PersistentProperties` is In-Memory Only (Does NOT Persist to Disk):**
   - Quickshell's `PersistentProperties` type only retains properties during in-process live QML reloads. When the quickshell process is restarted (`systemctl --user restart niri-nilastia-shell.service`), crashes, or reboots, `PersistentProperties` resets to its initial default declared values.
   - For desktop widgets requiring persistence across shell restarts (such as custom desktop clock offsets, scale, and lock states), persistent disk storage via `FileView` targeting `${Paths.state}/desktop_clock.json` with debounced write operations must be used.

---

## Niri X-Ray Blur on Layer Shell Surfaces & Fullscreen Fallback Gotcha

### The Issue
* The desktop shell drawer window (`modules/drawers/ContentWindow.qml` with namespace `nilastia-drawers`) is a fullscreen `anchors.fill: parent` (1920x1080) surface hosted on `WlrLayer.Top` (in front of all workspace application windows).
* In Niri, `xray true` in a `background-effect` block instructs the compositor to sample directly from the backdrop wallpaper, bypassing and ignoring all intervening surfaces.
* When `nilastia-drawers` had `xray true` in `80-layer-rules.kdl`, toggling X-ray mode caused all workspace windows to become completely transparent and invisible.

### The Deep Root Cause
1. **Quickshell `set_blur_region(nullptr)` on Empty Regions:**
   - In Quickshell's C++ core (`src/wayland/background_effect/surface.cpp`), `BackgroundEffectSurface::setBlurRegion(const QRegion& region)` checks:
     `if (region.isEmpty()) { this->set_blur_region(nullptr); return; }`
   - When all drawer panels are closed and the bar is not hovered, `blurRegionRef` evaluates to an empty `QRegion`. Quickshell unconditionally unsets the Wayland blur region with `set_blur_region(nullptr)`.
2. **Niri Fallback to Fullscreen Surface Geometry:**
   - In Niri's `background_effect::render_params_for_tile`, if `blur_region` is `None`, Niri assumes effects not requested by the surface apply to the entire surface geometry (`params.geometry = 1920x1080`, `subregion = None`).
   - With `xray true`, Niri's `XrayElement::draw` has no subregion to filter damage against. It renders blurred wallpaper across the entire 1920x1080 screen on `WlrLayer.Top`, erasing all workspace application windows underneath.

### Critical Constraints & Architectural Solution
1. **Never Allow `QRegion::isEmpty()` on `blurRegionRef`:**
   - `blurRegionRef` in `modules/drawers/ContentWindow.qml` MUST contain an offscreen 1x1 anchor region:
     ```qml
     Region {
         x: -100
         y: -100
         width: 1
         height: 1
     }
     ```
   - This ensures `region.isEmpty()` is always false in Quickshell, guaranteeing that Quickshell never unsets the Wayland blur region with `nullptr`.
2. **Subregion Damage Filtering in Niri:**
   - Because `blur_region` is always `Some(TransformedRegion)`, Niri always filters damage against `subregion`.
   - When all panels are closed, the offscreen `[-100, -100, 1, 1]` rect has zero intersection with the viewport `(0, 0, 1920, 1080)`. `filtered_damage` is empty and Niri returns `Ok(())` immediately without drawing a single pixel over workspace windows.
   - When any panel opens, `filtered_damage` contains that panel's exact footprint, and Niri renders X-ray wallpaper blur strictly inside the active panel.
3. **Compositor Synchronization:**
   - `setLayerRuleBlur()` in `compositorconfig.cpp` safely synchronizes `m_blur_xray` (`xray true`/`xray false`) across `80-layer-rules.kdl`, allowing users to toggle X-ray blur on both windows and shell panels simultaneously.
4. **Never Conditionally Set `BackgroundEffect.blurRegion` to `null` on Shell Opacity:**
   - Setting `BackgroundEffect.blurRegion: shellBlurActive ? blurRegionRef : null` where `shellBlurActive` required `root.surfaceColour.a < 1.0` caused `blurRegion` to evaluate to `null` whenever the user set shell opacity to 100%.
   - Setting `blurRegion` to `null` passed `nullptr` to Wayland, completely bypassing the offscreen anchor protection and prompting Niri to fall back to fullscreen geometry (`1920x1080`), erasing all workspace windows.
   - `BackgroundEffect.blurRegion` MUST be permanently and unconditionally bound to `blurRegionRef` (`BackgroundEffect.blurRegion: blurRegionRef`).

---

## Menu Active Item Pure Black Text & `m3onTertiaryContainer` Zeroed Out

### The Issue
* In the Nexus Settings panel, opening the "Color Palette" dropdown (or other selection menus) displayed pure black text (`#000000`) and icons on the currently selected item against a dark surface background, rendering it completely unreadable.
* **Mechanism:**
  1. `components/controls/Menu.qml` bound the active item text color to `Colours.palette.m3onTertiaryContainer`.
  2. `services/Colours.qml` declared `property color m3onTertiaryContainer: "#000000"` by default.
  3. All 11 dark color scheme definition files in `cli/src/nilastia/data/schemes/` (`catppuccin/mocha`, `catppuccin/macchiato`, `catppuccin/frappe`, `gruvbox/hard`, `gruvbox/medium`, `gruvbox/soft`, `onedark/default`, `rosepine/main`, `rosepine/moon`, `shadotheme/default`, `oldworld/default`) had `onTertiaryContainer 000000`.

### Critical Constraints
1. **Dynamic Luminance Contrast Enforcement in Selection Menus:**
   - Never assume palette tokens are guaranteed to maintain sufficient WCAG contrast in user-customized or imported schemes.
   - In `components/controls/Menu.qml`, active text color must be validated with dynamic luminance checking:
     ```qml
     readonly property color activeOnColour: {
         const c = Colours.palette.m3onSecondaryContainer;
         return Colours.getLuminance(c) < 0.35 ? Colours.palette.m3primary : c;
     }
     ```
   - If the theme token evaluates to low luminance on a dark background, automatically promote the text to `m3primary` or high-contrast foreground.
2. **Sanitize Dark Scheme Template Values:**
   - Dark scheme files must never define `onTertiaryContainer` or `onSecondaryContainer` as `000000`. Use high-contrast light colors (such as `#ffdcc3`).

---

## QML `Rectangle.radius` Property Collision (`Property value set multiple times`)

### The Issue
* In Qt Quick, `Rectangle` includes a built-in property `radius: real` for corner rounding.
* Declaring a custom helper property named `readonly property real radius: ...` inside any `Rectangle` element produces a fatal QML syntax error:
  `ERROR: caused by @components/controls/ColorPicker.qml[390:44]: Property value set multiple times`
* This error prevents the entire component and any parent window (such as Nexus or shell drawers) from instantiating.

### Critical Constraints
* Never declare custom properties named `radius` inside `Rectangle` elements.
* Always use explicit, disambiguated property names such as `maxRadius`, `wheelRadius`, or `radialDistance`.

---

## 2D Saturation-Value Surface Performance in Qt Quick Scene Graph

### The Issue
* Using an HTML5-style `Canvas` or CPU image buffer to paint a 2D Saturation-Value color area requires re-evaluating pixel arrays on dimension changes and causes noticeable frame stutter when dragging across high-refresh (144Hz) displays.

### Critical Constraints
* Construct the 2D Saturation-Value area using 3 GPU scene-graph accelerated layered `Rectangle` items:
  1. Base `Rectangle` filled with solid `root.hueRgbColor`.
  2. Overlay `Rectangle` with a horizontal `Gradient` from `#ffffff` (position 0.0) to `transparent` (position 1.0) for Saturation.
  3. Overlay `Rectangle` with a vertical `Gradient` from `transparent` (position 0.0) to `#000000` (position 1.0) for Value/Brightness.
* This pure declarative approach requires zero Framebuffer Object (FBO) allocations, runs entirely within the hardware scene graph at native display refresh rates, and delivers instant, zero-latency touch and cursor tracking.

---

## Niri Drop Shadows Require Explicit 'on' Node

### The Issue
* In Niri configuration (`20-layout-and-overview.kdl`), the `shadow { ... }` block is disabled by default.
* Merely commenting out `// off` inside `shadow { ... }` does NOT enable drop shadows; Niri defaults to shadows being OFF unless an explicit `on` directive is present inside the block.
* Attempting to toggle shadows by commenting/uncommenting `off` results in shadows remaining completely inactive.

### Critical Constraints
* To activate window drop shadows in Niri, write explicit `on` inside `shadow { ... }`.
* To deactivate shadows, write explicit `off` inside `shadow { ... }`.
* The C++ compositor helper uses `getToggleState()` and `setToggleState()` to write `on` and `off` deterministically.

---

## Niri Focus Ring vs Window Border Multi-Monitor Semantics

### The Issue
* Users often expect `inactive-color` in `focus-ring { ... }` to draw around unfocused windows on the same workspace/monitor.
* In Niri's design, `focus-ring` only ever draws around the currently active focused window on the active monitor. Its `inactive-color` is strictly reserved for the focused window of *inactive secondary monitors* in multi-monitor setups.
* To draw outlines around inactive/unfocused windows on the same screen, users must enable `border { ... }` (`border_enabled = true`). Inactive windows are colored by `border { inactive-color "..." }`.

### Critical Constraints
* Provide distinct UI controls and descriptions for both `focus-ring` and `border`.
* Clarify in UI labels that Focus Ring Inactive Color applies only to secondary monitors.
* Provide an explicit `focus_ring_enabled` toggle so users who prefer static borders can disable the focus ring.

---

## Qt Quick Text.color Undefined Fallback Trap & Missing Singleton Imports

### The Issue
* When a QML page or component references a singleton property (e.g. `Colours.palette.m3outline`) without explicitly importing its provider module (`import qs.services`), the property binding silently evaluates to `undefined`.
* In Qt Quick, assigning `undefined` to `StyledText.color` or `Text.color` causes Qt to fall back immediately to literal `"black"` (`#000000`).
* On dark themes and dark container backgrounds, this renders text (such as hex color codes and row descriptions) completely black and invisible.

### Critical Constraints
* Always verify that `import qs.services` is declared in every QML file referencing `Colours`.
* Protect secondary text, labels, and readouts by using `m3onSurfaceVariant` with dynamic luminance fallback: `Colours.getLuminance(c) < 0.35 ? Colours.palette.m3onSurface : c`.

---

## SliderRow Property API (Absence of subtext)

### The Issue
* Unlike `ToggleRow`, `StepperRow`, `SelectRow`, and `InfoRow`, `modules/nexus/common/SliderRow.qml` only declares properties: `icon`, `label`, `valueLabel`, and `value`.
* It does not define a `subtext` property. Assigning `subtext: "..."` to `SliderRow` triggers `Cannot assign to non-existent property "subtext"` and causes fatal instantiation failures for the registry and drawer hierarchy.

### Critical Constraints
* Do not declare `subtext` on `SliderRow` instances; embed explanatory context within `label` or in surrounding row subtexts.

---

## Conditional Row Visibility and ConnectedRect Rounding Traps

### The Issue
* When building grouped cards with `ConnectedRect` delegates (`ToggleRow`, `SelectRow`, `SliderRow`), assigning a hardcoded `last: true` to an conditionally visible child (such as `VRR` which hides if `!vrrSupported`) causes the container card to lose its bottom rounded corners whenever the conditional row is hidden.
* Furthermore, if an umbrella subpage hosts only one or two isolated settings, users struggle with discoverability and encounter broken interaction loops (e.g. overriding adaptive refresh rate in Display but having to visit Compositor to re-enable it).

### Critical Constraints
* In cards with conditional rows, ensure the final unconditionally visible element anchors the card with `last: true` (or use dynamic bindings `last: condition`).
* Colocate power-saving overrides with the primary features they govern (e.g. adaptive refresh rate directly inside display settings, adaptive blur directly inside blur & transparency settings).

---

## Adaptive Opacity State Restoration and Pre-Battery Baseline Retention

### The Issue
* When overriding window opacities (`active_opacity`, `inactive_opacity`) and shell transparency on battery power, if the pre-battery baseline is not recorded before writing `1.0` to the compositor configuration, plugging the charger back in will restore incorrect defaults or leave the session locked at 100% opacity.
* Similarly, if a user changes their preferred opacity while on AC power, the baseline must immediately update so subsequent battery discharge cycles remember the newly configured target.

### Critical Constraints
* Track transition state using an internal latch (`wasForcedOpaque` in `BatteryMonitor.qml`) that stashes current active, inactive, and shell opacities prior to forcing `1.0`.
* Persist preferred baselines in `GeneralBattery` (`preferredActiveOpacity`, `preferredInactiveOpacity`, `preferredShellTransparency`) so that state persists reliably even if the shell is restarted while running on battery.

---

## QML JavaScript Parameter Default Values and Type Annotation Traps

### The Issue
* Declaring default parameter values alongside type annotations in QML JavaScript functions (e.g. `function getEffectiveLuminance(c: color, bgLum: real = -1): real`) triggers fatal parsing errors (`Type annotations are not supported (yet)` or parser syntax exception), crashing the entire `ServiceLoader` and desktop shell during startup.

### Critical Constraints
* Do not declare default parameter values in typed QML function signatures. Omit the default value in the signature (e.g. `function getEffectiveLuminance(c: color, bgLum): real`) and handle optional fallbacks inside the function body: `const bg = (bgLum !== undefined && bgLum >= 0) ? bgLum : fallback`.

---

## Translucent Control Contrast and RGB vs Alpha Luminance Traps

### The Issue
* Standard RGB luminance calculations (`Colours.getLuminance(c)`) evaluate only red, green, and blue channels, completely ignoring alpha (`c.a`).
* When controls like `SplitButton.qml` use `tPalette.m3primary` over dark card containers, the button on screen is dark because of low alpha (e.g. 0.20 - 0.40).
* However, because `m3primary` has light RGB values, `getLuminance(colour)` returns a high value (> 0.70). The contrast guard incorrectly assumes the background is bright and selects dark text (`m3onPrimary`), resulting in illegible dark-on-dark text.
* Reducing shell transparency or layers opacity makes the button darker, causing the text to disappear even further.

### Critical Constraints
* When checking contrast for translucent surfaces, always calculate effective visual luminance: `(c.a * getLuminance(c)) + ((1.0 - c.a) * bgLuminance)`.
* If the contrast difference between the effective background and text is under 0.40, dynamically fall back to `m3onSurface`.

---

## Screen Recording: Portal/PipeWire Bottleneck vs Direct KMS Capture & Framerate Stability

### The Issue
* Capturing via Wayland portal (`-w portal`) through `xdg-desktop-portal` and PipeWire negotiates untuned frame rates (`Framerate: 0/1` BGRx) that throttle capture update rates to ~19–26 FPS, inducing severe desktop stutter and frame drops.
* Attempting to force 144 FPS screen recording on Intel VA-API (`h264_vaapi`) at 1080p leads to fluctuating capture rates (68–137 FPS) and dropped frames because VA-API encoding load cannot reliably sustain continuous 144 FPS capture alongside desktop composition.

### Critical Constraints
1. **Direct KMS Capture:**
   * On Wayland/Niri setups where the display is attached to Intel KMS (`/dev/dri/card1`), capture directly via `gpu-screen-recorder -w eDP-1` using `gsr-kms-server`. This bypasses PipeWire and portal overhead, locking update rates at a steady 60.0–61.0 FPS.
2. **Default to 60 FPS for Rock-Solid Stability:**
   * Target framerates should default to 60 FPS (`-f 60`) rather than panel refresh rate (`144 Hz`), guaranteeing zero dropped frames and fluid recording without impacting desktop smoothness. Users can explicitly override via `--fps 144` if desired.
3. **Hybrid Laptop Division of Labor:**
   * The dedicated NVIDIA dGPU (RTX 4050) remains free to render demanding 3D games/applications without encoding contention. Intel KMS captures and encodes display scanout with zero CPU overhead, leaving the discrete GPU unburdened.
4. **Unconditional VRR vs On-Demand VRR (`variable-refresh-rate on-demand=true`):**
   * If `variable-refresh-rate` is configured unconditionally in Niri, any background process reading or presenting at 60 FPS (such as direct KMS recording via `gsr-kms-server`) causes the display panel to dynamically downclock from 144 Hz to 60 Hz.
   * Always use `variable-refresh-rate on-demand=true` so that the desktop remains locked at maximum native refresh rate (144 Hz) and VRR is only triggered for matching fullscreen 3D game surfaces.
5. **Direct KMS Scanout Buffer Locking vs Wayland Screencopy CPU Saturation:**
   * When `gpu-screen-recorder` captures from KMS (`gsr-kms-server`) at a lower framerate (e.g. 60 FPS) than the panel (144 Hz), scanout buffer locks delay atomic commits, physically dragging Niri down to 60 FPS.
   * Conversely, when `wf-recorder` is used at 144 FPS, pulling 1.2 GB/s of raw framebuffers across the Wayland socket on the CPU and running software filters consumes **103% CPU**, creating severe input/cursor lag.
   * **The Solution:** Run `gpu-screen-recorder` at the monitor's native refresh rate (`-f 144`) with `variable-refresh-rate on-demand=true`. Because sampling matches Niri's vertical presentation cadence and uses zero-copy DMA-BUF, CPU overhead drops to ~25% with zero pageflip throttling and zero refresh rate drops.

---

## Drawer Container Layout Traps & Shell Cutout Shadow Behind Windows

### The Issue
1. **Never Bind Layout Wrapper Visibility to Animated Child State (`osdWrapper` / `sessionWrapper`):**
   * Drawer wrappers in `modules/drawers/Panels.qml` (`osdWrapper`, `sessionWrapper`) act as persistent spatial anchors for mouse event tracking (`inRightPanel`, `withinPanelHeight` in `Interactions.qml`).
   * Forcing `visible: osd.visible` and `opacity: osd.opacity` on `osdWrapper` causes the wrapper to evaluate to `visible = false` when the OSD is retracted. This disables mouse hit testing on the right screen edge, prevents mouse hover triggers from opening the OSD, and disables child layout passes, breaking the volume and brightness sliders completely.
   * Ghost shadow suppression must instead be applied to `osdBg` / `sessionBg` and `PanelShadow` (`active: offsetScale < 0.99`), leaving wrapper layout items visible and interactive.
2. **Wayland Layer Shell Hierarchy & Niri Workspace Transitions (`WlrLayer.Bottom` vs `place-within-backdrop`):**
   * Normal application windows in Wayland compositors sit between `WlrLayer.Bottom` and `WlrLayer.Top`.
   * Surfaces rendered on `WlrLayer.Top` (like `ContentWindow.qml`) paint in front of windows, making them unsuitable for cutout shadows.
   * However, in Niri, surfaces on `WlrLayer.Bottom` without `place-within-backdrop` participate in workspace transitions, causing any shadow rendered on `WlrLayer.Bottom` to slide with each workspace as if each workspace has its own cutout shadow.
   * **The Solution:** Host the cutout shadow inside `wallpaperWin` (`name: "background-wallpaper"` on `WlrLayer.Background`), which matches Niri's `place-within-backdrop true` layer rule in `80-layer-rules.kdl`. Niri locks backdrop surfaces to the output behind all workspace windows, ensuring the shadow stays completely static across workspace switches as a singular overall screen shadow.
3. **Cutout Edge Origin vs. Monitor Edge Bleed:**
   * Inset SDF shaders that cut off immediately at `d >= 0.0` create 1px-2px light gaps due to anti-aliased border edges and smoothing fillets (`smaxSharpA` in `blob.frag`).
   * However, naively setting full shadow opacity for all `d >= 0.0` causes the shadow to fill the entire perimeter area all the way to `x=0, y=0` (the physical monitor edge), making the shadow appear as if it originates from the outer monitor frame rather than the cutout lip.
   * **The Solution:** Clamp the under-border shadow overlap to strictly 1.5px (`d <= 1.5`) and immediately discard any pixels beyond that (`d > 1.5`). This eliminates light slivers and anti-aliasing gaps without bleeding to the monitor edge.
4. **Medial-Axis Diagonal Creases in Inward Rounded Box Distance Fields:**
   * In standard Euclidean distance fields (`sdRoundedBox`), the inward distance $u = -d = R - \max(q.x, q.y)$ develops a sharp 90-degree ridge along the diagonal as soon as $u \ge R$, producing pinched 45-degree diagonal creases.
   * Replacing the hard $\max$ with a polynomial smooth maximum `smax(q.x, q.y, k)` preserves concentric circular curves around corners across all blur distances without creases.

### Critical Constraints
1. **Preserve Layout Wrapper States in `Panels.qml`:**
   * Never bind `visible` or `opacity` on `osdWrapper` or `sessionWrapper`. Guard visibility at the `PanelBg` level (`visible: panels.osd.visible && panels.osd.opacity > 0`).
2. **Host Cutout Shadows in Backdrop Layer (`place-within-backdrop true`):**
   * Keep outer cutout shadows inside `wallpaperWin` on `WlrLayer.Background` with Niri rule `place-within-backdrop true` so open windows sit cleanly on top and the shadow remains static during workspace transitions.
3. **Limit Border Overlap to 1.5px:**
   * Restrict shadow under the frame to `d <= 1.5` px to prevent monitor-edge shadow bleed while locking sub-pixel seams.
4. **Use `sdSmoothRoundedBox` with `smax`:**
   * Calculate inward distance using smooth maximum with $k \ge R \times 0.5$ to eliminate diagonal corner creases.

---

## Drawer Motion Stalls & Translucent Drop Shadows

### The Issue
1. **Scene Graph Shearing Stalls:** Applying a non-affine `Matrix4x4` deform matrix to dense QML containers (like `dashboard`) forces Qt Quick's scene graph to re-tessellate vertex geometry on every frame, bypassing fast 2D hardware translation and causing micro-stutters and blurry text.
2. **QML `ComponentRef` Slot Registration:** `onTargetChanged` only fires when the `target` property transitions after instantiation. If `target` is resolved at creation time, the slot assignment never executes without an explicit `Component.onCompleted` handler.
3. **Solid Drop Shadows Under Translucent Surfaces:** Standard `RectangularShadow` fills a solid rectangle underneath the target geometry. When used behind translucent surfaces (`Colours.tPalette.m3surface`), the dark shadow darkens the entire body of the panel rather than projecting only from the exterior edge.

### Critical Constraints
1. **Bypass 4x4 Deform Matrix on UI Controls:**
   * Animate drawer containers via linear Y/X offsets. Keep jelly spring deformation restricted to background vector shapes if desired, not interactive UI trees.
2. **Always Include `Component.onCompleted` in Dynamic Registrars:**
   * Ensure `ComponentRef` assigns `target[slot] = component` in `Component.onCompleted` to avoid initialization misses.
3. **Gate Drop Shadows to Resting State:**
   * Do not run multi-pass Gaussian drop shadows concurrently with compositor backdrop blur during fast transitions. Gate shadows to `offsetScale < 0.05`.
4. **Hollow Out Interior Pixels on Translucent Glass Shadows:**
   * Never use filled rectangular shadows (`RectangularShadow`) directly behind translucent glass surfaces (`Colours.tPalette.m3surface` or `root.surfaceColour.a < 1.0`), as the solid black underlay will shine through and dull the entire component body.
   * Use a signed distance field shader (`panel_edge_shadow.frag.qsb`) with `sdSmoothRoundedBox`: unconditionally discard interior pixels deeper than 1.5px (`d < -1.5`), tuck a 1.5px anti-aliased seam lock (`-1.5 <= d <= 0.0`) under the perimeter rim to prevent light gaps, and project quartic contact and ambient drop shadows strictly outward into the surrounding desktop (`d > 0.0`).

---

## Niri Layer Rule Blur Deactivation & Moving Shadow Drag

### The Issue
1. **Empty Layer Rule in Niri:** In Niri (version 26.04+), `ext-background-effect-v1` protocol support is enabled by default. Merely removing layer rules from `80-layer-rules.kdl` does not force-disable blur; it leaves Niri free to honor client background-effect requests.
2. **Wayland `nullptr` Region Gotcha:** In the Wayland background-effects protocol, passing `nullptr` to `set_blur_region()` does not mean "disable blur"; it means "remove region constraints and blur the entire surface geometry". Setting `BackgroundEffect.blurRegion: null` causes Quickshell to send `nullptr`, triggering fullscreen blur fallbacks.
3. **Moving Shadow Drag:** Gating `PanelShadow` with `active: offsetScale < 0.99` causes a 30px soft-blurred drop shadow to translate synchronously with moving panels during opening and closing animations. To the user, a moving, diffused 30px shape behind a translucent panel looks like a "blurred panel moving behind it", even when compositor blur is off.

### Critical Constraints
1. **Explicitly Set `blur false` in Layer Rules:**
   * When `layer_blur_enabled` is false, `setLayerRuleBlur()` must write explicit `layer-rule { match namespace="nilastia-drawers"; background-effect { blur false; } }` and third-party rules with `blur false` to strictly forbid Niri from applying blur.
2. **Permanently Bind `blurRegionRef` with Offscreen Anchor:**
   * Keep `BackgroundEffect.blurRegion: blurRegionRef` permanently bound with `Region { x: -100; y: -100; width: 1; height: 1 }`. Never assign `null`.
   * Evaluate subregions (`dashBg`, `launcherBg`, `utilsBg`, etc.) to `width: 0` and `height: 0` when `!shellBlurActive` or during sliding motion (`offsetScale >= 0.05`).
3. **Gate All Panel Shadows to Rest State (`offsetScale < 0.05`):**
   * All `PanelShadow` instances must require `offsetScale < 0.05` and include `Behavior on opacity { Anim {} }`. Shadows must remain dormant during animation and smoothly fade in only when the drawer is fully seated.

---

## Desktop Cutout Clamped Thickness & Edge Pass-Through

### The Issue
1. **`clampedThickness` Forcing Margins:** `BorderConfig::clampedThickness()` previously had `std::max(minThickness(), m_thickness)` where `minThickness()` returned 2. When disabling the desktop cutout, `Regions.qml` and `Exclusions.qml` reading `clampedThickness` or `thickness` would always enforce a 2px margin, preventing full edge-to-edge window placement and clipping mouse inputs near physical display edges.
2. **Inverted Rect Visibility in Blob Group:** `BlobGroup` stores `m_invertedRect` when `BlobInvertedRect` registers. If `BlobInvertedRect` has its visibility bound to false, other sibling shapes in the group would still consider `m_invertedRect` active unless explicitly checked via `inv->isVisible()`, causing edge shapes to calculate SDF inner border cutouts against an invisible frame.

### Critical Constraints
1. **Zero Thickness When Disabled:**
   * `clampedThickness()` in `BorderConfig` must check `if (!m_enabled) return 0;` so exclusion margins, input masks, and visual offsets evaluate to exact zero.
2. **Check Item Visibility in Blob Shapes:**
   * In `BlobShape::prepareGroup()`, guard inverted rect processing with `if (inv && inv->isVisible())`.
   * In `ContentWindow.qml`, gate `BlobInvertedRect` visibility with `root.borderThickness > 0 || root.borderRounding > 0 || bar.implicitWidth > 0`.

---

## 🖱️ Zero-Cutout Panel Input Mask Collapse on Non-Empty Workspaces

### The Issue
* When the desktop cutout is disabled (`border.enabled = false`), `borderThickness` evaluates to `0`.
* In `ContentWindow.qml`, `dragMaskPadding` evaluates to up to 30px on empty workspaces, but explicitly drops to `0` when `activeWorkspace.windows > 0` to let windows receive edge clicks.
* In `Regions.qml`, child regions for closed panels calculated `height: panel ? (panel.offsetScale < 1 ? panel.height + root.borderThickness : root.borderThickness) : 0`.
* With `root.borderThickness == 0`, closed panels collapsed to `height: 0` (or `width: 0`), leaving a 0px interactive mask at the physical screen edge. Every mouse click passed through to the window underneath, breaking click-to-open and hover-to-open triggers on non-empty workspaces.

### Critical Constraints
1. **Preserve Dedicated Edge Trigger Masks for Interactive Panels:**
   * In `Regions.qml`, when a panel is closed but enabled with `revealMode == "click"` or `"hover"` and `borderThickness == 0`, provide an unrounded 4px trigger strip bounded strictly by the panel's width/height:
     ```qml
     function panelTriggerHeight(panel, cfg) {
         if (!panel) return 0;
         if (panel.offsetScale < 1)
             return panel.height + root.borderThickness;
         if (isTriggerable(cfg))
             return Math.max(root.borderThickness, root.edgeTriggerSize);
         return root.borderThickness;
     }
     ```
2. **Zero-Radius on Closed Trigger Strips:**
   * `R` must only apply corner rounding when open (`radius: panel && panel.offsetScale < 1 ? Tokens.rounding.extraLarge : 0`), preventing large rounding radii (e.g. 25px) from eliminating thin edge hitboxes.
3. **Align Interactions Hit Testing:**
   * `Interactions.qml` `inTopPanel`, `inBottomPanel`, and `inRightPanel` must check `Math.max(4, root.borderThickness + panelHeight)` to ensure physical click events fall within the trigger evaluation window.

---

## 🎚️ `StyledSlider` Normalized Interaction Trap & Mouse Grab Conflicts

### The Issue
1. **Normalized Float Signal (`interaction(pos)` in `[0.0, 1.0]`):**
   * In `StyledSlider.qml`, the slider internal `posBinding` clamps `mouse.pressStartPos + mouse.dragMovement` strictly between `0` and `1`.
   * The `signal interaction(v: real)` always emits `v` as a normalized real in `[0.0, 1.0]`, regardless of whether `from` and `to` properties are defined.
   * If a consumer sets `from: 1`, `to: 10`, `value: 6` and binds `onInteraction: v => setLevel(Math.round(v))`, `Math.round(v)` evaluates to `0` or `1`. On the very first mouse drag or touch pixel, `setLevel(1)` or `(0)` is invoked, collapsing `value` to `1` and trapping the slider handle permanently at minimum value.
2. **Nested `MouseArea` Event Grabs:**
   * Wrapping a `StyledSlider` in a parent `CustomMouseArea` without passing mouse buttons causes hit testing collisions. If a mouse click lands outside the slider handle's immediate implicit height, the parent `CustomMouseArea` captures the mouse press and swallows drag events, preventing `StyledSlider` from sliding.
3. **Missing `Colours` Import in Nexus Sub-Pages:**
   * Referencing `Colours.palette.*` in sub-pages without `import qs.services` causes runtime `ReferenceError: Colours is not defined`, breaking font color bindings and layout evaluation.

### Critical Constraints
1. **Always Normalize `StyledSlider` Value and Interaction:**
   * Leave `StyledSlider` on its native `0.0` to `1.0` range.
   * Map domain values to `[0.0, 1.0]` for `value`, and map `v` back to domain values in `onInteraction`:
     ```qml
     StyledSlider {
         Layout.fillWidth: true
         implicitHeight: parent.implicitHeight
         value: (Compositor.active_preset_intensity - 1) / 9.0
         onInteraction: v => {
             const lvl = Math.round(1 + Math.max(0, Math.min(1, v)) * 9);
             Compositor.setPresetIntensity(lvl);
         }
     }
     ```
2. **Use Non-Blocking `WheelHandler` for Scroll Increments:**
   * Rather than wrapping sliders in a blocking `CustomMouseArea`, place a `WheelHandler` on the container `Item`. `WheelHandler` reacts exclusively to scroll wheels without intercepting or blocking pointer presses and drag gestures.
3. **Always Include `import qs.services`:**
   * Every QML page or component utilizing `Colours` must explicitly import `qs.services`.

---

## 🌀 Niri Spring Physics Settling Time & Asymptotic Freeze Trap

### The Issue
1. **High Stiffness Duration Compression ($k \ge 450$):**
   * In Niri spring animations, settling time is dictated by natural frequency $\omega_n = \sqrt{k}$.
   * At $k \ge 450$ with $\zeta = 1.00$, the settling time $t_{95\%} \approx 4.74 / \omega_n$ completes in under 220ms. Across a full 1080p display, completing workspace and horizontal column shifts in 220ms feels stiff, abrupt, and rushed rather than smooth and cinematic.
2. **Critically Damped Asymptotic Freeze ("Stucky" Snap):**
   * Setting damping ratio to exactly $\zeta = 1.00$ (critically damped) causes displacement to decay exponentially ($e^{-\omega_n t}$).
   * Over the final 10–15 pixels, velocity drops near zero while the spring crawls asymptotically. When remaining displacement hits `epsilon = 0.0001`, Niri terminates physics and snaps to the resting pixel. The eye perceives this as the window wading through molasses and abruptly freezing ("getting stuck").
3. **High-Stiffness Springs on Window Lifecycle:**
   * Window open/close transitions lack physical gesture momentum. Using high-stiffness springs ($k \ge 500$) causes windows to shoot open with violent initial acceleration and instantly stick at window boundaries, creating a harsh pop-in rather than an organic fade/scale.

### Critical Constraints
1. **Target $k \approx 110\text{–}380$ for Authentic 450ms–680ms Glides:**
   * For the "Smooth" motion profile, keep stiffness between $k = 110$ (ultra-deep luxury glide, ~680ms) and $k = 380$ (responsive smooth glide, ~340ms).
2. **Soften Damping Ratio ($\zeta = 0.90\text{–}0.94$):**
   * Slightly softening damping to $\zeta \approx 0.90\text{–}0.94$ provides a subtle deceleration cushion. This eliminates the asymptotic flat freeze, allowing the animation to float naturally into its final position without hard-snapping against epsilon.
3. **Synchronize Related Camera & Window Movement Targets:**
   * Keep `horizontal-view-movement`, `window-movement`, and `window-resize` on identical parameters to prevent multi-window camera shifts from desyncing or hitching during layout reorganizations.

---

## 🖼️ Inherited `layer.textureSize` Downscaling on `VerticalFadeFlickable` / `VerticalFadeListView` (Nexus Pixelation)

* **Cause:** [`StyledFlickable.qml`](file:///home/saravana/projects/calestia/nilastia/components/containers/StyledFlickable.qml) and [`StyledListView.qml`](file:///home/saravana/projects/calestia/nilastia/components/containers/StyledListView.qml) set `layer.textureSize` to `0.75×` for active motion-blur FBOs. Subclasses [`VerticalFadeFlickable.qml`](file:///home/saravana/projects/calestia/nilastia/components/containers/VerticalFadeFlickable.qml) and [`VerticalFadeListView.qml`](file:///home/saravana/projects/calestia/nilastia/components/containers/VerticalFadeListView.qml) override `layer.enabled: true` and `layer.effect: Mask { ... }` permanently, so without resetting `layer.textureSize: Qt.size(0, 0)`, the entire Nexus panel rendered at 0.75× resolution at rest.
* **Fix:** Explicitly set `layer.textureSize: Qt.size(0, 0)` in both `VerticalFadeFlickable.qml` and `VerticalFadeListView.qml` to restore native 1:1 FBO resolution.



















