#!/usr/bin/env bash
#
# managers/yay.sh
#

################################################################################
# Проверка существования пакета
################################################################################

pkg_exists_yay() {

    local package="$1"

    yay -Si "$package" &>/dev/null
}

################################################################################
# Установка пакетов
################################################################################

install_yay() {

    (($# == 0)) && return 0

    if ! command -v yay >/dev/null 2>&1; then
        log_warn "yay not installed, skipping: $*"
        return 1
    fi

    # yay вызывает sudo/pacman внутри себя; в фоновой подоболочке без TTY
    # неудачный вызов sudo засчитывается pam_faillock как провал аутентификации.
    if [ "$(id -u)" -ne 0 ] && [[ "${SUDO_CACHED:-0}" != 1 ]]; then
        log_warn "Installing $* requires authenticated sudo (skipping)"
        return 1
    fi

    yay -S --needed --noconfirm "$@"
}