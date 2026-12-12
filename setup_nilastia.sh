#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "Building Nilastia QML plugins..."
cmake -B build -DCMAKE_INSTALL_PREFIX=build/install -DVERSION=0.1.0
cmake --build build -j"$(nproc)"
cmake --install build

mkdir -p "$HOME/.local/bin"
ln -sfn "$SCRIPT_DIR/bin/nilastia" "$HOME/.local/bin/nilastia"

mkdir -p "$HOME/.config/quickshell"
ln -sfn "$SCRIPT_DIR/build/install/etc/xdg/quickshell/nilastia" "$HOME/.config/quickshell/niri-nilastia-shell"

echo "Nilastia built and linked!"
echo "  Binary: ~/.local/bin/nilastia"
echo "  Shell:  ~/.config/quickshell/niri-nilastia-shell"
echo "Run './setup install' for full dependency, Niri config, and systemd setup."
