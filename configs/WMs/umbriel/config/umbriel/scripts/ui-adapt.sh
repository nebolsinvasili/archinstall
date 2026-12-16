#!/usr/bin/env bash
#
# WMs/umbriel/config/umbriel/scripts/ui-adapt.sh
#
# Адаптация интерфейса Umbriel под разрешение подключённых экранов.
#
# Базовая конфигурация (config/umbriel/config.toml, config/noctalia/config.toml)
# рассчитана на широкий экран: бар ~1100 px по центру, толщина 26, плавающие
# панели Noctalia 1020x900. На узких экранах (1366x768 и подобных) эти значения
# не помещаются: бар сжимается в середину и теряет виджеты, а панель настроек
# выше самого экрана.
#
# Скрипт читает геометрию выходов у запущенного Umbriel и раскладывает поправки
# только для тех экранов, которым они нужны:
#
#   ~/.config/noctalia/90-adaptive.toml      — толщина, масштаб и отступы бара
#   ~/.config/umbriel/generated/tuning.toml  — размеры плавающих панелей Noctalia
#
# Второй файл подключён в config.toml через [include.optional], первый Noctalia
# читает как обычный *.toml из каталога конфигурации. Оба файла подхватываются
# без перезапуска сессии.
#
# Заодно пересчитываются адаптеры приложений (foot, GTK, VS Code, Obsidian,
# Helium): их скрипты adapt.sh лежат рядом с приложениями в репозитории.
#
# Использование:
#   ui-adapt.sh             пересчитать файлы (setup.sh, старт сессии)
#   ui-adapt.sh --dry-run   показать результат, ничего не записывая
#   ui-adapt.sh --watch     пересчитывать при подключении/отключении экранов
#                            (журнал: ~/.local/state/umbriel/ui-adapt.log)
#
# Скрипт лежит в ~/.config и должен работать без репозитория, поэтому lib/init.sh
# не подключает: расчёт профиля берёт из lib/screen_profile.sh, найденного
# относительно реального пути скрипта (симлинк ведёт в репозиторий).

set -euo pipefail

SCRIPT_REAL="$(readlink -f "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(dirname -- "$SCRIPT_REAL")"

# Поиск корня репозитория по маркеру "pkg-installer". Если репозиторий рядом
# не найден, адаптация Umbriel/Noctalia всё равно работает: lib/screen_profile.sh
# обязателен, без него нечего считать.
ROOT_DIR="$SCRIPT_DIR"
while [[ ! -d "$ROOT_DIR/pkg-installer" && "$ROOT_DIR" != "/" ]]; do
    ROOT_DIR="$(dirname "$ROOT_DIR")"
done

if [[ ! -f "$ROOT_DIR/lib/screen_profile.sh" ]]; then
    echo "ошибка: не найден lib/screen_profile.sh в корне репозитория." >&2
    exit 1
fi

source "$ROOT_DIR/lib/screen_profile.sh"

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
NOCTALIA_OVERRIDES="$CONFIG_HOME/noctalia/90-adaptive.toml"
UMBRIEL_OVERRIDES="$CONFIG_HOME/umbriel/generated/tuning.toml"
LOG_FILE="$STATE_HOME/umbriel/ui-adapt.log"

# Адаптеры приложений, которые пересчитываются при смене экранов. Файлы
# лежат рядом с приложениями в репозитории; отсутствующие пропускаются.
ADAPTERS=(
    "$ROOT_DIR/programs/terminal/foot/adapt.sh"
    "$ROOT_DIR/configs/gtk/adapt.sh"
    "$ROOT_DIR/programs/file-managers/nemo/adapt.sh"
    "$ROOT_DIR/programs/dev/vscode/adapt.sh"
    "$ROOT_DIR/programs/office/obsidian/adapt.sh"
    "$ROOT_DIR/programs/browsers/helium/adapt.sh"
)

# Опорная ширина бара: столько логических пикселей бар занимает на широком
# экране. Отступы по краям считаются от неё, но не уже 60% ширины экрана.
BAR_REFERENCE_WIDTH=1100
BAR_MIN_SCREEN_SHARE=0.6

# Базовые значения из config/noctalia/config.toml. Совпадающий с ними выход
# не попадает в сгенерированный файл — базовая конфигурация остаётся как есть.
BAR_BASE_THICKNESS=26
BAR_BASE_SCALE=1.00
BAR_BASE_MARGIN=34

# Плавающие панели Noctalia: app_id и базовый размер из panels.toml. Если на
# экране панель не помещается, для этого выхода пишется правило с меньшим
# размером: не больше полезной площади минус запас.
PANEL_RULES=(
    "^dev.noctalia.Noctalia$ 1020 900"
    "^dev.noctalia.UmbrielSharePicker$ 800 600"
    "^dev.noctalia.UmbrielShortcuts$ 940 640"
)
PANEL_MARGIN_WIDTH=24
PANEL_MARGIN_HEIGHT=16

MODE=once

# ============================================================
# Логирование
# ============================================================
log() { printf '%s\n' "$*"; }
warn() { printf 'предупреждение: %s\n' "$*" >&2; }
fail() { printf 'ошибка: %s\n' "$*" >&2; }

usage() {
    cat <<'EOF'
Адаптация интерфейса Umbriel и приложений под разрешение экранов.

  ui-adapt.sh             пересчитать поправки для текущих мониторов
  ui-adapt.sh --dry-run   показать результат, ничего не записывая
  ui-adapt.sh --watch     следить за выходами и пересчитывать на лету
  ui-adapt.sh -h|--help   эта справка
EOF
}

parse_args() {
    local arg
    for arg in "$@"; do
        case "$arg" in
            --dry-run) MODE=dry-run ;;
            --watch) MODE=watch ;;
            -h|--help) usage; exit 0 ;;
            *) fail "неизвестный аргумент: $arg"; usage >&2; exit 2 ;;
        esac
    done
}

# ============================================================
# Профили
# ============================================================
# Ширина в логических пикселях задаёт профиль (см. lib/screen_profile.sh):
#   wide    (>= 2560) — базовые значения, поправки не нужны;
#   regular (1600..2559) — чуть плотнее, чтобы бар не расползался;
#   compact (< 1600) — тоньше бар и меньше масштаб содержимого.
# Толщина и масштаб бара берутся из профиля библиотеки.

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

# ============================================================
# Обнаружение выходов
# ============================================================
outputs_json=""

collect_outputs() {
    local attempt
    for attempt in 1 2 3 4 5 6 7 8 9 10; do
        if outputs_json="$(umbriel outputs --json 2>/dev/null)" && [[ -n "$outputs_json" ]]; then
            return 0
        fi
        sleep 0.2
    done
    return 1
}

# ============================================================
# Генерация фрагментов
# ============================================================
# Блок бара для одного выхода. Возвращает 1, если править нечего.
noctalia_block() {
    local name="$1" margin="$2" thickness="$3" scale="$4"
    local -a lines=()

    (( thickness != BAR_BASE_THICKNESS )) && lines+=("thickness   = $thickness")
    [[ "$scale" != "$BAR_BASE_SCALE" ]] && lines+=("scale       = $scale")
    (( margin != BAR_BASE_MARGIN )) && lines+=("margin_ends = \"${margin}%\"")

    (( ${#lines[@]} )) || return 1

    printf '\n[bar.main.monitor."%s"]\n' "$name"
    printf '%s\n' "${lines[@]}"
}

# Правила размеров плавающих панелей для одного выхода. Возвращает 1, если все
# панели помещаются и переопределять нечего.
umbriel_panels() {
    local name="$1" usable_w="$2" usable_h="$3"
    local rule app base_w base_h width height printed=false

    for rule in "${PANEL_RULES[@]}"; do
        read -r app base_w base_h <<<"$rule"

        width=$(( usable_w - PANEL_MARGIN_WIDTH ))
        (( width > base_w )) && width=$base_w
        height=$(( usable_h - PANEL_MARGIN_HEIGHT ))
        (( height > base_h )) && height=$base_h

        [[ "$width" == "$base_w" && "$height" == "$base_h" ]] && continue

        printf '\n[[window_rule]]\n'
        printf 'match.app_id = "%s"\n' "$app"
        printf 'match.output = "%s"\n' "$name"
        printf 'default_floating_size_px = { width = %s, height = %s }\n' "$width" "$height"
        printed=true
    done

    [[ "$printed" == true ]]
}

# ============================================================
# Установка файлов
# ============================================================
# Перемещает подготовленный файл на место, если содержимое изменилось.
# Возвращает 0 при обновлении, 1 при отсутствии изменений.
install_if_changed() {
    local tmp="$1" path="$2"

    mkdir -p "$(dirname "$path")"

    if [[ -f "$path" ]] && cmp -s "$tmp" "$path"; then
        rm -f "$tmp"
        return 1
    fi

    mv -f "$tmp" "$path"
    return 0
}

reload_noctalia() {
    command -v noctalia >/dev/null 2>&1 || return 0
    noctalia msg config-reload >/dev/null 2>&1 || true
}

validate_configs() {
    if command -v noctalia >/dev/null 2>&1; then
        noctalia config validate >/dev/null 2>&1 \
            || warn "Noctalia не приняла сгенерированный файл: noctalia config validate"
    fi
    if command -v umbriel >/dev/null 2>&1; then
        umbriel config validate >/dev/null 2>&1 \
            || warn "Umbriel не принял сгенерированные правила: umbriel config validate"
    fi
}

# Вызывает адаптеры приложений. Ошибка одного приложения не прерывает
# остальные и не срывает адаптацию Umbriel/Noctalia.
apply_app_adapters() {
    local adapter

    for adapter in "${ADAPTERS[@]}"; do
        [[ -x "$adapter" ]] || continue
        if [[ "$MODE" == dry-run ]]; then
            "$adapter" --dry-run || warn "адаптер $adapter завершился с ошибкой"
        else
            "$adapter" || warn "адаптер $adapter завершился с ошибкой"
        fi
    done
}

# ============================================================
# Основной проход
# ============================================================
apply_adaptation() {
    local rows name w h usable_w usable_h margin
    local tmp_noctalia tmp_umbriel noctalia_changed=false umbriel_changed=false

    command -v jq >/dev/null 2>&1 || { fail "нужен jq"; return 1; }

    if ! command -v umbriel >/dev/null 2>&1; then
        warn "umbriel не найден — адаптация выполнится при входе в сессию."
        apply_app_adapters
        return 0
    fi

    if ! collect_outputs; then
        warn "Umbriel не запущен — адаптация выполнится при входе в сессию."
        apply_app_adapters
        return 0
    fi

    rows="$(jq -r '.[]
        | select(.enabled == true)
        | [.name, .logical_size.width, .logical_size.height,
           .usable_area.width, .usable_area.height,
           (.scale // 1.0),
           (.physical_size.width_mm // 0),
           (.physical_size.height_mm // 0)]
        | @tsv' <<<"$outputs_json")" || { fail "не удалось разобрать umbriel outputs --json"; return 1; }

    tmp_noctalia="$(mktemp)"
    tmp_umbriel="$(mktemp)"

    cat >"$tmp_noctalia" <<EOF
# Сгенерировано ~/.config/umbriel/scripts/ui-adapt.sh — не редактировать вручную.
# Поправки к base-конфигурации под разрешение конкретных мониторов.
# Пересчитать: ui-adapt.sh (старт сессии) или ui-adapt.sh --watch.
EOF

    cat >"$tmp_umbriel" <<EOF
# Сгенерировано ~/.config/umbriel/scripts/ui-adapt.sh — не редактировать вручную.
# Плавающие панели Noctalia, которые не помещаются на экран целиком.
# Пересчитать: ui-adapt.sh (старт сессии) или ui-adapt.sh --watch.
EOF

    while IFS=$'\t' read -r name w h usable_w usable_h scale phys_w_mm phys_h_mm; do
        [[ -n "$name" ]] || continue

        screen_profile_apply "$w" "$h" "$scale" "$phys_w_mm" "$phys_h_mm"
        margin="$(margin_percent "$w")"

        if noctalia_block "$name" "$margin" "$SCREEN_BAR_THICKNESS" "$SCREEN_BAR_SCALE" >>"$tmp_noctalia"; then
            log "$name: ${w}x${h}, профиль $SCREEN_PROFILE, бар $SCREEN_BAR_THICKNESS px / $SCREEN_BAR_SCALE / отступы ${margin}%"
        else
            log "$name: ${w}x${h}, профиль $SCREEN_PROFILE, базовые значения"
        fi

        umbriel_panels "$name" "$usable_w" "$usable_h" >>"$tmp_umbriel" || true
    done <<<"$rows"

    if [[ "$MODE" == dry-run ]]; then
        log ""
        log "== $NOCTALIA_OVERRIDES =="
        cat "$tmp_noctalia"
        log ""
        log "== $UMBRIEL_OVERRIDES =="
        cat "$tmp_umbriel"
        rm -f "$tmp_noctalia" "$tmp_umbriel"
        log ""
        log "== адаптеры приложений =="
        apply_app_adapters
        return 0
    fi

    # Файл бара Noctalia проверяем до установки: битый файл ломает весь конфиг.
    noctalia_ok=true
    if command -v noctalia >/dev/null 2>&1 \
        && ! noctalia config validate "$tmp_noctalia" >/dev/null 2>&1; then
        fail "сгенерированный файл бара не прошёл проверку, оставляю предыдущий."
        noctalia_ok=false
        rm -f "$tmp_noctalia"
    elif install_if_changed "$tmp_noctalia" "$NOCTALIA_OVERRIDES"; then
        noctalia_changed=true
    fi

    if install_if_changed "$tmp_umbriel" "$UMBRIEL_OVERRIDES"; then
        umbriel_changed=true
    fi

    if [[ "$noctalia_changed" == true ]]; then
        log "Обновлён $NOCTALIA_OVERRIDES"
    fi
    if [[ "$umbriel_changed" == true ]]; then
        log "Обновлён $UMBRIEL_OVERRIDES"
    fi
    if [[ "$noctalia_ok" == true && "$noctalia_changed" == false && "$umbriel_changed" == false ]]; then
        log "Поправки под текущие экраны не изменились."
    fi

    [[ "$noctalia_changed" == true ]] && reload_noctalia
    validate_configs
    apply_app_adapters
    return 0
}

# ============================================================
# Режим наблюдения
# ============================================================
watch_outputs() {
    local lock="${XDG_RUNTIME_DIR:-$STATE_HOME}/ui-adapt-watch.lock"

    mkdir -p "$(dirname "$LOG_FILE")"
    : >"$LOG_FILE"
    exec >>"$LOG_FILE" 2>&1

    if command -v flock >/dev/null 2>&1; then
        exec 9>"$lock"
        if ! flock -n 9; then
            warn "Наблюдение уже запущено, второй экземпляр не нужен."
            exit 0
        fi
    fi

    log "=== $(date '+%F %T') следим за выходами ==="
    apply_adaptation || true

    umbriel subscribe outputs 2>/dev/null | while IFS= read -r _event; do
        apply_adaptation || true
    done
}

# ============================================================
# Точка входа
# ============================================================
main() {
    parse_args "$@"

    case "$MODE" in
        once|dry-run) apply_adaptation ;;
        watch) watch_outputs ;;
    esac
}

[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"
