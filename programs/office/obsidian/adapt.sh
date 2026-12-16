#!/usr/bin/env bash
#
# programs/office/obsidian/adapt.sh
#
# Адаптация интерфейса Obsidian под разрешение и плотность пикселей экрана.
#
# Задаёт interfaceFontSize и baseFontSize в $VAULT_DIR/.obsidian/appearance.json
# (по умолчанию ~/Workspace). Остальные поля appearance.json сохраняются.
#
# Использование:
#   adapt.sh             пересчитать размеры шрифтов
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

VAULT_DIR="${VAULT_DIR:-$HOME/Workspace}"
APPEARANCE_FILE="$VAULT_DIR/.obsidian/appearance.json"

DRY_RUN=false

usage() {
    cat <<'EOF'
Адаптация интерфейса Obsidian под разрешение экрана.

  adapt.sh             пересчитать размеры шрифтов в appearance.json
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
    local font_size tmp

    command -v jq >/dev/null 2>&1 || { screen_fail "нужен jq"; return 1; }

    if [[ ! -d "$VAULT_DIR/.obsidian" ]]; then
        screen_warn "хранилище Obsidian не найдено ($VAULT_DIR) — адаптация пропущена."
        return 0
    fi

    if ! screen_profile_detect; then
        screen_warn "не удалось определить экран — настройки Obsidian не обновлены."
        return 0
    fi

    font_size="$(screen_obsidian_font_size)"
    tmp="$(mktemp)"

    if [[ -f "$APPEARANCE_FILE" ]] && [[ -s "$APPEARANCE_FILE" ]]; then
        jq --argjson size "$font_size" '
            . + {interfaceFontSize: $size, baseFontSize: $size}
        ' "$APPEARANCE_FILE" >"$tmp" \
            || { screen_fail "не удалось разобрать $APPEARANCE_FILE"; rm -f "$tmp"; return 1; }
    else
        jq -n --argjson size "$font_size" '
            {interfaceFontSize: $size, baseFontSize: $size}
        ' >"$tmp"
    fi

    if [[ "$DRY_RUN" == true ]]; then
        screen_log "== $APPEARANCE_FILE =="
        cat "$tmp"
        rm -f "$tmp"
        return 0
    fi

    if screen_install_if_changed "$tmp" "$APPEARANCE_FILE"; then
        screen_log "Обновлён $APPEARANCE_FILE (профиль $SCREEN_PROFILE, шрифт ${font_size}px)"
    else
        screen_log "Адаптация Obsidian не изменилась (профиль $SCREEN_PROFILE, шрифт ${font_size}px)"
    fi
}

main() {
    parse_args "$@"
    apply_adaptation
}

[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"
