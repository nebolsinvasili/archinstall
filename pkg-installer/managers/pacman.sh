#!/usr/bin/env bash
#
# managers/pacman.sh
#

################################################################################
# Проверка существования пакета
################################################################################

pkg_exists_pacman() {

    local package="$1"

    pacman -Si "$package" &>/dev/null
}

################################################################################
# Установка пакетов
################################################################################

install_pacman() {

    (($# == 0)) && return 0

    local -a cmd

    if [ "$(id -u)" -eq 0 ]; then
        cmd=(pacman)
    elif [[ "${SUDO_CACHED:-0}" == 1 ]]; then
        # Установщик запускается в фоновой подоболочке без TTY, поэтому sudo
        # работает только на уже аутентифицированном кэше (см. update_manager).
        cmd=(sudo -n pacman)
    else
        log_warn "Installing $* requires root (sudo is not authenticated, skipping)"
        return 1
    fi

    "${cmd[@]}" -S --needed --noconfirm "$@"
}
