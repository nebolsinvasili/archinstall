#!/usr/bin/env bash
#
# programs/terminal/foot/adapt.sh
#
# Адаптация foot под разрешение и плотность пикселей текущего экрана.
#
# Базовый foot.ini задаёт тему и раскладку, а размер шрифта, отступы и
# масштаб берутся из сгенерированного ~/.config/foot/adaptive.ini (подключён
# через include= в foot.ini). Файл должен существовать до запуска foot,
# поэтому setup.sh вызывает adapt.sh сразу после раскладки конфигурации.
#
# Использование:
#   adapt.sh             пересчитать adaptive.ini
#   adapt.sh --dry-run   показать результат, ничего не записывая
#   adapt.sh -h|--help   справка
#
# Скрипт лежит в ~/.config и вызывается в том числе из ui-adapt.sh при смене
# экранов, поэтому не требует lib/init.sh: lib/screen_profile.sh подключается
# относительно пути к репозиторию.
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
FOOT_DIR="$CONFIG_HOME/foot"
ADAPTIVE_FILE="$FOOT_DIR/adaptive.ini"
FOOT_CONFIG="$FOOT_DIR/foot.ini"
FONT_FAMILY="JetBrainsMono Nerd Font"

DRY_RUN=false

usage() {
    cat <<'EOF'
Адаптация foot под разрешение экрана.

  adapt.sh             пересчитать ~/.config/foot/adaptive.ini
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

render_adaptive() {
    local font_pt="$1" pad_px="$2"

    cat <<EOF
# Сгенерировано programs/terminal/foot/adapt.sh — не редактировать вручную.
# Профиль экрана: $SCREEN_PROFILE (${SCREEN_WIDTH}x${SCREEN_HEIGHT}, PPI $SCREEN_PPI).
# Пересчитать: adapt.sh или ui-adapt.sh --watch.
font=$FONT_FAMILY:size=$font_pt
pad=${pad_px}x${pad_px}
# Масштаб выхода учитывает композитор, повторно применять DPI не нужно.
dpi-aware=no
EOF
}

validate_config() {
    command -v foot >/dev/null 2>&1 || return 0
    [[ -f "$FOOT_CONFIG" ]] || return 0

    foot --check-config -c "$FOOT_CONFIG" >/dev/null 2>&1 \
        || screen_warn "foot не принял конфигурацию: foot --check-config -c $FOOT_CONFIG"
}

apply_adaptation() {
    local font_pt pad_px tmp

    if ! screen_profile_detect; then
        screen_warn "не удалось определить экран — adaptive.ini не обновлён."
        return 0
    fi

    font_pt="$(screen_font_pt)"
    pad_px="$(screen_pad_px)"

    tmp="$(mktemp)"
    render_adaptive "$font_pt" "$pad_px" >"$tmp"

    if [[ "$DRY_RUN" == true ]]; then
        screen_log "$ADAPTIVE_FILE:"
        cat "$tmp"
        rm -f "$tmp"
        return 0
    fi

    if screen_install_if_changed "$tmp" "$ADAPTIVE_FILE"; then
        screen_log "Обновлён $ADAPTIVE_FILE (профиль $SCREEN_PROFILE, шрифт $font_pt, отступы ${pad_px}px)"
    else
        screen_log "Адаптация foot не изменилась (профиль $SCREEN_PROFILE, шрифт $font_pt, отступы ${pad_px}px)"
    fi

    validate_config
}

main() {
    parse_args "$@"
    apply_adaptation
}

[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"
