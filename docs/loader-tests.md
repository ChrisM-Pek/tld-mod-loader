# TLD Vibe-Loader — Rapport de tests du loader

Date : 2026-12-28
Version testée : **TLD Vibe-Loader 0.1.0** (`loader/mod_loader.gd`, 612 lignes, autoload `ModLoader`)
Moteur : Godot 4.8.stable.official.6b1d9928 (binaire console `E:\godot\godotengine\Godot_v4.8-stable_win64_console.exe`, mode `--headless`)
Résultat global : **143 vérifications PASS, 0 FAIL** (4 scénarios, ~2 s)

---

## 1. Périmètre et fichiers

| Élément | Chemin |
|---|---|
| Loader testé | `E:\godot\tld-mod-loader\loader\mod_loader.gd` |
| Projet Godot mock | `E:\godot\work\loader_unit\` (`project.godot`, `main.tscn`, `main.gd`, `autoload/game_first.gd`, `autoload/game_second.gd`, `mock_override.txt`) |
| Générateur de PCK de test | `E:\godot\work\pckgen\` (`project.godot`, `make_pck.gd`, script `SceneTree` + `PCKPacker`) |
| Harnais de test | `E:\godot\work\loader_unit\run_tests.js` (Node.js ; régénère tous les fixtures et lance les 4 scénarios) |
| Sorties archivées | `E:\godot\work\loader_unit\out\{A,B,C,D}.{stdout,stderr,mod_loader}.txt` (écrasées à chaque exécution) |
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

Suite complète (fixtures + 4 scénarios + assertions) :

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

## 4. Ordre d'exécution observé (précis)

Trace stdout du scénario A, dans cet ordre exact :

1. `ModLoader._init()` : journal (bannière → analyse → ordre résolu → pour chaque mod : montage PCK puis chargement de l'entrée). Les `_init()` des scripts d'entrée s'exécutent **pendant** `ModLoader._init()`, intercalés avec les logs du loader ; le crochet `mod_loaded(info)` est appelé juste après `add_child()`, donc aussi pendant `ModLoader._init()`.
2. `GameFirst._init`, `GameSecond._init` (instanciation des autoloads du jeu, dans l'ordre).
3. `GameFirst._enter_tree`, `GameSecond._enter_tree` (tous les `_enter_tree` des autoloads sont émis avant le moindre `_ready` d'autoload).
4. `_ready()` des entrées des mods, dans l'ordre de chargement (`zbase`, `adep`, `pckmod`, `pckoverride1`, `pckoverride2`), chacun sous `/root/ModLoader/Mod_<id>`.
5. `ModLoader._ready()` : ligne de résumé `8 mod(s) chargé(s) sur 16 dossier(s)`, fermeture du journal, émission de `mods_loaded` (le handler connecté dans `zbase._ready` s'exécute ici).
6. `GameFirst._ready`, `GameSecond._ready`.
7. `_ready()` de la scène principale, puis `get_tree().quit(0)`.

Conséquences vérifiées :

- Les messages du loader précèdent tous ceux des autoloads du jeu ; les scripts d'entrée peuvent être initialisés en `_init()` avant les autoloads du jeu.
- Un script d'entrée peut utiliser le nom global `ModLoader` dans `_ready()` (connexion à `mods_loaded`, appels `get_mods()`, `log()`…). Dans `_init()` et dans `mod_loaded()` le nom global n'est pas encore assigné : utiliser `self`/l'argument `info` ou différer (`call_deferred`).
- Dans `mod_loaded(info)`, `info["pck"]` est déjà rempli mais `info["order"]` vaut encore `-1` (il n'est fixé qu'après le chargement complet du mod).
- Les autoloads du jeu voient déjà les fichiers des PCK dans leur `_init()` et leur `_ready()` (testé : `GameFirst._init` lit `OVERRIDE2`).

## 5. Montage des PCK — constats

- `ProjectSettings.load_resource_pack(ProjectSettings.globalize_path("user://mods/<id>/<fichier>.pck"), true)` fonctionne appelé depuis `_init()` de l'autoload (chemin absolu globalisé, ex. `C:/Users/.../TLDLoaderUnit/mods/pckmod/packs/new.pck`).
- Un nouveau fichier (`res://modtest/added.txt`) est lisible immédiatement après le montage, depuis le script d'entrée comme depuis les autoloads du jeu et la scène principale.
- La surcharge d'un fichier existant (`res://mock_override.txt`) gagne sur le contenu de base : `BASE_CONTENT` → `OVERRIDE1` → `OVERRIDE2`. Entre deux mods qui écrasent le même fichier, **le mod chargé le plus tard gagne**.
- Montage mod par mod : dans le `_init()` de `pckmod`, seuls son propre PCK et les précédents sont visibles (`added=ADDED_BY_PCKMOD`, `override=BASE_CONTENT`) ; dans le `_init()` de `pckoverride1`, `override=OVERRIDE1` ; dans tous les `_ready()`, `override=OVERRIDE2`.
- Auto-découverte : tous les `*.pck` à la racine du dossier du mod (pas les sous-dossiers), triés par nom (insensible à la casse uniquement pour l'extension), montés dans cet ordre. `pck` absent, vide ou de type invalide → auto-découverte ; `pck` en chaîne simple accepté.
- Un PCK corrompu fait renvoyer `false` à `load_resource_pack` sans crash ; le mod est sauté.
- Les chemins de PCK et d'entrée sont validés : pas de chemin absolu, pas de `res://`/`user://`, pas de segment `..` (les `\` sont normalisés en `/`).

## 6. Journal `user://logs/mod_loader.log`

- Écrit dans `%APPDATA%\TLDLoaderUnit\logs\mod_loader.log` pour les tests (`%APPDATA%\TLD\logs\mod_loader.log` pour le vrai jeu).
- Tronqué à chaque démarrage ; chaque ligne est suivie d'un `flush()`.
- Format vérifié sur toutes les lignes : `[HH:MM:SS] [INFO|WARN|ERROR] message`.
- Bannière observée :

```text
[15:52:33] [INFO] ============================================================
[15:52:33] [INFO] TLD Vibe-Loader 0.1.0 — Godot 4.8-stable (official)
[15:52:33] [INFO] Dossier des mods : C:/Users/Chris/AppData/Roaming/TLDLoaderUnit/mods
[15:52:33] [INFO] Date : 2026-12-28 15:52:33
[15:52:33] [INFO] ============================================================
```

- Console : préfixe `[TLD Vibe-Loader] ` ; INFO/WARN sur stdout (`print`), ERROR sur stderr (`printerr`). Parité vérifiée : la suite exacte des messages INFO/WARN du journal est identique à celle de stdout, et le nombre de lignes ERROR du journal est égal au nombre de lignes `[TLD Vibe-Loader]` sur stderr (6 en scénario A).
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
3. Le montage PCK se fait mod par mod, entrée comprise : si le script d'entrée d'un mod précharge une ressource `res://` que seul un mod **ultérieur** surcharge, il verra l'ancienne version. Utiliser `_ready()` (où tous les PCK sont montés) pour charger des ressources surchargeables.
4. Les dépendances ne sont pas versionnées (`dependencies` = ids uniquement, pas de contraintes de version).
5. Un mod dont le manifeste est illisible n'a pas d'id exploitable au-delà de son nom de dossier ; ses dépendants sont diagnostiqués via ce nom de dossier.
6. `get_mods()` / `get_mod()` ne reflètent que les mods chargés avec succès (pas de liste des mods découverts ou en échec dans l'API ; le journal contient ces informations).

## 9. Nettoyage

Les exécutions sont synchrones (`spawnSync`), chaque boot se termine par `get_tree().quit(0)` après 2 frames ; aucun processus Godot ni serveur n'est laissé en arrière-plan. Les fichiers temporaires de PCK sont sous `E:\godot\work\loader_unit\tmp_src` (supprimés en fin de suite).
