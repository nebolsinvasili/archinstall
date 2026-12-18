#!/usr/bin/env bash
#
# programs/dev/podman/config.sh
#
# Настройка Podman: rootless-диапазоны subuid/subgid, пользовательский
# сокет API и проверка работы движка.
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

# Диапазоны subordinate UID/GID для rootless-контейнеров (см. podman(1)).
SUBUID_START=100000
SUBUID_COUNT=65536
SUBUID_RANGE="${SUBUID_START}-$((SUBUID_START + SUBUID_COUNT - 1))"

# ============================================================
# Helpers
# ============================================================
has_subid_entry() {
    local file="$1"
    local user="$2"

    [[ -f "$file" ]] && grep -q "^${user}:" "$file"
}

ensure_subid_range() {
    local file="$1"
    local user="$2"
    local flag

    if has_subid_entry "$file" "$user"; then
        log_debug "Диапазон уже настроен: $file"
        return 0
    fi

    case "$file" in
        /etc/subuid) flag="--add-subuids" ;;
        /etc/subgid) flag="--add-subgids" ;;
        *)
            log_error "Неизвестный файл subordinate ID: $file"
            return 1
            ;;
    esac

    log_info "Добавление диапазона subordinate ID в $file для $user..."
    sudo usermod "$flag" "$SUBUID_RANGE" "$user"
}

configure_subids() {
    local user="$USER"

    ensure_subid_range /etc/subuid "$user"
    ensure_subid_range /etc/subgid "$user"
}

enable_podman_socket() {
    if ! command_exists systemctl; then
        log_warn "systemctl не найден — сокет Podman не включён."
        return 0
    fi

    if ! systemctl --user show-environment >/dev/null 2>&1; then
        log_warn "Пользовательская сессия systemd недоступна — сокет Podman запустится при входе."
        return 0
    fi

    log_info "Enabling and starting Podman user socket..."
    systemctl --user enable --now podman.socket
}

verify_podman() {
    if ! command_exists podman; then
        log_warn "Команда podman не найдена — проверка пропущена."
        return 0
    fi

    log_info "Проверка Podman..."
    if podman info >/dev/null 2>&1; then
        log_ok "Podman работает в rootless-режиме."
    else
        log_warn "Podman пока не может запустить контейнер (возможно, требуется перелогин)."
    fi
}

# ============================================================
# Main
# ============================================================
main() {
    local dry_run=false
    local arg

    for arg in "$@"; do
        case "$arg" in
            -n|--dry-run) dry_run=true ;;
        esac
    done

    if [[ "$dry_run" == true ]]; then
        log_info "[dry-run] Пропуск настройки Podman."
        return 0
    fi

    log_info "Configuring Podman..."

    configure_subids
    enable_podman_socket
    verify_podman

    log_ok "Podman configuration completed successfully!"
}

# ============================================================
# Entry point
# ============================================================
[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"
