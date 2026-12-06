#!/usr/bin/env bash
#
# update.sh
#
# Обновление менеджеров пакетов перед установкой.
#

set -euo pipefail


################################################################################
# ensure_sudo_cache
#
# Однократно аутентифицирует sudo в интерактивном терминале.
#
# Нужно потому, что пакеты устанавливаются в фоновых подоболочках
# (parallel_install_groups) без TTY, а неудачный неинтерактивный вызов sudo
# (sudo -n / sudo без терминала) засчитывается pam_faillock как провал
# аутентификации. При deny=3 (значение по умолчанию на Arch) три такие
# проверки блокируют пользователя на unlock_time секунд, и после этого
# отвергается даже правильный пароль.
#
################################################################################

ensure_sudo_cache() {
    # root не нуждается в sudo
    if [ "$(id -u)" -eq 0 ]; then
        return 0
    fi

    if ! command -v sudo >/dev/null 2>&1; then
        return 1
    fi

    if [ ! -t 0 ]; then
        return 1
    fi

    if ! sudo -v; then
        return 1
    fi

    SUDO_CACHED=1
}


################################################################################
# update_manager
#
# Обновляет один менеджер пакетов.
#
# Parameters:
#   $1 - имя менеджера
#
################################################################################

update_manager() {
    local manager="$1"

    # Проверяем, установлена ли команда в системе (кроме pacman, он есть всегда)
    if [[ "$manager" != "pacman" ]] && ! command -v "$manager" &> /dev/null; then
        log_debug "Manager $manager is not installed. Skipping."
        return 0
    fi

    case "$manager" in
         pacman)
             log_info "Updating pacman database..."
             if [ "$(id -u)" -eq 0 ]; then
                 pacman -Sy || log_warn "pacman -Sy failed"
             elif [[ "${SUDO_CACHED:-0}" == 1 ]]; then
                 sudo -n pacman -Sy || log_warn "pacman -Sy failed"
             else
                 log_warn "Skipping pacman -Sy (sudo is not authenticated)"
             fi
             ;;
          yay)
             log_info "Updating yay database..."
             if ! command -v yay >/dev/null 2>&1; then
                 log_warn "yay not installed, skipping update"
             elif [ "$(id -u)" -ne 0 ] && [[ "${SUDO_CACHED:-0}" != 1 ]]; then
                 log_warn "Skipping yay -Sy (sudo is not authenticated)"
             else
                 yay -Sy 2>&1 | tail -2 || log_warn "yay -Sy failed"
             fi
             ;;
          flatpak)
             log_info "Updating flatpak database..."
             flatpak update --appstream
             ;;
          cargo)
             log_info "Updating cargo registry..."
             cargo install-update -a
             ;;
          npm)
             log_info "Updating npm..."
             npm update -g
             ;;
          *)
             log_debug "No update handler for manager: $manager"
             ;;
     esac
}


################################################################################
# update_managers
#
# Обновляет все зарегистрированные менеджеры один раз.
#
################################################################################

update_managers()
{
    local manager


    log_info "Updating package managers..."


    # При dry-run sudo не запрашиваем и базы не трогаем.
    if [[ "$DRY_RUN" == true ]]; then
        log_debug "Dry-run: sudo is not requested"
    elif ! ensure_sudo_cache; then
        log_warn "sudo is not authenticated: installation may be skipped"
    fi


    for manager in "${!MANAGERS[@]}"; do

        update_manager "$manager"

    done


    log_info "Package managers updated."

}
