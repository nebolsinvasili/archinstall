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
# Main
# ============================================================
main() {
    local dry_run=false

    screen_args_have_dry_run "$@" && dry_run=true

    log_info "Install nemo..."

    "$PKG_INSTALLER_DIR/dependencies_installer.sh" \
        --file "$DEPENDENCIES_FILE" \
        "$@" \
        && adapt_ui "$dry_run" \
        && configure_archive_apps "$dry_run"
}

# ============================================================
# Entry point
# ============================================================
[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"
