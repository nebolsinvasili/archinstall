#!/usr/bin/env bash
# ============================================================
#
# umbriel.sh
#
# Установка Umbriel (Wayland-композитор + Noctalia) в целевую систему.
#
# Логика установки не дублируется: репозиторий проекта копируется в
# домашний каталог пользователя целевой системы, после чего в arch-chroot
# запускаются готовые скрипты configs/WMs/umbriel/setup.sh и
# setup-greeter.sh. Репозиторий остаётся в системе, потому что адаптеры
# (ui-adapt.sh, noctalia-adapt.sh) ищут lib/screen_profile.sh и programs/*
# относительно реального пути скрипта.
#
# Подключается из builder/archinstall, отдельно не запускается.
# ============================================================

[[ -n "${__UMBRIEL_SH:-}" ]] && return
readonly __UMBRIEL_SH=1

# Каталог репозитория в целевой системе (относительно $HOME пользователя).
UMBRIEL_REPO_DIR_NAME=".local/share/easyarch"

# Временный sudoers-файл: нужен, чтобы зависимости Umbriel ставились от
# пользователя (yay не работает от root), а sudo не спрашивал пароль
# в неинтерактивной установке.
UMBRIEL_SUDOERS_FILE="/etc/sudoers.d/99-easyarch-umbriel"

# Каталог репозитория пользователя в целевой системе
umbriel_repo_dir() {
    local user=$1
    printf '%s\n' "/home/$user/$UMBRIEL_REPO_DIR_NAME"
}

# Копирование репозитория в целевую систему. Копируются только каталоги,
# нужные установщику Umbriel и адаптерам; .git не переносится.
copy_umbriel_repo() {
    local target=$1
    local user=$2
    local project_root=$3
    local repo_dir target_repo

    repo_dir=$(umbriel_repo_dir "$user")
    target_repo="$target$repo_dir"

    echo "  → Копирование конфигураций Umbriel в $repo_dir..."

    mkdir -p "$target/home/$user/.local/share"
    rm -rf "$target_repo"
    mkdir -p "$target_repo"

    if ! ( cd "$project_root" && tar --exclude='.git' --exclude='*/.git' -cf - \
            lib pkg-installer configs programs ) | tar -xf - -C "$target_repo"; then
        echo -e "\033[1;31m  ✗ Не удалось скопировать репозиторий Umbriel\033[0m"
        return 1
    fi

    # Пользователь существует только внутри целевой системы, поэтому chown
    # выполняется через arch-chroot.
    arch-chroot "$target" chown -R "$user:$user" "/home/$user/$UMBRIEL_REPO_DIR_NAME"
}

# Запуск готового setup.sh внутри chroot от имени пользователя.
# TTY нужен движку зависимостей для sudo, временный sudoers с NOPASSWD
# позволяет пройти аутентификацию без запроса пароля.
run_umbriel_setup() {
    local target=$1
    local user=$2
    local script=$3
    local sudoers_target="$target$UMBRIEL_SUDOERS_FILE"
    local quser qhome qconfig qscript rc=0

    if [ ! -x "$target/usr/bin/sudo" ]; then
        echo "  → Установка sudo..."
        arch-chroot "$target" pacman -S --noconfirm --needed sudo \
            || { echo -e "\033[1;31m  ✗ Не удалось установить sudo\033[0m"; return 1; }
    fi

    mkdir -p "$target/etc/sudoers.d"
    printf '%s ALL=(ALL:ALL) NOPASSWD: ALL\n' "$user" > "$sudoers_target"
    chmod 0440 "$sudoers_target"
    chown root:root "$sudoers_target"

    quser=$(printf '%q' "$user")
    qhome=$(printf '%q' "/home/$user")
    qconfig=$(printf '%q' "/home/$user/.config")
    qscript=$(printf '%q' "$script")

    if ! arch-chroot "$target" script -qec \
            "sudo -u $quser -H env HOME=$qhome XDG_CONFIG_HOME=$qconfig LOG_DIR=/tmp/easyarch-log MISSING_DIR=/tmp/easyarch-log $qscript" \
            /dev/null; then
        echo -e "\033[1;31m  ✗ Установщик Umbriel завершился с ошибкой\033[0m"
        rc=1
    fi

    rm -f "$sudoers_target"
    return $rc
}

# Установка Umbriel в целевую систему: копирование репозитория и запуск
# готового setup.sh (пакеты, stow, AUR-курсор, приложения по умолчанию,
# адаптация интерфейса).
install_umbriel() {
    local target=$1
    local user=$2
    local project_root="${PROJECT_ROOT:-}"
    local repo_dir script

    if [ -z "$user" ]; then
        echo -e "\033[1;31m  ✗ Umbriel: пользователь не создан\033[0m"
        return 1
    fi

    if [ -z "$project_root" ] || [ ! -f "$project_root/pkg-installer/dependencies_installer.sh" ]; then
        echo -e "\033[1;31m  ✗ Umbriel: не найден корень репозитория (pkg-installer)\033[0m"
        return 1
    fi

    if [ ! -f "$project_root/configs/WMs/umbriel/setup.sh" ]; then
        echo -e "\033[1;31m  ✗ Umbriel: не найден $project_root/configs/WMs/umbriel/setup.sh\033[0m"
        return 1
    fi

    copy_umbriel_repo "$target" "$user" "$project_root" || return 1

    repo_dir=$(umbriel_repo_dir "$user")
    script="$repo_dir/configs/WMs/umbriel/setup.sh"

    echo "  → Запуск установщика Umbriel..."
    run_umbriel_setup "$target" "$user" "$script" || return 1

    echo -e "\033[1;32m  ✓ Umbriel установлен\033[0m"
}

# Настройка входа в систему: greetd + noctalia-greeter.
# Вызывается из install_display_manager при эффективном диспетчере greetd.
install_umbriel_greeter() {
    local target=$1
    local user=$2
    local repo_dir script rc=0

    if [ -z "$user" ]; then
        echo -e "\033[1;31m  ✗ greetd: пользователь не создан\033[0m"
        return 1
    fi

    repo_dir=$(umbriel_repo_dir "$user")
    script="$repo_dir/configs/WMs/umbriel/setup-greeter.sh"

    if [ ! -f "$target$script" ]; then
        echo -e "\033[1;33m  ! Не найден setup-greeter.sh — настройка greetd пропущена\033[0m"
        echo "    (greetd настраивается вместе с Umbriel)"
        return 1
    fi

    echo "  → Настройка greetd + noctalia-greeter..."

    if ! arch-chroot "$target" env LOG_DIR=/tmp/easyarch-log "$script"; then
        echo -e "\033[1;31m  ✗ Не удалось настроить greetd\033[0m"
        rc=1
    fi

    # init.sh при запуске от root создаёт cache/tmp в репозитории
    arch-chroot "$target" chown -R "$user:$user" "$repo_dir"

    return $rc
}
