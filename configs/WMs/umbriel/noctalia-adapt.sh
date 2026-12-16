#!/usr/bin/env bash
#
# configs/WMs/umbriel/noctalia-adapt.sh
#
# Настройка масштаба и шрифта Noctalia под разрешение подключённых экранов.
#
# Генерирует ~/.config/noctalia/zz-adaptive.toml — единственный владелец всех
# адаптивных значений Noctalia:
#
#   [accessibility]
#   ui_scale   — масштаб лаунчера, центра управления, буфера и настроек;
#   font_scale — размер текста всего шелла без изменения отступов и иконок.
#
#   [shell]
#   font_family — семейство шрифта всего шелла.
#
#   [bar.main.monitor."<выход>"]
#   thickness / scale / margin_ends — поправки бара для конкретного монитора.
#
# Базовые значения остаются в config/noctalia/config.toml: файл перекрывает их
# только теми ключами, которые действительно отличаются от базы. Имя файла
# начинается с zz, потому что Noctalia сливает *.toml в алфавитном порядке —
# поправки должны читаться последними.
#
# Использование:
#   noctalia-adapt.sh             пересчитать поправки
#   noctalia-adapt.sh --dry-run   показать результат, ничего не записывая
#   noctalia-adapt.sh -h|--help   справка
#

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# Поиск корня репозитория по маркеру "pkg-installer" и подключение расчёта
# профиля экрана. Скрипт вызывается и из ui-adapt.sh во время сессии, поэтому
# lib/init.sh не подключает.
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
NOCTALIA_CONFIG_DIR="$CONFIG_HOME/noctalia"
ADAPTIVE_FILE="$NOCTALIA_CONFIG_DIR/zz-adaptive.toml"

NOCTALIA_FONT_FAMILY="JetBrainsMono Nerd Font"

# Базовые значения из config/noctalia/config.toml. Совпадающий с ними выход
# не попадает в сгенерированный файл — базовая конфигурация остаётся как есть.
NOCTALIA_BASE_UI_SCALE=1.00
NOCTALIA_BASE_FONT_SCALE=1.00
BAR_BASE_THICKNESS=26
BAR_BASE_SCALE=1.00
BAR_BASE_MARGIN=34

# Опорная ширина бара: столько логических пикселей бар занимает на широком
# экране. Отступы по краям считаются от неё, но не уже 60% ширины экрана.
BAR_REFERENCE_WIDTH=1100
BAR_MIN_SCREEN_SHARE=0.6

DRY_RUN=false

usage() {
    cat <<'EOF'
Настройка масштаба и шрифта Noctalia под разрешение экрана.

  noctalia-adapt.sh             пересчитать ~/.config/noctalia/zz-adaptive.toml
  noctalia-adapt.sh --dry-run   показать результат, ничего не записывая
  noctalia-adapt.sh -h|--help   эта справка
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

# Процент отступа от краёв: бар держится около BAR_REFERENCE_WIDTH, но не уже
# BAR_MIN_SCREEN_SHARE ширины экрана. Для 3440 px выходит те же 34%, что и в
# базовой конфигурации, для 1366 px — 20%.
margin_percent() {
    local width="$1"

    awk -v w="$width" -v ref="$BAR_REFERENCE_WIDTH" -v share="$BAR_MIN_SCREEN_SHARE" 'BEGIN {
        content = w * share
        if (content > ref) content = ref
        pct = int((1 - content / w) * 50 + 0.5)
        if (pct < 2) pct = 2
        if (pct > 49) pct = 49
        print pct
    }'
}

# Собирает JSON с выходами Umbriel. jq нужен и здесь: без него геометрию не
# разобрать. При незапущенном Umbriel возвращает 1 — вызывающий код решит,
# писать ли глобальные значения по fallback.
outputs_json=""

collect_outputs() {
    local attempt

    command -v jq >/dev/null 2>&1 || return 1

    for attempt in 1 2 3 4 5 6 7 8 9 10; do
        if outputs_json="$(umbriel outputs --json 2>/dev/null)" && [[ -n "$outputs_json" ]]; then
            return 0
        fi
        sleep 0.2
    done

    return 1
}

# Блок бара для одного выхода. Возвращает 1, если править нечего.
bar_block() {
    local name="$1" margin="$2" thickness="$3" scale="$4"
    local -a lines=()

    (( thickness != BAR_BASE_THICKNESS )) && lines+=("thickness   = $thickness")
    [[ "$scale" != "$BAR_BASE_SCALE" ]] && lines+=("scale       = $scale")
    (( margin != BAR_BASE_MARGIN )) && lines+=("margin_ends = \"${margin}%\"")

    (( ${#lines[@]} )) || return 1

    printf '\n[bar.main.monitor."%s"]\n' "$name"
    printf '%s\n' "${lines[@]}"
}

# Глобальные поправки шелла: масштаб интерфейса, размер и семейство шрифта.
# Семейство пишем всегда: в базовом config.toml [shell] font_family не задан,
# и без поправки шелл берёт системный шрифт.
global_block() {
    local ui_scale="$1" font_scale="$2" font_family="$3"

    if [[ "$ui_scale" != "$NOCTALIA_BASE_UI_SCALE" || "$font_scale" != "$NOCTALIA_BASE_FONT_SCALE" ]]; then
        printf '\n[accessibility]\n'
        printf 'ui_scale   = %s\n' "$ui_scale"
        printf 'font_scale = %s\n' "$font_scale"
    fi

    printf '\n[shell]\n'
    printf 'font_family = "%s"\n' "$font_family"
}

# Генерирует содержимое файла: сначала глобальные ключи (по основному экрану),
# затем поправки бара по каждому выходу. Пишет во временный файл.
render_adaptive() {
    local tmp="$1"
    local rows name w h scale phys_w_mm phys_h_mm margin
    local main=false

    cat >"$tmp" <<EOF
# Сгенерировано configs/WMs/umbriel/noctalia-adapt.sh — не редактировать вручную.
# Масштаб и шрифт Noctalia под разрешение подключённых экранов.
# Пересчитать: noctalia-adapt.sh или ui-adapt.sh --watch.
EOF

    if ! collect_outputs; then
        screen_warn "Umbriel не запущен — поправки Noctalia не обновлены."
        return 1
    fi

    rows="$(jq -r '.[]
        | select(.enabled == true)
        | [.name, .logical_size.width, .logical_size.height,
           (.scale // 1.0),
           (.physical_size.width_mm // 0),
           (.physical_size.height_mm // 0)]
        | @tsv' <<<"$outputs_json")" || {
        screen_fail "не удалось разобрать umbriel outputs --json"
        return 1
    }

    [[ -n "$rows" ]] || {
        screen_warn "нет включённых выходов — поправки Noctalia не обновлены."
        return 1
    }

    while IFS=$'\t' read -r name w h scale phys_w_mm phys_h_mm; do
        [[ -n "$name" ]] || continue

        screen_profile_apply "$w" "$h" "$scale" "$phys_w_mm" "$phys_h_mm"
        margin="$(margin_percent "$w")"

        # Глобальные значения берём по первому (основному) выходу: они не
        # привязаны к монитору.
        if [[ "$main" == false ]]; then
            global_block \
                "$(screen_noctalia_ui_scale)" \
                "$(screen_noctalia_font_scale)" \
                "$NOCTALIA_FONT_FAMILY" >>"$tmp"
            main=true
        fi

        bar_block "$name" "$margin" "$SCREEN_BAR_THICKNESS" "$SCREEN_BAR_SCALE" >>"$tmp" || true
    done <<<"$rows"

    return 0
}

validate_config() {
    command -v noctalia >/dev/null 2>&1 || return 0

    noctalia config validate "$ADAPTIVE_FILE" >/dev/null 2>&1 \
        || screen_warn "Noctalia не приняла $ADAPTIVE_FILE: noctalia config validate"
}

reload_noctalia() {
    command -v noctalia >/dev/null 2>&1 || return 0

    noctalia msg config-reload >/dev/null 2>&1 || true
}

apply_adaptation() {
    local tmp changed=false

    tmp="$(mktemp)"

    if ! render_adaptive "$tmp"; then
        rm -f "$tmp"
        return 0
    fi

    if [[ "$DRY_RUN" == true ]]; then
        screen_log "$ADAPTIVE_FILE:"
        cat "$tmp"
        rm -f "$tmp"
        return 0
    fi

    # Битый файл ломает весь конфиг Noctalia, поэтому проверяем до установки.
    if command -v noctalia >/dev/null 2>&1 \
        && ! noctalia config validate "$tmp" >/dev/null 2>&1; then
        screen_fail "сгенерированный файл не прошёл проверку, оставляю предыдущий."
        rm -f "$tmp"
        return 0
    fi

    mkdir -p "$NOCTALIA_CONFIG_DIR"

    if screen_install_if_changed "$tmp" "$ADAPTIVE_FILE"; then
        changed=true
    fi

    if [[ "$changed" == true ]]; then
        screen_log "Обновлён $ADAPTIVE_FILE (профиль $SCREEN_PROFILE, ui_scale $(screen_noctalia_ui_scale), font_scale $(screen_noctalia_font_scale), шрифт $NOCTALIA_FONT_FAMILY)"
        reload_noctalia
    else
        screen_log "Настройка Noctalia не изменилась (профиль $SCREEN_PROFILE, ui_scale $(screen_noctalia_ui_scale), font_scale $(screen_noctalia_font_scale), шрифт $NOCTALIA_FONT_FAMILY)"
    fi

    validate_config
}

main() {
    parse_args "$@"
    apply_adaptation
}

[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"