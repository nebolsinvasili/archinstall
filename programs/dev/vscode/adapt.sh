#!/usr/bin/env bash
#
# programs/dev/vscode/adapt.sh
#
# Адаптация интерфейса VS Code под разрешение и плотность пикселей экрана.
#
# Задаёт window.zoomLevel в ~/.config/Code/User/settings.json. Один шаг
# zoomLevel равен масштабу 1.2, поэтому значение дробное (например, -0.6).
# Остальные настройки пользователя сохраняются.
#
# Использование:
#   adapt.sh             пересчитать window.zoomLevel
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
VSCODE_SETTINGS="$CONFIG_HOME/Code/User/settings.json"

DRY_RUN=false

usage() {
    cat <<'EOF'
Адаптация интерфейса VS Code под разрешение экрана.

  adapt.sh             пересчитать window.zoomLevel в settings.json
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

apply_adaptation() {
    local zoom tmp target

    command -v jq >/dev/null 2>&1 || { screen_fail "нужен jq"; return 1; }

    if ! screen_profile_detect; then
        screen_warn "не удалось определить экран — настройки VS Code не обновлены."
        return 0
    fi

    zoom="$(screen_vscode_zoom)"
    tmp="$(mktemp)"

    # settings.json развёрнут через stow и является симлинком на файл в
    # репозитории. Пишем в цель ссылки, чтобы не заменить сам симлинк.
    target="$VSCODE_SETTINGS"
    if [[ -L "$target" ]]; then
        target="$(readlink -f "$target")"
    fi

    if [[ -f "$target" ]] && [[ -s "$target" ]]; then
        jq --argjson zoom "$zoom" '. + {window: ((.window // {}) + {zoomLevel: $zoom})}' \
            "$target" >"$tmp" \
            || { screen_fail "не удалось разобрать $target"; rm -f "$tmp"; return 1; }
    else
        jq -n --argjson zoom "$zoom" '{window: {zoomLevel: $zoom}}' >"$tmp"
    fi

    if [[ "$DRY_RUN" == true ]]; then
        screen_log "== $VSCODE_SETTINGS =="
        cat "$tmp"
        rm -f "$tmp"
        return 0
    fi

    if screen_install_if_changed "$tmp" "$target"; then
        screen_log "Обновлён $VSCODE_SETTINGS (профиль $SCREEN_PROFILE, window.zoomLevel = $zoom)"
    else
        screen_log "Адаптация VS Code не изменилась (профиль $SCREEN_PROFILE, window.zoomLevel = $zoom)"
    fi
}

main() {
    parse_args "$@"
    apply_adaptation
}

[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"
