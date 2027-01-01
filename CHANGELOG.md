# Changelog

All notable changes to Nilastia are documented in this file.

## [0.2.0] - 2027-01-01

### Added
- **Rust CLI (`cli-rs/`):** Full port of the `nilastia` CLI to Rust (`clap`, `material-colors`, `image`, `ratatui`, `crossterm`, `ureq`, `nix`), reducing CLI startup latency from ~93–125 ms to ~1.7–3.0 ms and eliminating `python-pillow` / `python-materialyoucolor` runtime dependencies.
- **Automated CLI Releases:** Added `.github/workflows/release-cli.yml` to build and publish `nilastia-linux-x86_64` under the `cli-latest` GitHub Release.
- **Unified Launcher Search:** Search Apps, Actions (`>calc`, `>wallpaper`, `>scheme`, `>variant`, `>settings`, `Random`, `Light`, `Dark`), and Nexus Settings directly in normal search with `All` / `Apps` / `Settings` / `Actions` filter chips.
- **Nexus Updates & Plugins:** Added live git update polling, changelog diff viewer, Material 3 `LoadingIndicator` animations for plugin refresh/install/update, and `Updates`/`Plugins` search indexing.

### Changed
- **Bootstrapper & Wrapper (`bin/nilastia`, `setup`, `install.sh`):** Updated to prefer the native Rust binary (or auto-download `cli-latest`), with `cargo` and legacy Python fallbacks.
- **System Doctor (`nilastia doctor`):** Fixed Intel iGPU `lspci -k` detection to match display controllers (`i915` / `xe`) rather than SPI devices.
- **Plugins Page:** Normalized `detailOverlay` slide transition (`slideProgress`) to prevent false slide-outs during initial layout or window resizes.
