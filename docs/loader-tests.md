# TLD Vibe-Loader — Rapport de tests du loader

Date : 2026-12-28
Version testée : **TLD Vibe-Loader 0.2.1** (`loader/mod_loader.gd`, 1034 lignes, autoload `ModLoader`)
Moteur : Godot 4.8.stable.official.6b1d9928 (binaire console `E:\godot\godotengine\Godot_v4.8-stable_win64_console.exe`, mode `--headless`)
Résultat global : **245 vérifications PASS, 0 FAIL** (6 scénarios A–F, ~3.1 s)

> Historique : la suite a d'abord été écrite pour le loader **0.1.0** (143 vérifications, 4 scénarios A–D). Elle a été étendue pour le loader **0.2.0** (+75 vérifications : scénario E « pages de réglages / API du menu Mods » et mises à jour des attentes de version et de la ligne INFO d'absence de menu), puis pour le loader **0.2.1** (+27 vérifications : 2 contrôles d'ordre en scénario A et scénario F « montage PCK en deux phases », 25 vérifications). Les scénarios A–E testent toujours les mêmes comportements.

---

## 1. Périmètre et fichiers

| Élément | Chemin |
|---|---|
| Loader testé | `E:\godot\tld-mod-loader\loader\mod_loader.gd` (**0.2.1**, 1034 lignes, autoload `ModLoader`) |
| Projet Godot mock | `E:\godot\work\loader_unit\` (`project.godot`, `main.tscn`, `main.gd`, `autoload/game_first.gd`, `autoload/game_second.gd`, `mock_override.txt`, `mock_lib.gd`) — en 0.2.1 : ajout de `mock_lib.gd` (`const WHO := "BASE"`) pour le scénario F |
| Générateur de PCK de test | `E:\godot\work\pckgen\` (`project.godot`, `make_pck.gd`, script `SceneTree` + `PCKPacker`) |
| Harnais de test | `E:\godot\work\loader_unit\run_tests.js` (Node.js ; régénère tous les fixtures et lance les 6 scénarios A–F) |
| Sorties archivées | `E:\godot\work\loader_unit\out\{A,B,C,D,E,F}.{stdout,stderr,mod_loader}.txt` (écrasées à chaque exécution) |
| Dossier utilisateur de test | `%APPDATA%\TLDLoaderUnit\` (dédié, nettoyé avant chaque scénario) |

Le projet mock déclare :

- `config/use_custom_user_dir=true`, `config/custom_user_dir_name="TLDLoaderUnit"`
- `config/project_settings_override="user://override.cfg"`
- autoloads de « jeu » : `GameFirst`, `GameSecond` (scripts qui tracent `_init`, `_enter_tree`, `_ready`)
- fichier de base `res://mock_override.txt` = `BASE_CONTENT`

Avant chaque scénario, le harnais recrée `%APPDATA%\TLDLoaderUnit\` avec :

- `mod_loader/mod_loader.gd` = copie du loader
- `override.cfg` :

```ini
[autoload_prepend]

ModLoader="*user://mod_loader/mod_loader.gd"
```

et les mods sous `%APPDATA%\TLDLoaderUnit\mods\<id>\`.

**Aucun test n'a touché `%APPDATA%\TLD`, le dossier du jeu ni les données de référence.**

## 2. Commandes exactes

Lancement d'un boot du projet mock (utilisé par le harnais) :

```powershell
& "E:\godot\godotengine\Godot_v4.8-stable_win64_console.exe" --headless --path E:\godot\work\loader_unit
```

Fabrication d'un PCK de test (un ou plusieurs couples `res://chemin=fichier_source`) :

```powershell
& "E:\godot\godotengine\Godot_v4.8-stable_win64_console.exe" --headless --path E:\godot\work\pckgen --script res://make_pck.gd -- <sortie.pck> "res://modtest/added.txt=<source>"
```

Suite complète (fixtures + 6 scénarios A–F + assertions) :

```powershell
node E:\godot\work\loader_unit\run_tests.js
```

`make_pck.gd` utilise `PCKPacker` dans un script `extends SceneTree`, avec `OS.get_cmdline_user_args()` pour les arguments après `--`. Le projet `pckgen` est volontairement séparé du projet mock (pas d'`override.cfg`, pas de loader chargé pendant la génération).

## 3. Scénarios et résultats

### Scénario A — découverte, ordre, dépendances, PCK, entrées, erreurs (complet)

16 dossiers dans `user://mods` + 1 fichier `readme.txt` à la racine (ignoré, loggé INFO).

| Dossier | Manifeste | Attendu | Observé |
|---|---|---|---|
| `alpha_manifest` | `name=Alpha`, `version=1.2.3`, `author=Tester`, `description`, `load_order=2`, pas d'entrée | chargé (manifeste seul), ordre 2 | OK |
| `beta` | `load_order=2` | chargé, après alpha (départage alpha) | OK, ordre 3 |
| `zbase` | `load_order=1` + `main.gd` sans clé `entry` | entrée `main.gd` auto-détectée, ordre 0 | OK |
| `adep` | `load_order=-5`, `dependencies=["zbase"]` + `main.gd` avec `mod_loaded(info)` | placé après `zbase` malgré -5 ; crochet appelé | OK, ordre 1 |
| `weird_types` | `name:123`, `version:true`, `author:["x"]`, `description:{}`, `load_order:"7"`, `dependencies:"zbase"`, `pck:42`, `entry:99` | 8 WARN, valeurs par défaut, `load_order` converti en 7, chargé | OK |
| `pckmod` | `pck:["packs/new.pck"]`, `entry:"entry.gd"` | PCK monté (sous-dossier), nouveau fichier `res://modtest/added.txt` lisible | OK |
| `pckoverride1` | pas de clé `pck`, `entry:"check.gd"` ; `01_extra.pck`, `02_override.pck` à la racine | auto-découverte triée, montage des deux | OK, `pck=["01_extra.pck","02_override.pck"]` |
| `pckoverride2` | `pck:"ov2.pck"` (chaîne), `entry:"check.gd"` | montage, écrase la surcharge de `pckoverride1` | OK |
| `disabled_mod` | `enabled:false` | INFO « désactivé », non chargé, non compté | OK |
| `missing_dep` | `dependencies:["ghost"]` | ERROR dépendance introuvable, sauté | OK |
| `baddep_child` | `dependencies:["missing_dep"]` | ERROR dépendance en échec, sauté (transitivité) | OK |
| `dep_on_disabled` | `dependencies:["disabled_mod"]` | ERROR dépend du mod désactivé | OK |
| `dep_on_badmanifest` | `dependencies:["badjson"]` | ERROR dépend d'un mod au manifeste invalide | OK |
| `badjson` | JSON invalide | ERROR `mod.json invalide`, sauté | OK |
| `badobj` | `[1,2,3]` | ERROR « doit contenir un objet JSON », sauté | OK |
| `nodep_manifest` | pas de `mod.json` | WARN `mod.json manquant`, sauté | OK |

Ordre final `get_mods()` : `zbase, adep, alpha_manifest, beta, weird_types, pckmod, pckoverride1, pckoverride2` (`order` 0..7).
Résumé : `8 mod(s) chargé(s) sur 16 dossier(s)`. Journal : 6 ERROR (les 6 mods en échec ci-dessus), 9 WARN (8 champs de `weird_types` + `mod.json manquant`).

Clés de chaque dictionnaire de `get_mods()` vérifiées exactement : `abs_dir, author, description, dir, entry, id, load_order, name, order, pck, version`.
Valeurs vérifiées : `dir="user://mods/<id>"`, `abs_dir="C:/Users/.../TLDLoaderUnit/mods/<id>"` (slashes), `load_order` entier quand la valeur JSON est entière, `entry` = `""` sans entrée, `order` = index final, `pck` = chemins relatifs effectivement montés.
API : `get_mod_count()=8`, `is_mod_loaded("__unknown__")=false`, `get_mod("__unknown__")={}`, mutations sur la copie retournée par `get_mods()` (y compris `pck`) sans effet sur `get_mod()` (copies profondes).

**Chargement en deux phases (0.2.1)** : les PCK sont tous montés (phase 1) avant le chargement de la moindre entrée (phase 2). Les scripts d'entrée s'exécutent donc avec l'état final des surcharges : `pckmod._init` observe `added=ADDED_BY_PCKMOD override=OVERRIDE2` (en 0.2.0 : `override=BASE_CONTENT`) et `pckoverride1._init` observe `override=OVERRIDE2 extra=EXTRA_OV1` (en 0.2.0 : `override=OVERRIDE1`). Deux nouvelles vérifications, en stdout et dans le journal : les 4 lignes `PCK monté` précèdent la première des 5 lignes `entrée '...' chargée`. Tout le reste du scénario A est inchangé (8 mods chargés sur 16 dossiers, 6 ERROR, 9 WARN, ordre `zbase` … `pckoverride2`).

### Scénario B — cycles et auto-dépendance

`cyc_a` ↔ `cyc_b`, `cyc_c` → `cyc_a`, `selfdep` → `selfdep`, `good` (entrée `main.gd`).

- Journal ERROR : `cyc_a` « cycle de dépendances (impliquant 'cyc_b') », `cyc_b` « cycle de dépendances (impliquant 'cyc_a') », `selfdep` « cycle de dépendances (le mod dépend de lui-même) », `cyc_c` « dépend de 'cyc_a' qui n'a pas pu être chargé (cycle ou dépendance en échec) ».
- Seul `good` est chargé (`1 mod(s) chargé(s) sur 5 dossier(s)`), son entrée s'exécute, le jeu démarre normalement (code de sortie 0).

### Scénario C — dossier utilisateur vierge (ni `mods`, ni `logs`)

- `user://mods` et `user://logs` sont créés automatiquement.
- Journal : « Dossier des mods créé : … », « 0 mod(s) chargé(s) sur 0 dossier(s) ».
- `get_mod_count()=0`, `get_mods()=[]`, `res://mock_override.txt` intact, `res://modtest/added.txt` absent, boot normal.

### Scénario D — erreurs d'entrée et de PCK, id avec point

| Dossier | Cas | Attendu / observé |
|---|---|---|
| `badentry_missing` | `entry:"does_not_exist.gd"` | ERROR « script d'entrée introuvable », mod **chargé** sans entrée |
| `badentry_refcounted` | script `extends RefCounted` | ERROR « doit étendre Node », mod chargé sans entrée |
| `badentry_syntax` | script avec erreur de syntaxe | ERROR « ne peut pas être instancié » (Godot logue aussi l'erreur de parsing), mod chargé sans entrée |
| `badentry_escape` | `entry:"../escape.gd"` | ERROR « chemin de script d'entrée invalide », mod chargé sans entrée |
| `pck_as_string` | `pck:"single.pck"`, `entry:"check.gd"` | monté, `res://modtest/single.txt` = `SINGLE_OK` lu dans `_ready()` |
| `badpck_missing` | `pck:["nope.pck"]` | ERROR « PCK introuvable », mod **sauté** |
| `dep_on_badpck` | dépend de `badpck_missing` | ERROR « sa dépendance 'badpck_missing' n'a pas été chargée », sauté |
| `badpck_corrupt` | `corrupt.pck` = texte quelconque | `load_resource_pack` renvoie `false` → ERROR « échec du montage du PCK 'corrupt.pck' », sauté |
| `badpck_escape` | `pck:["../outside.pck"]` | ERROR « chemin de PCK invalide », sauté |
| `dot.id` | id contenant un point + `main.gd` | chargé ; nœud nommé `Mod_dot_id` (assaini), parent `ModLoader` |

Résultat : 6 mods chargés sur 10 dossiers, 8 ERROR, ordre `badentry_missing, badentry_refcounted, badentry_syntax, badentry_escape, pck_as_string, dot.id`.

### Scénario E — pages de réglages des mods / API du menu Mods (75 vérifications)

Ajouté pour le loader 0.2.0. Fixtures : `pageman` (`name="Page Man"`, `version="2.1.0"`, `description="Description du manifeste"`, `load_order=1`) et `zpage` (`name="Zed Page"`, `version="0.3.0"`, `load_order=2`), deux mods avec script d'entrée `main.gd` qui appellent l'API dans leur `_ready()` et tracent des lignes `MOCK PAGES …` (dont des vidages JSON de `get_mod_pages()`). Le projet mock **n'a pas d'autoload `/root/Menu`** : cette suite couvre l'API et le registre des pages uniquement (la page native `ModsPage` elle-même relève du rapport de test en jeu `docs/mods-menu-test.md`).

| # | Vérification | Attendu / observé |
|---|---|---|
| 1 | Avant tout enregistrement | `get_mod_pages()` vide, `has_mod_page("pageman")` faux, `unregister_mod_page("pageman")` faux ; les mods sans page sont chargés normalement : `get_mod_count()=2`, `get_mods()` = `pageman, zpage`, aucune entrée d'id `mods` (`is_mod_loaded("mods")` faux) — la page native n'est pas un mod |
| 2 | Surface publique | `has_method("register_mod_page"/"unregister_mod_page"/"has_mod_page"/"get_mod_pages")` vrais, signal `mod_pages_changed` présent ; constantes `MODS_MENU_ID="mods"`, `MODS_MENU_TITLE="Mods"`, `MODS_MENU_ORDER=20`, `LOADER_VERSION="0.2.1"` |
| 3 | Enregistrement valide, titre vide | `register_mod_page("pageman", "", Callable(self, "_build_plain"))` → `true` ; titre replié sur le nom du manifeste « Page Man » ; `has_mod_page` vrai (y compris id entouré d'espaces, `strip_edges`) |
| 4 | Forme de la page | 1 seule entrée ; clés exactes `description, mod_id, mod_name, mod_version, order, title` ; valeurs `title="Page Man"`, `order=50` (int), `description="Description du manifeste"`, `mod_name="Page Man"`, `mod_version="2.1.0"`, `mod_id="pageman"` |
| 5 | Copies | muter le dictionnaire/tableau renvoyé par `get_mod_pages()` (titre, ordre, clé ajoutée, entrée ajoutée) ne change pas l'état interne ; `_get_mod_page("inconnu")` → `{}` |
| 6 | Page interne / builder | `_get_mod_page("pageman")` contient `builder` (clés `builder, description, mod_id, order, title`), builder valide appelable → `Control` nommé `PagePerso` ; le builder est absent des copies publiques |
| 7 | Appels rejetés | `register_mod_page("inconnu", …)` faux + WARN « mod inconnu ou non chargé » ; `register_mod_page("", …)` et `register_mod_page("   ", …)` faux + WARN « identifiant de mod vide » ; `register_mod_page("pageman", "X", Callable())` faux + WARN « builder invalide » ; état inchangé (1 page, titre « Page Man »), aucun signal émis |
| 8 | Options et remplacement | `register_mod_page("pageman", "  Page Perso  ", …, {"order": "7.5", "description": "Desc perso", "inconnu": 1})` → `true`, titre épuré « Page Perso », `order=7.5`, description « Desc perso », toujours une seule entrée (remplacement, pas de doublon), WARN « 'order' fourni en chaîne ('7.5') converti en nombre », option inconnue ignorée silencieusement |
| 9 | Options invalides | `{"order": "abc", "description": 42}` → `true`, titre « Bad options », `order=50` (défaut) + WARN « 'order' doit être un nombre (reçu String) — 50 utilisé », description repliée sur celle du manifeste + WARN « 'description' doit être une chaîne (reçue int) — description du manifeste utilisée » |
| 10 | Tri | ordre croissant sur `order` puis titre insensible à la casse puis `mod_id` : pageman(`order=5`, « Page Man ») avant zpage(`order=50`, « Zed ») ; zpage(`order=5`, « Alpha ») avant pageman(`order=5`, « Page Man ») ; égalité order+titre → `pageman` avant `zpage` |
| 11 | Signal `mod_pages_changed` | compteur connecté depuis `pageman._ready()` : exactement 1 émission par enregistrement accepté et par retrait réussi (10 au total sur le scénario), aucune pour les appels rejetés (unknown, id vide, builder invalide, retrait d'un mod sans page) |
| 12 | Désenregistrement | `unregister_mod_page("pageman")` → `true` puis `false` ; `has_mod_page("pageman")` faux ; `get_mod_pages()` ne contient plus que zpage puis devient vide après retrait de zpage ; `unregister_mod_page("inconnu")` faux ; `get_mod_count()` reste 2, `get_mods()` = `pageman, zpage`, toujours pas d'entrée `mods` |
| 13 | Journal — INFO | 8 lignes `Mod '<id>' : page de réglages '<titre>' enregistrée pour le menu Mods` (pageman « Page Man » ×3, « Page Perso » ×1, « Bad options » ×1, « Alpha » ×1 ; zpage « Zed » ×1, « Alpha » ×1) et 2 lignes `Mod '<id>' : page de réglages retirée du menu Mods` (pageman, zpage) |
| 14 | Journal — WARN / ERROR | 7 WARN exactement (mod inconnu ×1, id vide ×2, builder invalide ×1, order chaîne ×1, order invalide ×1, description invalide ×1) ; 0 ERROR ; aucun message sur stderr |
| 15 | Menu absent | `Autoload Menu introuvable : bouton Mods natif non installé` (INFO) présent exactement une fois, avant le résumé, dans stdout comme dans le journal ; aucune ligne `[TLD Vibe-Loader]` après `2 mod(s) chargé(s) sur 2 dossier(s)` |
| 16 | Parité stdout / journal | suite exacte des messages INFO/WARN identique entre stdout et journal (y compris les logs émis pendant les `_ready()` des mods), format `[HH:MM:SS] [NIVEAU] message` respecté, ordre stdout complet vérifié, code de sortie 0 |

Total du scénario E : **74 vérifications** (dont le format du journal) + **1 nouvelle vérification en scénario A** (ligne INFO d'absence de Menu unique avant le résumé) = **+75 vérifications** par rapport à la suite 0.1.0 (143 → 218).

Mises à jour des attentes existantes pour 0.2.0 (scénarios A–D) :

- **Scénario A** : marqueur de séquence et bannière du journal `TLD Vibe-Loader 0.1.0` → `TLD Vibe-Loader 0.2.0` (2 assertions).
- **Scénario A** : nouvelle vérification de la ligne INFO `Autoload Menu introuvable : bouton Mods natif non installé` (une seule occurrence, avant le résumé) — le journal et stdout la contiennent désormais dans tous les scénarios.
- **Scénarios A–D** : tout le reste est inchangé et passe (parité stdout/journal, format du journal, dernier message loader = résumé, comptes ERROR/WARN du scénario A : 6 ERROR / 9 WARN) ; aucune assertion n'a été relâchée.

### Scénario F — montage PCK en deux phases (25 vérifications)

Ajouté pour le loader 0.2.1. Fixtures : `mock_lib.gd` à la racine du projet mock (`extends RefCounted`, `const WHO := "BASE"`) ; mod `early_user` (`name="Early User"`, `load_order: 0`, `main.gd` auto-détecté commençant par `const Lib = preload("res://mock_lib.gd")` et traçant `MOCK MOD early_user._init who=…` / `_ready who=…`) et mod `late_override` (`name="Late Override"`, `load_order: 10`, `entry: ""` sans entrée, `mod.pck` auto-découvert généré par `makePck` fournissant `res://mock_lib.gd` avec `const WHO := "OVERRIDE"`).

Pourquoi : avec l'ancien chargement en une passe (monter le PCK du mod puis charger son entrée, mod par mod), le script d'entrée de `early_user` (`load_order: 0`, chargé en premier) était compilé **avant** le montage du PCK de `late_override` : son `preload("res://mock_lib.gd")` résolvait `BASE` et la surcharge arrivait trop tard. En deux phases, tous les PCK sont montés avant la compilation des entrées : `early_user` voit `OVERRIDE` dès son `_init()`. C'est la même classe de bug qu'en jeu réel avec `usure_pneus` (`load_order: 0`, références typées à `Vehicle` / `VehicleWheel`) qui figeait `vehicle.gd` / `vehicle_surfaces.gd` avant la surcharge PCK de `grip_menu` (`load_order: 15`). Le projet mock n'a pas d'autoload `/root/Menu` : la page native `ModsPage` reste couverte par les rapports de test en jeu.

| # | Vérification(s) | Attendu / observé |
|---|---|---|
| 1–2 | Génération du PCK (`pckgen mod.pck`, `F: PCK late_override genere`) | `late_override/mod.pck` créé, contenant `res://mock_lib.gd` (`WHO="OVERRIDE"`) |
| 3–6 | Boot : code de sortie 0, aucune erreur de parsing GDScript (`Parse Error` absent de stdout, aucun `mod_loader.gd` sur stderr), journal présent, format de toutes les lignes du journal (`[HH:MM:SS] [INFO\|WARN\|ERROR] message`) | OK |
| 7 | Ordre des mods chargés (`get_mods()`) | `early_user,late_override` |
| 8 | `get_mod_count()` (scène principale) | `2` |
| 9–11 | `late_override` : `pck` auto-découvert `["mod.pck"]`, `entry=""`, `order=1` | OK |
| 12–13 | `early_user` : `entry="main.gd"`, `order=0` | OK |
| 14 | `early_user._init` | `MOCK MOD early_user._init who=OVERRIDE` |
| 15 | `early_user._ready` | `MOCK MOD early_user._ready who=OVERRIDE` |
| 16 | `FileAccess.get_file_as_string("res://mock_lib.gd")` dans `_ready()` | contient `OVERRIDE` (`contains_override=true`) |
| 17 | Séquence stdout complète | bannière `TLD Vibe-Loader 0.2.1` → `Mod 'late_override' : PCK découverts automatiquement : mod.pck` → `PCK monté 'mod.pck'` → `MOCK MOD early_user._init who=OVERRIDE` → `Mod 'early_user' : entrée 'main.gd' chargée (nœud 'Mod_early_user')` → `chargé [1/2]` → `chargé [2/2]` → `early_user._ready who=OVERRIDE` → `2 mod(s) chargé(s) sur 2 dossier(s)` → `MOCK Main._ready count=2` → `MOCK Main.quit` |
| 18 | stdout : montage du PCK avant la première entrée | index de `Mod 'late_override' : PCK monté 'mod.pck'` < index de la première ligne `chargée (nœud` |
| 19 | Journal : entrée de `early_user` après le montage du PCK de `late_override` | OK |
| 20 | Journal : `Mod 'late_override' : PCK découverts automatiquement : mod.pck` | présente |
| 21 | Journal : résumé `2 mod(s) chargé(s) sur 2 dossier(s)` | présent |
| 22–23 | Journal : nombre de lignes `ERROR` / `WARN` | 0 / 0 |
| 24 | Nombre de messages `[TLD Vibe-Loader]` sur stdout = nombre de lignes INFO/WARN du journal | égalité vérifiée |
| 25 | Parité stdout / journal (INFO/WARN) | suites identiques |

Total du scénario F : **25 vérifications**. Avec les 2 contrôles d'ordre ajoutés en scénario A, la suite passe de 218 (0.2.0) à **245 vérifications** (0.2.1).

Mises à jour des attentes existantes pour 0.2.1 (scénarios A–E) :

- **Version** : bannière du journal et marqueur de séquence `TLD Vibe-Loader 0.2.0` → `TLD Vibe-Loader 0.2.1` (scénario A) ; `LOADER_VERSION="0.2.1"` (scénario E).
- **Scénario A — deux phases** : `pckmod._init` observe `added=ADDED_BY_PCKMOD override=OVERRIDE2` (au lieu de `override=BASE_CONTENT`) et `pckoverride1._init` observe `override=OVERRIDE2 extra=EXTRA_OV1` (au lieu de `override=OVERRIDE1`) ; 2 nouvelles vérifications d'ordre (stdout et journal) : toutes les lignes `PCK monté` avant la première ligne `entrée '...' chargée`.
- **Scénarios A–E** : tout le reste est inchangé et passe (A : 9 WARN / 6 ERROR ; B ; C ; D : 8 ERROR ; E : 7 WARN / 0 ERROR ; parité stdout/journal ; dernière ligne loader = résumé) ; aucune assertion n'a été relâchée.

## 4. Ordre d'exécution observé (précis)

Trace stdout du scénario A, dans cet ordre exact :

1. `ModLoader._init()` : journal (bannière → analyse → ordre résolu → **phase 1** : pour chaque mod dans l'ordre, montage de ses PCK → **phase 2** : pour chaque mod dans l'ordre, chargement de son entrée puis lignes de chargement). Les `_init()` des scripts d'entrée s'exécutent **pendant** `ModLoader._init()`, en phase 2 : toutes les lignes `PCK monté` précèdent le premier `_init()` d'entrée (vérifié en A et F) ; le crochet `mod_loaded(info)` est appelé juste après `add_child()`, donc aussi pendant `ModLoader._init()`.
2. `GameFirst._init`, `GameSecond._init` (instanciation des autoloads du jeu, dans l'ordre).
3. `GameFirst._enter_tree`, `GameSecond._enter_tree` (tous les `_enter_tree` des autoloads sont émis avant le moindre `_ready` d'autoload).
4. `_ready()` des entrées des mods, dans l'ordre de chargement (`zbase`, `adep`, `pckmod`, `pckoverride1`, `pckoverride2`), chacun sous `/root/ModLoader/Mod_<id>`.
5. `ModLoader._ready()` : tentative d'installation de la page native « Mods » dans `/root/Menu` (depuis la 0.2.0 ; le projet mock n'a pas de Menu, donc ligne INFO `Autoload Menu introuvable : bouton Mods natif non installé`), ligne de résumé `8 mod(s) chargé(s) sur 16 dossier(s)`, fermeture du journal, émission de `mods_loaded` (le handler connecté dans `zbase._ready` s'exécute ici).
6. `GameFirst._ready`, `GameSecond._ready`.
7. `_ready()` de la scène principale, puis `get_tree().quit(0)`.

Conséquences vérifiées :

- Les messages du loader précèdent tous ceux des autoloads du jeu ; les scripts d'entrée peuvent être initialisés en `_init()` avant les autoloads du jeu.
- Un script d'entrée peut utiliser le nom global `ModLoader` dans `_ready()` (connexion à `mods_loaded`, appels `get_mods()`, `log()`…). Dans `_init()` et dans `mod_loaded()` le nom global n'est pas encore assigné : utiliser `self`/l'argument `info` ou différer (`call_deferred`).
- Dans `mod_loaded(info)`, `info["pck"]` est déjà rempli mais `info["order"]` vaut encore `-1` (il n'est fixé qu'après le chargement complet du mod).
- Les autoloads du jeu voient déjà les fichiers des PCK dans leur `_init()` et leur `_ready()` (testé : `GameFirst._init` lit `OVERRIDE2`).
- Tout script d'entrée compile et s'exécute après le montage de **tous** les PCK (0.2.1) : un `preload("res://…")` en tête d'entrée voit la surcharge d'un mod de `load_order` supérieur (scénario F).

## 5. Montage des PCK — constats

- `ProjectSettings.load_resource_pack(ProjectSettings.globalize_path("user://mods/<id>/<fichier>.pck"), true)` fonctionne appelé depuis `_init()` de l'autoload (chemin absolu globalisé, ex. `C:/Users/.../TLDLoaderUnit/mods/pckmod/packs/new.pck`).
- Un nouveau fichier (`res://modtest/added.txt`) est lisible immédiatement après le montage, depuis le script d'entrée comme depuis les autoloads du jeu et la scène principale.
- La surcharge d'un fichier existant (`res://mock_override.txt`) gagne sur le contenu de base : `BASE_CONTENT` → `OVERRIDE1` → `OVERRIDE2`. Entre deux mods qui écrasent le même fichier, **le mod chargé le plus tard gagne**.
- Montage en deux phases (0.2.1) : **tous** les PCK sont montés (phase 1) avant que le moindre script d'entrée ne soit chargé (phase 2). Dans le scénario A, le dernier PCK de l'ordre (`ov2.pck`) est donc déjà monté quand les entrées se compilent : `pckmod._init` observe `added=ADDED_BY_PCKMOD override=OVERRIDE2` et `pckoverride1._init` observe `override=OVERRIDE2 extra=EXTRA_OV1` ; dans tous les `_ready()`, `override=OVERRIDE2`. En 0.2.0 (chargement mod par mod), `pckmod._init` voyait encore `override=BASE_CONTENT` et `pckoverride1._init` `override=OVERRIDE1` : c'est ce gel des scripts déjà compilés que corrige la 0.2.1 (scénario F).
- Surcharge d'un script préchargé (`preload`) : scénario F — le script d'entrée d'un mod `load_order: 0` qui fait `preload("res://mock_lib.gd")` voit la version fournie par le PCK d'un mod `load_order: 10` (`WHO="OVERRIDE"` au lieu de `WHO="BASE"`), dans `_init()`, dans `_ready()` et via `FileAccess.get_file_as_string()`.
- Auto-découverte : tous les `*.pck` à la racine du dossier du mod (pas les sous-dossiers), triés par nom (insensible à la casse uniquement pour l'extension), montés dans cet ordre. `pck` absent, vide ou de type invalide → auto-découverte ; `pck` en chaîne simple accepté.
- Un PCK corrompu fait renvoyer `false` à `load_resource_pack` sans crash ; le mod est sauté.
- Les chemins de PCK et d'entrée sont validés : pas de chemin absolu, pas de `res://`/`user://`, pas de segment `..` (les `\` sont normalisés en `/`).

## 6. Journal `user://logs/mod_loader.log`

- Écrit dans `%APPDATA%\TLDLoaderUnit\logs\mod_loader.log` pour les tests (`%APPDATA%\TLD\logs\mod_loader.log` pour le vrai jeu).
- Tronqué à chaque démarrage ; chaque ligne est suivie d'un `flush()`.
- Format vérifié sur toutes les lignes : `[HH:MM:SS] [INFO|WARN|ERROR] message`.
- Bannière observée :

```text
[23:07:51] [INFO] ============================================================
[23:07:51] [INFO] TLD Vibe-Loader 0.2.1 — Godot 4.8-stable (official)
[23:07:51] [INFO] Dossier des mods : C:/Users/Chris/AppData/Roaming/TLDLoaderUnit/mods
[23:07:51] [INFO] Date : 2026-12-28 23:07:51
[23:07:51] [INFO] ============================================================
```

- Console : préfixe `[TLD Vibe-Loader] ` ; INFO/WARN sur stdout (`print`), ERROR sur stderr (`printerr`). Parité vérifiée : la suite exacte des messages INFO/WARN du journal est identique à celle de stdout, et le nombre de lignes ERROR du journal est égal au nombre de lignes `[TLD Vibe-Loader]` sur stderr (6 en scénario A).
- Depuis la 0.2.0 (y compris en 0.2.1), dans le projet mock (pas de `/root/Menu`), chaque boot émet en INFO `Autoload Menu introuvable : bouton Mods natif non installé` juste avant la ligne de résumé ; elle est vérifiée présente exactement une fois, avant le résumé, dans stdout et dans le journal.
- Ordre des lignes en 0.2.1 : toutes les lignes `PCK monté` précèdent toutes les lignes `entrée '...' chargée`, dans stdout comme dans le journal (vérifié en scénarios A et F).
- Un `log()` tardif (après `_ready()`, journal refermé) rouvre le fichier en ajout ; un `log()` émis depuis un `_ready()` d'entrée de mod (avant `ModLoader._ready()`) atterrit bien dans le journal.
- Tout ce qui explique un échec est dans le journal seul : dossier analysé, mod trouvé (nom, version, load_order, dépendances, entrée), raison de chaque rejet (manifeste manquant/invalide/non-objet, désactivé, dépendance introuvable/désactivée/en échec/cycle, PCK introuvable/invalide/échec de montage, entrée introuvable/invalide/non-GDScript/non instanciable/non-Node), ordre résolu, chaque montage PCK avec son résultat, chaque entrée chargée, résumé final.

## 7. Précisions et écarts de schéma `mod.json`

Aucun écart par rapport au schéma demandé ; précisions de comportement :

| Cas | Comportement |
|---|---|
| `name`/`version` chaîne vide | remplacés par l'id / `0.0.0` |
| `name`, `version`, `author`, `description` de mauvais type | WARN (nom de type Godot : `float`, `bool`, `Array`, `Dictionary`, `String`) + valeur par défaut |
| `enabled` de mauvais type | WARN + `true` |
| `load_order` chaîne numérique (`"7"`) | WARN + conversion en nombre |
| `load_order` autre type / chaîne non numérique | WARN + `0` |
| `load_order` non entier (`2.5`) | accepté tel quel (tri numérique) ; stocké en `float` dans `info.load_order` ; un entier JSON est restitué en `int` |
| `dependencies` de mauvais type | WARN + `[]` |
| `dependencies` : éléments non-chaîne ou vides | WARN + ignorés ; doublons dédupliqués |
| `pck` de mauvais type / absent / vide | WARN si mauvais type, puis auto-découverte des `*.pck` à la racine |
| `pck` tableau avec éléments invalides | WARN + éléments ignorés ; si la liste résultante est vide → auto-découverte |
| `entry` de mauvais type | WARN + comportement par défaut (`main.gd` s'il existe) |
| `entry` = `""` | aucune entrée |
| `enabled:false` | INFO, le mod n'est ni chargé ni compté, mais reste « connu » pour diagnostiquer les dépendances qui le visent |
| Dépendance vers un dossier au manifeste invalide | ERROR « dépend du mod 'X' qui a échoué au chargement (raison) » |

Autres points :

- **Échec de montage d'un PCK** → le mod entier est ignoré (non compté, absent de `get_mods()`), et ses dépendants sont sautés avec ERROR. Les PCK du mod déjà montés avant l'échec restent montés (l'engine ne permet pas de démonter) : ne pas compter sur les fichiers d'un mod en échec.
- **Erreur d'entrée** (script absent, invalide, non-Node…) → ERROR, l'entrée est ignorée mais le mod reste chargé et ses PCK restent montés ; `info.entry` conserve la valeur déclarée.
- **`func log()` et fonction native `log()`** : GDScript résout l'appel non qualifié `log(...)` vers la fonction mathématique native même dans la classe. Tous les appels internes du loader utilisent `self.log(...)` ; ne pas les « simplifier » en `log(...)`. `@warning_ignore("shadowed_global_identifier")` est posé sur la déclaration.
- **`get_mods()` et `get_mod()`** renvoient des copies profondes ; `mods_loaded` émet une copie profonde équivalente.

## 8. Limites connues

1. Les tests tournent avec le binaire éditeur Godot 4.8 sur un projet dossier (pas le template d'export ni le vrai jeu) ; le boot réel via `%APPDATA%\TLD\override.cfg` reste à valider par le test d'intégration de l'orchestrateur. Le mécanisme d'autoload `prepend` et l'ordre observé ici viennent du même code moteur (`main.cpp`), mais le chargement de GDScript texte depuis `user://` et `load_resource_pack` en template exporté ne sont pas couverts ici.
2. Pas de test de performance ni de gros PCK / nombreux mods (16 dossiers, 5 PCK).
3. Le chargement en deux phases (0.2.1) monte tous les PCK avant de compiler les entrées : un script d'entrée qui précharge une ressource `res://` voit la surcharge d'un mod **ultérieur** (scénario F) — c'était la limite de la 0.2.0, corrigée. Limite restante : les ressources chargées par le moteur avant `ModLoader._init()`, ou par un mod dont un PCK a échoué après un premier montage réussi (§7), ne sont pas couvertes.
4. Les dépendances ne sont pas versionnées (`dependencies` = ids uniquement, pas de contraintes de version).
5. Un mod dont le manifeste est illisible n'a pas d'id exploitable au-delà de son nom de dossier ; ses dépendants sont diagnostiqués via ce nom de dossier.
6. `get_mods()` / `get_mod()` ne reflètent que les mods chargés avec succès (pas de liste des mods découverts ou en échec dans l'API ; le journal contient ces informations).
7. La page native « Mods » (`ModsPage`, installation dans `/root/Menu`, rendu et navigation) n'est **pas** couverte par cette suite (scénarios A–F, y compris F en 0.2.1) : le projet mock n'a pas d'autoload Menu. Le harnais couvre uniquement l'API et le registre des pages de réglages (`register_mod_page`, `unregister_mod_page`, `has_mod_page`, `get_mod_pages`, `_get_mod_page`, signal `mod_pages_changed`, constantes). La page elle-même relève du rapport de test en jeu `docs/mods-menu-test.md`.

## 9. Nettoyage

Les exécutions sont synchrones (`spawnSync`), chaque boot se termine par `get_tree().quit(0)` après 2 frames ; aucun processus Godot ni serveur n'est laissé en arrière-plan. Les fichiers temporaires de PCK sont sous `E:\godot\work\loader_unit\tmp_src` (supprimés en fin de suite).
