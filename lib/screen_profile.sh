#!/usr/bin/env bash
#
# screen_profile.sh
#
# Определение профиля экрана и плотности пикселей для адаптации интерфейса
# приложений под разрешение мониторов.
#
# Модуль автономный: не требует lib/init.sh, чтобы его могли подключать
# скрипты адаптации, работающие из autostart и при смене экранов.
#
# Основной источник геометрии — `umbriel outputs --json`. Если Umbriel не
# запущен (установка из TTY), используется fallback по /sys/class/drm.
#
# Профили по логической ширине:
#   wide    (>= 2560) — базовая конфигурация для широких экранов;
#   regular (1600..2559) — промежуточные отступы;
#   compact (< 1600) — компактные отступы и курсор.
#
# Плотность пикселей (PPI) умножает размеры шрифтов и масштаб приложений.
# Учитывается логический PPI (физический делится на масштаб выхода): масштаб
# выхода уже применён композитором, повторно увеличивать интерфейс нельзя.
# Нижняя граница множителя 1.0: на небольших экранах шрифт не уменьшается,
# чтобы оставаться читаемым; верхняя 1.25 — поправка для плотных матриц.
#
# Итоговый масштаб приложений — произведение масштаба профиля и поправки PPI.
# Он ограничен диапазоном SCREEN_APP_SCALE_MIN..MAX.
#

[[ -n "${__SCREEN_PROFILE_SH:-}" ]] && return
readonly __SCREEN_PROFILE_SH=1

SCREEN_PROFILE_BASE_PPI=110
SCREEN_PROFILE_PPI_FACTOR_MIN=1.00
SCREEN_PROFILE_PPI_FACTOR_MAX=1.25
SCREEN_PROFILE_WIDE_WIDTH=2560
SCREEN_PROFILE_REGULAR_WIDTH=1600

SCREEN_APP_SCALE_MIN=0.80
SCREEN_APP_SCALE_MAX=1.50

# Базовые размеры шрифтов приложений (в пунктах), от которых считается масштаб.
SCREEN_BASE_GTK_FONT=10
SCREEN_BASE_OBSIDIAN_FONT=16
SCREEN_BASE_DPI=96

# Тема курсора в стиле macOS (пакет apple_cursor, AUR).
SCREEN_CURSOR_THEME="macOS"

# ============================================================
# Логирование и установка файлов
# ============================================================

screen_log() { printf '%s\n' "$*"; }
screen_warn() { printf 'предупреждение: %s\n' "$*" >&2; }
screen_fail() { printf 'ошибка: %s\n' "$*" >&2; }

# Проверяет, передан ли в аргументах установщика режим dry-run.
screen_args_have_dry_run() {
    local arg

    for arg in "$@"; do
        case "$arg" in
            -n|--dry-run) return 0 ;;
        esac
    done
    return 1
}

# Перемещает подготовленный файл на место, если содержимое изменилось.
# Возвращает 0 при обновлении, 1 при отсутствии изменений.
screen_install_if_changed() {
    local tmp="$1" path="$2"

    mkdir -p "$(dirname "$path")"

    if [[ -f "$path" ]] && cmp -s "$tmp" "$path"; then
        rm -f "$tmp"
        return 1
    fi

    mv -f "$tmp" "$path"
    return 0
}

# ============================================================
# Определение экрана
# ============================================================

# Заполняет SCREEN_* и SCREEN_PROFILE* для основного выхода.
# Возвращает 1, если не удалось определить ни одного включённого экрана.
screen_profile_detect() {
    local json="" name="" width="" height="" scale="" phys_w_mm="" phys_h_mm=""
    local row=""

    if command -v umbriel >/dev/null 2>&1; then
        json="$(umbriel outputs --json 2>/dev/null || true)"
    fi

    if [[ -n "$json" ]] && command -v jq >/dev/null 2>&1; then
        row="$(jq -r '
            ((map(select(.enabled == true and .focused == true)) | .[0])
             // (map(select(.enabled == true)) | .[0])
             // empty)
            | [.name,
               .logical_size.width,
               .logical_size.height,
               (.scale // 1.0),
               (.physical_size.width_mm // 0),
               (.physical_size.height_mm // 0)]
            | @tsv
        ' <<<"$json" 2>/dev/null || true)"
    fi

    if [[ -n "$row" ]]; then
        IFS=$'\t' read -r name width height scale phys_w_mm phys_h_mm <<<"$row"
    else
        detect_from_drm || return 1
        name="$DRM_NAME"
        width="$DRM_WIDTH"
        height="$DRM_HEIGHT"
        scale=1.0
        phys_w_mm="$DRM_PHYS_W_MM"
        phys_h_mm="$DRM_PHYS_H_MM"
    fi

    if [[ -z "${width:-}" || -z "${height:-}" ]]; then
        return 1
    fi

    screen_profile_apply "$width" "$height" "$scale" "$phys_w_mm" "$phys_h_mm"
    SCREEN_NAME="$name"
    return 0
}

# Fallback без Umbriel: ищем подключённый выход в /sys/class/drm и берём
# размеры матрицы из EDID (байты 21 и 22, в сантиметрах).
detect_from_drm() {
    local drm_dir status mode_file edid_file mode cm_w cm_h

    DRM_NAME=""
    DRM_WIDTH=""
    DRM_HEIGHT=""
    DRM_PHYS_W_MM=0
    DRM_PHYS_H_MM=0

    for drm_dir in /sys/class/drm/card*-*; do
        [[ -d "$drm_dir" ]] || continue
        status="$(cat "$drm_dir/status" 2>/dev/null || true)"
        [[ "$status" == "connected" ]] || continue

        mode_file="$drm_dir/modes"
        [[ -r "$mode_file" ]] || continue
        mode="$(head -n1 "$mode_file" 2>/dev/null || true)"
        [[ "$mode" =~ ^([0-9]+)x([0-9]+) ]] || continue

        DRM_NAME="$(basename "$drm_dir" | sed 's/^card[0-9]*-//')"
        DRM_WIDTH="${BASH_REMATCH[1]}"
        DRM_HEIGHT="${BASH_REMATCH[2]}"

        edid_file="$drm_dir/edid"
        if [[ -r "$edid_file" ]]; then
            cm_w="$(od -An -tu1 -j 21 -N 1 "$edid_file" 2>/dev/null | tr -d ' ')"
            cm_h="$(od -An -tu1 -j 22 -N 1 "$edid_file" 2>/dev/null | tr -d ' ')"
            [[ -n "$cm_w" ]] && DRM_PHYS_W_MM=$((cm_w * 10))
            [[ -n "$cm_h" ]] && DRM_PHYS_H_MM=$((cm_h * 10))
        fi
        return 0
    done

    return 1
}

# Логический PPI: физический делится на масштаб выхода, потому что
# композитор уже умножает логические пиксели на scale.
calculate_ppi() {
    local width="$1" height="$2" phys_w_mm="$3" phys_h_mm="$4"

    if [[ "${phys_w_mm:-0}" -le 0 || "${phys_h_mm:-0}" -le 0 ]]; then
        printf '%s\n' "$SCREEN_PROFILE_BASE_PPI"
        return 0
    fi

    awk -v w="$width" -v h="$height" -v wmm="$phys_w_mm" -v hmm="$phys_h_mm" '
        BEGIN {
            diag_px = sqrt(w ^ 2 + h ^ 2)
            diag_in = sqrt(wmm ^ 2 + hmm ^ 2) / 25.4
            if (diag_in > 0) printf "%.1f\n", diag_px / diag_in
            else print 0
        }'
}

calculate_ppi_factor() {
    local ppi="$1"

    awk -v p="$ppi" -v base="$SCREEN_PROFILE_BASE_PPI" \
        -v lo="$SCREEN_PROFILE_PPI_FACTOR_MIN" -v hi="$SCREEN_PROFILE_PPI_FACTOR_MAX" '
        BEGIN {
            if (p <= 0) p = base
            f = p / base
            if (f < lo) f = lo
            if (f > hi) f = hi
            printf "%.2f\n", f
        }'
}

calculate_app_scale() {
    local ui_scale="$1" ppi_factor="$2"

    awk -v u="$ui_scale" -v f="$ppi_factor" \
        -v lo="$SCREEN_APP_SCALE_MIN" -v hi="$SCREEN_APP_SCALE_MAX" '
        BEGIN {
            x = u * f
            if (x < lo) x = lo
            if (x > hi) x = hi
            printf "%.2f\n", x
        }'
}

# Задаёт параметры профиля по ширине. Значения нужны и для бара Umbriel, и
# для приложений, поэтому функция не зависит от остальных SCREEN_*.
profile_for_width() {
    local width="$1"

    if (( width >= SCREEN_PROFILE_WIDE_WIDTH )); then
        SCREEN_PROFILE=wide
        SCREEN_UI_SCALE=1.00
        SCREEN_FONT_SIZE=10.0
        SCREEN_PAD=15
        SCREEN_CURSOR_SIZE=24
        SCREEN_BAR_THICKNESS=26
        SCREEN_BAR_SCALE=1.00
    elif (( width >= SCREEN_PROFILE_REGULAR_WIDTH )); then
        SCREEN_PROFILE=regular
        SCREEN_UI_SCALE=0.95
        SCREEN_FONT_SIZE=10.0
        SCREEN_PAD=12
        SCREEN_CURSOR_SIZE=24
        SCREEN_BAR_THICKNESS=26
        SCREEN_BAR_SCALE=0.95
    else
        SCREEN_PROFILE=compact
        SCREEN_UI_SCALE=0.90
        SCREEN_FONT_SIZE=9.0
        SCREEN_PAD=10
        SCREEN_CURSOR_SIZE=20
        SCREEN_BAR_THICKNESS=24
        SCREEN_BAR_SCALE=0.85
    fi
}

# Применяет профиль к конкретному выходу и заполняет все SCREEN_* переменные.
screen_profile_apply() {
    local width="$1" height="$2" scale="${3:-1.0}"
    local phys_w_mm="${4:-0}" phys_h_mm="${5:-0}"

    SCREEN_WIDTH="$width"
    SCREEN_HEIGHT="$height"
    SCREEN_SCALE="$scale"

    SCREEN_PPI="$(calculate_ppi "$width" "$height" "$phys_w_mm" "$phys_h_mm")"
    SCREEN_PPI_FACTOR="$(calculate_ppi_factor "$SCREEN_PPI")"
    profile_for_width "$width"
    SCREEN_APP_SCALE="$(calculate_app_scale "$SCREEN_UI_SCALE" "$SCREEN_PPI_FACTOR")"
}

# ============================================================
# Итоговые значения для приложений
# ============================================================

# Размер шрифта терминала в пунктах с шагом 0.5.
screen_font_pt() {
    awk -v v="$SCREEN_FONT_SIZE" -v f="$SCREEN_PPI_FACTOR" '
        BEGIN { x = v * f; printf "%.1f\n", int(x * 2 + 0.5) / 2 }'
}

# Отступы терминала в пикселях.
screen_pad_px() {
    awk -v v="$SCREEN_PAD" -v f="$SCREEN_PPI_FACTOR" '
        BEGIN { printf "%d\n", int(v * f + 0.5) }'
}

# Размер курсора в пикселях.
screen_cursor_px() {
    awk -v v="$SCREEN_CURSOR_SIZE" -v f="$SCREEN_PPI_FACTOR" '
        BEGIN { printf "%d\n", int(v * f + 0.5) }'
}

# Размер шрифта GTK (в пунктах) под профиль экрана.
screen_gtk_font_size() {
    awk -v v="$SCREEN_BASE_GTK_FONT" -v u="$SCREEN_UI_SCALE" '
        BEGIN {
            x = int(v * u + 0.5)
            if (x < 8) x = 8
            print x
        }'
}

# gtk-xft-dpi в единицах GTK (1024 * DPI) — поправка на плотность матрицы.
screen_gtk_xft_dpi() {
    awk -v dpi="$SCREEN_BASE_DPI" -v f="$SCREEN_PPI_FACTOR" '
        BEGIN { printf "%d\n", int(dpi * f * 1024 + 0.5) }'
}

# Множитель масштаба для Chromium/Electron (Helium).
screen_app_scale() {
    awk -v x="$SCREEN_APP_SCALE" 'BEGIN { printf "%.2f\n", x }'
}

# window.zoomLevel для VS Code: один шаг равен 1.2.
screen_vscode_zoom() {
    awk -v x="$SCREEN_APP_SCALE" '
        BEGIN { printf "%.1f\n", log(x) / log(1.2) }'
}

# Размер шрифта Obsidian с поправкой на профиль и плотность.
screen_obsidian_font_size() {
    awk -v v="$SCREEN_BASE_OBSIDIAN_FONT" -v x="$SCREEN_APP_SCALE" '
        BEGIN {
            n = int(v * x + 0.5)
            if (n < 10) n = 10
            print n
        }'
}

# Масштаб поверхностей Noctalia (лаунчер, центр управления, буфер, настройки)
# — accessibility.ui_scale. Бар масштабируется отдельно (bar.scale).
screen_noctalia_ui_scale() {
    awk -v x="$SCREEN_UI_SCALE" 'BEGIN { printf "%.2f\n", x }'
}

# Множитель размера текста всего шелла Noctalia (accessibility.font_scale).
# Считается от плотности матрицы: на плотных экранах текст чуть крупнее.
screen_noctalia_font_scale() {
    awk -v x="$SCREEN_PPI_FACTOR" 'BEGIN { printf "%.2f\n", x }'
}
