# Validation réelle — correctif ordre de chargement (TLD Vibe-Loader 0.2.1) avec les mods réels

- **Date** : 2026-12-28 (soir), machine Windows de Chris, installation live `%APPDATA%\TLD` (`C:\Users\Chris\AppData\Roaming\TLD`)
- **Dépôt** : `E:\godot\tld-mod-loader` (loader repo = 0.2.1, `loader\mod_loader.gd`, SHA-256 `A493F078FE381EFF01DAA465D9D6CA457C3AFC8F157C2BC9A610FC1CEB276887`, 39 812 octets, `const LOADER_VERSION := "0.2.1"`)
- **Répertoire de travail** : `E:\godot\work\grip_order_ev\` (backup, test_mod, scripts, out, aside)
- **Preuves** : `E:\godot\tld-mod-loader\docs\evidence\grip_order_ev\`
- **Exécutable** : `C:\Users\Chris\AppData\Local\Temp\opencode\tld_sandbox\TheLongDrive.exe` (Godot 4.8-stable official, headless)
- **Résultat** : **`RESULT: 43/43 PASS, 0 FAIL`** (deux runs headless identiques), aucun `[ERROR]` dans `mod_loader.log`, aucun `SCRIPT ERROR` / `Parse Error` / `ERROR` dans `godot.log` du run 2.

---

## 1. Bug reproduit avant correctif (loader 0.2.0 en place)

État live au départ (relevé à 23:07:00, avant sauvegarde) :

- `mod_loader\mod_loader.gd` : `1FE493774EE4A3AEE8F786A0522BAB3ABA45D19F2FDB8A7D6E37C7C872020DEE`, 37 616 octets, `const LOADER_VERSION := "0.2.0"`.
- `mods\` : `attach_everything` (1.3.4, load_order 20), `grip_menu` (1.1.0, load_order 15, entrée main.gd), `rocket_uzi` (1.0.0, load_order 30, entrée main.gd), `usure_pneus` (1.0.0, load_order 0, entrée main.gd, GDScript pur), **et un 5e dossier non annoncé dans la consigne : `rocket_uzi_test`** (1.0.0, load_order 100, entrée main.gd, mod de test temporaire d'un autre harnais `work\rocket_uzi_ev`). Aucun `grip_menu.zip` à la racine de `mods\`.
- `usure_pneus\mod.json` : `"load_order": 0`, `"enabled": true`, `"entry": "main.gd"` (inchangé, hash `2B012C584680421E0D0073CBCEE9C2BD7337DB32B4DBD7B2381B7F597D8D629F`).

Extrait du `%APPDATA%\TLD\logs\mod_loader.log` du run 0.2.0 précédent (lus à 23:07:00, avant écrasement par le staging) :

```
[23:06:48] [INFO] TLD Vibe-Loader 0.2.0 - Godot 4.8-stable (official)
[23:06:48] [INFO] Analyse de 5 dossier(s) de mods dans C:/Users/Chris/AppData/Roaming/TLD/mods
[23:06:48] [INFO] Ordre de chargement résolu : usure_pneus, grip_menu, attach_everything, rocket_uzi, rocket_uzi_test
[23:06:48] [INFO] Mod 'usure_pneus' : entrée 'main.gd' chargée (noud 'Mod_usure_pneus')
[23:06:48] [INFO] Mod 'usure_pneus' (Usure des pneus v1.0.0) chargé [1/5]
[23:06:48] [INFO] Mod 'grip_menu' : PCK découverts automatiquement : mod.pck
[23:06:48] [INFO] Mod 'grip_menu' : PCK monté 'mod.pck' (C:/Users/Chris/AppData/Roaming/TLD/mods/grip_menu/mod.pck)
...
[23:06:49] [INFO] 5 mod(s) chargé(s) sur 5 dossier(s)
[23:06:53] [ERROR] Grip Menu : mod.pck manquant ou surcharge inactive - mod désactivé.
```

L'entrée `usure_pneus` (load_order 0, types `Vehicle`/`VehicleWheel`) était compilée avant le montage du PCK de `grip_menu` : `VehicleSurfaces.KINDS` restait le `const` d'origine (lecture seule) et `grip_menu._setup()` (exécuté à la fin de la 1re frame, ~23:06:53) journalisait l'erreur. Le même message apparaît dans les logs 0.2.0 rotatés `godot2026-12-28T23.06.47.log`, `23.09.40.log`, `23.10.32.log`, `23.11.06.log` et dans la copie `baseline_0.2.0_windowed_rocket_uzi_ev_godot.log` (run fenêtré 0.2.0 du harnais rocket_uzi_ev, 23:10:32–23:11:06).

---

## 2. Sauvegarde (23:07:35)

`scripts\backup.ps1` — `work\grip_order_ev\backup\` : 47 fichiers :

- `mods\` complet (24 fichiers : attach_everything 6, grip_menu 3, rocket_uzi 9, rocket_uzi_test 2, usure_pneus 4)
- `saves\` complet (20 fichiers : 10 .save + 10 .jpg)
- `mod_loader\mod_loader.gd` (0.2.0, hash ci-dessus), `settings.cfg`, `override.cfg`

`work\grip_order_ev\state_before.txt` : SHA-256 + taille + mtime de chaque fichier + processus. Aucun processus `TheLongDrive` au moment du backup (arrêté à 23:07:0x par `Stop-Process`, PID 36164, comme demandé). Aucun processus Manager en cours à 23:07:35 (le `TLD-Vibe-Loader-Manager` PID 28768 vu à 23:07:04 avait quitté de lui-même entre-temps ; il n'a jamais été ciblé).

Points notables :

- `settings.cfg` contenait déjà `skip_main_menu=true` sous `[game]` (posé par un harnais antérieur, pas par cette passe ; vérification idempotente de `install.ps1` : « déjà présent »). Il est restauré tel quel depuis le backup.
- Le backup inclut `rocket_uzi_test` (état réel de l'installation).

---

## 3. Staging loader 0.2.1 + mod de test (23:10:5x, `scripts\install.ps1`)

- `%APPDATA%\TLD\mod_loader\mod_loader.gd` ← `E:\godot\tld-mod-loader\loader\mod_loader.gd` : hash destination = repo = `A493F078FE381EFF01DAA465D9D6CA457C3AFC8F157C2BC9A610FC1CEB276887`, ligne `const LOADER_VERSION := "0.2.1"`.
- Mod de test temporaire `%APPDATA%\TLD\mods\zz_order_grip_test\` (copié depuis `work\grip_order_ev\test_mod\`, hashes identiques) :
  - `mod.json` (472 o, SHA-256 `ECD4601DCA00B47326514CED7F3AB5349FB45D3AFE0AEEAAA30152C6E12E4E8B`) : name "Order Grip Test", version 1.0.0, `enabled: true`, **`load_order: 5`** (avant grip_menu 15), `entry: "main.gd"`.
  - `main.gd` (21 072 o, SHA-256 `7862B9F48ECEC048C3B18E4155CAA4491DB85C793BE94541B14BA2006DEDFF67`) : `extends Node`, `process_mode = ALWAYS`, variables typées `var _veh: Vehicle = null`, `var _wheel: VehicleWheel = null` et sonde statique `_probe_types(v: Vehicle, w: VehicleWheel)` (résolution de `Vehicle`/`VehicleWheel` à la compilation de l'entrée), `_boot()` différé qui attend `/root/Settings` et `/root/Menu`, puis attend que les pages `usure_pneus` et `grip_menu` soient enregistrées (ou une erreur `Grip Menu :` dans le journal, max 30 s), attend 2 s de plus, exécute 43 vérifications et écrit `user://logs/grip_order_test.txt` (flush à chaque ligne) : `PASS <label>`, `FAIL <label> :: détail`, `INFO ...`, `RESULT: n/n PASS, f FAIL`, `DONE`. Watchdog 90 s.
- **`rocket_uzi_test` mis de côté** pendant le test : déplacé vers `work\grip_order_ev\aside\rocket_uzi_test` (hashes inchangés : `main.gd` `9F091C3D163A3FE6B046C5A680A2EB3E6F82D5AFEEF14D4AE6CC278AABAF99CE`, `mod.json` `986BEAAF009A80471DC55FD36BEEFCFF33EAF3F165EC1BDF70FA672492507527`). Raison : la consigne attend `get_mod_count() == 5` et l'ordre `usure_pneus, zz_order_grip_test, grip_menu, attach_everything, rocket_uzi` (4 mods utilisateur + mod de test) ; le mod de test d'un autre harnais (load_order 100) aurait fait 6 mods et exécuté son propre harnais (spawns, écritures de logs) pendant la mesure. Il est restauré à l'identique depuis le backup (voir §6). Le mod de test lui-même a `load_order: 5` : dans l'ancien schéma 0.2.0 il aurait aussi contribué au danger, en 0.2.1 il compile après le montage de tous les PCK.
- `usure_pneus\mod.json` relu : `"load_order": 0`, `"enabled": true`, `"entry": "main.gd"` (non modifié).

### Vérification de syntaxe du mod de test

Projet Godot temporaire `C:\Users\Chris\AppData\Local\Temp\opencode\grip_order_check` (autoload `ModLoader` stub + `class_name Vehicle / VehicleWheel / VehicleSurfaces` stubs avec `static var STAND_GRIP`, `FIRM_FROM`, `KINDS`, `VANILLE`…), script `scripts\syntax_check.ps1`, Godot 4.8 console `--headless --path <tmp>` avec scène lanceuse chargeant `res://main.gd` :

```
CHECK has_node(/root/ModLoader)=true
CHECK result ok=true why=
--- exit code: 0 ---
```

---

## 4. Exécution réelle headless (2 runs)

Commande : `powershell -NoProfile -ExecutionPolicy Bypass -File work\grip_order_ev\scripts\run.ps1 -TimeoutSec 120`, qui lance :

```
C:\Users\Chris\AppData\Local\Temp\opencode\tld_sandbox\TheLongDrive.exe --headless
```

(stdout/stderr redirigés vers `out\stdout.txt` / `out\stderr.txt`), attend la ligne `DONE` dans `%APPDATA%\TLD\logs\grip_order_test.txt` (poll 1 s), puis arrête le jeu (`CloseMainWindow` puis `Stop-Process`), et copie `grip_order_test.txt`, `mod_loader.log`, `godot.log` dans `out\`.

| Run | Début | PID | `DONE` | Durée poll | Résultat | `godot.log` |
|---|---|---|---|---|---|---|
| 1 | 2026-12-28 23:11:06 | 4884 | oui | 9,1 s | `RESULT: 43/43 PASS, 0 FAIL` | 3 WARNING car04 UID + 1 `ERROR` vanilla intermittent `tld_fluids.gd::_fill_random` (voir §5) |
| 2 | 2026-12-28 23:11:52 | 34836 | oui | 9,1 s | `RESULT: 43/43 PASS, 0 FAIL` | 0 ERROR / 0 SCRIPT ERROR / 0 Parse Error ; 3 WARNING car04 UID |

Les fichiers du run 2 sont les fichiers principaux de `out\` ; ceux du run 1 sont conservés en `out\run1_*` (et copiés dans les preuves).

### 4.1 Journal du mod de test (run 2, `out\grip_order_test.txt`)

```
BOOT engine=4.8-stable (official) display=headless headless=true pid=34836
INFO autoloads presents t=3.1s Settings=true Menu=true
INFO setup attendu t=6.9s has_page_grip=true has_page_usure=true
PASS loader_version_0.2.1
INFO loader_version=0.2.1
PASS mods_count_5
INFO mods_ids=usure_pneus,zz_order_grip_test,grip_menu,attach_everything,rocket_uzi
PASS mods_order_expected
PASS mods_no_rocket_uzi_test
PASS mods_order_index
PASS mods_load_order_values
INFO mod usure_pneus|Usure des pneus|v1.0.0|load_order=0|pck=[]|entry=main.gd
INFO mod zz_order_grip_test|Order Grip Test|v1.0.0|load_order=5|pck=[]|entry=main.gd
INFO mod grip_menu|Grip Menu|v1.1.0|load_order=15|pck=["mod.pck"]|entry=main.gd
INFO mod attach_everything|Attach Everything|v1.3.4|load_order=20|pck=["mod.pck"]|entry=
INFO mod rocket_uzi|Rocket Uzi|v1.0.0|load_order=30|pck=["mod.pck"]|entry=main.gd
PASS mods_names_versions
PASS mods_all_loaded_flag
PASS mods_pck_manifest
PASS mods_entry_manifest
INFO VehicleSurfaces script=res://addons/alapok_vehicle/vehicle_surfaces.gd KINDS=Dictionary(12) VANILLA=Dictionary(12)
PASS surfaces_kinds_mutable
PASS surfaces_vanilla_readonly
PASS surfaces_sand_grip_default
INFO surfaces sand_grip=0.3600 kinds_count=12 vanilla_count=12
INFO VehicleSurfaces load(vehicle_surfaces.gd) is_same=true
PASS vehicle_consts_not_const
INFO Vehicle script=res://addons/alapok_vehicle/vehicle.gd load(vehicle.gd) is_same=true consts_left=[]
PASS vehicle_script_override_active
INFO Vehicle statics STAND_GRIP=0.9000 FIRM_FROM=9.7222 FIRM_AT=27.7778 worn_loss=0.3000 bare_loss=0.6000
PASS vehicle_stand_grip_0.9
PASS vehicle_firm_from_default
PASS vehicle_worn_loss_0.3
PASS vehicle_bare_loss_0.6
PASS vehicle_statics_dynamic_read
PASS page_grip_present
PASS page_usure_present
INFO pages(2)=["grip_menu|Grip & surfaces|order=15|mod=Grip Menu v1.1.0", "usure_pneus|Usure des pneus|order=50|mod=Usure des pneus v1.0.0"]
PASS pages_count_2
PASS page_grip_details
PASS page_usure_details
PASS pages_sorted_grip_then_usure
INFO mod_loader.log bytes=3197 lines=35 errors=0 warns=0
PASS log_loader_banner_0.2.1
PASS log_grip_page_registered
PASS log_usure_page_registered
PASS log_no_error_line
PASS log_no_grip_pck_missing
PASS log_no_grip_error_at_all
PASS log_mod_count_line_5_of_5
PASS log_order_resolved
PASS log_no_entry_failure
INFO log indices: pck_grip=1289 pck_attach=1490 pck_rocket=1700 entry_usure=1818 entry_test=1980 entry_grip=2163 entry_rocket=2395
PASS log_pck_lines_present
PASS log_entry_lines_present
PASS log_grip_pck_before_usure_entry
PASS log_grip_pck_before_test_entry
PASS log_grip_pck_before_grip_entry
PASS log_all_pck_before_any_entry
INFO log last_pck=1700 first_entry=1818
PASS log_loaded_sequence_1_to_5
PASS usure_loaded_normally
RESULT: 43/43 PASS, 0 FAIL
DONE
```

(Run 1 : identique à 1 octet près sur le PID/l'instant ; `RESULT: 43/43 PASS, 0 FAIL`, `DONE`.)

### 4.2 Preuve d'ordre dans `mod_loader.log` (run 2, 35 lignes, 0 `[ERROR]`, 0 `[WARN]`)

```
[23:11:52] [INFO] TLD Vibe-Loader 0.2.1 - Godot 4.8-stable (official)
[23:11:52] [INFO] Analyse de 5 dossier(s) de mods dans C:/Users/Chris/AppData/Roaming/TLD/mods
[23:11:52] [INFO] Ordre de chargement résolu : usure_pneus, zz_order_grip_test, grip_menu, attach_everything, rocket_uzi
[23:11:52] [INFO] Mod 'grip_menu' : PCK découverts automatiquement : mod.pck
[23:11:52] [INFO] Mod 'grip_menu' : PCK monté 'mod.pck' (C:/Users/Chris/AppData/Roaming/TLD/mods/grip_menu/mod.pck)
[23:11:52] [INFO] Mod 'attach_everything' : PCK découverts automatiquement : mod.pck
[23:11:52] [INFO] Mod 'attach_everything' : PCK monté 'mod.pck' (C:/Users/Chris/AppData/Roaming/TLD/mods/attach_everything/mod.pck)
[23:11:52] [INFO] Mod 'rocket_uzi' : PCK découverts automatiquement : mod.pck
[23:11:52] [INFO] Mod 'rocket_uzi' : PCK monté 'mod.pck' (C:/Users/Chris/AppData/Roaming/TLD/mods/rocket_uzi/mod.pck)
[23:11:52] [INFO] Mod 'usure_pneus' : entrée 'main.gd' chargée (noud 'Mod_usure_pneus')
[23:11:52] [INFO] Mod 'usure_pneus' (Usure des pneus v1.0.0) chargé [1/5]
[23:11:52] [INFO] Mod 'zz_order_grip_test' : entrée 'main.gd' chargée (noud 'Mod_zz_order_grip_test')
[23:11:52] [INFO] Mod 'zz_order_grip_test' (Order Grip Test v1.0.0) chargé [2/5]
[23:11:52] [INFO] Mod 'grip_menu' : entrée 'main.gd' chargée (noud 'Mod_grip_menu')
[23:11:52] [INFO] Mod 'grip_menu' (Grip Menu v1.1.0) chargé [3/5]
[23:11:52] [INFO] Mod 'attach_everything' (Attach Everything v1.3.4) chargé [4/5]
[23:11:52] [INFO] Mod 'rocket_uzi' : entrée 'main.gd' chargée (noud 'Mod_rocket_uzi')
[23:11:52] [INFO] Mod 'rocket_uzi' (Rocket Uzi v1.0.0) chargé [5/5]
[23:11:53] [INFO] Mod 'usure_pneus' : page de réglages 'Usure des pneus' enregistrée pour le menu Mods
[23:11:53] [INFO] [usure_pneus] page de reglages « Usure des pneus » enregistree pour le menu Mods.
[23:11:53] [INFO] [usure_pneus] pret : l'usure s'affiche sur le pneu vise, monte ou detache (jusqu'a 10 m) ; affichage active.
[23:11:53] [INFO] Menu du jeu : page native « Mods » ajoutée (id 'mods', ordre 20, menu principal + pause)
[23:11:53] [INFO] 5 mod(s) chargé(s) sur 5 dossier(s)
[23:11:57] [INFO] Mod 'grip_menu' : page de réglages 'Grip & surfaces' enregistrée pour le menu Mods
[23:12:01] [INFO] Rocket Uzi: arme + chargeurs ajoutes dans la maison de depart (3 objets, StartItems frame (0.0, 10.97658, 0.0)).
```

(Accents : le fichier `mod_loader.log` est en UTF-8 ; la console PowerShell de capture affiche les caractères non ASCII en `?`/remplacement, sans effet sur le contenu. Les lignes exactes ci-dessus sont celles du fichier, vérifiées par `contains()` côté GDScript.)

Points clés :

- **Les 3 lignes `PCK monté 'mod.pck'` (grip_menu, attach_everything, rocket_uzi) précèdent toutes les lignes `entrée 'main.gd' chargée`** (dont `usure_pneus`, `zz_order_grip_test`, `grip_menu`, `rocket_uzi`). Indices dans le fichier : `pck_grip=1289 < pck_attach=1490 < pck_rocket=1700 < entry_usure=1818 < entry_test=1980 < entry_grip=2163 < entry_rocket=2395`.
- `usure_pneus` (load_order 0) se charge normalement (entrée + page « Usure des pneus », ordre 50).
- `grip_menu` enregistre sa page **« Grip & surfaces »** (ordre 15, mod Grip Menu v1.1.0) à 23:11:57 (fin de la 1re frame, lente ~4,5 s) — sans aucune erreur, contrairement au `[ERROR] Grip Menu : mod.pck manquant…` de 0.2.0.
- `VehicleSurfaces.KINDS` est un `Dictionary` modifiable (surcharge PCK active), `VehicleSurfaces.VANILLA` reste en lecture seule, `info("sand").grip = 0.36`.
- `Vehicle` = script surchargé (`load("res://addons/alapok_vehicle/vehicle.gd")` renvoie le même script ; `FIRM_FROM`, `STAND_GRIP`, `FIRM_AT`, `FIRM_AGAIN`, `LOOSE_SPRAY`, `BURNOUT_K` absents de la table des constantes), `Vehicle.STAND_GRIP = 0.9`, `FIRM_FROM = 9.7222` (= 35/3,6), `FIRM_AT = 27.7778`, `worn_loss = 0.3`, `bare_loss = 0.6`, lecture dynamique via l'objet `Script` OK.
- Aucune ligne `[ERROR]` ni `[WARN]` dans `mod_loader.log` ; aucune ligne `Grip Menu : …` ; ligne `5 mod(s) chargé(s) sur 5 dossier(s)` présente.

### 4.3 `godot.log` (run 2, `out\godot.log`, SHA-256 `01870EAA993A26CA426FBAA9A16027F834452721A5F9ED51783C58A6026F327F`)

- 0 `SCRIPT ERROR`, 0 `Parse Error`, 0 `ERROR:`, 0 `Failed`.
- 3 `WARNING` attendus : UID externes invalides `car04_bal.tscn` / `car04_jobb.tscn` / `car04_kmh.tscn` (`uid://b2i6oh5junp88`, `uid://bl1o6jd6qldmx`, `uid://ba2imautb8jec`).
- `stderr.txt` (run 2) : uniquement Steam breakpad/SteamID + ces 3 WARNING. `stdout.txt` : sortie Godot + lignes `[TLD Vibe-Loader]` et `[grip_order_test]`, se termine par `RESULT: 43/43 PASS, 0 FAIL` / `DONE`.

### 4.4 Run 1 — erreur vanilla intermittente `tld_fluids.gd`

Le `godot.log` du run 1 (`out\run1_godot.log`) contient en plus, après `Rocket Uzi: arme + chargeurs ajoutes…` (donc après la fin des vérifications) :

```
ERROR: Error calling deferred method: 'Node(tld_fluids.gd)::_fill_random': Cannot convert argument 1 from Object to Object.
   at: _call_function (core/object/message_queue.cpp:220)
```

Diagnostic : erreur **du script de base du jeu** `res://addons/tld_items/tld_fluids.gd` (aucun mod ne le surcharge), course de durée de vie au démarrage du monde : `_loot_added()` fait `_fill_random.call_deferred(n, …)` sur un nœud de loot (bouteille/containeur) libéré avant l'appel différé (`game-src\addons\tld_items\tld_fluids.gd` lignes 198–237). Elle est **intermittente et préexistante**, indépendante du loader 0.2.1 et du mod de test :

- documentée dans `docs\evidence\attach_ev\v13\synthese_v13.txt` (« 1 ERROR intermittent au démarrage du monde (avant tout test), script de base du jeu non surchargé … Absent du headless n2 et du controle sans mod de test ») et `docs\evidence\rocket_uzi\verification_restore.txt` ;
- présente aussi avec le loader **0.2.0** : `baseline_0.2.0_windowed_rocket_uzi_ev_godot.log` (run fenêtré 0.2.0 + rocket_uzi_test du harnais rocket_uzi_ev, 23:10:32–23:11:06 : `Grip Menu : mod.pck manquant…` ET la même erreur `tld_fluids.gd::_fill_random`) ;
- absente du run 2 (même binaire, mêmes mods, même commande) → confirme le caractère intermittent.


Aucun autre `ERROR`, `SCRIPT ERROR`, `Parse Error` ou échec de chargement dans l'un ou l'autre run. Aucune erreur provenant du loader, de `grip_menu`, `usure_pneus`, `zz_order_grip_test`, `attach_everything` ou `rocket_uzi`.

---

## 5. Restauration de l'installation (23:12:38, `scripts\restore.ps1`)

- `mods\zz_order_grip_test` supprimé ; `mods\` et `saves\` resynchronisés sur `backup\` (copie de tous les fichiers du backup + suppression des extras) ; `settings.cfg` et `override.cfg` recopiés du backup ; `logs\grip_order_test.txt` supprimé (aucun `grip_order_*.png`).
- `mod_loader\mod_loader.gd` **non restauré** : conservé = 0.2.1, SHA-256 `A493F078FE381EFF01DAA465D9D6CA457C3AFC8F157C2BC9A610FC1CEB276887` = repo, `const LOADER_VERSION := "0.2.1"`.
- Vérification : `issues=0 modifierCount=0 extras=0` → les 47 fichiers du backup (24 mods + 20 saves + settings.cfg + override.cfg + le loader 0.2.0 d'origine, ce dernier seul différent car remplacé par 0.2.1) sont identiques ou restaurés à l'identique. `out\final_hashes.txt` : chaque fichier `mods\`/`saves\`/`settings.cfg`/`override.cfg` en `MATCH` ; section « Fichiers live en trop » = `(aucun)`.
- `state_before.txt` vs `out\state_after.txt` (lignes de fichiers SHA-256) : **seule différence = `mod_loader/mod_loader.gd`** (`1FE49377…` 37 616 o 0.2.0 → `A493F078…` 39 812 o 0.2.1).
- `%APPDATA%\TLD\mods\` final : `attach_everything`, `grip_menu`, `rocket_uzi`, `rocket_uzi_test` (restauré du backup, hashes identiques), `usure_pneus`. `usure_pneus\mod.json` : `load_order: 0` inchangé.
- `settings.cfg` restauré : `world_seed=626411`, `last_start_cars=["bus02_full", "car03_full", …]` d'origine (les runs headless avaient régénéré `world_seed=238168` et une autre liste : écrasés par la restauration) ; `skip_main_menu=true` reste présent comme dans le backup.
- Aucun fichier de test restant (`grip_order*`, `zz_order_grip_test`, `usure_pneus.cfg`) sous `%APPDATA%\TLD`. Aucun processus `TheLongDrive` ni `Manager` en cours à 23:12:38. Le Manager n'a jamais été stoppé ni modifié par cette passe.

### Fichiers produits

- `out\grip_order_test.txt` (run 2, SHA-256 `FC5E4EA4EBE5BB0E15D1A641638B5880046D4A6671DF12E3A267E37968D33919`)
- `out\mod_loader.log` (run 2, `142B5E02A80ACB3732D0DEB5BB7C8FBD6DA910C0452F21BE412336942B44B1D2`)
- `out\godot.log` (run 2, `01870EAA993A26CA426FBAA9A16027F834452721A5F9ED51783C58A6026F327F`)
- `out\stdout.txt` (run 2, `6CF7916B81CF764698172E6EAEF3299965AE3A75715BEC65B4A74F289ACB10D3`), `out\stderr.txt` (run 2, `E624CBB608797004635976CD2034A9C0182FEB551119CD663EB477DD4BEB90C3`)
- `out\run1_*` (run 1), `out\baseline_0.2.0_windowed_rocket_uzi_ev_godot.log` (log rotaté 0.2.0 du harnais rocket_uzi_ev, 23:11:06)
- `out\final_hashes.txt`, `out\state_after.txt`, `state_before.txt`
- `backup\` (47 fichiers), `test_mod\mod.json`, `test_mod\main.gd`, `scripts\{backup,install,run,restore,syntax_check,copy_evidence}.ps1`, `aside\rocket_uzi_test\`

---

## 6. Anomalies et points d'attention

1. **`rocket_uzi_test` présent dans `mods\` au départ** (non mentionné dans la consigne qui annonçait 4 mods). C'est un mod de test temporaire d'un autre harnais (`work\rocket_uzi_ev`, load_order 100). Il a été mis de côté pendant la mesure pour respecter le périmètre attendu (5 mods = 4 mods utilisateur + mod de test, ordre exact) et éviter que son harnais n'agisse pendant le run ; il est restauré du backup (hash identique). L'installation finale contient donc 5 dossiers de mods comme au moment du backup.
2. **Activité concurrente d'un autre harnais sur l'installation live** :
   - Un `TheLongDrive` fenêtré (PID 36164, harnais `rocket_uzi_ev`, mod `rocket_uzi_test`) tournait au début de cette passe ; il a été arrêté à ~23:07:05 comme demandé (« Stop any running TheLongDrive process first »), ce qui a tronqué son run (son `work\rocket_uzi_ev\out\windowed_rocket_uzi_test.txt` de 23:06:57 s'arrête sans `RESULT`).
   - Ce même harnais a relancé le jeu à **23:12:30** (rotation `godot2026-12-28T23.12.30.log`, écritures `logs\` à 23:12:36–37) pendant/juste après ma restauration ; l'étape « arrêt de TheLongDrive » de `restore.ps1` (~23:12:37) l'a arrêté à son tour. `settings.cfg` vérifié après restauration : identique au backup. Les logs rotatés du jeu dans `%APPDATA%\TLD\logs\` (`godot2026-12-28T23.10.32.log`, `23.11.06.log`, `23.11.52.log`, `23.12.30.log`, `godot.log`, `mod_loader.log`, `rocket_uzi_test.txt`) ne font pas partie du backup et n'ont pas été nettoyés (ils contiennent p. ex. la trace du run 0.2.0 et du run interrompu de 23:12:30). Si un autre harnais relance le jeu après 23:12:38, il peut à nouveau modifier `settings.cfg`/`saves\`/`logs\` : l'état vérifié « propre » est celui de 23:12:38 (`out\state_after.txt`).
3. **`skip_main_menu=true` était déjà dans `settings.cfg`** avant la passe (sous `[game]`, avec une ligne vide après `[game]`) ; aucune modification n'a été nécessaire, et le fichier restauré est celui du backup (avec cette clé).
4. **`godot.log` run 1** : erreur vanilla intermittente `tld_fluids.gd::_fill_random` (voir §4.4), absente du run 2 ; ce n'est ni un `SCRIPT ERROR`, ni un `Parse Error`, ni une erreur du loader ou d'un mod.
5. **Pas de `grip_menu.zip`** à la racine de `mods\` (mentionné comme « peut-être » dans la consigne) : absent avant et après.
6. **`logs\` non restauré** : la consigne ne demandait de restaurer que `mods\`, `mod_loader\mod_loader.gd` (conservé 0.2.1), `settings.cfg`, `override.cfg`, `saves\` ; seul le log de test `grip_order_test.txt` a été supprimé.
7. Le chargement de la 1re frame prend ~4,5 s (menu/monde) : `grip_menu._setup()` s'exécute à la fin de cette frame (~23:11:57 pour un lancement à 23:11:52), d'où l'erreur 0.2.0 datée 23:06:53 pour un lancement à 23:06:48. Le mod de test attend donc les pages enregistrées (avec plafond 30 s) avant de vérifier, et non un délai fixe.
8. **Preuve du correctif** : avec le loader 0.2.0, le même ordre de mods (usure_pneus load_order 0 avant grip_menu 15) produisait `[ERROR] Grip Menu : mod.pck manquant ou surcharge inactive` et un `VehicleSurfaces.KINDS` en lecture seule ; avec 0.2.1, tous les PCK sont montés avant la compilation de toute entrée (`pck_rocket=1700 < entry_usure=1818`), `KINDS` est modifiable, `Vehicle` est la version surchargée (static var), les deux pages sont enregistrées et le journal ne contient aucune erreur.

9. **Deuxième restauration (23:14:19)** : le harnais concurrent `rocket_uzi_ev` a relancé le jeu en fenêtré à 23:13:08 (rotation `godot2026-12-28T23.13.08.log`) ; son run s'est terminé normalement (`logs\rocket_uzi_test.txt` : `RESULT: 85/85 PASS, 0 FAIL`, `DONE`, 23:13:43) mais a réécrit `settings.cfg` (`world_seed=959921`, autre `last_start_cars`) et `override.cfg` (contenu identique, octets différents) à 23:13:45. Aucun processus jeu ne tournait plus à 23:14:06 ; `restore.ps1` a donc été rejoué à 23:14:19 (`issues=0 modifierCount=0 extras=0`), puis `out\final_hashes.txt` et `out\state_after.txt` (horodatés 23:14:19) ont été recopiés dans les preuves. État live vérifié à 23:14:2x : `mods\`, `saves\`, `settings.cfg`, `override.cfg` identiques au backup, loader 0.2.1 en place, aucun processus `TheLongDrive`/`Manager`.

