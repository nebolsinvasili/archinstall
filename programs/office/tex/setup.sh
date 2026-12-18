#!/usr/bin/env bash
#
# programs/office/tex/setup.sh
#
# Установка TeX Live и TeXstudio, проверка установки.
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
# Раскладка конфигурации
# ============================================================
deploy_config() {
    [[ -d "$SCRIPT_DIR/config" ]] || return 0

    stow -R -v -d "$SCRIPT_DIR" -t "$HOME/.config" config
}

# ============================================================
# Проверка установки
# ============================================================
run_tests() {
    local dry_run="$1"

    [[ -d "$SCRIPT_DIR/test" ]] || return 0

    if [[ "$dry_run" == true ]]; then
        log_info "[dry-run] Пропуск тестовой сборки TeX."
        return 0
    fi

    log_info "Запуск тестов..."
    (cd "$SCRIPT_DIR/test" && make all)
}

# ============================================================
# Main
# ============================================================
main() {
    local dry_run=false

    screen_args_have_dry_run "$@" && dry_run=true

    log_info "Установка TeX Live и TeXstudio..."

    "$PKG_INSTALLER_DIR/dependencies_installer.sh" \
        --file "$DEPENDENCIES_FILE" \
        "$@"

    if [[ "$dry_run" == true ]]; then
        log_info "[dry-run] Пропуск stow и тестовой сборки TeX."
        return 0
    fi

    deploy_config
    run_tests "$dry_run"
}

# ============================================================
# Entry point
# ============================================================
[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"
