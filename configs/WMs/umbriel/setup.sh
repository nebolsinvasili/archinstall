#!/usr/bin/env bash
#
# WMs/umbriel/setup.sh
#
# Установка Wayland-композитора Umbriel и его конфигурации.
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
# Раскладка конфигурации в ~/.config
# ============================================================
deploy_config() {

    [[ -d "$SCRIPT_DIR/config" ]] || return 0

    local target_config="$HOME/.config/umbriel/config.toml"

    # stow не перезаписывает реальные файлы — уводим существующий в бэкап.
    if [[ -e "$target_config" && ! -L "$target_config" ]]; then
        log_warn "Существующий $target_config сохранён как config.toml.bak"
        mv -f "$target_config" "$target_config.bak"
    fi

    stow -R -v -d "$SCRIPT_DIR" -t "$HOME/.config" config

    if command_exists umbriel; then
        umbriel config validate || log_warn "Проверка конфигурации umbriel не прошла."
    fi
}

# ============================================================
# Звук: PipeWire / WirePlumber
# ============================================================
# PipeWire и WirePlumber, запущенные до установки pipewire-audio, не видят
# ALSA/BlueZ-плагины из /usr/lib/spa-0.2 — перезапуск подхватывает их без
# перелогина. Конфиг WirePlumber лежит в config/wireplumber и уже разложен
# через stow, поэтому перезапускаем после deploy_config.
#
# Без аргументов — установка: включаем автозапуск сокетов и перезапускаем
# сервисы. С аргументом "no-enable" — только перезапуск (для dry-run, чтобы
# не менять систему).
restart_audio() {

    if ! command_exists systemctl; then
        log_warn "systemctl не найден — звук запустится при следующем входе."
        return 0
    fi

    # Без пользовательской сессии systemd (TTY, ssh, chroot) юнитами управлять нельзя.
    if ! systemctl --user show-environment >/dev/null 2>&1; then
        log_warn "Пользовательская сессия systemd недоступна — звук запустится при входе."
        return 0
    fi

    if ! systemctl --user cat pipewire.service >/dev/null 2>&1; then
        log_warn "Юниты PipeWire не найдены — звук не настроен."
        return 0
    fi

    local sockets=(pipewire.socket) unit

    for unit in pipewire-pulse.socket; do
        systemctl --user cat "$unit" >/dev/null 2>&1 && sockets+=("$unit")
    done

    systemctl --user daemon-reload \
        || log_warn "systemctl --user daemon-reload завершился с ошибкой."

    # daemon-reload пересоздаёт pipewire.socket, поэтому включаем и запускаем уже после него.
    # Сокеты нужны после перелогина: они поднимают pipewire и pipewire-pulse.
    if [[ "${1:-}" == "no-enable" ]]; then
        systemctl --user start "${sockets[@]}" >/dev/null 2>&1 \
            || log_warn "Не удалось запустить звуковые сокеты."
    elif systemctl --user enable --now "${sockets[@]}"; then
        log_info "Автозапуск звука включён: ${sockets[*]}"
    else
        log_warn "Не удалось включить автозапуск звуковых сокетов."
    fi

    # PipeWire подхватывает SPA-плагины из /usr/lib/spa-0.2, WirePlumber —
    # ALSA-устройства и уровни из config/wireplumber.
    if systemctl --user restart pipewire.service wireplumber.service; then
        log_info "PipeWire/WirePlumber перезапущены."
    else
        log_warn "Не удалось перезапустить PipeWire/WirePlumber — проверьте: systemctl --user status wireplumber"
    fi
}

# ============================================================
# Адаптация интерфейса под разрешение экранов
# ============================================================
# noctalia-adapt.sh генерирует ~/.config/noctalia/zz-adaptive.toml (масштаб
# интерфейса, размер и семейство шрифта, поправки бара по мониторам), а
# ui-adapt.sh — ~/.config/umbriel/generated/tuning.toml (размеры плавающих
# панелей Noctalia). При входе в сессию и при подключении экранов ui-adapt.sh
# запускает Umbriel через general.autostart и вызывает адаптеры повторно.
#
# Если Umbriel не запущен (установка из TTY), поправки не пишутся — базовые
# значения из конфигурации остаются рабочими, а адаптация выполнится при входе.
adapt_ui() {

    local dry_run="$1"
    local noctalia_script="$SCRIPT_DIR/noctalia-adapt.sh"
    local script="$SCRIPT_DIR/config/umbriel/scripts/ui-adapt.sh"

    if [[ -x "$noctalia_script" ]]; then
        if [[ "$dry_run" == true ]]; then
            "$noctalia_script" --dry-run || log_warn "Не удалось определить разрешение экранов."
        else
            "$noctalia_script" || log_warn "Не удалось определить разрешение экранов."
        fi
    else
        log_warn "Не найден $noctalia_script — адаптация Noctalia пропущена."
    fi

    if [[ ! -x "$script" ]]; then
        log_warn "Не найден $script — адаптация интерфейса пропущена."
        return 0
    fi

    if [[ "$dry_run" == true ]]; then
        "$script" --dry-run || log_warn "Не удалось определить разрешение экранов."
    else
        "$script" || log_warn "Не удалось определить разрешение экранов."
    fi
}

# ============================================================
# Приложения по умолчанию: изображения и видео
# ============================================================
# imv и mpv назначаются обработчиками для своих MIME-типов, если их
# desktop-файлы установлены. Существующие ассоциации в mimeapps.list
# сохраняются — xdg-mime меняет только перечисленные типы.
configure_default_apps() {

    local dry_run="$1"
    local imv_types=(
        image/png image/jpeg image/gif image/webp image/bmp image/tiff
        image/svg+xml image/heif image/jxl image/qoi
    )
    local mpv_types=(
        video/mp4 video/x-matroska video/webm video/x-msvideo video/mpeg
        video/quicktime video/x-flv video/ogg video/3gpp
    )

    if ! command_exists xdg-mime; then
        log_warn "xdg-mime не найден — приложения по умолчанию не назначены."
        return 0
    fi

    local app mime

    if [[ -f /usr/share/applications/imv.desktop ]]; then
        for mime in "${imv_types[@]}"; do
            if [[ "$dry_run" == true ]]; then
                log_info "[DRY-RUN] xdg-mime default imv.desktop $mime"
            else
                xdg-mime default imv.desktop "$mime" \
                    || log_warn "Не удалось назначить imv для $mime."
            fi
        done
    else
        log_warn "imv не установлен — изображения откроются прежним приложением."
    fi

    if [[ -f /usr/share/applications/mpv.desktop ]]; then
        for mime in "${mpv_types[@]}"; do
            if [[ "$dry_run" == true ]]; then
                log_info "[DRY-RUN] xdg-mime default mpv.desktop $mime"
            else
                xdg-mime default mpv.desktop "$mime" \
                    || log_warn "Не удалось назначить mpv для $mime."
            fi
        done
    else
        log_warn "mpv не установлен — видео откроются прежним приложением."
    fi
}

# ============================================================
# Вход в систему: greetd + noctalia-greeter
# ============================================================
# setup-greeter.sh ставит конфиг greetd, инициализирует состояние
# noctalia-greeter и включает greetd вместо LightDM. Требует root; при запуске
# без sudo только подсказывает команду, чтобы не запрашивать пароль из
# неинтерактивного контекста.
configure_greeter() {

    local dry_run="$1"
    local script="$SCRIPT_DIR/setup-greeter.sh"

    if [[ ! -x "$script" ]]; then
        log_warn "Не найден $script — настройка greetd пропущена."
        return 0
    fi

    if [[ "$dry_run" == true ]]; then
        log_info "[DRY-RUN] sudo $script"
        return 0
    fi

    if [[ "$(id -u)" -ne 0 ]]; then
        log_warn "Для настройки greetd нужны права root: sudo $script"
        return 0
    fi

    "$script"
}

# ============================================================
# Main
# ============================================================
main() {

    local dry_run=false arg

    for arg in "$@"; do
        case "$arg" in
            -n|--dry-run) dry_run=true ;;
        esac
    done

    log_info "Install umbriel..."

    "$PKG_INSTALLER_DIR/dependencies_installer.sh" \
        --file "$DEPENDENCIES_FILE" \
        "$@" \
        && deploy_config \
        && adapt_ui "$dry_run" \
        && configure_default_apps "$dry_run" \
        && configure_greeter "$dry_run" \
        || return $?

    if [[ "$dry_run" == true ]]; then
        log_info "Режим --dry-run: автозапуск PipeWire не включается."
        restart_audio no-enable
        return 0
    fi

    restart_audio
}

# ============================================================
# Entry point
# ============================================================
[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"
