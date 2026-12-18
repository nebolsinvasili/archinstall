#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

for d in "$SCRIPT_DIR"/*/; do
    [[ -d "$d" ]] || continue

    if [[ -f "$d/setup.sh" ]]; then
        name="$(basename "$d")"
        echo "[*] Запуск ${name}/setup.sh"
        (cd "$d" && chmod +x ./setup.sh && ./setup.sh) \
            || echo "[!] Ошибка при выполнении ${name}/setup.sh, продолжаю..." >&2
    fi
done

echo "[+] Все setup.sh пройдены"
