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
    local -a missing=()
    local package

    # Уже установленные пакеты не передаём в pacman: -S обновил бы их
    # в обход остальной системы (partial upgrade) и мог сломать зависимости.
    for package in "$@"; do
        if ! pacman -Q "$package" &>/dev/null; then
            missing+=("$package")
        fi
    done

    ((${#missing[@]} == 0)) && return 0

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

    "${cmd[@]}" -S --needed --noconfirm "${missing[@]}"
}
