#!/usr/bin/env bash
#
# programs/browsers/helium/adapt.sh
#
# Адаптация интерфейса Helium под разрешение и плотность пикселей экрана.
#
# Пишет ~/.config/helium-browser-flags.conf с --force-device-scale-factor.
# Wrapper /opt/helium-browser-bin/helium-wrapper читает этот файл при каждом
# запуске, поэтому изменение подхватывается после перезапуска браузера.
#
# Использование:
#   adapt.sh             пересчитать флаги Helium
#   adapt.sh --dry-run   показать результат, ничего не записывая
#   adapt.sh -h|--help   справка
#

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# Поиск корня репозитория по маркеру "pkg-installer" и подключение расчёта
# профиля экрана.
ROOT_DIR="$SCRIPT_DIR"
while [[ ! -d "$ROOT_DIR/pkg-installer" && "$ROOT_DIR" != "/" ]]; do
    ROOT_DIR="$(dirname "$ROOT_DIR")"
done

[[ -f "$ROOT_DIR/lib/screen_profile.sh" ]] || {
    echo "Не найден корень проекта (маркер 'pkg-installer')." >&2
    exit 1
}

source "$ROOT_DIR/lib/screen_profile.sh"

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
FLAGS_FILE="$CONFIG_HOME/helium-browser-flags.conf"

DRY_RUN=false

usage() {
    cat <<'EOF'
Адаптация интерфейса Helium под разрешение экрана.

  adapt.sh             пересчитать helium-browser-flags.conf
  adapt.sh --dry-run   показать результат, ничего не записывая
  adapt.sh -h|--help   эта справка
EOF
}

parse_args() {
    local arg

    for arg in "$@"; do
        case "$arg" in
            --dry-run) DRY_RUN=true ;;
            -h|--help) usage; exit 0 ;;
            *) screen_fail "неизвестный аргумент: $arg"; usage >&2; exit 2 ;;
        esac
    done
}

render_flags() {
    local scale="$1"

    cat <<EOF
# Сгенерировано programs/browsers/helium/adapt.sh — не редактировать вручную.
# Профиль экрана: $SCREEN_PROFILE (${SCREEN_WIDTH}x${SCREEN_HEIGHT}, PPI $SCREEN_PPI).
# Пересчитать: adapt.sh или ui-adapt.sh --watch; перезапустить браузер.
--force-device-scale-factor=$scale
EOF
}

apply_adaptation() {
    local scale tmp

    if ! screen_profile_detect; then
        screen_warn "не удалось определить экран — флаги Helium не обновлены."
        return 0
    fi

    scale="$(screen_app_scale)"
    tmp="$(mktemp)"
    render_flags "$scale" >"$tmp"

    if [[ "$DRY_RUN" == true ]]; then
        screen_log "== $FLAGS_FILE =="
        cat "$tmp"
        rm -f "$tmp"
        return 0
    fi

    if screen_install_if_changed "$tmp" "$FLAGS_FILE"; then
        screen_log "Обновлён $FLAGS_FILE (профиль $SCREEN_PROFILE, масштаб $scale)"
    else
        screen_log "Адаптация Helium не изменилась (профиль $SCREEN_PROFILE, масштаб $scale)"
    fi
}

main() {
    parse_args "$@"
    apply_adaptation
}

[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"
