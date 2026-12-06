#!/usr/bin/env bash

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

# Флаги: -n/--dry-run отключает реальные изменения (в т.ч. раскладку dotfiles)
DRY_RUN=${DRY_RUN:-0}
# --restart-terminal перезапускает сервер GNOME Terminal, чтобы новые окна
# сразу открывались в zsh (по умолчанию только подсказка)
RESTART_TERMINAL=${RESTART_TERMINAL:-0}

# ============================================================
# Usage
# ============================================================
usage() {

    cat <<EOF
${C_CYAN}Установка zsh${C_RESET}

${C_CYAN}Использование:${C_RESET}
  $0 [-h] [--restart-terminal] [пользователь...]

${C_CYAN}Аргументы:${C_RESET}
  пользователь   учётная запись (можно указать несколько через пробел или запятую)

${C_CYAN}Примеры:${C_RESET}
  $0                      zsh для всех пользователей (dotfiles не раскладываются)
  $0 tester               zsh и dotfiles только для tester
  $0 tester,svc           zsh и dotfiles для tester и svc
  $0 -n tester            dry-run: ничего не меняется, включая stow
  $0 --restart-terminal tester
                          после успешной установки перезапустить сервер
                          GNOME Terminal (иначе только подсказка)
EOF
}

# ============================================================
# zsh
# ============================================================
ensure_zsh_installed() {

    if command -v zsh >/dev/null 2>&1; then
        log_ok "zsh уже установлен."
        return 0
    fi

    log_info "Устанавливаем zsh..."

    if [[ $EUID -eq 0 ]]; then
        pacman -S --noconfirm zsh
    else
        sudo pacman -S --noconfirm zsh
    fi
}

# Без записи в /etc/shells chsh откажется назначать zsh
ensure_zsh_in_shells() {

    if grep -qxF /bin/zsh /etc/shells; then
        return 0
    fi

    log_info "Добавляем /bin/zsh в /etc/shells..."

    if [[ $EUID -eq 0 ]]; then
        echo /bin/zsh >> /etc/shells
    else
        echo /bin/zsh | sudo tee -a /etc/shells >/dev/null
    fi
}

# Пользователи для обработки: переданный список или, если он пуст,
# Если список пользователей не передан - берём root и все учётные записи
# с UID 1000-65534, иначе используем только переданный список
list_shell_users() {

    local -a requested=("$@")

    if [[ ${#requested[@]} -eq 0 ]]; then
        getent passwd |
            awk -F: '($1 == "root" || ($3 >= 1000 && $3 < 65534)) { print $1 }'
        return 0
    fi

    local user name resolved=()
    local -a names=()

    # список мог прийти как "tester,svc"
    for user in "${requested[@]}"; do
        names+=("${user//,/ }")
    done

    for name in ${names[@]}; do
        user="$(getent passwd "$name" | cut -d: -f1)"

        if [[ -z "$user" ]]; then
            log_error "Пользователь не найден: $name."
            return 1
        fi

        resolved+=("$user")
    done

    printf '%s\n' "${resolved[@]}"
}

apply_shell() {

    local user="$1"
    local shell="$2"

    if [[ $EUID -eq 0 ]]; then
        usermod -s "$shell" "$user"
    else
        sudo usermod -s "$shell" "$user"
    fi
}

# Раскладка dotfiles из config/ в домашний каталог пользователя через GNU stow.
# Цель - $HOME (в дереве есть .zshrc и .zprofile), а не ~/.config.
deploy_dotfiles() {

    local user="$1"
    local tree="$SCRIPT_DIR/config"
    local home file

    if [[ ! -d "$tree" ]]; then
        log_info "Каталог config отсутствует - раскладка dotfiles пропущена."
        return 0
    fi

    if ! command -v stow >/dev/null 2>&1; then
        log_error "Не найден stow - раскладка dotfiles невозможна."
        return 1
    fi

    home="$(getent passwd "$user" | cut -d: -f6)"
    if [[ -z "$home" || ! -d "$home" ]]; then
        log_error "Не найден домашний каталог пользователя $user."
        return 1
    fi

    if [[ $DRY_RUN -eq 1 ]]; then
        log_info "[dry-run] stow -R -v -t $home config"
        return 0
    fi

    # Не затираем чужие файлы: stow умеет только свои симлинки
    for file in "$home/.zshrc" "$home/.zprofile" "$home/.config/zsh"; do
        if [[ -e "$file" && ! -L "$file" ]]; then
            log_error "$file уже существует и не управляется stow."
            log_error "Сделай бэкап и повтори запуск (или разложи вручную: stow --adopt)."
            return 1
        fi
    done

    log_info "Раскладываем конфигурацию zsh для $user через stow..."

    if [[ $EUID -eq 0 ]]; then
        ( cd "$SCRIPT_DIR" && runuser -u "$user" -- stow -R -v -t "$home" config ) || return 1
    elif [[ "$user" == "$(id -un)" ]]; then
        ( cd "$SCRIPT_DIR" && stow -R -v -t "$home" config ) || return 1
    else
        log_error "Нужны права root, чтобы разложить конфигурацию для $user."
        return 1
    fi

    log_ok "Конфигурация zsh разложена: $home."
}

# zsh оболочкой по умолчанию: для переданных пользователей или для всех
set_shell_for_users() {

    local shell="/bin/zsh"
    local user current found
    local changed=0
    local failed=0
    local deploy_failed=0
    local explicit=0
    local -a users=()

    if ! found="$(list_shell_users "$@")"; then
        return 1
    fi

    (($#)) && explicit=1

    mapfile -t users < <(printf '%s\n' "$found" | grep -v '^$' | sort -u)

    if [[ ${#users[@]} -eq 0 ]]; then
        log_error "Не найдено пользователей для обработки."
        return 1
    fi

    for user in "${users[@]}"; do
        current="$(getent passwd "$user" | cut -d: -f7)"

        if [[ "$current" == "$shell" ]]; then
            log_info "Оболочка пользователя $user уже $shell."
        elif apply_shell "$user" "$shell"; then
            log_ok "Оболочка пользователя $user: $shell"
            changed=1
        else
            log_error "Не удалось сменить оболочку пользователя $user."
            failed=$(( failed + 1 ))
        fi

        # dotfiles раскладываем только явно перечисленным пользователям
        if [[ $explicit -eq 1 ]]; then
            deploy_dotfiles "$user" || deploy_failed=$(( deploy_failed + 1 ))
        fi
    done

    if [[ $explicit -eq 0 ]]; then
        log_info "Dotfiles не раскладывались: укажи пользователей явно (например: $0 ИМЯ)."
    fi

    if [[ $failed -gt 0 ]]; then
        log_error "Оболочка не изменена у $failed пользователей."
    elif [[ $changed -eq 0 ]]; then
        log_info "Смена оболочки не требуется."
    fi

    if [[ $deploy_failed -gt 0 ]]; then
        log_error "Конфигурация zsh не разложена для $deploy_failed пользователей."
        return 1
    fi
}

# ============================================================
# Среда сессии
# ============================================================
# Уже запущенная графическая сессия хранит SHELL=/bin/bash: терминалы
# наследуют его и открываются в bash до перезахода в сессию. Обновляем
# окружение systemd (--user) и D-Bus, чтобы этого не требовалось.
# Проверяем, запущен ли процесс внутри окна GNOME Terminal: перезапускать
# сервер из него нельзя, иначе окно закроется вместе с установкой.
under_terminal_server() {

    local pid=$$ parent comm

    while [[ $pid -gt 1 ]]; do
        parent="$(ps -o ppid= -p "$pid" 2>/dev/null | tr -d ' ')"
        [[ -z "$parent" ]] && return 1

        comm="$(ps -o comm= -p "$parent" 2>/dev/null)"
        [[ "$comm" == gnome-terminal-* ]] && return 0

        pid="$parent"
    done

    return 1
}

update_session_environment() {

    if [[ $DRY_RUN -eq 1 ]]; then
        log_info "[dry-run] systemctl --user set-environment SHELL=/bin/zsh"
        log_info "[dry-run] dbus-update-activation-environment --systemd SHELL=/bin/zsh"
        return 0
    fi

    if [[ $EUID -eq 0 ]]; then
        log_info "Скрипт запущен от root - среда графической сессии не обновляется."
        return 0
    fi

    if [[ -z "${XDG_RUNTIME_DIR:-}" || ! -S "${XDG_RUNTIME_DIR}/bus" ]]; then
        log_info "Графическая сессия не обнаружена - среда сессии не обновляется."
        return 0
    fi

    if command -v systemctl >/dev/null 2>&1; then
        if systemctl --user set-environment SHELL=/bin/zsh >/dev/null 2>&1; then
            log_ok "systemd (--user): SHELL=/bin/zsh."
        else
            log_error "Не удалось обновить SHELL в systemd (--user)."
        fi
    fi

    if command -v dbus-update-activation-environment >/dev/null 2>&1; then
        if dbus-update-activation-environment --systemd SHELL=/bin/zsh; then
            log_ok "D-Bus: SHELL=/bin/zsh."
        else
            log_error "Не удалось обновить SHELL в D-Bus."
        fi
    fi

    if pgrep -f '^/usr/lib/gnome-terminal-server' >/dev/null 2>&1; then
        if [[ $RESTART_TERMINAL -eq 1 ]]; then
            if under_terminal_server; then
                log_info "Скрипт запущен внутри GNOME Terminal - сервер не перезапускаю."
                log_info "Закрой все окна терминала и открой новое: оно откроется в zsh."
            elif pkill -f '^/usr/lib/gnome-terminal-server' >/dev/null 2>&1; then
                log_ok "Сервер GNOME Terminal перезапущен: новые окна откроются в zsh."
            else
                log_error "Не удалось перезапустить сервер GNOME Terminal."
            fi
        else
            log_info "Закрой все окна GNOME Terminal (или запусти с --restart-terminal) - новые окна откроются в zsh."
        fi
    fi

    return 0
}

# ============================================================
# Main
# ============================================================
main() {

    local -a users=()

    while (($#)); do
        case "$1" in

            -h|--help)

                usage
                return 0
                ;;

            -n|--dry-run)

                DRY_RUN=1
                shift
                ;;

            --restart-terminal)

                RESTART_TERMINAL=1
                shift
                ;;

            -*)
                # прочие флаги установщика пакетов (например -v) не касаются zsh
                shift
                ;;

            *)

                users+=("$1")
                shift
                ;;

        esac
    done

    if [[ $DRY_RUN -eq 1 ]]; then
        log_info "Режим dry-run: изменения (включая stow) выполняться не будут."
    fi

    log_info "Changing shell..."

    ensure_zsh_installed
    ensure_zsh_in_shells

    if ! set_shell_for_users "${users[@]}"; then
        log_error "Установка завершена с ошибками."
        return 1
    fi

    log_ok "Установка успешно завершена."

    # без перезагрузки: обновляем окружение сессии, чтобы новые окна
    # терминала открывались в zsh (иначе наследуется старый SHELL=/bin/bash)
    update_session_environment
}

# ============================================================
# Entry point
# ============================================================
[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"
