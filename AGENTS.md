# AGENTS.md

Bash-based Arch Linux setup/installer toolkit. No build system, no test framework, no linter, no CI, no git repo. All scripts are Bash with `set -euo pipefail`.

## Environment init: `lib/init.sh`

Every script (setup/config/install/standalone) locates the repo root itself and sources `lib/init.sh`. There are **no hardcoded absolute repo paths** — the repo may live anywhere.

The standard preamble (used by `dependencies_installer.sh:50` and the top of every `setup.sh`/`install.sh`):

```bash
ROOT_DIR="$SCRIPT_DIR"
while [[ ! -d "$ROOT_DIR/pkg-installer" && "$ROOT_DIR" != "/" ]]; do
    ROOT_DIR="$(dirname "$ROOT_DIR")"
done
[[ -f "$ROOT_DIR/lib/init.sh" ]] || { echo "Не найден корень проекта (маркер 'pkg-installer')." >&2; exit 1; }
source "$ROOT_DIR/lib/init.sh"
```

The repo root marker is a `pkg-installer/` directory. Before the preamble, scripts define `SCRIPT_DIR` from `dirname "${BASH_SOURCE[0]}"`.

`lib/init.sh` is idempotent (module guards `__*.sh`). It exports `ROOT_DIR`, `LIB_DIR` (from `BASH_SOURCE[0]`), then sources, in order: `core.sh` (exports `PKG_INSTALLER_DIR`, `CONFIGS_DIR`, `CACHE_DIR`, `TMP_DIR`, `LOG_DIR` default `$ROOT_DIR/log`, and `mkdir`-s them), `env.sh` (mkdir `$ROOT_DIR/bin`, prepends it to `PATH`, sets `LC_ALL/LANG=C.UTF-8`), `colors.sh`, `icons.sh`, `logging.sh` + `log_init` (`log_*`, `log_title`, `log_separator`), `utils.sh` (`command_exists` et al.), `path_helpers.sh` (`project_path`, `config_path`, `lib_path`).

To add a shared helper, put it in a new `lib/<name>.sh` with a `__<NAME>_SH` guard and source it from `lib/init.sh`.

## Package-install engine

`pkg-installer/dependencies_installer.sh` is the core. Pipeline: `parse_args -> ensure_prereqs -> validate_managers -> install_dependency_tree -> show_install_report`.

- **Managers**: only `pacman` and `yay` are registered/active (`dependencies_installer.sh:75-97`). To add a manager, create `pkg-installer/managers/<name>.sh` defining `pkg_exists_<name>` + `install_<name>`, source it, and call `register_manager`. Other managers (paru/apt/dnf/zypper) exist only as commented-out stubs.
- **Dependency files** are JSON with named blocks; each block has `packages[]` and optional `manager`/`enabled`. Both inherit down nested objects (`parser.sh:9-13`). Block names become dotted paths.
- **manager resolution** (`registry.sh:resolve_managers`): `auto` tries pacman first, then yay; a preferred manager (e.g. `"manager": "yay"`) is tried first, then the rest.
- Packages that no manager can resolve are logged per-run to `missingApps_<timestamp>.log` (dir controlled by `MISSING_DIR`, default `$SCRIPT_DIR`).
- Flags: `-f/--file FILE`, `-p/--prog PKG...`, `-n/--dry-run`, `-v/--verbose` (`--file` and `--prog` are mutually exclusive).
- Requires `jq` (installed by `pkg-installer/prereq.sh`, `PREREQ_PACKAGES` lives in `dependencies_installer.sh:32`) and `dialog`.
- `pkg-installer/prereq.sh` (formerly `bootstrap.sh`) checks/installs prereq packages, guarded by `ensure_prereqs`.

## Architecture / directory roles

- `configs/<name>/` — dotfile/tool setups, each a self-contained unit: `setup.sh` + `dependencies.json` (+ optional `config/`, `config.sh`, `modules/`).
- `configs/WMs/umbriel/` — Umbriel + Noctalia session. Base configs target a wide screen (3440x1440); narrow screens are handled by `config/umbriel/scripts/ui-adapt.sh`, which is deployed with the dotfiles and generates `~/.config/umbriel/generated/tuning.toml` (Noctalia floating panel sizes, included via `[include.optional]`). Noctalia scale/font adaptation lives in `configs/WMs/umbriel/noctalia-adapt.sh`: it generates `~/.config/noctalia/zz-adaptive.toml` (`[accessibility] ui_scale`/`font_scale`, `[shell] font_family`, per-monitor bar thickness/scale/margins) and is called from `setup.sh` and from `ui-adapt.sh`. `--watch` keeps it in sync on monitor hotplug and is started from `general.autostart`; `setup.sh` calls both scripts once after `deploy_config`. Never hand-edit the generated files. Umbriel's `dependencies.json` also installs `foot` (terminal), `mpv` (video), `imv` (images), `wl-clipboard`, plus `jq`/`python`/`xdg-utils` for the adapters and `setup-greeter.sh`; `setup.sh` (`configure_default_apps`) associates image/video MIME types via `xdg-mime` when their desktop files exist. Screenshots use Noctalia's built-in `noctalia msg screenshot-region|fullscreen|window` bound to `Print`/`Shift+Print`/`Alt+Print` in `config/umbriel/config.toml` (no grim/slurp/satty needed). Login is `greetd` + `noctalia-greeter` (Wayland): `greeter-config.toml` is the `/etc/greetd/config.toml` template, `setup-greeter.sh` (run via `sudo`, called by `setup.sh` when root) installs the greetd config, initializes `noctalia-greeter` state, writes `[cursor]` (`macOS`, 24 px, `/usr/share/icons`) into `/var/lib/noctalia-greeter/greeter.toml` and enables `greetd` while disabling `lightdm` (without stopping the current session); it does not remove XFCE/LightDM packages or user configs. Cursor theme is `macOS` from AUR package `apple_cursor` (added to Umbriel and GTK `dependencies.json`): `lib/screen_profile.sh` defines `SCREEN_CURSOR_THEME="macOS"`, `configs/gtk/adapt.sh` writes `gtk-cursor-theme-name`/`gtk-cursor-theme-size` to GTK 3/4 and gsettings `cursor-theme`/`cursor-size`, `config/umbriel/config.toml` sets `[input.cursor] theme = "macOS"` while `ui-adapt.sh` writes adaptive `[input.cursor] size` into `tuning.toml`, `config/environment.d/90-cursor.conf` (stowed to `~/.config/environment.d`) exports `XCURSOR_THEME`/`XCURSOR_SIZE`, and `configs/zsh/config/.zprofile` exports the same defaults for shell apps. Lock/suspend are key-only: `Mod+Shift+L` → `noctalia msg session lock`, `XF86Sleep` → `noctalia msg session lock-and-suspend`; Noctalia `[idle]` only turns the screen off after 600 s, auto-lock/auto-suspend stay disabled.
- `lib/screen_profile.sh` — shared screen profile and PPI calculation (wired through `lib/init.sh`): detects the active output from `umbriel outputs --json` with a `/sys/class/drm` fallback, picks the `wide`/`regular`/`compact` profile by logical width, and derives font/pad/cursor/scale values. Per-app `adapt.sh` scripts source it directly (they also run from `ui-adapt.sh --watch`), and `ui-adapt.sh` reuses the same profile functions. Each app's `setup.sh`/`install.sh` calls its own `adapt.sh`; `ui-adapt.sh` calls all of them on hotplug.
- Per-app adaptation: `programs/terminal/foot/adapt.sh` (`~/.config/foot/adaptive.ini`, included by `foot.ini`), `configs/gtk/adapt.sh` (`~/.config/gtk-{3,4}.0/settings.ini`), `programs/file-managers/nemo/adapt.sh` (gsettings: `WhiteSur-Dark` theme, `WhiteSur-dark` icons, `JetBrainsMono Nerd Font` font; zoom level left to Nemo). Nemo's `dependencies.json` also installs `xarchiver` (GTK3, native Wayland) with `7zip`/`unrar` instead of `file-roller`, and `setup.sh` (`configure_archive_apps`) binds archive MIME types to `xarchiver.desktop` via `xdg-mime`; `programs/dev/vscode/adapt.sh` (`~/.config/Code/User/settings.json`, `window.zoomLevel`; базовые минималистичные настройки из `programs/dev/vscode/config/Code/User/settings.json` разворачиваются через stow с `--no-folding`, существующий `settings.json` сохраняется в резервную копию, а `adapt.sh` пишет в цель симлинка), `programs/office/obsidian/adapt.sh` (`$VAULT_DIR/.obsidian/appearance.json`), `programs/browsers/helium/adapt.sh` (`~/.config/helium-browser-flags.conf`). Generated files must exist before first launch of the app. Font family is `JetBrainsMono Nerd Font` everywhere; GTK theme `WhiteSur-Dark`, icons `WhiteSur-dark`. `programs/dev/vscode/setup.sh` также устанавливает расширения из `programs/dev/vscode/extensions.txt` через `code --install-extension` (при `--dry-run` только выводит список).
- `programs/cli|dev|office/<name>/` — per-app setups, same pattern; `langs/*` also use `setup.sh` + `dependencies.json` with the same engine.
- `drivers/<name>/`, `managers/aur/` — device drivers and the AUR (yay) installer.
- `lib/` — shared shell libraries, wired through `lib/init.sh` (colors, icons, logging, utils, path helpers, env, core).
- `scripts/` — standalone utility scripts (`proxy-setup.sh`, `mount_disk.sh`) with the same preamble.
- `cache/`, `log/` — runtime scratch dirs (default `LOG_DIR` is `$ROOT_DIR/log`); safe to ignore.
- `builder/archinstall` — entrypoint of the separate EasyArch OS installer (interactive disk/menu tool), **not** part of the pkg-installer flow. It only resolves `SCRIPT_DIR`, sources the modules from `builder/lib/` and calls `main_installation`, so the whole `builder/` directory must be present. Modules: `core.sh` (globals, `PROJECT_ROOT`, banner), `ui.sh`, `pacman.sh`, `disk.sh`, `partition.sh`, `locale.sh`, `user.sh`, `aur.sh`, `hardware.sh`, `bootloader.sh`, `umbriel.sh` (copies the repo into the target user's `~/.local/share/easyarch` and runs the ready `configs/WMs/umbriel/setup.sh` / `setup-greeter.sh` inside `arch-chroot`), `desktop.sh` (includes the `28) Umbriel (WM, Wayland)` profile and greetd display manager), `kernel.sh`, `menus.sh`, `install.sh`; each has a `__<NAME>_SH` guard and is not run standalone. `builder/README.md` describes the EasyArch project.
- `test/test.sh` — a `dialog` menu mock, not a real test suite. There are no meaningful tests; verify changes by running the affected `setup.sh` with a dry-run (`-n`, expects to stop at `sudo`/`yay`).

## Conventions

- **Language**: script comments, log messages, and UI strings are in Russian (Cyrillic). Preserve this style; do not translate existing messages.
- **Standard setup.sh pattern**: preamble above → define `DEPENDENCIES_FILE="$SCRIPT_DIR/dependencies.json"` → run `"$PKG_INSTALLER_DIR/dependencies_installer.sh" --file "$DEPENDENCIES_FILE" "$@"` → then optional `"$SCRIPT_DIR/config.sh"` → then dotfiles via `stow`. Dotfiles use GNU stow: `[ -d "$SCRIPT_DIR/config" ] && stow -R -v -d "$SCRIPT_DIR" -t "$HOME/.config" config`. При `--dry-run` (`screen_args_have_dry_run "$@" && dry_run=true`) постобработка (stow, `config.sh`, `adapt.sh`, клонирование) пропускается. **Exception**: `configs/zsh` deploys from `config.sh` (per user, `stow -R -v -t "$HOME" config`), because its tree has `.zshrc`/`.zprofile` at the top level — target `~/.config` would be wrong there. It only deploys for explicitly passed users.
- Engine invocation inside a script must use `"$PKG_INSTALLER_DIR/dependencies_installer.sh"` (env-provided) — never an absolute path.
- Script entrypoints guard with `[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"`.
- Every script must remain Bash (globals like `declare -Ag MANAGERS`, namerefs are used). Don't convert to sh.
- `.env` at root is empty and unused. There is no environment bootstrap beyond `lib/init.sh`.