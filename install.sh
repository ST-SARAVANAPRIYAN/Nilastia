#!/usr/bin/env bash
set -euo pipefail

# Nilastia Universal Bootstrapper (Arch & Fedora)
# Usage:
#   curl -fsSL <raw-url>/extras/install.sh | bash
#   or: ./extras/install.sh [github-user] [extra nilastia install flags...]

GH_USER="ST-SARAVANAPRIYAN"
if [ "$#" -gt 0 ] && [[ "$1" != -* ]]; then
    GH_USER="$1"
    shift
fi

REPO_URL="https://github.com/${GH_USER}/Nilastia.git"
TARGET_DIR="${NILASTIA_DIR:-$HOME/.local/share/nilastia-repo}"

echo "=== Nilastia Bootstrapper ==="

# Pre-flight disk space check (require at least 2500 MiB free on $HOME's filesystem)
avail_mb=$(df -Pm "$HOME" | awk 'NR==2 {print $4}')
if [ -n "${avail_mb:-}" ] && [ "$avail_mb" -lt 2500 ]; then
    echo "Error: Not enough disk space (${avail_mb} MiB free, need at least 2500 MiB)."
    exit 1
fi

# Pre-flight network check
if command -v getent >/dev/null 2>&1 && ! getent hosts github.com >/dev/null 2>&1; then
    echo "Error: Cannot resolve github.com — please check your internet connection."
    exit 1
fi

if ! command -v git >/dev/null 2>&1 || ! command -v python3 >/dev/null 2>&1 || ! command -v cmake >/dev/null 2>&1; then
    if command -v pacman >/dev/null 2>&1; then
        sudo pacman -Syu --needed --noconfirm git python cmake base-devel
        export NILASTIA_DB_SYNCED=1
    elif command -v dnf >/dev/null 2>&1; then
        sudo dnf install -y git python3 cmake gcc-c++
    else
        echo "Please install git, python3, and cmake first, then re-run."
        exit 1
    fi
fi

if [ -f "./setup" ] && [ -f "./CMakeLists.txt" ]; then
    REPO_DIR="$(pwd)"
else
    if [ -d "$TARGET_DIR/.git" ]; then
        echo "Updating existing checkout at $TARGET_DIR..."
        git -C "$TARGET_DIR" pull --ff-only || true
    else
        echo "Cloning Nilastia into $TARGET_DIR..."
        mkdir -p "$(dirname "$TARGET_DIR")"
        git clone --depth 1 "$REPO_URL" "$TARGET_DIR"
    fi
    REPO_DIR="$TARGET_DIR"
fi

chmod +x "$REPO_DIR/setup" "$REPO_DIR/bin/nilastia" "$REPO_DIR/cli/bin/nilastia"
INSTALL_ARGS=()
HAS_MODE=0
for arg in "$@"; do
    case "$arg" in
        --minimal|--extras) HAS_MODE=1; INSTALL_ARGS+=("$arg") ;;
        --full) HAS_MODE=1 ;;
        *) INSTALL_ARGS+=("$arg") ;;
    esac
done
if [ "$HAS_MODE" -eq 0 ] && [ ! -t 0 ]; then
    INSTALL_ARGS=("--minimal" "${INSTALL_ARGS[@]}")
fi

if [ ! -t 0 ] && (exec < /dev/tty) 2>/dev/null; then
    exec "$REPO_DIR/setup" install "${INSTALL_ARGS[@]}" < /dev/tty
else
    exec "$REPO_DIR/setup" install "${INSTALL_ARGS[@]}"
fi
