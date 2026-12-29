<div align="center">

<h1>Nilastia</h1>

<p><strong>A fluid, Material 3 Expressive desktop shell built natively for Niri.</strong></p>

[![Last Commit](https://img.shields.io/github/last-commit/ST-SARAVANAPRIYAN/Nilastia?style=for-the-badge&labelColor=0d1117&color=cba6f7)](https://github.com/ST-SARAVANAPRIYAN/Nilastia/commits/main)
[![Stars](https://img.shields.io/github/stars/ST-SARAVANAPRIYAN/Nilastia?style=for-the-badge&labelColor=0d1117&color=89b4fa)](https://github.com/ST-SARAVANAPRIYAN/Nilastia/stargazers)
[![Niri](https://img.shields.io/badge/WM-Niri-cba6f7?style=for-the-badge&labelColor=0d1117)](https://github.com/YaLTeR/niri)
[![Quickshell](https://img.shields.io/badge/Engine-Quickshell-89b4fa?style=for-the-badge&labelColor=0d1117)](https://quickshell.outfoxxed.me)
[![Distro](https://img.shields.io/badge/OS-Arch%20%7C%20Fedora-a6e3a1?style=for-the-badge&labelColor=0d1117)](#installation)

<br />

[**Watch 60s Showcase Video**](https://github.com/ST-SARAVANAPRIYAN/Nilastia/blob/main/assets/media/nilastia-promo-60s.mp4) &nbsp;·&nbsp; [**Installation**](#installation) &nbsp;·&nbsp; [**Features**](#highlights) &nbsp;·&nbsp; [**Keybindings**](#keybindings)

</div>

---

## Showcase

<div align="center">
  <a href="https://github.com/ST-SARAVANAPRIYAN/Nilastia/blob/main/assets/media/nilastia-promo-60s.mp4">
    <img src="assets/screenshots/panels.png" alt="Nilastia 60s Showcase — Click to Watch" width="100%" />
  </a>
  <p>Click the preview above to play the <a href="https://github.com/ST-SARAVANAPRIYAN/Nilastia/blob/main/assets/media/nilastia-promo-60s.mp4">60-second showcase video (720p, 4.4 MB)</a>.</p>
</div>

<table>
  <tr>
    <td align="center" width="50%">
      <img src="assets/screenshots/launcher.png" alt="Unified Launcher" />
      <br />
      <strong>Unified Launcher</strong> — Apps, Actions &amp; Settings with filter chips
    </td>
    <td align="center" width="50%">
      <img src="assets/screenshots/nexus.png" alt="Nexus Settings" />
      <br />
      <strong>Nexus Control Panel</strong> — Material 3 Expressive settings &amp; live updates
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="assets/screenshots/circle-to-search.png" alt="CircleToSearch & Cutout Shadows" />
      <br />
      <strong>Plugins &amp; Cutout Shadows</strong> — CircleToSearch &amp; Niri tiling integration
    </td>
    <td align="center" width="50%">
      <img src="assets/screenshots/panels.png" alt="Edge Bar & Popouts" />
      <br />
      <strong>Edge Bar &amp; Popouts</strong> — Workspaces, clock, Bluetooth &amp; audio
    </td>
  </tr>
</table>

---

## Highlights

- **Native Niri Integration** — Live IPC event-stream translation for scrolling workspaces, active window metadata, and per-output state.
- **144Hz-Preserving Blur & Shadows** — Unmapped-at-idle drawer blur surface with dynamic `wl_region` tracking (`xray=false` with zero idle refresh-rate drop) plus GPU cutout and shell drop shadows.
- **Unified Launcher Search** — Search installed apps, prefix commands (`>calc`, `>wallpaper`, `>scheme`, `>variant`, `>settings`, `Random`, `Light`, `Dark`), and Nexus settings from one bar with `All` / `Apps` / `Settings` / `Actions` filter chips.
- **Nexus Settings & Live Updates** — Deep-linked Material 3 Expressive settings (`niri-nilastia-shell`), background git update polling, commit changelog viewer, and GitHub diff links.
- **Plugin Store & Dynamic Keybinds** — Browse, install, update, and configure plugins in-app (*CircleToSearch*, *FluidChargingRipple*, *BlueWire*, *IME Panel*, *F1 Weather*, *Yoink*) with automatic `75-plugin-binds.kdl` injection and Material 3 loading indicators.
- **Material You Theming** — Extracts dynamic palettes from static, GIF, or video wallpapers via `materialyoucolor` &amp; `matugen`, syncing shell, Kitty, VSCode, and GTK/Chromium themes.
- **Two-Stage Hybrid Installer & Greeter** — Fast `--minimal` TTY bootstrapper with post-login extras prompt, plus optional `greetd` (`nilastia-greeter`) login screen.

---

## Installation

### One-Line Bootstrapper (Arch Linux & Fedora)

```bash
curl -fsSL https://st-saravanapriyan.github.io/Nilastia/i | bash
```

- **Default (`--minimal`):** Installs core desktop, Niri, Quickshell, `greetd` greeter, and essential Qt/font packages first, then offers **Install Extras** (`nilastia install --extras`) on first login.
- **Full Install:** Pass `--full` to select all package groups upfront:
  ```bash
  curl -fsSL https://st-saravanapriyan.github.io/Nilastia/i | bash -s -- --full
  ```

### Manual Local Install

```bash
git clone --depth 1 https://github.com/ST-SARAVANAPRIYAN/Nilastia.git ~/.local/share/nilastia-repo
cd ~/.local/share/nilastia-repo
./setup install
```

### CLI Maintenance

```bash
nilastia doctor             # Verify dependencies, systemd service & greetd status
nilastia update             # Interactive TUI updater (backup, pull, rebuild, restart)
nilastia install --extras   # Install optional tools after minimal setup
nilastia scheme set ...     # Apply Material You colour schemes
nilastia wallpaper set ...  # Set static, GIF, or video wallpaper
```

---

## Keybindings

<details>
<summary>Default Niri &amp; Nilastia IPC bindings (<code>~/.config/niri/config.d/70-binds.kdl</code>)</summary>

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

</details>

<details>
<summary>Repository layout</summary>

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

</details>

---

## Credits

- **[Caelestia Shell](https://github.com/caelestia-dots/shell)** — Original fluid desktop shell and widget design by **[Soramane](https://github.com/Soramane)** and contributors.
- **[Quickshell](https://quickshell.outfoxxed.me)** — QML-based Wayland shell engine by **[Outfoxxed](https://github.com/Outfoxxed)**.
- **[iNiR](https://github.com/snowarch/iNiR)** — Niri shell reference and Wayland integration inspiration.
