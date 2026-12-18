#!/usr/bin/env bash
#
# programs/dev/langs/java/setup.sh
#
# Установка OpenJDK и jdtls.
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

# jdtls из AUR тянет ~50 МБ с download.eclipse.org, и curl у yay падает
# на TLS-хэндшейке (OpenSSL bad decrypt). Скачиваем источник заранее по HTTP/1.1
# с докачкой и ретраями; при совпадении sha256 из PKGBUILD yay использует готовый файл.
JDTLS_PKG="jdtls"
JDTLS_URL="https://download.eclipse.org/jdtls/milestones/1.64.0/jdt-language-server-1.64.0-202612071418.tar.gz"
JDTLS_ARCHIVE="${JDTLS_URL##*/}"
JDTLS_SHA256="3621cbc4649c676873676bfde8bcf07bf3ed08da19e04bd98ab8aff5debdf6fd"
JDTLS_CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/yay/$JDTLS_PKG"
JDTLS_RETRY_DELAY=2
JDTLS_MAX_ATTEMPTS=20

# Докачивает архив jdtls в кэш yay, пока не совпадёт sha256 или не кончатся попытки.
prefetch_jdtls_source() {
    local archive_path="$JDTLS_CACHE_DIR/$JDTLS_ARCHIVE"
    local part_path="$archive_path.part"
    local attempt=1

    mkdir -p "$JDTLS_CACHE_DIR"
    if [[ -f "$archive_path" ]] && verify_jdtls_archive "$archive_path"; then
        return 0
    fi

    log_info "Загрузка исходников jdtls..."
    while (( attempt <= JDTLS_MAX_ATTEMPTS )); do
        if curl --http1.1 -f -sS -L -C - -o "$part_path" "$JDTLS_URL" &&
            verify_jdtls_archive "$part_path"; then
            mv -f "$part_path" "$archive_path"
            log_ok "Исходники jdtls готовы."
            return 0
        fi
        log_warn "Попытка загрузки jdtls $attempt/$JDTLS_MAX_ATTEMPTS не удалась, повтор..."
        attempt=$((attempt + 1))
        sleep "$JDTLS_RETRY_DELAY"
    done

    log_warn "Не удалось заранее загрузить jdtls; yay скачает его сам."
    return 1
}

# Проверяет sha256 архива: при несовпадении файл мог скачаться повреждённым.
verify_jdtls_archive() {
    local file="$1"
    [[ -f "$file" ]] || return 1
    printf '%s  %s\n' "$JDTLS_SHA256" "$file" | sha256sum -c --status
}

# ============================================================
# Main
# ============================================================
main() {
    local dry_run=false

    screen_args_have_dry_run "$@" && dry_run=true

    log_info "Установка OpenJDK и jdtls..."

    if [[ "$dry_run" == false ]]; then
        prefetch_jdtls_source || true
    fi

    "$PKG_INSTALLER_DIR/dependencies_installer.sh" \
        --file "$DEPENDENCIES_FILE" \
        "$@"
}

# ============================================================
# Entry point
# ============================================================
[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"
