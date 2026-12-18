#!/usr/bin/env bash
#
# programs/dev/langs/python/setup.sh
#
# Установка Pyenv, Poetry и настроек Python-окружения.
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

ZSHRC_FILE="$HOME/.zshrc"
PYENV_MARKER="# ------ PYENV ------"

# ============================================================
# Настройка Poetry
# ============================================================
configure_poetry() {
    local dry_run="$1"

    if [[ "$dry_run" == true ]]; then
        log_info "[dry-run] poetry config virtualenvs.in-project true"
        return 0
    fi

    log_info "Настройка Poetry (virtualenvs.in-project)..."
    poetry config virtualenvs.in-project true
}

# ============================================================
# Настройка Pyenv в ~/.zshrc
# ============================================================
configure_pyenv() {
    local dry_run="$1"

    if [[ -f "$ZSHRC_FILE" ]] && grep -Fq "$PYENV_MARKER" "$ZSHRC_FILE"; then
        log_info "Блок Pyenv уже добавлен в $ZSHRC_FILE."
        return 0
    fi

    if [[ "$dry_run" == true ]]; then
        log_info "[dry-run] Добавление блока Pyenv в $ZSHRC_FILE"
        return 0
    fi

    log_info "Добавление блока Pyenv в $ZSHRC_FILE..."
    cat << 'EOF' >> "$ZSHRC_FILE"
# ------ PYENV ------
export PYENV_ROOT="$HOME/.pyenv"
[[ -d $PYENV_ROOT/bin ]] && export PATH="$PYENV_ROOT/bin:$PATH"
eval "$(pyenv init - zsh)"
EOF
}

# ============================================================
# Main
# ============================================================
main() {
    local dry_run=false

    screen_args_have_dry_run "$@" && dry_run=true

    log_info "Установка Pyenv и Poetry..."

    "$PKG_INSTALLER_DIR/dependencies_installer.sh" \
        --file "$DEPENDENCIES_FILE" \
        "$@" \
        && configure_poetry "$dry_run" \
        && configure_pyenv "$dry_run"
}

# ============================================================
# Entry point
# ============================================================
[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"
