#!/bin/bash
# bootstrap.sh - Fresh Fedora install restoration script for dotfiles.

set -e

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
echo "=== Starting Dotfiles Restoration from ${DOTFILES_DIR} ==="

# 1. Install GNU Stow if not available
if ! command -v stow &> /dev/null; then
    echo "Installing GNU Stow..."
    sudo dnf install -y stow
fi

# 2. Restore DNF packages
if [ -f "${DOTFILES_DIR}/packages/dnf.txt" ] && command -v dnf &> /dev/null; then
    echo "Installing DNF packages..."
    pkgs=$(grep -v '^#' "${DOTFILES_DIR}/packages/dnf.txt" | xargs)
    if [ -n "$pkgs" ]; then
        sudo dnf install -y $pkgs
    fi
fi

# 3. Restore Flatpak packages
if [ -f "${DOTFILES_DIR}/packages/flatpak.txt" ] && command -v flatpak &> /dev/null; then
    echo "Installing Flatpak packages..."
    grep -v '^#' "${DOTFILES_DIR}/packages/flatpak.txt" | while read -r line; do
        if [ -n "$line" ]; then
            flatpak install -y flathub "$line" || true
        fi
    done
fi

# 4. Stow all configurations
echo "Restoring configurations via GNU Stow..."
if [ -d "${DOTFILES_DIR}/stow" ]; then
    find "${DOTFILES_DIR}/stow" -maxdepth 1 -mindepth 1 -type d | while read -r dir; do
        pkg_name=$(basename "$dir")
        echo "Stowing package: $pkg_name"
        stow --adopt -d "${DOTFILES_DIR}/stow" -t "$HOME" "$pkg_name" || true
    done

    # Symlink categorized script executables into ~/.local/bin/ root for direct PATH resolution
    mkdir -p "$HOME/.local/bin"
    find "$HOME/.local/bin/rofi" "$HOME/.local/bin/sway" "$HOME/.local/bin/media" "$HOME/.local/bin/system" -maxdepth 1 \( -type f -o -type l \) 2>/dev/null | while read -r script_path; do
        ln -sf "$script_path" "$HOME/.local/bin/$(basename "$script_path")"
    done

    if command -v fc-cache &> /dev/null; then
        echo "Updating font cache..."
        fc-cache -fv || true
    fi
fi

echo "=== Dotfiles Restoration Complete! ==="
