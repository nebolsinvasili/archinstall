#!/usr/bin/env bash
#
# programs/file-managers/nemo/adapt.sh
#
# Адаптация интерфейса Nemo под разрешение экрана.
#
# Приводит шрифт, GTK-тему и тему иконок к значениям, которые сейчас
# используются в Thunar (xsettings): тема WhiteSur-Dark, иконки WhiteSur-dark,
# шрифт JetBrainsMono Nerd Font. Размер шрифта берётся из профиля экрана
# (lib/screen_profile.sh). Масштаб (zoom level) Nemo подбирает сам — его не
# трогаем.
#
# Значения пишутся в gsettings org.gnome.desktop.interface и в шрифт рабочего
# стола Nemo (org.nemo.desktop font). Остальные настройки не меняются.
#
# Использование:
#   adapt.sh             применить настройки
#   adapt.sh --dry-run   показать значения, ничего не записывая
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

# Значения, как сейчас в Thunar (xsettings.xml).
NEMO_GTK_THEME="WhiteSur-Dark"
NEMO_ICON_THEME="WhiteSur-dark"
NEMO_FONT_FAMILY="JetBrainsMono Nerd Font"
NEMO_DESKTOP_FONT_FAMILY="JetBrainsMono Nerd Font"

# Терминал для «Открыть в терминале» в Nemo: Nemo читает
# org.cinnamon.desktop.default-applications.terminal и подставляет exec-arg
# перед командой. GIO для приложений с Terminal=true ищет xdg-terminal-exec.
NEMO_TERMINAL_EXEC="foot"
NEMO_TERMINAL_ARG="--"
GIO_TERMINAL_EXEC="xdg-terminal-exec"

DRY_RUN=false

usage() {
    cat <<'EOF'
Адаптация интерфейса Nemo под разрешение экрана.

  adapt.sh             применить шрифт, GTK-тему и иконки
  adapt.sh --dry-run   показать значения, ничего не записывая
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
# Возвращает 0 при изменении, 1 при отсутствии изменений.
set_gsettings_if_changed() {
    local schema="$1" key="$2" value="$3"
    local current

    current="$(gsettings get "$schema" "$key" 2>/dev/null || true)"
    if [[ "$current" == "$value" ]]; then
        return 1
    fi

    gsettings set "$schema" "$key" "$value"
    return 0
}

apply_adaptation() {
    local font_size font_name desktop_font
    local changed=false

    command -v gsettings >/dev/null 2>&1 || {
        screen_warn "gsettings не найден — настройки Nemo не обновлены."
        return 0
    }

    if ! screen_profile_detect; then
        screen_warn "не удалось определить экран — настройки Nemo не обновлены."
        return 0
    fi

    font_size="$(screen_gtk_font_size)"
    font_name="$NEMO_FONT_FAMILY $font_size"
    desktop_font="$NEMO_DESKTOP_FONT_FAMILY $font_size"

    if [[ "$DRY_RUN" == true ]]; then
        screen_log "org.gnome.desktop.interface gtk-theme  = $NEMO_GTK_THEME"
        screen_log "org.gnome.desktop.interface icon-theme = $NEMO_ICON_THEME"
        screen_log "org.gnome.desktop.interface font-name  = $font_name"
        screen_log "org.nemo.desktop font                 = $desktop_font"
        screen_log "org.cinnamon.desktop.default-applications.terminal exec     = $NEMO_TERMINAL_EXEC"
        screen_log "org.cinnamon.desktop.default-applications.terminal exec-arg = $NEMO_TERMINAL_ARG"
        screen_log "org.gnome.desktop.default-applications.terminal exec        = $GIO_TERMINAL_EXEC"
        return 0
    fi

    set_gsettings_if_changed org.gnome.desktop.interface gtk-theme "'$NEMO_GTK_THEME'" && changed=true
    set_gsettings_if_changed org.gnome.desktop.interface icon-theme "'$NEMO_ICON_THEME'" && changed=true
    set_gsettings_if_changed org.gnome.desktop.interface font-name "'$font_name'" && changed=true
    set_gsettings_if_changed org.nemo.desktop font "'$desktop_font'" && changed=true
    set_gsettings_if_changed org.cinnamon.desktop.default-applications.terminal exec "'$NEMO_TERMINAL_EXEC'" && changed=true
    set_gsettings_if_changed org.cinnamon.desktop.default-applications.terminal exec-arg "'$NEMO_TERMINAL_ARG'" && changed=true
    set_gsettings_if_changed org.gnome.desktop.default-applications.terminal exec "'$GIO_TERMINAL_EXEC'" && changed=true

    if [[ "$changed" == true ]]; then
        screen_log "Обновлены настройки Nemo (профиль $SCREEN_PROFILE, тема $NEMO_GTK_THEME, иконки $NEMO_ICON_THEME, шрифт $font_name, терминал $NEMO_TERMINAL_EXEC)"
    else
        screen_log "Адаптация Nemo не изменилась (профиль $SCREEN_PROFILE, тема $NEMO_GTK_THEME, иконки $NEMO_ICON_THEME, шрифт $font_name, терминал $NEMO_TERMINAL_EXEC)"
    fi
}

main() {
    parse_args "$@"
    apply_adaptation
}

[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"
