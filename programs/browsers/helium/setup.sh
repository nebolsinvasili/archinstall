#!/usr/bin/env bash
#
# programs/browsers/helium/setup.sh
#
# Установка Helium и адаптация интерфейса под разрешение экрана.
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
# Адаптация интерфейса Helium под разрешение экрана
# ============================================================
adapt_ui() {
    local dry_run="$1"

    if [[ "$dry_run" == true ]]; then
        "$SCRIPT_DIR/adapt.sh" --dry-run || log_warn "Не удалось определить разрешение экрана."
    else
        "$SCRIPT_DIR/adapt.sh" || log_warn "Не удалось определить разрешение экрана."
    fi
}

# ============================================================
# Main
# ============================================================
main() {
    local dry_run=false

    screen_args_have_dry_run "$@" && dry_run=true

    log_info "Установка браузера Helium..."

    "$PKG_INSTALLER_DIR/dependencies_installer.sh" \
        --file "$DEPENDENCIES_FILE" \
        "$@"

    if [[ "$dry_run" == true ]]; then
        log_info "[dry-run] Пропуск адаптации интерфейса."
        return 0
    fi

    adapt_ui "$dry_run"
}

# ============================================================
# Entry point
# ============================================================
[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"
