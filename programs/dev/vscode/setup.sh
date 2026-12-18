#!/usr/bin/env bash
#
# programs/dev/vscode/setup.sh
#
# Установка Visual Studio Code, расширений и адаптация интерфейса под экран.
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
# --no-folding нужен, чтобы ~/.config/Code оставался реальным каталогом:
# VS Code хранит там кэш, расширения и другие данные, которые не должны
# попадать в репозиторий через симлинк. Существующий пользовательский
# settings.json сохраняем в резервную копию, чтобы stow мог создать ссылку.
deploy_config() {
    local target="$HOME/.config"
    local settings_path="$target/Code/User/settings.json"
    local backup_path

    [[ -d "$SCRIPT_DIR/config" ]] || return 0

    if [[ -f "$settings_path" && ! -L "$settings_path" ]]; then
        backup_path="${settings_path}.bak.$(date +%Y%m%d_%H%M%S)"
        mv "$settings_path" "$backup_path"
        log_warn "Существующий settings.json сохранён: $backup_path"
    fi

    stow -R --no-folding -v -d "$SCRIPT_DIR" -t "$target" config
}

# ============================================================
# Установка расширений VS Code
# ============================================================
install_extensions() {
    local dry_run="$1"
    local extensions_file="$SCRIPT_DIR/extensions.txt"
    local extension

    [[ -f "$extensions_file" ]] || return 0

    if ! command -v code >/dev/null 2>&1; then
        log_error "Не найдена команда code — расширения VS Code не установлены."
        return 1
    fi

    while IFS= read -r extension || [[ -n "$extension" ]]; do
        extension="${extension%%#*}"
        extension="${extension//[[:space:]]/}"
        [[ -n "$extension" ]] || continue

        if [[ "$dry_run" == true ]]; then
            log_info "[dry-run] code --install-extension $extension"
            continue
        fi

        code --install-extension "$extension" >/dev/null \
            || { log_error "Не удалось установить расширение VS Code: $extension"; return 1; }
    done < "$extensions_file"
}

# ============================================================
# Адаптация интерфейса VS Code под разрешение экрана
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

    log_info "Установка Visual Studio Code..."

    "$PKG_INSTALLER_DIR/dependencies_installer.sh" \
        --file "$DEPENDENCIES_FILE" \
        "$@"

    if [[ "$dry_run" == true ]]; then
        log_info "[dry-run] Пропуск раскладки конфигурации и расширений VS Code."
        return 0
    fi

    deploy_config
    install_extensions "$dry_run"
    adapt_ui "$dry_run"
}

# ============================================================
# Entry point
# ============================================================
[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"
