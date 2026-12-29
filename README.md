<div align="center">

```text
    _   ___ __           __  _
   / | / (_) /___ ______/ /_(_)___ _
  /  |/ / / / __ `/ ___/ __/ / __ `/
 / /|  / / / /_/ (__  ) /_/ / /_/ /
/_/ |_/_/_/\__,_/____/\__/_/\__,_/
```

**Fluid Material 3 Expressive Desktop Shell for Niri**

*Niri · Quickshell · Qt6 · Material You · Arch & Fedora*

<br>

[![Last Commit](https://img.shields.io/github/last-commit/ST-SARAVANAPRIYAN/Nilastia?style=for-the-badge&labelColor=0d1117&color=cba6f7)](https://github.com/ST-SARAVANAPRIYAN/Nilastia/commits/main)
[![Stars](https://img.shields.io/github/stars/ST-SARAVANAPRIYAN/Nilastia?style=for-the-badge&labelColor=0d1117&color=89b4fa)](https://github.com/ST-SARAVANAPRIYAN/Nilastia/stargazers)
[![WM](https://img.shields.io/badge/WM-Niri-cba6f7?style=for-the-badge&labelColor=0d1117)](https://github.com/YaLTeR/niri)
[![Engine](https://img.shields.io/badge/Shell-Quickshell-89b4fa?style=for-the-badge&labelColor=0d1117)](https://quickshell.outfoxxed.me)

</div>

---

## Showcase (60s Tour)

<div align="center">

<video src="https://raw.githubusercontent.com/ST-SARAVANAPRIYAN/Nilastia/main/assets/media/nilastia-promo-60s.mp4" controls muted playsinline width="100%"></video>

<sub>If the inline player does not load in your viewer, open <a href="assets/media/nilastia-promo-60s.mp4"><code>assets/media/nilastia-promo-60s.mp4</code></a> directly.</sub>

</div>

---

## Screenshots

<table align="center">
  <tr>
    <td align="center" width="50%">
      <img src="assets/screenshots/panels.png" alt="Bar, Clock & Bluetooth Popout" />
      <br />
      <sub><strong>Edge Bar & Popouts</strong> — Taskbar, Clock, Bluetooth & Audio</sub>
    </td>
    <td align="center" width="50%">
      <img src="assets/screenshots/launcher.png" alt="Unified Launcher Search" />
      <br />
      <sub><strong>Unified Launcher</strong> — Apps, Actions & Settings with Filter Chips</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="assets/screenshots/nexus.png" alt="Nexus Settings" />
      <br />
      <sub><strong>Nexus Control Panel</strong> — Material 3 Expressive Settings</sub>
    </td>
    <td align="center" width="50%">
      <img src="assets/screenshots/circle-to-search.png" alt="CircleToSearch & Niri Cutout" />
      <br />
      <sub><strong>Plugin Ecosystem</strong> — CircleToSearch, Cutout Shadows & Niri</sub>
    </td>
  </tr>
</table>

<div align="center">
  <img src="assets/screenshots/utilities.png" alt="Utilities & Charging Ripple" width="75%" />
  <br />
  <sub><strong>Utilities & Fluid Charging Ripple</strong> — Screen Recorder, Quick Toggles & Live Plugins</sub>
</div>

---

## Architecture & Highlights

* **Native Niri Translation Layer** — IPC event-stream parser and workspace ribbon integration driving smooth bar pills, active window metadata, and per-monitor state.
* **144Hz-Preserving Blur & Shadows** — Unmapped-at-idle drawer blur surface with dynamic `wl_region` tracking (`xray=false` without idle frame-rate drops) plus GPU cutout and shell drop shadows.
* **Unified Launcher Search** — Search installed apps, prefix commands (`>calc`, `>wallpaper`, `>scheme`, `>variant`, `>settings`, `Random`, `Light`, `Dark`), and Nexus settings from one bar with `All` / `Apps` / `Settings` / `Actions` filter chips.
* **Nexus Settings & Live Updates** — Deep-linked Material 3 Expressive settings (`niri-nilastia-shell`), background git update polling, live commit changelog viewer, and GitHub diff links.
* **Plugin Store & Dynamic Keybinds** — Browse, install, update, and configure plugins in-app (including *CircleToSearch*, *FluidChargingRipple*, *BlueWire*, *IME Panel*, *F1 Weather*, and *Yoink*) with automatic `75-plugin-binds.kdl` injection and Material 3 loading indicators.
* **Material You Theming** — Extracts palettes from static images, GIFs, or video wallpapers via `materialyoucolor` & `matugen`, syncing shell, Kitty, VSCode, and GTK/Chromium themes on the fly.
* **Two-Stage Hybrid Installer & Greeter** — Fast `--minimal` TTY bootstrapper with post-login onboarding for optional extras, plus optional `greetd` (`nilastia-greeter`) setup.

---

## Keybindings

Default bindings live in `~/.config/niri/config.d/70-binds.kdl` (plugin binds in `75-plugin-binds.kdl`):

```kdl
// Toggle resource & media dashboard
Super+G     { spawn "quickshell" "-c" "niri-nilastia-shell" "ipc" "call" "drawers" "toggle" "dashboard"; }

// Toggle unified launcher (Apps, Actions & Settings)
Mod+Space   { spawn "quickshell" "-c" "niri-nilastia-shell" "ipc" "call" "drawers" "toggle" "launcher"; }

// Open Nexus settings
Mod+N       { spawn "quickshell" "-c" "niri-nilastia-shell" "ipc" "call" "nexus" "open"; }

// Toggle session / power drawer
Mod+Shift+Q { spawn "quickshell" "-c" "niri-nilastia-shell" "ipc" "call" "drawers" "toggle" "session"; }

// Screenshot region / window picker
Mod+Shift+S { spawn "quickshell" "-c" "niri-nilastia-shell" "ipc" "call" "picker" "open"; }

// Clipboard history
Mod+V       { spawn "quickshell" "-c" "niri-nilastia-shell" "ipc" "call" "clipboard" "open"; }

// Lock screen
Mod+Alt+L   { spawn "quickshell" "-c" "niri-nilastia-shell" "ipc" "call" "lock" "lock"; }
```

---

## Installation

### 1. One-Line Bootstrapper (Arch Linux & Fedora)

Run from a fresh TTY or terminal:

```bash
curl -fsSL https://st-saravanapriyan.github.io/Nilastia/i | bash
```

* **Default (`--minimal`):** Installs core desktop, Niri, Quickshell, `greetd` greeter, and essential Qt/font dependencies first, then offers **Install Extras** (`nilastia install --extras`) on first login for screenshots, visualizer, Bluetooth, and IME tools.
* **Full Install:** Select all package groups upfront:
  ```bash
  curl -fsSL https://st-saravanapriyan.github.io/Nilastia/i | bash -s -- --full
  ```

### 2. Manual Local Install

```bash
git clone --depth 1 https://github.com/ST-SARAVANAPRIYAN/Nilastia.git ~/.local/share/nilastia-repo
cd ~/.local/share/nilastia-repo
./setup install
```

### 3. CLI Maintenance

```bash
nilastia doctor             # Verify dependencies, systemd service & greetd status
nilastia update             # Interactive TUI updater (backup, pull, rebuild, restart)
nilastia install --extras   # Install optional tools after minimal setup
nilastia scheme set ...     # Apply Material You colour schemes
nilastia wallpaper set ...  # Set static, GIF, or video wallpaper
```

---

## Repository Layout

```text
.
├── cli/        # Python `nilastia` CLI (install, update, doctor, scheme, wallpaper)
├── modules/    # Quickshell QML modules (bar, drawers, launcher, lock, nexus, utilities)
├── services/   # Core singletons (Hypr/Niri IPC, Updates, Wallpapers, Audio, Nmcli, Weather)
├── plugin/     # C++ Qt6 plugins (Nilastia, Config, Services, Plugins, M3Shapes)
├── niri/       # Modular Niri configuration (`config.d/*.kdl`)
├── greeter/    # `greetd` + Cage greeter integration
└── assets/     # Themes, fonts, showcase media, and default configurations
```

---

## Credits

* **[Caelestia Shell](https://github.com/caelestia-dots/shell)** — Original fluid desktop shell and widget design by **[Soramane](https://github.com/Soramane)** and contributors.
* **[Quickshell](https://quickshell.outfoxxed.me)** — QML-based Wayland shell engine by **[Outfoxxed](https://github.com/Outfoxxed)**.
* **[iNiR](https://github.com/snowarch/iNiR)** — Niri shell reference and Wayland integration inspiration.
