#!/usr/bin/env bash
#
# programs/dev/langs/rust/install.sh
#
# Установка Rust через rustup (фиксация тулчейна на проект).
#

set -euo pipefail

if [[ -z "${SCRIPT_DIR:-}" ]]; then
    SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
fi

# Поиск корня репозитория по маркеру "pkg-installer" и подключение окружения.
ROOT_DIR="$SCRIPT_DIR"
while [[ ! -d "$ROOT_DIR/pkg-installer" && "$ROOT_DIR" != "/" ]]; do
    ROOT_DIR="$(dirname "$ROOT_DIR")"
done

[[ -f "$ROOT_DIR/lib/init.sh" ]] || {
    echo "Не найден корень проекта (маркер 'pkg-installer')." >&2
    exit 1
}

source "$ROOT_DIR/lib/init.sh"

# Пакет rust конфликтует с rustup, а --noconfirm не разрешает конфликты.
# pacman -Q rust может вернуть rustup (он предоставляет псевдоимя rust), поэтому ищем точное имя пакета.
if pacman -Qq rust 2>/dev/null | grep -qx 'rust'; then
    log_error "Package 'rust' conflicts with rustup. Remove it first: sudo pacman -Rns rust"
    exit 1
fi

log_info "Installing Rust toolchain (rustup)..."
yay -S rustup --needed --noconfirm
rustup default stable
rustup update stable

log_info "Pin a per-project toolchain: rustup override set <toolchain> (or rust-toolchain.toml)"
log_ok "Rust toolchain installed."
