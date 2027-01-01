# TLD Vibe-Loader — mod loader for The Long Drive (Godot 4.8)

**TLD Vibe-Loader** is a startup mod loader for *The Long Drive* (Godot 4.8.stable, PCK embedded in the executable). It installs **entirely on the user side**, in `%APPDATA%\TLD` (`user://`): the Steam game folder is **never modified**, nor are the game's saves or settings. The install is one config file (`override.cfg`) and one `mod_loader\` folder, removed cleanly by one script. Version **0.2.2**.

> GitHub repository: [ChrisM-Pek/tld-mod-loader](https://github.com/ChrisM-Pek/tld-mod-loader) — release [v0.2.2](https://github.com/ChrisM-Pek/tld-mod-loader/releases/tag/v0.2.2): archive `TLD-Vibe-Loader-v0.2.2.zip`, `TLD-Vibe-Loader-Manager.exe`, `TLD-Vibe-Loader-Manager-0.2.2-x86_64.AppImage` (+ `.sha256`) and `SHA256SUMS.txt`.

## Features
- **Pure GDScript mods**: a folder with `mod.json` + `main.gd`, no PCK.
- **PCK mods**: override game files (scripts, data, resources) with `ProjectSettings.load_resource_pack`, mounted **before** the game loads its autoloads.
- **Native Mods menu**: a **Mods** button in the main menu and the pause menu. Not a mod: it lists the mods that expose a settings page (e.g. Grip Menu), registered with `ModLoader.register_mod_page(...)` — see [Native Mods menu](#native-mods-menu).
- **Bundled mods**: `grip_menu` (Grip Menu 1.2.0), `attach_everything` (1.4.0), `rocket_uzi` (Rocket Uzi 1.1.0) and three example mods — see [Bundled mods and examples](#bundled-mods-and-examples).
- **Logging**: `%APPDATA%\TLD\logs\mod_loader.log` and `godot.log`.
- **TLD Vibe-Loader Manager**: native GUI (Rust) for Windows and Linux (AppImage) to enable/disable and reorder mods, read loader status and logs, install/uninstall the loader and example mods, launch the game; UI in French for now (English planned) — see [TLD Vibe-Loader Manager](#tld-vibe-loader-manager).

## How it works
1. **Godot's override entry point.** The game declares `application/config/project_settings_override="user://override.cfg"`, so the engine merges `%APPDATA%\TLD\override.cfg` into `ProjectSettings` at startup. The installer adds:
   ```ini
   [autoload_prepend]
   ModLoader="*user://mod_loader/mod_loader.gd"
   ```
   `[autoload_prepend]` registers the `ModLoader` singleton **before every autoload of the game** — a standard engine mechanism; no game file is touched.
2. **Loading in `_init()` (two phases).** `mod_loader.gd` is a plain `extends Node` script whose `_init()` runs before the game's autoload scripts load. It scans `user://mods` (one folder per mod with a `mod.json`) and resolves the load order, then: **phase 1** mounts **all** mod PCKs in resolved load order with `ProjectSettings.load_resource_pack(path, true)` (`true` replaces files already loaded: later PCKs override earlier ones); **phase 2** loads the entry scripts and adds each as a `Mod_<id>` child of `ModLoader`. Entry scripts therefore always compile against the final overridden game scripts, whatever their `load_order`.
3. **Tree entry and `_ready()`.** Godot instantiates all autoloads, adds them to `/root`, then propagates `_ready()`:

   ```
   ModLoader._init() → game autoloads' _init() → _enter_tree → mod entry scripts' _ready()
   → ModLoader._ready() → game autoloads' _ready() → main scene
   ```

   Entry scripts' `_ready()` runs **before** the game's autoloads and the main scene. PCKs being mounted from `ModLoader._init()`, a `.gdc` + `.gd.remap` pair in a PCK replaces a game script (even an autoload) before the game loads it.
4. **Native Mods page.** At the end of `ModLoader._ready()` (after the mods' `_ready()`, before the game autoloads' `_ready()`), the loader adds the native page to the game's `Menu` autoload (`/root/Menu`) if present: `Menu.add_page("mods", "Mods", builder, 20, BOTH)` (mask `IN_GAME | IN_MAIN` read from the menu script, `3` by default; order `20`, right after Settings). Mods then register pages with `ModLoader.register_mod_page(...)`; the list may stay empty. Without `/root/Menu` (test projects) nothing is added and one INFO line is logged. `mods_loaded` is emitted **after** this installation.

In short: `override.cfg` → `[autoload_prepend]` → `ModLoader` before the game's autoloads → PCK mounts → entry scripts → native Mods page. **No game file is modified.** The game also stores its own settings in `override.cfg` and rewrites it cleanly; the loader's section and line are preserved (`docs\test-report.md`). Keep the file while mods should load; `install.ps1` restores it if needed.

## Requirements
- *The Long Drive* via Steam (Godot 4.8.stable, embedded PCK), on **Windows** or **Linux** (Windows build run through Proton, or a native Linux build).
- **Windows**: Windows PowerShell 5.1 (`powershell.exe`); `installer\install.ps1` targets PowerShell 5.1, source 100 % ASCII.
- **Linux**: `bash` and coreutils; `installer/install.sh` is the Linux counterpart of `install.ps1` (same options, automatic detection of the game's `user://` folder — see [Linux installation (Proton / native)](#linux-installation-proton--native)).
- Write access to the game's user folder (`%APPDATA%\TLD` under Windows or Proton, `~/.local/share/TLD` for a native Linux build) — **no administrator rights needed**.
- Only to **build PCK mods**: Godot 4.8 console and GDRE Tools (`docs\pack-tool.md`).

## Installation
From the repository root (or the extracted archive folder):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\installer\install.ps1" -WithExamples
```

`-ExecutionPolicy Bypass` avoids execution-policy blocks without changing system settings.

### `install.ps1` parameters
| Parameter | Effect |
|---|---|
| *(none)* | Installs the loader only. |
| `-WithExamples` | Also installs the example mods `hello_world`, `hello_menu`, `demo_override` into `mods\` (overwriting existing copies). |
| `-Root <path>` | Target user folder (default `%APPDATA%\TLD`); useful for draft-copy tests. |
| `-Uninstall` | Uninstalls the loader (see [Uninstallation](#uninstallation)). |
| `-Purge` | With `-Uninstall` only: also removes `mods\` and `logs\mod_loader.log`. |

### What installation does
- Copies **all** files from `loader\` into `%APPDATA%\TLD\mod_loader\` (created if needed, existing files overwritten).
- Creates `%APPDATA%\TLD\mods\` and `%APPDATA%\TLD\logs\` if missing.
- Updates `override.cfg`: adds `ModLoader="*user://mod_loader/mod_loader.gd"` under `[autoload_prepend]` (file or section created if needed), **preserves all other content**, backs the previous file up once to `override.cfg.bak`, writes UTF-8 without BOM; idempotent (never duplicates the line).
- With `-WithExamples`: replaces `mods\hello_world`, `mods\hello_menu` and (if present in the package) `mods\demo_override`.

Exit code `0` on success, `1` on error (`ERREUR : ...`); script output is in French.

### Alternative: the Manager
Download the standalone `TLD-Vibe-Loader-Manager.exe` asset, run it and click **« Installer le loader »** (*Install the loader*, orange banner shown while the loader is inactive), then **« Installer les mods d'exemple »** (*Install the example mods*) if no mod is installed; loader and example mods are embedded.

### Linux installation (Proton / native)
On Linux, use `installer/install.sh` — the bash counterpart of `install.ps1` (same behaviour, same French output, exit code `0`/`1`). The loader itself (`loader/mod_loader.gd`) and the mods are cross-platform; only the installer script differs.

```bash
bash installer/install.sh                      # loader only
bash installer/install.sh --with-examples      # + hello_world, hello_menu, demo_override
bash installer/install.sh --with-bundled       # + grip_menu, attach_everything, rocket_uzi
bash installer/install.sh --uninstall          # remove the loader (keeps mods and logs)
bash installer/install.sh --uninstall --purge  # + remove mods/ and logs/mod_loader.log
```

Requires `bash` (≥ 4.4) and coreutils; `python3` is only needed for `installer/test_override_parity.py`.

The game's `user://` folder (`config/use_custom_user_dir=true`, `custom_user_dir_name="TLD"`) is detected automatically:

| Game build | `user://` folder used |
|---|---|
| Windows build run through **Proton** (the Steam install on Linux) | `<steamapps>/compatdata/1017180/pfx/drive_c/users/steamuser/AppData/Roaming/TLD` |
| **Native Linux** build | `${XDG_DATA_HOME:-~/.local/share}/TLD` |

The Steam library is found from the usual Steam paths (`~/.local/share/Steam`, `~/.steam/steam`, Flatpak, `libraryfolders.vdf`). No game file is modified — the same `override.cfg` line and `mod_loader/` folder are created in the Proton prefix or in `~/.local/share/TLD`.

| Parameter | Effect |
|---|---|
| *(none)* | Installs the loader only. |
| `--with-examples` | Also installs the example mods `hello_world`, `hello_menu`, `demo_override` into `mods/` (overwriting existing copies). |
| `--with-bundled` | Also installs the bundled mods `grip_menu`, `attach_everything`, `rocket_uzi` into `mods/` (overwriting existing copies). |
| `--root <path>` | Target user folder (`user://`) instead of auto-detection. |
| `--game-dir <path>` | Game install folder (`.../steamapps/common/The Long Drive`) used to locate the Proton prefix (`compatdata/1017180`). |
| `--uninstall` | Uninstalls the loader. |
| `--purge` | With `--uninstall` only: also removes `mods/` and `logs/mod_loader.log`. |
| `-h`, `--help` | Shows usage. |

On the Linux/Proton setup, logs are in `<steamapps>/compatdata/1017180/pfx/drive_c/users/steamuser/AppData/Roaming/TLD/logs/` (`mod_loader.log`, `godot.log`). Details and tests: `docs/linux-installer.md`; automated tests: `installer/test_install.sh`.

### After installation
Launch the game **normally from Steam**; TLD Vibe-Loader starts with it. Then check `%APPDATA%\TLD\logs\mod_loader.log` (`%APPDATA%` is inside the Proton prefix on Linux; see above).

## Uninstallation
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\installer\install.ps1" -Uninstall
```

- Removes the `ModLoader` line from `override.cfg` (and the `[autoload_prepend]` header if empty; the file is deleted if nothing remains); other sections, keys and comments are preserved, `override.cfg.bak` is never touched.
- Deletes `%APPDATA%\TLD\mod_loader\`; **keeps** `mods\` and `logs\`.

To also remove the mods and the loader log, add `-Purge`:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\installer\install.ps1" -Uninstall -Purge
```

`-Purge` removes `mods\` and `logs\mod_loader.log` in addition; other game logs, settings and saves are not touched. `-Purge` alone (without `-Uninstall`) is refused (exit code 1). The Manager's **« Désinstaller le loader »** button equals `-Uninstall` (without `--purge`).

## Native Mods menu
TLD Vibe-Loader 0.2.0 adds a **Mods** entry to the game menu, in the **main menu** and the **pause menu** (in game via **Esc**), at order `20` (after Settings, before Credits and Developer tools). The loader provides it, **not a mod**: the Mods page never appears in `ModLoader.get_mods()`, `get_mod_count()`, the `mod_loader.log` mod count or the Manager's mod list, and creates no folder in `%APPDATA%\TLD\mods\`.

The page lists the loaded mods that registered a settings page: a button per page (title, description as tooltip) with an info line `<mod name> v<version> — <description>`, and the counter `N mod(s) avec réglages sur M chargé(s)` (*N mod(s) with settings out of M loaded*); with no page, `Aucun mod avec des réglages pour le moment.` (*No mod with settings for now*) and a hint. Clicking an entry opens the mod's page inside the Mods page, with its title and a `← Retour` (*Back*) button; `Menu.current_page()` stays `"mods"`. Built-in strings are French; titles come from the mods.

A mod registers its page with `ModLoader.register_mod_page(...)`:

```gdscript
ModLoader.register_mod_page("my_mod", "My mod", Callable(self, "_build_page"), {
	"order": 50,
	"description": "My mod's settings.",
})
```

Rules: [Add a settings page to the Mods menu](#add-a-settings-page-to-the-mods-menu), [ModLoader API](#modloader-api); details: `docs\mods-menu.md` (French).

## Writing a mod
A mod is a **subfolder of `%APPDATA%\TLD\mods\`**; the folder name is the mod **id** (used by `get_mod(id)`, dependencies and the `Mod_<id>` node name). It must contain a `mod.json`; a pure GDScript mod is just `mod.json` + `main.gd`:

```
%APPDATA%\TLD\mods\my_mod\
├─ mod.json
└─ main.gd
```

### `mod.json`
All keys are **optional** (folder name = id). Unknown keys are ignored; a wrong type logs a `WARN` and falls back to the default; a missing or invalid `mod.json` skips the mod, with the reason in the log.

| Key | Type | Default | Role |
|---|---|---|---|
| `name` | string | folder id | Human-readable name. |
| `version` | string | `"0.0.0"` | Mod version. |
| `author`, `description` | string | `""` | Author, description (default page description). |
| `enabled` | bool | `true` | `false`: mod skipped (logged); dependent mods are skipped too. |
| `load_order` | number | `0` | Ascending: a higher value loads later and its PCKs override earlier ones. Ties sorted by id. |
| `dependencies` | string array | `[]` | Mod ids that must load **before** this one; missing/disabled/failed dependency or cycle → mod skipped (`ERROR` log). |
| `pck` | string or string array | absent / empty | PCK paths **relative to the mod folder**, mounted in order. Absent or empty: all `*.pck` at the mod root, auto-discovered, sorted by name. |
| `entry` | string | `"main.gd"` if present | Entry GDScript (relative), must `extends Node`. Absent: `main.gd` if present. `""`: no entry (PCK/data-only mod). |

### Minimal `main.gd`
```gdscript
extends Node


func _ready() -> void:
	ModLoader.log("My mod starts before the game's autoloads!")
```

The loader instantiates the script as node `Mod_<id>` under the `ModLoader` autoload. The world is not loaded yet: initialize, log or register things; for the game scene, wait for a signal or use `call_deferred()` / `get_tree().process_frame`.

### Lifecycle and hooks
| Moment | When | `ModLoader` global | Notes |
|---|---|---|---|
| `_init()` | Instantiating the script, during `ModLoader._init()`. | **No** | Not in the tree (`get_tree()` is `null`). Avoid. |
| `mod_loaded(info: Dictionary)` | Optional hook, right after the node is added, during `ModLoader._init()`. | **No** | `info` = mod info (same fields as `get_mod(id)`). Use `print()` or `call_deferred()`. |
| `_enter_tree()` | Node enters the tree. | Yes | Game autoloads not ready yet. |
| `_ready()` | **Before** the game autoloads' `_ready()` and the main scene. | Yes | Recommended place for the API and `user://` files. |

### Load order and dependencies
- Sorted by `load_order` **ascending**, then **id** on ties; deterministic: each step loads the first ready mod in `(load_order, id)` order, after **all** its `dependencies`. A missing, disabled (`enabled: false`) or failed dependency (invalid manifest, unreadable PCK, …), or a cycle, skips the mod with an `ERROR` log.
- A later mod (higher `load_order`) **overrides** files of earlier mods.

### ModLoader API
| Member | Role |
|---|---|
| `ModLoader.LOADER_VERSION` | Loader version (`"0.2.2"`). |
| `ModLoader.MODS_MENU_ID`, `MODS_MENU_TITLE`, `MODS_MENU_ORDER` | Id (`"mods"`), title (`"Mods"`), order (`20`) of the native game-menu page. |
| `ModLoader.log(message: String, level: String = "INFO")` | Writes `[HH:MM:SS] [LEVEL] message` to `user://logs/mod_loader.log` and prints `[TLD Vibe-Loader] ...`; levels `"INFO"`, `"WARN"`, `"ERROR"`. |
| `ModLoader.get_mods() -> Array` | Copy of the loaded mods' info dictionaries, in load order. |
| `ModLoader.get_mod(id: String) -> Dictionary` | One mod's info dictionary, or `{}`. |
| `ModLoader.is_mod_loaded(id: String) -> bool` | Whether the mod is loaded. |
| `ModLoader.get_mod_count() -> int` | Number of loaded mods. |
| `ModLoader.register_mod_page(mod_id: String, title: String, builder: Callable, options: Dictionary = {}) -> bool` | Registers (or replaces) the settings page of `mod_id` (a loaded mod). `options`: `order` (default `50`), `description` (default: manifest description); empty `title` → manifest name. `false` + `WARN` on empty id, unknown/unloaded mod or invalid builder. Emits `mod_pages_changed`. |
| `ModLoader.unregister_mod_page(mod_id: String) -> bool` | Removes the mod's page; `true` if it existed (emits `mod_pages_changed`), `false` otherwise. |
| `ModLoader.has_mod_page(mod_id: String) -> bool` | Whether the mod registered a page. |
| `ModLoader.get_mod_pages() -> Array` | Copies of the pages, without the builder: `mod_id`, `title`, `description`, `order`, `mod_name`, `mod_version`; sorted by `order`, then `title` (case-insensitive), then `mod_id`. |
| `signal mods_loaded(mods: Array)` | Emitted at the end of `ModLoader._ready()`, after all mods loaded, their entry `_ready()` ran and the native Mods page was installed. |
| `signal mod_pages_changed()` | Emitted when a settings page is registered, replaced or removed. |

Mod info fields (`get_mod`, `mod_loaded` argument, elements of `get_mods`): `id` (folder name); `name`, `version`, `author`, `description` (from `mod.json`); `dir` (e.g. `user://mods/hello_world`); `abs_dir` (absolute); `load_order` (numeric); `pck` (mounted PCKs, relative paths); `entry` (relative entry path, `""` if none); `order` (load position, 0 = first, `-1` until registered).

### Add a settings page to the Mods menu
```gdscript
ModLoader.register_mod_page("my_mod", "My mod", Callable(self, "_build_page"), {
	"order": 50,
	"description": "My mod's settings.",
})

func _build_page() -> Control:
	var box := VBoxContainer.new()
	# ... game controls (SettingRow, ...) or standard Godot controls ...
	return box
```

- Only **loaded mods** can register a page (`mod_id` = mod id, the folder name, as in `get_mods()`).
- `builder` is called **with no arguments** each time the page opens and must return a `Control`; the hub adds the page title and the `← Retour` button. Otherwise the page shows an error label and a `WARN` is logged. If the returned `Control` defines `on_shown()`, it is called on opening.
- **One page per mod**: registering again replaces the previous page. Mods without a registration are not listed; the native Mods page is never a mod.
- `options` (optional): `order` — default `50` (ascending; ties by title, case-insensitive, then `mod_id`); `description` — default the manifest `description` (info line and tooltip). Empty `title` → manifest `name` (then the id).
- The page opens **inside** the Mods page (`Menu.current_page()` stays `"mods"`). `unregister_mod_page(mod_id)` removes the page for dynamic pages; the list refreshes on `mod_pages_changed` and each time the Mods page is shown. Register from `_ready()` or later.
- Works without `/root/Menu` (test projects): nothing is displayed, but `register_mod_page` / `has_mod_page` / `get_mod_pages` work. Real example: `mods\grip_menu\main.gd` (`_register_page`). Details: `docs\mods-menu.md` (French).

### Overriding game files with a PCK
A file in a PCK **at the same `res://` path as a game file replaces it** (PCKs mount with `load_resource_pack(path, true)`). For `.gd` scripts the tool compiles them to `.gdc` + `.gd.remap`: that pair replaces the game's compiled script (even an autoload) before it loads.

1. Mirror the `res://` tree under a source folder, e.g. `my_mod\src\addons\alapok_human\humans.gd` to override `res://addons/alapok_human/humans.gd`.
2. Build the PCK:

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File ".\tools\pack_mod.ps1" -Src ".\my_mod\src" -Out ".\my_mod\mod.pck"
   ```

   `-Src`: folder to pack (becomes the PCK's `res://` tree); `-Out`: `.pck` to produce; `-NoCompile`: pack as-is (no `.gd.remap`); `-GodotPath` / `-GdrePath`: Godot 4.8 console and GDRE Tools (defaults `E:\godot\godotengine\Godot_v4.8-stable_win64_console.exe`, `E:\godot\tools\gdre\gdre_tools.exe`, or `TLD_GODOT` / `TLD_GDRE`); `-Bytecode`: default `4.8.0`. Full details: `docs\pack-tool.md` (French).
3. Put `mod.pck` at the mod root (auto-discovered) or declare it: `"pck": "my_file.pck"` or a list, e.g. `["base.pck", "patch.pck"]`, mounted in order.
4. Restart the game: PCKs mount at startup, in load order; later mods override earlier ones.

## Bundled mods and examples
Three full mods ship with the repository; three small example mods are installed by `-WithExamples` (or the Manager's **« Installer les mods d'exemple »** button). **`-WithExamples` installs the three examples only**: `attach_everything`, `grip_menu` and `rocket_uzi` must be copied by hand into `%APPDATA%\TLD\mods\`.

> **Game update of 31/12/2026**: the bundled mods `attach_everything` 1.4.0, `grip_menu` 1.2.0 and `rocket_uzi` 1.1.0 are re-merged on the 31/12/2026 game scripts (PCK `2026/12/31`) and replace `vehicle.gd`, `vehicle_surfaces.gd`, `tld_firearm.gd`, `tld_start_items.gd`, `tld_attach.gd` and `tld_attachable.gd`. The previous versions (1.3.4 / 1.1.0 / 1.0.0) no longer load with that game build. See [docs/releases/v0.2.2.md](docs/releases/v0.2.2.md).

### `attach_everything` 1.4.0 — PCK mod
**Attach Everything** (`mods\attach_everything\`, `load_order: 20`) is a GDScript port of Kuri's Unity mod *Mount Anything Everywhere*: **any object** becomes attachable like the pallet (raklap), by overriding `tld_start_items.gd`, `tld_attach.gd` and `tld_attachable.gd` (`.gdc` + `.gd.remap`).

- In game: **G** attaches the held object to the aimed target (vehicle, wall, ground, other object); empty-handed **G** detaches the nearest attached object; **RShift+R** cycles the snap point (**Closest point** → Origin → Flat); **R** toggles collision for the held object. Attachments are saved; attached objects no longer collide with their carrier vehicle or block its wheel raycasts.
- Details, history and tests: `docs\attach-everything.md`, `docs\attach-everything-test.md`, `mods\attach_everything\README.md`.

### `grip_menu` 1.2.0 — GDScript + PCK mod
**Grip Menu** (`mods\grip_menu\`, `load_order: 15`) tunes vehicle grip and surfaces live. Its `mod.pck` overrides `res://addons/alapok_vehicle/vehicle_surfaces.gd` (the 12-surface table becomes the mutable `KINDS`) and `res://addons/alapok_vehicle/vehicle.gd` (13 constants become `static var`s).

- **79 settings**: *Surfaces* (12 surfaces × 5 parameters: grip, side grip, spin grip, rolling resistance, spray), *Sable & dérive* (speed-dependent sand firmness, drift, burnout), *Véhicules & pneus* (per-vehicle multipliers, `dig_in_sand` / `power_oversteer` modes, tire wear). Applied immediately, saved in `%APPDATA%\TLD\settings.cfg` under `[grip]`.
- **Opening**: **Mods** → **« Grip & surfaces »**, from the main menu or the pause menu (**Esc**); needs loader **0.2.0+**, with loader 0.1.0 it falls back to its old direct pause-menu page (`Menu.add_page("grip", …, 15, Menu.IN_GAME)`).
- **Page strings are French**: tabs `Surfaces`, `Sable & dérive`, `Véhicules & pneus`; footer button **« Réinitialiser Grip »** (*Reset Grip* — click once, confirm within 3 s). Details: `mods\grip_menu\README.md`, `docs\grip-menu.md`; tests: `docs\grip-menu-test.md`.

### `rocket_uzi` 1.1.0 - GDScript + PCK mod
**Rocket Uzi** (`mods\rocket_uzi\`, `load_order: 30`) adds an automatic **Uzi that fires rockets**, spawned directly in the starting house: the gun (30-rocket magazine loaded) and 2 full spare magazines appear on the start-house table once per save (key `RocketUziStart` in `tld_things`, no override of `tld_start_items.gd`). Compact blue-steel procedural model (92 built-in meshes, red rocket tip and barrel band), reload with `geppityu_ammo` magazines (look at a magazine, press **R**). Rockets fly at 55 m/s (4 s lifetime) and explode on impact: **5 m radius**, 300 falloff damage to creatures, breakables, glass, prop/vehicle impulses, **no player damage**. Its `mod.pck` overrides only `res://addons/tld_items/tld_firearm.gd` (item kind `rocket_uzi` + network layer). **Multiplayer sync**: shooter-authoritative ghost rockets for other peers, host-authoritative blast effects and deduplicated explosion FX on every peer (RPCs `_rocket_fire_remote`, `_rocket_exploded_request`, `_rocket_blast_remote` on `Firearm`). Tested in real game: solo 79/79 headless + 85/85 windowed, two-process multiplayer 62/62 host + 14/14 client (two identical runs).
- Details, tests and evidence: `docs\rocket-uzi.md`, `docs\evidence\rocket_uzi\`, `mods\rocket_uzi\README.md`.

### Example mods
| Mod | Kind | What it shows |
|---|---|---|
| `hello_world` | GDScript | Logs that it runs before the game's autoloads, reads its info (`get_mod`), uses the `mod_loaded` hook, writes `loaded_marker.txt`. |
| `hello_menu` | GDScript | Adds an orange **Hello World** label below the game title in the main menu (`Menu` autoload). |
| `demo_override` | PCK | Overrides the `Humans` autoload (`res://addons/alapok_human/humans.gd`) to add one log line; `load_order: 10`, no entry script; source: `examples\demo_override\`. |

## TLD Vibe-Loader Manager
**TLD Vibe-Loader Manager** (version **0.2.2**) is a native companion app written in Rust (sources in `manager/`), available as `dist\TLD-Vibe-Loader-Manager.exe` on Windows and as `dist/TLD-Vibe-Loader-Manager-0.2.2-x86_64.AppImage` on Linux (built with `manager/build_appimage.sh`). The standalone executable embeds loader 0.2.2 and the three example mods: no `install.ps1` or PowerShell needed. **The interface is currently in French; an English UI is planned.** It works on the game's `user://` folder (`%APPDATA%\TLD`, or `--root <dir>`):

- **Mods**: enables/disables (`enabled`), reorders with `[−]` / `[+]` (`load_order`), shows effective order, dependency warnings and status (`Chargé #N`, `Désactivé`, `Ignoré : raison`).
- **Loader**: badge `Actif v0.2.2` or orange « Loader inactif » banner, buttons **« Installer le loader »**, **« Réinstaller le loader »**, **« Désinstaller le loader »** (= `install.ps1 -Uninstall`) and **« Installer les mods d'exemple »** (when no mod is installed); reports in « Sortie de la dernière installation ».
- **Logs, folders, launch**: tail of `logs\mod_loader.log`, open `mods\` / `logs\`, **« Lancer The Long Drive »** and **« Via Steam »** (`steam://rungameid/1017180`).

CLI options: `--root <dir>`, `--install-loader [--with-examples]`, `--uninstall-loader [--purge]`, `--selftest` (draft copies only: rewrites one `mod.json`), `--launch-game`, `--version` (`tld-vibe-loader-manager 0.2.2`), `--out <file>`. `--selftest`, `--launch-game`, `--install-loader` and `--uninstall-loader` are mutually exclusive; `--with-examples` requires `--install-loader`, `--purge` requires `--uninstall-loader` (invalid combination → exit code 2).

Build (Rust stable, `Cargo.lock` provided; `eframe 0.38`, `serde`, `serde_json`):

```powershell
cd .\manager
cargo build --release --locked     # or: manager\build.ps1 (build + copy to dist\)
```

`dist\` and `manager\target\` are **not tracked by git**. Interface, configuration, tests: `docs\manager.md` (French).

Linux build / AppImage (Rust stable, `Cargo.lock` provided; `cargo`, `rsvg-convert`, `curl`; `linuxdeploy` and `appimagetool` are downloaded on first run into `manager/target/appimage-tools/`):

```bash
cd manager
cargo test --locked
./build_appimage.sh    # -> ../dist/TLD-Vibe-Loader-Manager-0.2.2-x86_64.AppImage (+ .sha256)
```

On Linux the manager auto-detects the game in the Steam libraries (`libraryfolders.vdf`, `~/.steam/steam`, Flatpak) and the `user://` folder (`compatdata/1017180/pfx/drive_c/users/steamuser/AppData/Roaming/TLD` for the Windows build under Proton, `${XDG_DATA_HOME:-~/.local/share}/TLD` for a native build). A Windows build of the game is launched via Steam (Proton), a native Linux build directly; folders open with `xdg-open`. The AppImage relies on the system windowing/graphics libraries (X11, Wayland, OpenGL/Vulkan), as usual on desktop Linux.

## Files and folders
### Repository
```
tld-mod-loader\
├─ installer\install.ps1      # install / uninstall script (Windows, PowerShell 5.1)
├─ installer\install.sh       # Linux install / uninstall script (bash; Proton and native)
├─ installer\test_install.sh  # automated tests of install.sh (temporary folders only)
├─ installer\test_override_parity.py # differential test: override.cfg logic vs install.ps1
├─ loader\mod_loader.gd       # the loader (autoload ModLoader) → %APPDATA%\TLD\mod_loader\
├─ manager\                   # Rust sources of TLD Vibe-Loader Manager (Windows + Linux)
│  ├─ build_appimage.sh       # Linux build + AppImage (linuxdeploy + appimagetool) → dist/
│  ├─ tld-vibe-loader-manager.desktop, assets\tld-vibe-loader-manager.svg
├─ mods\
│  ├─ attach_everything\      # bundled PCK mod (mod.json, mod.pck, src\, README.md)
│  ├─ grip_menu\              # bundled GDScript + PCK mod: Grip & surfaces page
│  ├─ rocket_uzi\              # bundled GDScript + PCK mod: Rocket Uzi (start house + multiplayer sync)
│  ├─ hello_world\            # example mod, plain GDScript
│  └─ hello_menu\             # example mod: "Hello World" label in the main menu
├─ examples\demo_override\    # example PCK mod overriding a game script
├─ tools\pack_mod.ps1, pck_packer.gd   # PCK builder (.gdc + .gd.remap) and Godot helper
├─ docs\                      # technical docs (French) and test evidence
├─ CREDITS.md, LICENSE, README.md
└─ dist\                      # build output (not tracked): TLD-Vibe-Loader-Manager.exe
```

### User folder `%APPDATA%\TLD\` (= `user://`)
> On Linux: inside the Proton prefix (`<steamapps>/compatdata/1017180/pfx/drive_c/users/steamuser/AppData/Roaming/TLD`) for the Windows build, or `~/.local/share/TLD` for a native Linux build.

```
%APPDATA%\TLD\
├─ override.cfg               # installer-written ([autoload_prepend] ModLoader line); override.cfg.bak backup
├─ vibe_manager.json          # Manager configuration (game path, ...)
├─ mod_loader\mod_loader.gd   # the loader
├─ mods\<id>\                 # one folder per mod; folder name = mod id (mod.json, optional main.gd / *.pck)
├─ logs\
│  ├─ mod_loader.log          # loader and mods log (rewritten on every launch)
│  └─ godot.log               # Godot engine log (console output, script errors)
└─ settings.cfg, saves\, ...  # game files: never modified by TLD Vibe-Loader
```

A `.pck` placed directly in `%APPDATA%\TLD\mods\` is **not** loaded: PCKs belong inside a mod folder (auto-discovered at the mod root, or declared in its `mod.json`). `override.cfg` after installation (other content is kept):

```ini
[autoload_prepend]
ModLoader="*user://mod_loader/mod_loader.gd"
```

## Logs and troubleshooting
| File | Content |
|---|---|
| `%APPDATA%\TLD\logs\mod_loader.log` | Loader and mods log (`ModLoader.log`), **rewritten on every launch**: `[HH:MM:SS] [INFO\|WARN\|ERROR] message` — version, scan, mods found/skipped, load order, PCKs, entries, Mods page, settings pages, final count. |
| `%APPDATA%\TLD\logs\godot.log` | Godot engine log: console output (mod `print()`, `[TLD Vibe-Loader] ...`), script and loader errors. |

- **Mod not loaded** — folder directly under `%APPDATA%\TLD\mods\`, valid `mod.json`, `enabled` not `false`, `dependencies` loaded, `entry` (or `main.gd`) present; the exact reason is in `mod_loader.log`.
- **No Mods button / mod not listed** — needs loader 0.2.0+ (check `LOADER_VERSION` in the log banner); without `/root/Menu` no page is installed; a mod is listed only after a successful `register_mod_page()`.
- **A bundled mod disables itself** (`ERROR` in the log, no page) — its `mod.pck` is missing or overridden by another mod: restore it and check the load order; with loader 0.2.0 or older, an early pure-GDScript mod referencing game classes could leave a later mod's PCK override inactive — update to loader **0.2.1+** (all PCKs are mounted before any entry script loads).
- **PCK override not applied or broken after a game update** — PCKs mount at startup only: restart the game and look for `PCK monté`. Overrides target the game build they were compiled against; rebuild or disable the mod.
- **Disable mods** — `"enabled": false` in `mod.json` (or the Manager) or remove the folder; dependent mods are skipped too. To disable everything without uninstalling, rename or remove `override.cfg` (re-run `install.ps1` to restore it).
- **Loader script missing or broken** — the game still starts, **without mods** (error in `godot.log`): reinstall the loader. `Aucun mod à charger` is normal when `mods\` has no valid mod folder.
- **Mod settings** (e.g. `[grip]` in `settings.cfg`) are stored by the mods and survive uninstalling the loader: reset them in the mod's page or edit the section. `override.cfg.bak` is the pre-install copy of `override.cfg`.

## Limitations
- **The Mods menu only hosts settings pages**: no enable/disable or reorder there (Manager or `mod.json`); one page per mod; no automatic UI from `Settings.define` (mods build their own `Control`); registry rebuilt each launch; no multiplayer sync.
- **No hot reload or unload**: mods and PCK overrides apply at the next launch. The `ModLoader` global is unavailable in `_init()` and `mod_loaded()`.
- **No conflict detection**: two mods overriding the same game script or file → the last one in load order wins.
- **Trust-based**: no PCK encryption/signing, no merge with the game's PCK, no duplicate-path check; `dependencies` are local folder ids (no download or version manager).
- **PCK tooling handles scripts only**: scenes, textures, shaders and `.import` files are packed as-is (exported scenes need an adapted `.tscn.remap`, see `docs\pack-tool.md`).
- **Game-specific**: bundled mod overrides are tied to the game build they were compiled against (currently the game update of 31/12/2026: `vehicle.gd`, `vehicle_surfaces.gd`, `tld_firearm.gd`, `tld_start_items.gd`, `tld_attach.gd`, `tld_attachable.gd` re-merged on the 31/12/2026 game sources); Grip Menu settings are local, `dig_in_sand` is visual/sound only. **Windows and Linux**: the Manager is shipped as a Windows `.exe` and can be built as a Linux AppImage with `manager/build_appimage.sh` (Linux launch of the Windows build goes through Steam/Proton, without PID tracking); the loader, mods and PCK overrides are cross-platform.

## Documentation
Detailed documentation is in **French** (`docs\`):
- [docs/mods-menu.md](docs/mods-menu.md) — native Mods menu and mod settings pages (implementation, API, `ModsPage`, limits).
- [docs/mods-menu-test.md](docs/mods-menu-test.md) — in-game test report: Mods menu and settings pages (173/173 checks PASS, 4 runs + sanity).
- [docs/loader-tests.md](docs/loader-tests.md) — loader unit tests (headless mock project).
- [docs/grip-menu.md](docs/grip-menu.md) — Grip Menu: PCK overrides, page, 79 settings, physics.
- [docs/grip-menu-test.md](docs/grip-menu-test.md) — Grip Menu in-game test report (v1.0.0 page placement; settings unchanged in 1.1.0).
- [docs/rocket-uzi.md](docs/rocket-uzi.md) - Rocket Uzi: weapon, start-house spawn, explosion, multiplayer sync (host + client tests, evidence).
- [docs/attach-everything.md](docs/attach-everything.md) — Attach Everything: original Unity mod analysis, attach system, patched scripts, history.
- [docs/attach-everything-test.md](docs/attach-everything-test.md), [docs/attach-everything-repro.md](docs/attach-everything-repro.md) — in-game tests and bug reproduction notes.
- [docs/linux-installer.md](docs/linux-installer.md) — Linux installer (`install.sh`): auto-detection (Proton / native), options, tests.
- [docs/manager.md](docs/manager.md) — TLD Vibe-Loader Manager: interface, configuration, tests, Linux port and AppImage.
- [docs/pack-tool.md](docs/pack-tool.md) — `pack_mod.ps1`: GDRE compilation, remaps, limits.
- [docs/game-architecture.md](docs/game-architecture.md) — game architecture, autoloads, embedded PCK, `override.cfg`.
- [docs/reverse-engineering.md](docs/reverse-engineering.md) — binary and script reverse engineering.
- [docs/test-report.md](docs/test-report.md) — overall integration test report.
- [docs/releases/v0.2.2.md](docs/releases/v0.2.2.md) — release notes (bundled mods for the game update of 31/12/2026; previous: [v0.2.1](docs/releases/v0.2.1.md), [v0.2.0](docs/releases/v0.2.0.md), [v0.1.0](docs/releases/v0.1.0.md)).
- [docs/evidence/](docs/evidence/) — test evidence (integration logs/captures, `manager-*.png`, `attach_ev/`, `grip_ev/`, `grip_order_ev/` (0.2.1 in-game PCK order test), `mods_ev/`, `rocket_uzi/`).

## Credits and license
- **GodotModLoader** ([GodotModding/godot-mod-loader](https://github.com/GodotModding/godot-mod-loader), CC0 1.0) — conceptual inspiration (JSON manifest per mod folder, dependencies, load order, entry script); **no source code was copied**.
- **GDRE Tools / gdsdecomp** ([GDRETools/gdsdecomp](https://github.com/GDRETools/gdsdecomp), MIT) — external tool, not bundled; used for the documented reverse engineering and by `pack_mod.ps1` to compile PCK scripts to `.gdc`.
- **Kuri — *Mount Anything Everywhere*** — original Unity mod idea behind `attach_everything`, rewritten in GDScript without Unity code.
- **Godot Engine 4.8** (MIT) — engine of the game, the PCK helper and the tests; **eframe/egui 0.38, serde, serde_json** (MIT OR Apache-2.0) for the Manager. Full list: [CREDITS.md](CREDITS.md).
- ***The Long Drive*** — game and scripts belong to their authors; TLD Vibe-Loader is an **unofficial, unaffiliated** project. Decompiled game scripts in `examples\demo_override\src\` and `docs\` are included for study and interoperability only. Author: Chris (`ChrisM-Pek`), 2026.

License: **Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International (CC BY-NC-SA 4.0)** — see [LICENSE](LICENSE). You may fork, modify and share with attribution and an indication of changes; **no commercial use**; derivative works under the same license; third-party components keep their own licenses.
