#!/usr/bin/env bash
#
# programs/file-managers/nemo/setup.sh
#
# Установка Nemo и адаптация его интерфейса под разрешение экрана.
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
# Адаптация интерфейса Nemo под разрешение экрана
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
# Архивы: xarchiver вместо file-roller
# ============================================================
# xarchiver на GTK3 работает нативно на Wayland (без X11/XWayland) и не тянет
# GNOME/KDE-зависимости. Назначаем его обработчиком архивных MIME-типов.
configure_archive_apps() {

    local dry_run="$1"
    local archive_types=(
        application/zip application/x-tar application/x-7z-compressed
        application/x-rar application/vnd.rar application/x-zip-compressed
        application/gzip application/x-bzip2 application/x-xz
        application/x-compressed-tar application/x-gzip application/x-bzip
        application/x-zstd-compressed-tar application/zstd
        application/x-cd-image application/x-deb application/x-rpm
        application/java-archive application/vnd.android.package-archive
    )

    if ! command_exists xdg-mime; then
        log_warn "xdg-mime не найден — ассоциации архивов не назначены."
        return 0
    fi

    if [[ ! -f /usr/share/applications/xarchiver.desktop ]]; then
        log_warn "xarchiver не установлен — архивы откроются прежним приложением."
        return 0
    fi

    local mime

    for mime in "${archive_types[@]}"; do
        if [[ "$dry_run" == true ]]; then
            log_info "[DRY-RUN] xdg-mime default xarchiver.desktop $mime"
        else
            xdg-mime default xarchiver.desktop "$mime" \
                || log_warn "Не удалось назначить xarchiver для $mime."
        fi
    done
}

# ============================================================
# Раскладка действий Nemo (архивы через Xarchiver)
# ============================================================
# Пользовательские .nemo_action раскладываются в ~/.local/share/nemo/actions:
# контекстное меню Nemo подхватывает их без расширений-плагинов.
deploy_actions() {
    local dry_run="$1"
    local actions_dir="$HOME/.local/share/nemo/actions"
    local action

    [[ -d "$SCRIPT_DIR/config/nemo/actions" ]] || return 0

    for action in "$SCRIPT_DIR"/config/nemo/actions/*.nemo_action; do
        [[ -f "$action" ]] || continue

        if [[ "$dry_run" == true ]]; then
            log_info "[DRY-RUN] install -D -m 0644 $action $actions_dir/$(basename "$action")"
        else
            install -D -m 0644 "$action" "$actions_dir/$(basename "$action")" \
                || log_warn "Не удалось установить действие Nemo: $(basename "$action")."
        fi
    done
}

# ============================================================
# Текстовые файлы и код: neovim по умолчанию
# ============================================================
# org.neovim.nvim.desktop имеет Terminal=true; GIO запускает его через
# xdg-terminal-exec (пакет xdg-terminal-exec), который находит foot.
configure_text_apps() {
    local dry_run="$1"
    local text_types=(
        text/plain text/x-python application/x-shellscript text/x-shellscript
        text/x-csrc text/x-chdr text/x-c++src text/x-c++hdr text/x-c
        text/x-c++ text/x-java text/x-rust text/x-go text/x-makefile
        text/x-pascal text/x-tcl text/x-tex text/x-moc
    )

    if ! command_exists xdg-mime; then
        log_warn "xdg-mime не найден — ассоциации текстовых файлов не назначены."
        return 0
    fi

    if [[ ! -f /usr/share/applications/org.neovim.nvim.desktop ]]; then
        log_warn "neovim не установлен — текстовые файлы откроются прежним приложением."
        return 0
    fi

    local mime

    for mime in "${text_types[@]}"; do
        if [[ "$dry_run" == true ]]; then
            log_info "[DRY-RUN] xdg-mime default org.neovim.nvim.desktop $mime"
        else
            xdg-mime default org.neovim.nvim.desktop "$mime" \
                || log_warn "Не удалось назначить neovim для $mime."
        fi
    done
}

# ============================================================
# Main
# ============================================================
main() {
    local dry_run=false

    screen_args_have_dry_run "$@" && dry_run=true

    log_info "Установка Nemo..."

    "$PKG_INSTALLER_DIR/dependencies_installer.sh" \
        --file "$DEPENDENCIES_FILE" \
        "$@"

    if [[ "$dry_run" == true ]]; then
        log_info "[dry-run] Пропуск адаптации, ассоциаций и действий Nemo."
        return 0
    fi

    adapt_ui "$dry_run"
    configure_archive_apps "$dry_run"
    configure_text_apps "$dry_run"
    deploy_actions "$dry_run"
}

# ============================================================
# Entry point
# ============================================================
[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"
