#!/usr/bin/env bash
#
# configs/gtk/adapt.sh
#
# Адаптация интерфейса GTK (nemo и другие GTK-приложения) под разрешение
# и плотность пикселей текущего экрана.
#
# Пишет управляемые ключи в ~/.config/gtk-3.0/settings.ini и
# ~/.config/gtk-4.0/settings.ini:
#   gtk-xft-dpi          — поправка DPI на плотность матрицы;
#   gtk-font-name        — размер шрифта по профилю экрана;
#   gtk-cursor-theme-name — тема курсора в стиле macOS;
#   gtk-cursor-theme-size — размер курсора.
# Остальные секции, ключи и комментарии сохраняются.
#
# Использование:
#   adapt.sh             пересчитать settings.ini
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
GTK3_SETTINGS="$CONFIG_HOME/gtk-3.0/settings.ini"
GTK4_SETTINGS="$CONFIG_HOME/gtk-4.0/settings.ini"
GTK_FONT_FAMILY="JetBrainsMono Nerd Font"

DRY_RUN=false

usage() {
    cat <<'EOF'
Адаптация интерфейса GTK под разрешение экрана.

  adapt.sh             пересчитать settings.ini для GTK 3 и GTK 4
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

# Устанавливает ключ gsettings, только если текущее значение отличается.
set_gsettings_if_changed() {
    local schema="$1" key="$2" value="$3"
    local current

    current="$(gsettings get "$schema" "$key" 2>/dev/null || true)"
    [[ "$current" == "$value" ]] && return 0

    gsettings set "$schema" "$key" "$value" 2>/dev/null || true
}

# Обновляет секцию [Settings] в settings.ini, сохраняя остальное содержимое.
render_settings() {
    local source="$1" dpi="$2" font="$3" cursor_theme="$4" cursor="$5"

    awk -v dpi="$dpi" -v font="$font" -v cursor_theme="$cursor_theme" -v cursor="$cursor" '
        function is_managed(line) {
            return line ~ /^[[:space:]]*(gtk-xft-dpi|gtk-font-name|gtk-cursor-theme-name|gtk-cursor-theme-size)[[:space:]]*=/
        }
        {
            lines[NR] = $0
            if ($0 ~ /^[[:space:]]*\[Settings\][[:space:]]*$/) settings = NR
        }
        END {
            if (settings == 0) {
                for (i = 1; i <= NR; i++) print lines[i]
                if (NR > 0 && lines[NR] != "") print ""
                print "[Settings]"
                print "gtk-xft-dpi=" dpi
                print "gtk-font-name=" font
                print "gtk-cursor-theme-name=" cursor_theme
                print "gtk-cursor-theme-size=" cursor
                exit
            }

            end = NR
            for (i = settings + 1; i <= NR; i++) {
                if (lines[i] ~ /^[[:space:]]*\[/) { end = i - 1; break }
            }

            for (i = 1; i < settings; i++) print lines[i]
            print lines[settings]
            print "gtk-xft-dpi=" dpi
            print "gtk-font-name=" font
            print "gtk-cursor-theme-name=" cursor_theme
            print "gtk-cursor-theme-size=" cursor
            for (i = settings + 1; i <= end; i++) {
                if (!is_managed(lines[i])) print lines[i]
            }
            for (i = end + 1; i <= NR; i++) print lines[i]
        }
    ' "$source"
}

apply_adaptation() {
    local dpi font_name cursor cursor_theme tmp3 tmp4
    local changed3=false changed4=false

    if ! screen_profile_detect; then
        screen_warn "не удалось определить экран — настройки GTK не обновлены."
        return 0
    fi

    dpi="$(screen_gtk_xft_dpi)"
    font_name="$GTK_FONT_FAMILY $(screen_gtk_font_size)"
    cursor="$(screen_cursor_px)"
    cursor_theme="$SCREEN_CURSOR_THEME"

    tmp3="$(mktemp)"
    tmp4="$(mktemp)"

    if [[ -f "$GTK3_SETTINGS" ]]; then
        render_settings "$GTK3_SETTINGS" "$dpi" "$font_name" "$cursor_theme" "$cursor" >"$tmp3"
    else
        render_settings /dev/null "$dpi" "$font_name" "$cursor_theme" "$cursor" >"$tmp3"
    fi

    if [[ -f "$GTK4_SETTINGS" ]]; then
        render_settings "$GTK4_SETTINGS" "$dpi" "$font_name" "$cursor_theme" "$cursor" >"$tmp4"
    else
        render_settings /dev/null "$dpi" "$font_name" "$cursor_theme" "$cursor" >"$tmp4"
    fi

    if [[ "$DRY_RUN" == true ]]; then
        screen_log "== $GTK3_SETTINGS =="
        cat "$tmp3"
        screen_log "== $GTK4_SETTINGS =="
        cat "$tmp4"
        screen_log "org.gnome.desktop.interface cursor-theme = '$cursor_theme'"
        screen_log "org.gnome.desktop.interface cursor-size  = $cursor"
        rm -f "$tmp3" "$tmp4"
        return 0
    fi

    screen_install_if_changed "$tmp3" "$GTK3_SETTINGS" && changed3=true
    screen_install_if_changed "$tmp4" "$GTK4_SETTINGS" && changed4=true

    if command -v gsettings >/dev/null 2>&1; then
        set_gsettings_if_changed org.gnome.desktop.interface cursor-theme "'$cursor_theme'"
        set_gsettings_if_changed org.gnome.desktop.interface cursor-size "$cursor"
    fi

    if [[ "$changed3" == true || "$changed4" == true ]]; then
        screen_log "Обновлены настройки GTK (профиль $SCREEN_PROFILE, шрифт $font_name, курсор $cursor_theme ${cursor}px, DPI $dpi)"
    else
        screen_log "Адаптация GTK не изменилась (профиль $SCREEN_PROFILE, шрифт $font_name, курсор $cursor_theme ${cursor}px)"
    fi
}

main() {
    parse_args "$@"
    apply_adaptation
}

[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"
