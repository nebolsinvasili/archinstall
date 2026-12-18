#!/usr/bin/env bash
#
# programs/dev/langs/rust/setup.sh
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

DEPENDENCIES_FILE="$SCRIPT_DIR/dependencies.json"

# Пакет rust конфликтует с rustup, а --noconfirm не разрешает конфликты.
# pacman -Q rust может вернуть rustup (он предоставляет псевдоимя rust), поэтому ищем точное имя пакета.
check_rust_conflict() {
    if pacman -Qq rust 2>/dev/null | grep -qx 'rust'; then
        log_error "Пакет 'rust' конфликтует с rustup. Сначала удалите его: sudo pacman -Rns rust"
        return 1
    fi
}

# ============================================================
# Настройка тулчейна rustup
# ============================================================
configure_rustup() {
    local dry_run="$1"

    if [[ "$dry_run" == true ]]; then
        log_info "[dry-run] rustup default stable && rustup update stable"
        return 0
    fi

    rustup default stable
    rustup update stable
}

# ============================================================
# Main
# ============================================================
main() {
    local dry_run=false

    screen_args_have_dry_run "$@" && dry_run=true

    if [[ "$dry_run" == false ]]; then
        check_rust_conflict
    fi

    log_info "Установка Rust (rustup)..."

    "$PKG_INSTALLER_DIR/dependencies_installer.sh" \
        --file "$DEPENDENCIES_FILE" \
        "$@" \
        && configure_rustup "$dry_run"

    log_info "Зафиксируйте тулчейн на проект: rustup override set <toolchain> (или rust-toolchain.toml)"
}

# ============================================================
# Entry point
# ============================================================
[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"
