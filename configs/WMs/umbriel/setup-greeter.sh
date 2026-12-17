#!/usr/bin/env bash
#
# configs/WMs/umbriel/setup-greeter.sh
#
# Замена XFCE/LightDM на greetd + noctalia-greeter (Wayland-вход) и
# очистка пользовательских следов XFCE.
#
# Скрипт идемпотентен: повторный запуск ничего не ломает.
#
# ВАЖНО: LightDM не останавливается через --now, чтобы не оборвать текущую
# графическую сессию. Автозапуск LightDM отключается, greetd включается;
# переключение произойдёт после перезагрузки.
#
# Использование:
#   sudo configs/WMs/umbriel/setup-greeter.sh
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

# Скрипт запускается через sudo: пользовательские конфиги XFCE нужно чистить
# в домашнем каталоге реального пользователя, а не root.
REAL_USER="${SUDO_USER:-$USER}"
REAL_HOME="$(getent passwd "$REAL_USER" | cut -d: -f6)"
[[ -n "$REAL_HOME" ]] || REAL_HOME="$HOME"

GREETER_CONFIG_TEMPLATE="$SCRIPT_DIR/greeter-config.toml"
GREETER_CONFIG_TARGET="/etc/greetd/config.toml"
GREETER_STATE_CONFIG="/var/lib/noctalia-greeter/greeter.toml"
GREETER_CURSOR_THEME="macOS"
GREETER_CURSOR_SIZE=24
GREETER_CURSOR_PATH="/usr/share/icons"

# Пакеты XFCE/LightDM и связанные приложения. libxfce* удаляются вместе с
# зависимостями; polkit-gnome/upower/accountsservice защищены как явные.
XFCE_PACKAGE_PATTERN='^(exo|garcon|libxfce|mousepad|parole|ristretto|thunar|tumbler|xfce|xfconf|xfdesktop|xfwm|lightdm|xfburn)'
PROTECTED_PACKAGES=(polkit-gnome upower accountsservice)

# Пользовательские конфиги и кэш XFCE.
USER_XFCE_PATHS=(
    "$REAL_HOME/.config/xfce4"
    "$REAL_HOME/.config/Thunar"
    "$REAL_HOME/.config/Mousepad"
    "$REAL_HOME/.config/ristretto"
    "$REAL_HOME/.local/share/ristretto"
    "$REAL_HOME/.cache/sessions"
)

require_root() {
    if [[ "$(id -u)" -ne 0 ]]; then
        log_error "Нужны права root: sudo $0"
        exit 1
    fi
}

# Защищает нужные системе пакеты от удаления вместе с зависимостями XFCE.
protect_packages() {
    local package

    for package in "${PROTECTED_PACKAGES[@]}"; do
        if pacman -Q "$package" >/dev/null 2>&1; then
            pacman -D --asexplicit "$package" >/dev/null \
                || log_warn "Не удалось пометить $package как явно установленный."
        fi
    done
}

remove_xfce_packages() {
    local packages=()

    mapfile -t packages < <(pacman -Qq | grep -E "$XFCE_PACKAGE_PATTERN" || true)

    if (( ${#packages[@]} == 0 )); then
        log_info "Пакеты XFCE/LightDM не установлены — удаление не требуется."
        return 0
    fi

    log_info "Удаление пакетов XFCE/LightDM: ${#packages[@]} шт."
    protect_packages
    pacman -Rns --noconfirm "${packages[@]}"
    log_info "Пакеты XFCE/LightDM удалены."
}

# Убирает ассоциации удалённых XFCE-приложений из mimeapps.list.
clean_mimeapps() {
    local mimeapps="$REAL_HOME/.config/mimeapps.list"

    [[ -f "$mimeapps" ]] || return 0

    if ! grep -qE 'xfce4-web-browser\.desktop|org\.xfce\.mousepad\.desktop' "$mimeapps"; then
        return 0
    fi

    if ! command_exists python3; then
        log_warn "python3 не найден — очистите $mimeapps от XFCE вручную."
        return 0
    fi

    python3 - "$mimeapps" <<'PY'
import sys
from pathlib import Path

path = Path(sys.argv[1])
lines = path.read_text(encoding="utf-8").splitlines()
removed = ("xfce4-web-browser.desktop", "org.xfce.mousepad.desktop")
result = []

for line in lines:
    if "=" not in line or line.startswith("["):
        result.append(line)
        continue
    key, value = line.split("=", 1)
    items = [item for item in value.split(";") if item]
    filtered = [item for item in items if item not in removed]
    if filtered == items:
        result.append(line)
        continue
    if not filtered and key == "text/plain":
        # text/plain после удаления mousepad открываем в Neovim.
        filtered = ["org.neovim.nvim.desktop"]
    result.append(f"{key}={';'.join(filtered)}{';' if filtered else ''}")

path.write_text("\n".join(result) + "\n", encoding="utf-8")
PY

    log_info "Ассоциации XFCE удалены из $mimeapps."
}

remove_user_xfce_configs() {
    local path

    for path in "${USER_XFCE_PATHS[@]}"; do
        if [[ -e "$path" ]]; then
            rm -rf -- "$path"
            log_info "Удалён пользовательский каталог XFCE: $path"
        fi
    done
}

install_greeter_config() {
    [[ -f "$GREETER_CONFIG_TEMPLATE" ]] || {
        log_error "Не найден шаблон конфигурации: $GREETER_CONFIG_TEMPLATE"
        exit 1
    }

    install -d -m 0755 "$(dirname "$GREETER_CONFIG_TARGET")"

    if [[ -f "$GREETER_CONFIG_TARGET" ]] \
        && cmp -s "$GREETER_CONFIG_TEMPLATE" "$GREETER_CONFIG_TARGET"; then
        log_info "Конфигурация greetd уже актуальна."
    else
        if [[ -f "$GREETER_CONFIG_TARGET" ]]; then
            cp -a "$GREETER_CONFIG_TARGET" "$GREETER_CONFIG_TARGET.bak"
            log_info "Существующий $GREETER_CONFIG_TARGET сохранён как .bak."
        fi
        install -m 0644 "$GREETER_CONFIG_TEMPLATE" "$GREETER_CONFIG_TARGET"
        log_info "Установлена конфигурация greetd: $GREETER_CONFIG_TARGET"
    fi
}

initialize_greeter_state() {
    if command_exists systemd-tmpfiles; then
        systemd-tmpfiles --create noctalia-greeter.conf \
            || log_warn "systemd-tmpfiles не создал /var/lib/noctalia-greeter."
    fi

    if command_exists noctalia-greeter-apply-appearance; then
        noctalia-greeter-apply-appearance --setup-system \
            || log_warn "Не удалось инициализировать состояние noctalia-greeter."
        log_info "Состояние noctalia-greeter инициализировано."
    else
        log_warn "Команда noctalia-greeter-apply-appearance не найдена — установите noctalia-greeter."
    fi
}

# Задаёт тему курсора macOS на экране входа. greeter.toml принадлежит
# пользователю greeter, поэтому файл перезаписывается с сохранением владельца.
configure_greeter_cursor() {
    local state_dir owner group tmp

    state_dir="$(dirname "$GREETER_STATE_CONFIG")"
    if [[ ! -d "$state_dir" ]]; then
        log_warn "Каталог $state_dir не найден — настройка курсора greeter пропущена."
        return 0
    fi

    if ! command_exists python3; then
        log_warn "python3 не найден — настройте [cursor] в $GREETER_STATE_CONFIG вручную."
        return 0
    fi

    tmp="$(mktemp)"

    if [[ -f "$GREETER_STATE_CONFIG" ]]; then
        cp -- "$GREETER_STATE_CONFIG" "$tmp"
    else
        : >"$tmp"
    fi

    python3 - "$tmp" "$GREETER_CURSOR_THEME" "$GREETER_CURSOR_SIZE" "$GREETER_CURSOR_PATH" <<'PY'
import re
import sys
from pathlib import Path

path = Path(sys.argv[1])
theme, size, cursor_path = sys.argv[2], int(sys.argv[3]), sys.argv[4]

lines = path.read_text(encoding="utf-8").splitlines() if path.exists() else []

# Удаляем прежнюю секцию [cursor], если она есть.
result = []
skip = False
for line in lines:
    if re.match(r"^\s*\[", line):
        skip = bool(re.match(r"^\s*\[cursor\]\s*$", line))
        if skip:
            continue
    if not skip:
        result.append(line)

while result and result[-1] == "":
    result.pop()

if result:
    result.append("")

result += [
    "[cursor]",
    f'theme = "{theme}"',
    f"size = {size}",
    f'path = "{cursor_path}"',
]

path.write_text("\n".join(result) + "\n", encoding="utf-8")
PY

    owner="$(stat -c '%U' "$GREETER_STATE_CONFIG" 2>/dev/null || echo greeter)"
    group="$(stat -c '%G' "$GREETER_STATE_CONFIG" 2>/dev/null || echo greeter)"

    if [[ -f "$GREETER_STATE_CONFIG" ]] && cmp -s "$tmp" "$GREETER_STATE_CONFIG"; then
        rm -f "$tmp"
        log_info "Курсор greeter уже настроен ($GREETER_CURSOR_THEME)."
        return 0
    fi

    install -m 0640 -o "$owner" -g "$group" "$tmp" "$GREETER_STATE_CONFIG"
    rm -f "$tmp"
    log_info "Курсор greeter настроен: $GREETER_CURSOR_THEME ${GREETER_CURSOR_SIZE}px."
}

switch_display_manager() {
    if ! command_exists systemctl; then
        log_warn "systemctl не найден — переключите сервисы вручную."
        return 0
    fi

    if systemctl list-unit-files lightdm.service >/dev/null 2>&1 \
        && systemctl is-enabled lightdm.service >/dev/null 2>&1; then
        systemctl disable lightdm.service
        log_info "Автозапуск LightDM отключён (текущая сессия не прерывается)."
    fi

    if systemctl list-unit-files greetd.service >/dev/null 2>&1; then
        systemctl enable greetd.service
        log_info "Автозапуск greetd включён — вход через noctalia-greeter после перезагрузки."
    else
        log_warn "Юнит greetd.service не найден — установите пакет greetd."
    fi
}

main() {
    require_root

    log_info "Настройка входа: greetd + noctalia-greeter, удаление XFCE/LightDM..."

    remove_xfce_packages
    remove_user_xfce_configs
    clean_mimeapps
    install_greeter_config
    initialize_greeter_state
    configure_greeter_cursor
    switch_display_manager

    log_info "Готово. Перезагрузите систему, чтобы войти через noctalia-greeter."
}

[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"
