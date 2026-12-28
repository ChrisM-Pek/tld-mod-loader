# Rapport de test d'intégration — TLD Vibe-Loader 0.1.0 (The Long Drive, Godot 4.8)

Date : 2026-12-28 (15:57 → 16:01, heure locale de la machine de test).
Statut global : **PASS** — toutes les assertions demandées sont vérifiées sur le vrai exécutable du jeu.
Aucune erreur n'a été observée. Deux points d'attention (non bloquants) sont documentés en fin de rapport.

## 1. Environnement

| Élément | Valeur |
|---|---|
| Machine | Windows (DESKTOP-DIMEU6N), GPU NVIDIA GeForce RTX 4080, écran 3440x1440 |
| Jeu | The Long Drive, dossier `C:\Program Files (x86)\Steam\steamapps\common\The Long Drive` |
| Moteur | Godot 4.8.stable.official.6b1d9928d (sortie std : `Godot Engine v4.8.stable.official.6b1d9928d - https://godotengine.org`) |
| Dossier utilisateur | `C:\Users\Chris\AppData\Roaming\TLD` (ci-après `%APPDATA%\TLD`) |
| Projet loader | `E:\godot\tld-mod-loader` (non modifié par ce test) |
| Sandbox de lancement headless | `C:\Users\Chris\AppData\Local\Temp\opencode\tld_sandbox` (TheLongDrive.exe en hardlink vers l'exe réel + DLL copiées, mêmes tailles/mtimes) |
| Captures de travail | `E:\godot\work\integration` |
| Preuves archivées | `E:\godot\tld-mod-loader\docs\evidence` |

## 2. État initial (avant toute action)

Dossier du jeu — 4 fichiers, SHA-256 / taille / mtime :

| Fichier | Taille | mtime | SHA-256 |
|---|---:|---|---|
| TheLongDrive.exe | 1501410648 | 2026-12-28 15:28:24 | `4FB6330EB462FD4104775A4F79D497BC94B5DE98A08CD4D1F4A69BF1A4E0CBBC` |
| libgodotsteam.windows.template_release.x86_64.dll | 3982336 | 2026-12-28 15:28:24 | `176A0CC3B9C8E0F29C58126A98F0ED28EB772D0C859AAA8F894011BD54C94873` |
| libwebrtc_native.windows.template_release.x86_64.dll | 4058112 | 2026-12-28 15:28:24 | `3A8053D325A874493F596630B0F165F3A83E265C61D9FD87D82DA6CB4C2A81FD` |
| steam_api64.dll | 319128 | 2026-12-28 15:28:24 | `8DE54D32508E216C9135B8BF025749243D44E404C1C22A8E5FE35ACECABE7A9C` |

`%APPDATA%\TLD` avant installation : `CustomRadio\`, `logs\`, `saves\`, `shader_cache\`, `vulkan\`, `jerk_log.txt`, `loading_log.txt`, `perf_log.txt`, `settings.cfg`, `shaders_baked.txt`.
`override.cfg` : absent. `mod_loader\` : absent. `mods\` : absent. `logs\` : `godot.log` (989 octets, sonde de référence avant loader) + 4 logs rotés.
Sauvegarde de référence des saves : 12 fichiers (`2026-12-26-1224.jpg/.save` + 5 autosaves `.jpg/.save`), liste dans `E:\godot\work\saves_before.txt`.

## 3. Installation réelle (installateur PowerShell 5.1)

Commande : `powershell.exe -NoProfile -ExecutionPolicy Bypass -File "E:\godot\tld-mod-loader\installer\install.ps1" -WithExamples`

- Code de sortie : **0**. Sortie (extrait) :
```
=== TLD Vibe-Loader - installation (The Long Drive) ===
  [OK] Loader copie : E:\godot\tld-mod-loader\loader -> C:\Users\Chris\AppData\Roaming\TLD\mod_loader (1 fichier(s))
  [OK] Dossier cree : C:\Users\Chris\AppData\Roaming\TLD\mods
  [i]  Dossier deja present : C:\Users\Chris\AppData\Roaming\TLD\logs
  [OK] override.cfg cree : C:\Users\Chris\AppData\Roaming\TLD\override.cfg (section [autoload_prepend])
  [OK] Exemple installe : hello_world -> C:\Users\Chris\AppData\Roaming\TLD\mods\hello_world
  [OK] Exemple installe : demo_override -> C:\Users\Chris\AppData\Roaming\TLD\mods\demo_override
  Mods detectes                 : 2
    - demo_override
    - hello_world
```
- `override.cfg` créé : 66 octets, 1er octet = 0x5B (`[`), **aucun BOM**, SHA-256 `2E1B5070CF31BA7ED4EFBDBF4C6108A5EC52F6FC0ABE30E447C372A4C18A13A0`. Contenu :
```ini
[autoload_prepend]
ModLoader="*user://mod_loader/mod_loader.gd"
```
- Copies hash-égales aux sources (SHA-256 identique, voir `docs/evidence/hashes.txt`) :
  - `mod_loader\mod_loader.gd` == `loader\mod_loader.gd` (`CDA8A581...D72A`, 23691 o)
  - `mods\hello_world\mod.json` == source (`1103EBCA...9E37`, 376 o) ; `main.gd` == source (`E49EEF21...262E`, 2287 o)
  - `mods\demo_override\mod.json` == source (`0EE155E2...BB8FA`, 252 o) ; `mod.pck` == source (`DCFA0174...92B1`, 1656 o) ; `src\...\humans.gd` == source (`0454B729...569CB`, 1087 o)
- **Idempotence** : 2e exécution immédiate avec `-WithExamples` → code 0, message `[i]  override.cfg contient deja la ligne ModLoader : aucune modification`, octets de `override.cfg` identiques (même SHA-256), une seule ligne `ModLoader`. Un 3e passage après les lancements du jeu (sur l'`override.cfg` réécrit par le moteur, cf. §8) : code 0, « aucune modification », hash inchangé `84B7B48D...EE2A`.

## 4. Run headless d'intégration (sandbox, `--headless`)

Commande : `"C:\Users\Chris\AppData\Local\Temp\opencode\tld_sandbox\TheLongDrive.exe" --headless`, stdout/stderr redirigés vers `E:\godot\work\integration\headless_out.txt` / `headless_err.txt` (copies dans `docs\evidence`).
PID 15608, démarrage 15:57:12, **encore vivant après 30 s** (boucle principale, pas de `--quit`), tué par `Stop-Process -Id 15608 -Force` → disparu, 0 processus TheLongDrive restant.

### stdout complet (23 lignes, horodatage 15:57:12 pour le bloc loader et 15:57:13 pour `_ready`)
```
Godot Engine v4.8.stable.official.6b1d9928d - https://godotengine.org

[TLD Vibe-Loader] ============================================================
[TLD Vibe-Loader] TLD Vibe-Loader 0.1.0 — Godot 4.8-stable (official)
[TLD Vibe-Loader] Dossier des mods : C:/Users/Chris/AppData/Roaming/TLD/mods
[TLD Vibe-Loader] Date : 2026-12-28 15:57:12
[TLD Vibe-Loader] ============================================================
[TLD Vibe-Loader] Analyse de 2 dossier(s) de mods dans C:/Users/Chris/AppData/Roaming/TLD/mods
[TLD Vibe-Loader] Mod 'demo_override' trouvé : 'Demo Override (Humans)' v1.0.0 (load_order=10, dépendances : aucune, entrée : aucune)
[TLD Vibe-Loader] Mod 'hello_world' trouvé : 'Hello World' v1.0.0 (load_order=0, dépendances : aucune, entrée : main.gd)
[TLD Vibe-Loader] Ordre de chargement résolu : hello_world, demo_override
[TLD Vibe-Loader] Mod 'hello_world' : entrée 'main.gd' chargée (nœud 'Mod_hello_world')
[hello_world] mod_loaded() recu : Hello World v1.0.0
[TLD Vibe-Loader] Mod 'hello_world' (Hello World v1.0.0) chargé [1/2]
[TLD Vibe-Loader] Mod 'demo_override' : PCK découverts automatiquement : mod.pck
[TLD Vibe-Loader] Mod 'demo_override' : PCK monté 'mod.pck' (C:/Users/Chris/AppData/Roaming/TLD/mods/demo_override/mod.pck)
[TLD Vibe-Loader] Mod 'demo_override' (Demo Override (Humans) v1.0.0) chargé [2/2]
[TLD Vibe-Loader] [hello_world] _ready() : le mod tourne avant les autoloads du jeu (TLD Vibe-Loader).
[TLD Vibe-Loader] [hello_world] get_mod('hello_world') -> Hello World v1.0.0
[TLD Vibe-Loader] [hello_world] mod_loaded() avait recu : Hello World v1.0.0
[TLD Vibe-Loader] [hello_world] marqueur ecrit : C:/Users/Chris/AppData/Roaming/TLD/mods/hello_world/loaded_marker.txt
[TLD Vibe-Loader] 2 mod(s) chargé(s) sur 2 dossier(s)
[demo_override] humans.gd surcharge par le mod via PCK
```

### stderr (identique à la référence pré-loader, mêmes 3 avertissements UID)
```
Setting breakpad minidump AppID = 1017180
SteamInternal_SetMinidumpSteamID:  Caching Steam ID:  76561198058435236 [API loaded no]
WARNING: 'res://assets/items/pickupable/parts/car04/car04_bal/car04_bal.tscn': In external resource #0, invalid UID: 'uid://b2i6oh5junp88' - using text path instead: '.../balkijelzo.res'.
   at: open (core/io/resource_format_binary.cpp:1017)
WARNING: 'res://assets/items/pickupable/parts/car04/car04_jobb/car04_jobb.tscn': ... 'uid://bl1o6jd6qldmx' ... '.../balkijelzo_001.res'.
WARNING: 'res://assets/items/pickupable/parts/car04/car04_kmh/car04_kmh.tscn': ... 'uid://ba2imautb8jec' ... '.../kmhkijelzo.res'.
```
Aucune ligne `SCRIPT ERROR`, `Failed to instantiate an autoload`, `Parse Error`, ni aucun autre `ERROR`/`WARNING`.

### Vérifications (a → e)
- **a. mod_loader.log** (1667 o, `%APPDATA%\TLD\logs\mod_loader.log`) : bannière `[15:57:12] [INFO] TLD Vibe-Loader 0.1.0 — Godot 4.8-stable (official)` ; `[15:57:12] [INFO] Mod 'hello_world' : entrée 'main.gd' chargée (nœud 'Mod_hello_world')` ; `[15:57:12] [INFO] Mod 'demo_override' : PCK monté 'mod.pck' (...)` ; `[15:57:13] [INFO] 2 mod(s) chargé(s) sur 2 dossier(s)` ; lignes `[hello_world] _ready()`, `get_mod`, `mod_loaded() avait recu`, `marqueur ecrit`. **0 ligne [ERROR] / [WARN]**. Copie : `evidence/mod_loader-run1_headless.log`.
- **b. Marqueur** `%APPDATA%\TLD\mods\hello_world\loaded_marker.txt` (84 o, créé 15:57:13) :
```
date=2026-12-28 15:57:13
moteur=4.8-stable (official)
mod=Hello World
version=1.0.0
```
  (les clés sont en français : `moteur=4.8-stable (official)` — même contenu que ce que produit `mods\hello_world\main.gd`).
- **c. Surcharge PCK active** : la ligne exacte `[demo_override] humans.gd surcharge par le mod via PCK` est présente dans stdout **et** dans `logs\godot.log` — le script `res://addons/alapok_human/humans.gdc` du `mod.pck` a bien remplacé le script de l'autoload `Humans` du jeu pour la session.
- **d. Ordre** : stdout ligne 4 = bannière loader, ligne 13 = `[hello_world] mod_loaded()`, ligne 16 = `PCK monté`, ligne 22 = `2 mod(s) chargé(s) sur 2 dossier(s)`, **ligne 23 (dernière) = `[demo_override] ...`**. Toutes les lignes `[TLD Vibe-Loader]` et `[hello_world]` précèdent la ligne `[demo_override]` → le loader et les mods sont exécutés avant l'autoload `Humans` du jeu. `godot.log` : même ordre (lignes 1–24 avant les 3 WARNING).
- **e. Différences vs référence** : `godot.log` = en-tête + 20 lignes loader/mods + ligne `[demo_override]` + exactement les 3 mêmes WARNING UID que la référence pré-loader (`evidence/baseline-godot_before_loader.log`, 989 o). stderr idem. **Aucune erreur nouvelle.**

## 5. Run de référence `--headless --quit`

Commande : `TheLongDrive.exe --headless --quit` (sandbox) → **sortie propre seule en ~6 s** (exit code non capturé par l'objet Start-Process, processus terminé).
stdout = mêmes 23 lignes que §4 (horodatage 15:57:54, bannière 0.1.0, PCK monté, `2 mod(s) chargé(s) sur 2 dossier(s)`, `[demo_override] ...`). stderr = uniquement les 2 lignes Steam (pas d'avertissement UID : le jeu quitte avant la fin du chargement du menu). `godot.log` = 23 lignes, sans WARNING ni ERROR. `mod_loader.log` réécrit (1667 o, horodatage 15:57:54). Preuves : `evidence/quit_out.txt`, `evidence/quit_err.txt`, `evidence/godot-run2_quit.log`, `evidence/mod_loader-run2_quit.log`.

## 6. Robustesse — mod au manifeste invalide

Créé `%APPDATA%\TLD\mods\broken_mod\mod.json` contenant `{ not json` (UTF-8 sans BOM), puis `TheLongDrive.exe --headless` (sandbox), PID 25532, 15:58:07, vivant après 25 s puis tué (disparu).
- `mod_loader.log` : `[15:58:07] [ERROR] Mod 'broken_mod' ignoré : mod.json invalide (ligne 0 : Expected key)` puis chargement normal des 2 autres mods, `[15:58:08] [INFO] 2 mod(s) chargé(s) sur 3 dossier(s)` (`Analyse de 3 dossier(s) de mods`).
- stderr : la ligne d'erreur du loader y figure aussi (`[TLD Vibe-Loader] Mod 'broken_mod' ignoré : mod.json invalide (ligne 0 : Expected key)`, émise sur stderr par le loader), suivie des 2 lignes Steam et des 3 mêmes WARNING UID que la référence.
- stdout : 23 lignes, `2 mod(s) chargé(s) sur 3 dossier(s)` + `[demo_override] humans.gd surcharge par le mod via PCK` ; `broken_mod` n'apparaît pas dans stdout (erreur sur stderr + journal). Aucun crash, aucune autre erreur.
- `broken_mod\` supprimé après le test (`Test-Path` → False, `mods\` = `demo_override, hello_world`). Preuves : `evidence/mod_loader-run3_broken.log`, `evidence/broken_out.txt`, `evidence/broken_err.txt`, `evidence/godot-run3_broken.log`.

## 7. Run fenêtré sur l'exécutable réel (chemin utilisateur, sans argument)

### Run 4 — 15:58:50, PID 17844
`Start-Process "C:\Program Files (x86)\Steam\steamapps\common\The Long Drive\TheLongDrive.exe"` (sans argument, working dir = dossier du jeu).
- t+12 s et t+30 s : processus vivant, fenêtre `MainWindowHandle=1181352`, titre `TLD`, rect 0,0 3440x1442.
- `godot.log` (2838 o) : en-tête + `D3D12 12_0 - Forward+ - Using Device #0: NVIDIA - NVIDIA GeForce RTX 4080` + les 20 lignes loader/mods + `[demo_override] humans.gd surcharge par le mod via PCK` + les 3 WARNING UID habituels. Aucune erreur.
- `loading_log.txt` : nouvelle entrée `=== 2026-12-28 15:58:52  main menu  game 2026/12/25` (menu principal atteint) ; aucune ligne `error|fail` dans tout le fichier.
- Capture d'écran (CopyFromScreen de la région fenêtre) : la fenêtre du jeu était recouverte par une fenêtre de navigateur → capture non concluante, refaite au run 5.
- Fermeture : `CloseMainWindow()` → True, processus sorti proprement en < 12 s (sortie 15:59:21). Preuves : `evidence/godot-run4_windowed.log`, `evidence/mod_loader-run4_windowed.log`, `evidence/godot-run4_windowed_textlog.log`.

### Run 5 — 15:59:41, PID 9840 (après réécriture de override.cfg par le jeu, voir §8)
- Vivant à t+26 s, fenêtre `TLD` (hwnd 524474), même résolution 3440x1442. `godot.log` (2838 o) : contenu identique au run 4 (bannière 0.1.0, `2 mod(s) chargé(s) sur 2 dossier(s)` ligne 23, `[demo_override] ...` ligne 24, 3 WARNING lignes 25/27/29). `loading_log.txt` : `=== 2026-12-28 15:59:43  main menu  game 2026/12/25`. `mod_loader.log` : 1667 o, horodatage 15:59:43.
- **Capture réussie** via `user32.PrintWindow(hwnd, hdc, PW_RENDERFULLCONTENT=2)` (luminance moyenne 70,7 → image non noire), redimensionnée en 1720x720 : `E:\godot\tld-mod-loader\docs\evidence\integration-windowed.png` (2,2 Mo). Elle montre la fenêtre du jeu seule, au menu principal (boutons Continue, Start, Multiplayer, Load Game, Settings, Credits, Quit ; titre « The Long Drive » en haut à droite ; horloge système 16:00).
- Fermeture : `CloseMainWindow()` → True, sortie propre en < 12 s, processus disparu (~16:00:09). Preuves : `evidence/godot-run5_windowed2.log`, `evidence/mod_loader-run5_windowed2.log`.

## 8. État final

- **Installation laissée en place** = configuration d'exemple : `%APPDATA%\TLD\override.cfg` (ligne `ModLoader="*user://mod_loader/mod_loader.gd"` dans `[autoload_prepend]`), `mod_loader\mod_loader.gd` (hash source), `mods\hello_world\` (mod.json, main.gd, loaded_marker.txt), `mods\demo_override\` (mod.json, mod.pck, src\...\humans.gd). **Aucun `broken_mod`, aucun fichier temporaire** dans `mods\` ni dans `%APPDATA%\TLD`.
- **override.cfg réécrit par le moteur au moment de la sortie propre du jeu** : après le run fenêtré 4, le fichier fait 65 octets (SHA-256 `84B7B48D692F205DA8F01CF39A9D0898CF10E3F1A41DBE630B009CCAC982EE2A`) :
```ini
[autoload_prepend]

ModLoader="*user://mod_loader/mod_loader.gd"
```
  La ligne ModLoader est conservée (une seule occurrence) ; Godot a seulement ajouté une ligne vide après l'en-tête de section. **Preuve que ce fichier réécrit reste effectif : le run fenêtré 5, lancé après cette réécriture, charge bien les 2 mods et affiche `[demo_override] ...`.** L'installateur relancé sur cet état répond « override.cfg contient deja la ligne ModLoader : aucune modification » (hash inchangé). Copie : `evidence/override.cfg`.
- **Dossier du jeu intact** : mêmes 4 fichiers, mêmes tailles, mêmes mtime (2026-12-28 15:28:24) et mêmes SHA-256 qu'au §2 (voir `evidence/hashes.txt`). Aucun fichier ajouté/supprimé.
- **Saves préservés** : `%APPDATA%\TLD\saves` = 12 fichiers, diff vide avant/après (`E:\godot\work\saves_before.txt` vs `saves_after.txt`), mtimes au 2026-12-26 inchangés.
- **settings.cfg** : non touché par nous ; le jeu lui-même l'a réécrit à sa sortie propre (mtime 2026-12-28 16:00:09, taille 406 o inchangée, valeurs identiques à celles observées avant le test).
- **logs\** : `mod_loader.log` (1667 o, run fenêtré 5) + `godot.log` (2838 o, run fenêtré 5) + 4 logs rotés par le moteur : `godot2026-12-28T15.57.54.log` (2764 o, run 1), `...15.58.07.log` (1846 o, run 2), `...15.58.50.log` (2852 o, run 3), `...15.59.41.log` (2838 o, run 4). Les logs antérieurs (sonde 15.46.37, référence 989 o) ont été évincés par la rotation de Godot (nombre de fichiers rotés limité) ; leur contenu est archivé dans `docs\evidence\`.
- **Processus** : 0 `TheLongDrive` en cours.

## 9. Tableau PASS / FAIL

| # | Assertion | Résultat | Preuve |
|---|---|---|---|
| 1 | État initial enregistré (hashes, tailles, mtimes, listing TLD, absence override.cfg/mod_loader/mods) | **PASS** | §2, `hashes.txt` |
| 2 | Installeur `-WithExamples` : code 0, sortie OK | **PASS** | §3 |
| 3 | override.cfg : section `[autoload_prepend]`, ligne ModLoader, sans BOM (1er octet 0x5B) | **PASS** | §3, `override.cfg` |
| 4 | Fichiers installés hash-égaux aux sources (loader + hello_world + demo_override) | **PASS** | §3, `hashes.txt` |
| 5 | Idempotence de l'installateur (2e passage : aucun changement, 1 seule ligne ModLoader) | **PASS** | §3 |
| 6 | (a) mod_loader.log : bannière 0.1.0, `2 mod(s) chargé(s) sur 2 dossier(s)`, entrée script hello_world, PCK demo_override monté, 0 ERROR | **PASS** | `mod_loader-run1_headless.log` |
| 7 | (b) loaded_marker.txt : mod=Hello World, version=1.0.0, moteur 4.8 | **PASS** | `loaded_marker.txt` |
| 8 | (c) Ligne `[demo_override] humans.gd surcharge par le mod via PCK` dans stdout et godot.log | **PASS** | `headless_out.txt`, `godot-run1_headless.log` |
| 9 | (d) Lignes `[TLD Vibe-Loader]` et `[hello_world]` avant `[demo_override]` (stdout ligne 23/23) | **PASS** | §4.d |
| 10 | (e) Aucune erreur nouvelle vs référence (3 WARNING UID seulement, stderr identique) | **PASS** | `headless_err.txt`, `baseline-godot_before_loader.log` |
| 11 | Run `--headless --quit` : sortie seule en ~6 s, mêmes lignes, aucune erreur | **PASS** | §5 |
| 12 | Robustesse `broken_mod` : ERROR dans mod_loader.log, `2 mod(s) chargé(s) sur 3 dossier(s)`, boot normal, pas de crash | **PASS** | §6, `mod_loader-run3_broken.log` |
| 13 | Run fenêtré exe réel : processus + fenêtre `TLD` vivants, menu principal atteint (`main menu` dans loading_log), logs loader + `[demo_override]`, 0 erreur script | **PASS** | §7, `godot-run4_windowed.log`, `godot-run5_windowed2.log` |
| 14 | Capture d'écran de la fenêtre du jeu | **PASS** (run 5, PrintWindow ; run 4 non concluante : fenêtre occultée) | `evidence/integration-windowed.png` |
| 15 | Fermeture propre de la fenêtre (CloseMainWindow → sortie < 12 s) | **PASS** | §7 |
| 16 | État final propre (hello_world + demo_override, pas de broken_mod, pas de scratch) + installateur sans effet sur override.cfg réécrit | **PASS** | §8 |
| 17 | Dossier du jeu byte-identique (SHA-256, tailles, mtimes, liste) | **PASS** | §8, `hashes.txt` |
| 18 | Saves inchangés | **PASS** | §8 (`saves_before.txt` / `saves_after.txt`) |
| 19 | Aucun processus TheLongDrive résiduel | **PASS** | §8 |

## 10. Points d'attention / limites (factuels)

1. **override.cfg réécrit par le moteur à la sortie normale du jeu** (ConfigFile de Godot : `[autoload_prepend]\n\nModLoader="..."\n`, 65 o au lieu de 66). Sans effet fonctionnel constaté : le run fenêtré suivant a chargé les 2 mods, et l'installateur reconnaît le fichier comme déjà configuré. À savoir si un outil vérifie l'octet-à-octet le contenu de override.cfg après une session de jeu.
2. **settings.cfg** : mtime mis à jour par le jeu lors de ses sorties propres (contenu et taille inchangés, valeurs identiques) ; nous n'avons jamais écrit ce fichier.
3. Run `--headless --quit` : les 3 WARNING UID n'apparaissent pas (le jeu quitte avant la fin du chargement du menu) ; ce n'est pas une anomalie, le run `--headless` long et les runs fenêtrés les reproduisent à l'identique de la référence.
4. La ligne `[ERROR]` du loader pour `broken_mod` est émise sur **stderr** (préfixée `[TLD Vibe-Loader]`) en plus du journal — comportement attendu d'un log de niveau erreur, pas une erreur moteur.
5. **Pas de coquille dans le loader** : les octets sont corrects en UTF-8 — « nœud » = `6E C5 93 75 64` — dans `loader\mod_loader.gd` (ligne 596) et sa copie installée, ainsi que dans la sortie standard du jeu capturée dans `docs\evidence\headless_out.txt` (séquence `6E C5 93 75 64` vérifiée aux octets, offset 931). Le « noud » visible dans la console et dans l'extrait §4 n'est qu'un artefact de décodage de la console PowerShell 5.1 / Windows-1252 à l'affichage du caractère « œ ». `loader\mod_loader.gd` et sa copie installée `%APPDATA%\TLD\mod_loader\mod_loader.gd` sont identiques (SHA-256 `CDA8A581F80F1E0BB6B9410138B90B181B978F6DFB1280E8955272420877D72A`) ; aucune modification de code.
6. Processus headless (runs 1 et 3) : tués par `Stop-Process -Force` après le délai d'observation (pas de `--quit`), donc pas de sortie propre pour ces runs ; les runs 2, 4 et 5 sont sortis proprement.
7. L'exécutable réel n'a jamais été lancé depuis le dossier Steam en mode headless ; les runs headless utilisent le hardlink de la sandbox (même binaire, même PCK embarqué, même `user://`), les runs fenêtrés 4 et 5 utilisent l'exécutable réel du dossier Steam.

## 11. Fichiers de preuve (`E:\godot\tld-mod-loader\docs\evidence\`)

`hashes.txt`, `override.cfg`, `baseline-godot_before_loader.log`, `mod_loader-run1_headless.log`, `godot-run1_headless.log`, `headless_out.txt`, `headless_err.txt`, `loaded_marker.txt`, `quit_out.txt`, `quit_err.txt`, `godot-run2_quit.log`, `mod_loader-run2_quit.log`, `mod_loader-run3_broken.log`, `broken_out.txt`, `broken_err.txt`, `godot-run3_broken.log`, `godot-run4_windowed.log`, `mod_loader-run4_windowed.log`, `godot-run4_windowed_textlog.log`, `godot-run5_windowed2.log`, `mod_loader-run5_windowed2.log`, `integration-windowed.png`.
Captures brutes (non archivées) : `E:\godot\work\integration\` ; `saves_before.txt` / `saves_after.txt` dans `E:\godot\work\`.
