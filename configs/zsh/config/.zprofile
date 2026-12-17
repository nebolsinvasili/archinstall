# Автозапуск startx на tty1 здесь намеренно не задан:
# для bare-WM профилей его дописывает builder/lib/desktop.sh (setup_tty_autostart).

# Тема курсора в стиле macOS (пакет apple_cursor) для приложений из shell.
export XCURSOR_THEME="${XCURSOR_THEME:-macOS}"
export XCURSOR_SIZE="${XCURSOR_SIZE:-24}"
