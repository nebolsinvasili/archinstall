#!/usr/bin/env bash
#
# programs/dev/podman/setup.sh
#
# Установка Podman и настройка rootless-окружения.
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

# ============================================================
# Main
# ============================================================
main() {
    local dry_run=false

    screen_args_have_dry_run "$@" && dry_run=true

    log_info "Installing Podman and components..."

    "$PKG_INSTALLER_DIR/dependencies_installer.sh" \
        --file "$DEPENDENCIES_FILE" \
        "$@"

    if [[ "$dry_run" == true ]]; then
        log_info "[dry-run] Пропуск настройки Podman и stow."
        return 0
    fi

    "$SCRIPT_DIR/config.sh"

    if [[ -d "$SCRIPT_DIR/config" ]]; then
        stow -R -v -d "$SCRIPT_DIR" -t "$HOME/.config" config
    fi
}

# ============================================================
# Entry point
# ============================================================
[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"
