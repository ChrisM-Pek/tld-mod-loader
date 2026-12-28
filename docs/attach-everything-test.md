# Attach Everything — test fonctionnel en jeu

> **Passe 1 = v1.0.0** : tout le contenu ci-dessous jusqu'à « Limites et observations » / « Preuves » inclus décrit la passe 1 (mod v1.0.0, 2026-12-28 16:51–16:53). La **passe 2 (mod v1.1.0)** est ajoutée à la fin du document.

Test réel du mod **Attach Everything** dans The Long Drive (Godot 4.8-stable, TLD Vibe-Loader 0.1.0), exécuté le 2026-12-28 entre 16:51 et 16:53.

## Objectif

Vérifier en jeu, sans simulation ni lecture de code seule, que le mod :

1. ajoute à chaque objet du monde un composant `Attachable` générique réglé comme celui du raklap (`rigid = true`, `sits = true`) ;
2. laisse intacts les composants natifs (raklap, szelveny, ornements `attachable0x`, tournevis `Stuck`, objets `ATTACH_AT_START`) ;
3. permet réellement d'attacher un objet quelconque à un véhicule, à un autre objet et au monde statique, de le détacher, de sérialiser l'attache (`save_data`) et de la restaurer (`load_data`, chemin utilisé au chargement d'une sauvegarde).

## Environnement

- Binaire : `C:\Users\Chris\AppData\Local\Temp\opencode\tld_sandbox\TheLongDrive.exe` (lien dur vers l'exe Steam, même `%APPDATA%\TLD`) ; dossier de jeu non modifié.
- Mods présents dans `%APPDATA%\TLD\mods` : `attach_everything` (load_order 20, `mod.pck`) et le mod de test temporaire `attach_ev_test` (load_order 100, `main.gd`), créé pour l'occasion puis supprimé.
- Démarrage automatique : `[game] skip_main_menu=true` ajouté à `settings.cfg` (section absente à l'origine), pour entrer directement dans `TldWorld` (`res://addons/tld_items/tld_world.tscn`, objets sous `/root/TldWorld/Items`).
- Sauvegarde préalable de `saves\`, `settings.cfg`, `override.cfg` et des SHA-256 de `mods\attach_everything` dans `E:\godot\work\attach_ev\backup`.
- Trois lancements : headless n°1 (16:51:06), headless n°2 (16:51:39), fenêtré (16:52:28). Voir « Premier essai » et « Headless vs fenêtré ».

## Méthode

Le mod de test `attach_ev_test` (script `main.gd`, `extends Node`, chargé par le loader) écrit chaque ligne dans `user://logs/attach_ev_test.txt` (flush après chaque ligne) et un inventaire détaillé dans `user://logs/attach_ev_inventory.txt`. Il :

1. attend le gestionnaire `tld_things` et au moins 3 corps du groupe `thing` (poll 0,5 s), puis 5 s de stabilisation ;
2. inventorie tous les corps du groupe `thing` : nom, masse, `freeze`, méta `thing` (chemin, `kind`), enfants `Attachable`/`Stuck` (script, `sits`, `rigid`, `flat`, `attached`, `target_path`) ; compte les corps sans Attachable et vérifie les flags des Attachables génériques et des objets spéciaux ;
3. choisit `A` = objet générique (Attachable du mod, non gelé, non attaché, masse proche de 1 kg, hors `/parts/`) et `B` = autre objet générique libre, puis exécute avec les appels mêmes du gameplay :
   - 3.1 `attach_to(véhicule, pos + 1,2 m, UP, 0)` (snap Flat) → `attached`, `target_path` = chemin du véhicule, `freeze`, distance < 6 m ;
   - 3.2 `save_data()` → dictionnaire avec `target`, `point` (Vector3), `basis` (Basis), `local_basis` (Basis) ;
   - 3.3 `detach()` → `attached = false`, `freeze = false` ;
   - 3.4 `load_data(d)` (attente 2 s) → `attached = true`, même cible, `freeze = true`, plus écart de la position locale au véhicule < 0,10 m ;
   - 3.5 `attach_to(B, pos + 0,3 m, UP, 1)` (snap Closest) → cible = chemin de `B`, puis détachement ;
   - 3.6 `attach_to(null, pos + 0,5 m, UP, 0)` (monde statique) → `attached`, `target_path = ""`, `freeze`, position stable à 0,05 m près pendant 0,5 s, puis détachement ;
   - 3.7 état final de `A` : détaché ;
4. termine par `RESULT: PASS (n/n checks)` ou `RESULT: FAIL` + liste des échecs, puis `DONE`.

## Résultat

**Résultat : `RESULT: PASS (18/18 checks, 0 skipped)` en headless comme en fenêtré.**

| # | Scénario | Critère | Headless 16:51:39 | Fenêtré 16:52:28 |
|---|----------|---------|-------------------|------------------|
| 1.1 | Inventaire | ≥ 3 corps dans `thing` | PASS (141) | PASS (142) |
| 1.3 | Inventaire | 0 objet non-skeleton sans Attachable | PASS (0) | PASS (0) |
| 2.1 | Flags | Attachable générique : `rigid=true`, `sits=true` | PASS (119/119) | PASS (119/119) |
| 2.2 | Natifs | raklap : `sits=true`, `rigid=true` | PASS (2) | PASS (2) |
| 2.3 | Natifs | szelveny : `sits=true`, `rigid=true`, `flat=false` | PASS (3) | PASS (3) |
| 2.4 | Natifs | ornements `attachable0x` : `sits=false`, `rigid=false` | PASS (6) | PASS (7) |
| 2.5 | Natifs | tournevis : nœud `Stuck` seul, pas d'`Attachable` en plus | PASS (10) | PASS (10) |
| 3.1 | Attache véhicule | `attached`, `target_path` = chemin du véhicule, `freeze`, distance < 6 m | PASS (Car01, 1,35 m) | PASS (StartCar, 1,35 m) |
| 3.2 | `save_data` | `target`, `point` Vector3, `basis` Basis, `local_basis` Basis | PASS | PASS |
| 3.3 | Détachement | `attached=false`, `freeze=false` | PASS | PASS |
| 3.4 | `load_data` (restauration) | `attached=true`, même cible, `freeze=true` | PASS | PASS |
| 3.4b | Position restaurée | écart local au véhicule < 0,10 m | PASS (0,0000 m) | PASS (0,0000 m) |
| 3.5 | Attache objet → objet | `attached=true`, cible = `Items/OilCan` | PASS | PASS |
| 3.5b | Détachement après 3.5 | `attached=false`, `freeze=false` | PASS | PASS |
| 3.6 | Attache monde statique | `attached=true`, `target_path=""`, `freeze=true` | PASS | PASS |
| 3.6b | Verrou statique | déplacement < 0,05 m en 0,5 s | PASS (0,0000 m) | PASS (0,0000 m) |
| 3.6c | Détachement après 3.6 | `attached=false`, `freeze=false` | PASS | PASS |
| 3.7 | État final | `A` détaché | PASS | PASS |

- Objets testés : `A = Polip` (1,000 kg, `pickupable/polip/polip.tscn`) et `B = OilCan` (2,000 kg) dans les deux runs ; véhicule : `Car01` en headless, `StartCar` en fenêtré (groupe `vehicle`).
- Journal `godot.log`, stdout et stderr des deux runs : **aucune** ligne `SCRIPT ERROR`, `ERROR`, `Parse Error`, `Failed to instantiate` ; uniquement les 3 `WARNING` d'UID `car04_*` habituels (identiques au démarrage normal).
- Le loader charge bien les deux mods : `attach_everything` (PCK monté) puis `attach_ev_test`.

### Premier essai headless (16:51:06) — bug du script de test, pas du mod

Le premier jet du script de test classait les Attachables génériques avec la condition erronée `sits and rigid and not flat` (le mod laisse `flat = true` par défaut, seul szelveny a `flat = false`). Résultat : `FAIL 2.1 ... n=0 non_conformes=114` et `FAIL 3.0 selection objet A ... generiques=0`, alors que les 114 objets listés affichaient tous `sits=true rigid=true flat=true`. Condition corrigée en `sits and rigid`, puis runs ci-dessus. Sortie brute du 1er essai : `evidence/attach_ev/attach_ev_test_headless_run1_bug_script.txt`.

## Extraits bruts — `attach_ev_test.txt` (headless, 2e essai)

```text
BOOT t=3.4s engine=4.8-stable (official) display=headless headless=true
INFO monde pret apres 0.5s t=8.1s scene=TldWorld path=res://addons/tld_items/tld_world.tscn things=/root/TldWorld/Items bodies_thing=141
INV 1.1 total=141 scene=TldWorld meta_thing_absent=0 vehicles_dans_thing=0
PASS 1.1 corps dans le groupe thing: total=141
INFO 1.2 repartition: total=141 skeleton=0 sans_meta_thing=0 avec_attachable=141 non_skeleton_sans_attachable=0
PASS 1.3 objets non-skeleton sans Attachable: count=0 (aucun)
PASS 2.1 Attachable generique du mod (rigid=true sits=true): n=119 non_conformes=0 (aucun)
PASS 2.2 raklap natif inchange (sits=true rigid=true): n=2 Attachable[script=tld_attachable.gd sits=true rigid=true flat=true attached=false target='']
PASS 2.3 szelveny natif inchange (sits=true rigid=true flat=false): n=3 Attachable[script=tld_attachable.gd sits=true rigid=true flat=false attached=false target='']
PASS 2.4 ornements attachable0x natifs (sits=false rigid=false): n=6 Attachable[script=tld_attachable.gd sits=false rigid=false flat=true attached=false target='']
PASS 2.5 tournevis: noeud Stuck present, aucun Attachable en plus: n=10 conforme
INFO 2.6 objets ATTACH_AT_START presents=1 deja_attaches=1
INFO 3.0 selection A=Polip mass=1.000 path=res://assets/items/pickupable/polip/polip.tscn | B=OilCan | vehicule=Car01(RigidBody3D)
INFO 3.0 details B=OilCan mass=2.000 path=res://assets/items/pickupable/cans/oil_can/oil_can.tscn
PASS 3.1 attache vehicule: vehicule=Car01(RigidBody3D) attached=true target='Car01' attendu='Car01' freeze=true dist=1.35
PASS 3.2 save_data: attached=true keys=[&"target", &"point", &"basis", "local_basis"] target='Car01' target_path='Car01' point=(0.000026, 1.204658, -0.028742) point_type=Vector3 basis=Basis local_basis=Basis
PASS 3.3 detach: attached=false freeze=false target=''
PASS 3.4 load_data (restauration): attached=true target='Car01' attendu='Car01' freeze=true ecart_local_vehicule=0.000
PASS 3.4b position restauree sur le vehicule: ecart_local=0.0000 m (<0.10 attendu)
PASS 3.5 attache objet A -> objet B: A=Polip B=OilCan attached=true target='Items/OilCan' attendu='Items/OilCan' freeze=true B.freeze=false
PASS 3.5b detach apres A -> B: attached=false freeze=false
PASS 3.6 attache monde statique: attached=true target='' freeze=true pos=(-5.547, 12.301, 0.454)
PASS 3.6b verrou statique (position stable 0.5s): deplacement=0.0000 m (<0.05 attendu) attached=true
PASS 3.6c detach apres statique: attached=false freeze=false
PASS 3.7 etat final de A (detache): attached=false freeze=false target=''
RESULT: PASS (18/18 checks, 0 skipped)
DONE
```

## Extraits bruts — logs

`godot.log` (headless, 16:51:39) :

```text
[TLD Vibe-Loader] Mod 'attach_everything' (Attach Everything v1.0.0) chargé [1/2]
[TLD Vibe-Loader] Mod 'attach_ev_test' (Attach Everything Test v1.0.0) chargé [2/2]
[attach_ev_test] BOOT t=3.4s engine=4.8-stable (official) display=headless headless=true
[attach_ev_test] INFO monde pret apres 0.5s t=8.1s scene=TldWorld path=res://addons/tld_items/tld_world.tscn things=/root/TldWorld/Items bodies_thing=141
WARNING: 'res://assets/items/pickupable/parts/car04/car04_bal/car04_bal.tscn': In external resource #0, invalid UID: 'uid://b2i6oh5junp88' - using text path instead: ...
WARNING: 'res://assets/items/pickupable/parts/car04/car04_jobb/car04_jobb.tscn': In external resource #0, invalid UID: 'uid://bl1o6jd6qldmx' - using text path instead: ...
WARNING: 'res://assets/items/pickupable/parts/car04/car04_kmh/car04_kmh.tscn': In external resource #0, invalid UID: 'uid://ba2imautb8jec' - using text path instead: ...
```

`mod_loader.log` (headless, 16:51:39) :

```text
[16:51:39] [INFO] Analyse de 2 dossier(s) de mods dans C:/Users/Chris/AppData/Roaming/TLD/mods
[16:51:39] [INFO] Mod 'attach_ev_test' trouvé : 'Attach Everything Test' v1.0.0 (load_order=100, dépendances : aucune, entrée : main.gd)
[16:51:39] [INFO] Mod 'attach_everything' trouvé : 'Attach Everything' v1.0.0 (load_order=20, dépendances : aucune, entrée : aucune)
[16:51:39] [INFO] Ordre de chargement résolu : attach_everything, attach_ev_test
[16:51:39] [INFO] Mod 'attach_everything' : PCK monté 'mod.pck' (C:/Users/Chris/AppData/Roaming/TLD/mods/attach_everything/mod.pck)
[16:51:39] [INFO] Mod 'attach_everything' (Attach Everything v1.0.0) chargé [1/2]
[16:51:39] [INFO] Mod 'attach_ev_test' : entrée 'main.gd' chargée (nœud 'Mod_attach_ev_test')
[16:51:39] [INFO] Mod 'attach_ev_test' (Attach Everything Test v1.0.0) chargé [2/2]
[16:51:40] [INFO] 2 mod(s) chargé(s) sur 2 dossier(s)
```

Remarque : `godot.log` s'arrête après les 3 WARNING car le processus a été arrêté par `Stop-Process` après `DONE` (le jeu ne se ferme pas seul) ; la sortie complète est dans `attach_ev_test.txt` et dans le stdout redirigé.

## Headless vs fenêtré

| | Headless (16:51:39) | Fenêtré (16:52:28) |
|--|--|--|
| `DisplayServer` | `headless` | `Windows` |
| Monde prêt | 0,5 s (t = 8,1 s) | 0,5 s (t = 9,0 s) |
| Durée jusqu'à `DONE` | 22,3 s | 24,2 s |
| Corps dans `thing` | 141 | 142 |
| Attachables génériques | 119 | 119 |
| Ornements `attachable0x` | 6 | 7 |
| Véhicule testé | `Car01` | `StartCar` |
| Résultat | PASS 18/18 | PASS 18/18 |

Le mode headless a suffi (monde chargé, physique active, 18/18) ; le run fenêtré a été fait en confirmation. Le contenu du monde de départ varie d'un lancement à l'autre (136, 141, 142 corps ; véhicule `Car01` ou `StartCar`), d'où les petits écarts de compteurs. Les deux runs ont été arrêtés par `Stop-Process` après `DONE` (le jeu reste normalement ouvert sur le monde).

## Nettoyage et restauration

- `saves\` : contenu supprimé puis recopié depuis `backup\saves` ; 12 fichiers, SHA-256 identiques deux à deux (`evidence/attach_ev/verification_nettoyage.txt`).
- `settings.cfg` : restauré depuis `backup` ; SHA-256 `FAC585F2…AA8968` identique, plus de section `[game]`. `override.cfg` inchangé (`84B7B48D…82EE2A`).
- `mods\attach_ev_test` supprimé ; `logs\attach_ev_test.txt` et `logs\attach_ev_inventory.txt` supprimés.
- `mods\` ne contient plus que `attach_everything` ; SHA-256 inchangés : `mod.json` `76013AA9…4112CD`, `mod.pck` `44D419DE…FB3ED`, `README.md` `E4541CBE…E7FFD0`, `src\…\tld_start_items.gd` `151D65AC…AD64`.
- Processus du test (PID 1792, 17268, 26516) : tous terminés. Contrôle à 16:54:16 : `saves\` et `settings.cfg` identiques au backup, aucun processus du test.
- Session externe postérieure : un autre `TheLongDrive` (PID 23968), lancé à 16:53:39 par `TLD-Vibe-Loader-Manager.exe` (PID 25816) depuis le dossier de jeu réel, avec `attach_everything` seul et sans `skip_main_menu`, a tourné jusqu'à ~16:54:51 puis s'est fermé de lui-même. Il a créé `saves\2026-12-28-1654.save/.jpg` (nouvelle partie, absente du backup) et modifié `[tld]` dans `settings.cfg` (`world_seed=318120`, `last_start_cars=["bus02_full", "car03_full"]`). Ces changements ne viennent pas du test et ont été laissés intacts (`evidence/attach_ev/etat_apres_session_externe.txt`). Aucun processus `TheLongDrive` ne tourne à 16:55:44.
- Logs : Godot fait tourner `godot.log` à chaque lancement et ne garde que 5 fichiers datés ; 3 archives antérieures (16:37:35, 16:37:36, 16:38:06) ont été évincées par le moteur, l'ancien `godot.log` est devenu `godot2026-12-28T16.51.06.log` (`loading_log.txt`, `perf_log.txt`, `jerk_log.txt` réécrits par le jeu). Les copies des logs des runs sont dans `docs/evidence/attach_ev`.

## Limites et observations

- Le test pilote directement les méthodes du composant natif (`attach_to`, `detach`, `save_data`, `load_data`) avec les mêmes arguments que le gameplay ; il ne simule pas la touche **G** via `tld_grab`, ni `RShift+R`, ni un chargement de sauvegarde disque complet (le chemin `load_data` est couvert, pas l'aller-retour fichier).
- Aucun squelette (`kind = "skeleton"`) dans le monde de départ (`skeleton=0`) : le fait que ces corps n'aient pas d'Attachable n'est pas exercé ici (le mod n'agit que dans `make_prop`).
- Les 6 objets `ATTACH_AT_START` présents (Wunderbaum, wunderLongikorn, wundergk, wunderturd2, Doggyandi, Kolbasz_1 — 4 via des chemins `attachable0x`) sont restés natifs : `sits=false`, `rigid=false`, déjà attachés au démarrage (`target=''`, `freeze=true`).
- Inventaire headless : 141 corps, tous avec un Attachable (131 nommés `Attachable` + 10 nommés `Stuck`) ; 124 `Attachable` `sits=true` `rigid=true` (dont 5 natifs : 2 raklap + 3 szelveny), donc 119 génériques ; 7 `sits=false` (6 ornements + Kolbasz_1) ; 6 déjà attachés ; 12 gelés.
- Les 3 `WARNING` d'UID `car04_*` sont présents dans les deux modes, comme sur un démarrage normal ; sans rapport avec le mod.

## Preuves

`docs/evidence/attach_ev/` : `attach_ev_test_headless.txt`, `attach_ev_test_windowed.txt`, `attach_ev_test_headless_run1_bug_script.txt`, `inventory_headless_full.txt`, `inventory_summary.txt`, `godot_log_headless.log`, `godot_log_windowed.log`, `mod_loader_log_headless.log`, `mod_loader_log_windowed.log`, `verification_nettoyage.txt`, `etat_apres_session_externe.txt`. Bruts complets (stdout/stderr) dans `E:\godot\work\attach_ev\test_out`.

---

## Passe 2 — v1.1.0 : mode « Closest point » par défaut (orientation conservée)

Exécutée le 2026-12-28 : sauvegarde `backup_v11` à 17:02:06, runs finaux headless 17:08:09–17:08:40 et fenêtré 17:08:43–17:09:15 (heure locale), nettoyage vérifié à 17:09:44.

**Résultat : `RESULT: PASS (24/24 checks, 0 skipped)` en headless comme en fenêtré** (runs finaux, même script de test).

### Objectif

Retour utilisateur sur la v1.0.0 : un objet générique attaché (G) ne gardait pas l'orientation dans laquelle on le tenait — il était plaqué sur la surface (son axe Y aligné sur la normale du tir), parce que le composant générique avait `flat = true` → snap par défaut `SNAP_FLAT`. La v1.1.0 doit faire que l'objet générique attaché **conserve exactement l'orientation tenue** par défaut, tout en laissant le mode `Flat` disponible explicitement et les objets natifs inchangés.

### Changement testé (v1.1.0, installée dans `%APPDATA%\TLD\mods\attach_everything`)

- `mod.json` v1.1.0 (`a5a3c785…`), `mod.pck` (`74452b36…`) surcharge désormais **deux** scripts :
  - `addons/tld_items/tld_start_items.gdc` : l'`Attachable` générique ajouté à chaque objet sans composant est créé avec `rigid = true, sits = true, flat = false` (v1.0.0 : `flat` laissé à `true`) ;
  - `addons/tld_items/tld_attach.gdc` : dans `_switch`, la remise à zéro du snap après `SNAP_ORIGIN` est toujours `s = ATTACHABLE.SNAP_FLAT` (v1.0.0 : `s = ATTACHABLE.SNAP_FLAT if f else ATTACHABLE.SNAP_CLOSEST`). Comparaison des décompilations (`work\attach_ev\v11\baseline\out\tld_attach.gd` vs `v11\rt\decomp\tld_attach.gd`) : 1 ligne changée.
- Effet attendu : pour un objet générique (`sits = true, rigid = true, flat = false`), `attach_to(...)` sans argument `snap` (ou `snap = 1`, valeur initiale de `_snap[false]`) choisit `SNAP_CLOSEST` → `b = body.global_basis.orthonormalized()` (orientation tenue) et le point de surface le plus proche de l'objet est amené sur le point visé. Le cycle RShift+R devient Closest → Origin → Flat → Closest. Les natifs ne changent pas : raklap (`flat = true` → défaut `Flat`, Y aligné sur la normale), szelveny (`flat = false`, inchangé), ornements `attachable0x` (`sits = false`), tournevis (nœud `Stuck`).

### Méthode

Même principe que la passe 1 : mod de test temporaire `attach_ev_test` (load_order 100, `main.gd`), qui écrit chaque ligne dans `user://logs/attach_ev_test.txt` (flush) et l'inventaire complet dans `user://logs/attach_ev_inventory_v11.txt`, et lance le jeu avec `[game] skip_main_menu = true` ajouté temporairement à `settings.cfg`. Script conservé dans les preuves (`attach_ev_test_main.gd`).

1. Attente du monde : `get_tree().get_first_node_in_group(&"tld_things")` et ≥ 3 corps du groupe `thing` (poll 0,5 s, max 150 s), puis stabilisation : poll jusqu'à ≥ 20 corps (max 10 s) et attente fixe de 5 s.
2. Inventaire (groupe `thing`, RigidBody3D) : total, `meta thing`, enfants `Attachable`/`Stuck` (script `tld_attachable.gd`) et flags `sits/rigid/flat/attached/target`.
3. Scénario d'orientation :
   - `v` = véhicule du groupe `vehicle` le plus stable (rotation/déplacement mesurés sur 0,3 s ; les deux candidats avaient rot = 0,0000°) ;
   - `n = Vector3(0.25, 0.92, 0.3).normalized()`, `at = v.global_position + Vector3(0.4, 1.3, -0.2)` ;
   - `A` = objet générique libre (non gelé via `freeze`, non attaché, hors `/parts/`, masse ≤ 5 kg) dont l'axe Y courant est le moins aligné avec `n` (pour que `Closest` et `Flat` diffèrent nettement) ; `B` = autre objet générique libre ;
   - 3.1 `attach_to(v, at, n)` **sans argument snap** (défaut) → `attached`, `target_path`, `freeze`, angle entre `b0` et la base finale < 0,5°, distance au point visé < 2,5 m ;
   - 3.2 `save_data()` (types et `basis`) ; 3.3 `detach()` ; 3.4 `load_data(d)` (2 s) → même cible et orientation restaurée = `basis` sauvegardée (< 0,5°) ; 3.5 `attach_to(v, at, n, 0, {})` = **Flat explicite** → `y.dot(n) > 0.98` ; 3.6 objet → objet (`attach_to(B, B.pos + 0.3·UP, UP)`, défaut) ; 3.7 monde statique (`attach_to(null, A.pos + 0.5·UP, UP)`, défaut) → stable à 0,05 m près sur 0,5 s et orientation conservée ; 3.8 raklap `R` : `attach_to(v, at, n)` **sans snap** → défaut `Flat` attendu, `R.basis.y.dot(n) > 0.98`, puis `detach()` ; 3.9 contrôleur portant `addons/tld_items/tld_attach.gd` dans l'arbre (+ valeur initiale de `_snap`).
   - Mesures robustes : angles de bases calculés par quaternions (`2·acos(|q0·q1|)`) ; si le véhicule tournait de plus de 0,5° pendant l'attente, l'alignement est comparé à l'axe attendu relatif au véhicule (`v.basis(t) · v.basis(0)⁻¹ · n`) — en pratique `v_rot = 0,0000°` dans les runs finaux.

### Résultat — tableau PASS/FAIL (runs finaux, même script)

| # | Vérification | Critère | Headless 17:08:09 (Car01) | Fenêtré 17:08:43 (StartCar) |
|---|--------------|---------|---------------------------|-----------------------------|
| 2.1 | Inventaire | ≥ 3 corps dans `thing` | PASS (135) | PASS (137) |
| 2.2 | Inventaire | 0 objet non-skeleton sans Attachable | PASS (0) | PASS (0) |
| 2.3 | Flags | Attachables génériques (`sits=true rigid=true`, hors raklap/szelveny) tous `flat=false` | PASS (113/113, 0 non conforme) | PASS (115/115, 0 non conforme) |
| 2.4 | Natifs | raklap : `sits=true rigid=true flat=true` | PASS (2) | PASS (2) |
| 2.5 | Natifs | szelveny : `sits=true rigid=true flat=false` | PASS (3) | PASS (3) |
| 2.6 | Natifs | ornements `attachable0x` : `sits=false` | PASS (6) | PASS (6) |
| 2.7 | Natifs | tournevis : nœud `Stuck` seul, pas d'`Attachable` en plus | PASS (10) | PASS (10) |
| 3.1 | **Pose conservée (défaut)** | `attached=true`, `target_path` = chemin du véhicule, `freeze=true`, **angle b0→b1 < 0,5°**, distance à `at` < 2,5 m | PASS — **0,0396°**, dist 0,0522 m, `Car01` | PASS — **0,0396°**, dist 0,0522 m, `StartCar` |
| 3.2 | `save_data` | dict non vide, `target`/`point`/`basis`/`local_basis` typés, `basis ≈ b0` | PASS (angle 0,0396°) | PASS (angle 0,0396°) |
| 3.3 | Détachement | `attached=false`, `freeze=false` | PASS | PASS |
| 3.4 | `load_data` (restauration) | `attached=true`, même cible, `freeze=true` | PASS | PASS |
| 3.4b | Orientation restaurée | angle à `basis_saved` < 0,5° | PASS (direct 0,1813°, rel. véhicule 0,0885°) | PASS (direct 0,1119°, rel. véhicule 0,0791°) |
| 3.4c | Détachement après restauration | `attached=false`, `freeze=false` | PASS | PASS |
| 3.5 | **Flat explicite (snap 0)** | `attached=true`, `y.dot(n) > 0.98` | PASS — **y·n = 1,00000** (0,000°) ; angle(b0, base Flat) = **170,468°** | PASS — **y·n = 1,00000** (0,000°) ; angle(b0, base Flat) = **168,639°** |
| 3.5b | Détachement après Flat | `attached=false`, `freeze=false` | PASS | PASS |
| 3.6 | Objet → objet (défaut) | `attached=true`, cible = `Items/RevolverAmmo`, `freeze=true`, orientation relative conservée | PASS (0,0000°) | PASS (0,0000°) |
| 3.6b | Détachement après 3.6 | `attached=false`, `freeze=false` | PASS | PASS |
| 3.7 | Monde statique (défaut) | `attached=true`, `target_path=""`, `freeze=true`, déplacement < 0,05 m sur 0,5 s | PASS (0,00000 m) | PASS (0,00000 m) |
| 3.7b | Monde statique : orientation | angle < 0,5° | PASS (0,0000°) | PASS (0,0000°) |
| 3.7c | État final de `A` | détaché | PASS | PASS |
| 3.8 | **Régression raklap (défaut = Flat)** | `attached=true`, cible = véhicule, `freeze=true`, `R.basis.y.dot(n) > 0.98` | PASS — **y·n = 1,00000** (0,000°), rotation avant/après 38,242°, `Car01` | PASS — **y·n = 1,00000** (0,000°), rotation avant/après 38,006°, `StartCar` |
| 3.8b | Détachement raklap | immédiat : `attached=false, freeze=false` ; à 0,5 s : `attached=false, freeze=false` | PASS | PASS |
| 3.9 | **Contrôleur `tld_attach.gd` chargé** | nœud trouvé avec script `res://addons/tld_items/tld_attach.gd` | PASS — `/root/TldWorld/Attach` | PASS — `/root/TldWorld/Attach` |
| 3.9b | État initial `_snap` | `{true: 0, false: 1}` (`SNAP_FLAT`, `SNAP_CLOSEST`), méthode `_switch` présente | PASS | PASS |

- Objets testés : `A = Cigi_4` (0,050 kg, `pickupable/cigi/cigi.tscn`, base initiale Y ≈ −n, `y·n = −0,9234`, `freeze=false`) et `B = RevolverAmmo` (0,338 kg) dans les deux runs ; véhicule : `Car01` en headless, `StartCar` en fenêtré (groupe `vehicle`, avec aussi `Bike01`).
- Lecture : en 3.1 la base de `A` après attache est **identique** à `b0` (angle mesuré 0,0396°, soit l'arrondi du calcul flottant ; `v_rot = 0,0000°`) alors qu'en 3.5 le même objet avec `snap = 0` est plaqué à 170,47° / 168,64° de `b0` avec `y·n = 1,00000` : les deux modes diffèrent bien et le défaut est `Closest point`. Le raklap, lui, reste plaqué par défaut (`y·n = 1,00000`, 38,2° / 38,0° de rotation) : comportement d'origine conservé.
- 3.8b : le gel constaté « à 0,5 s » dans le premier run fenêtré ne s'est pas reproduit (voir incident ci-dessous) ; dans les runs finaux, `freeze=false` juste après `detach()` **et** 0,5 s après, avec `carry_frozen=false` et `parked_in=''`.

### Ajustements du script de test et incident (transparence)

1. **Headless n°1 (17:04:33)** : le script de test lisait `RigidBody3D.frozen` (propriété inexistante ou nulle en 4.8 → `null`) au lieu de `.freeze` ; le filtre « non gelé » des candidats était donc inopérant et la ligne 3.8 affichait `freeze=[…]` au lieu d'un booléen. Script corrigé (`.freeze`). Résultat de ce run tout de même `24/24` avec le même `A`/`B`/`R`. Sortie brute : `attach_ev_test_headless_run1_scriptbug_frozen.txt`.
2. **Headless n°2 (17:05:41, corrigé)** : `RESULT: PASS (24/24)` ; sortie : `attach_ev_test_headless_run2.txt`.
3. **Fenêtré n°1 (17:06:19, script sans la télémétrie 3.8b)** : `RESULT: FAIL (23/24)` — seul échec : `FAIL 3.8b raklap detache: attached=false freeze=true target=''` (0,5 s après `detach()`). Analyse : `tld_attachable._detach()` remet bien `body.freeze = false` ; le raklap, libéré au point visé (0,4 ; 1,3 ; −0,2) au-dessus de `StartCar`, retombe sur le véhicule dans les zones cargo par défaut (`VehicleCargo.DEFAULT_ZONES`, `y` 0,45–1,4 et 1,47–2,17) et le **système cargo natif du véhicule** (`vehicle_cargo.gd` : `_scan` toutes les 0,1 s → `_resting` ≥ 0,35 s → `_park` → `freeze = true`, `carry_frozen`, `parked_in`) le regèle pour le transporter avec la voiture. Sortie conservée : `attach_ev_test_windowed_run1_FAIL_3.8b.txt`. Télémétrie ajoutée (gel immédiat après `detach()`, puis `carry_frozen` / `parked_in` à 0,5 s) et condition 3.8b = détaché + `freeze=false` immédiatement + (`freeze=false` à 0,5 s **ou** re-gelé avec `parked_in` + `carry_frozen`, ce qui n'était pas le cas ici) ; avec ce script, le même scénario fenêtré repasse `freeze=false` aux deux instants. L'échec du run 1 est donc attribué au parking cargo natif du véhicule, pas au mod, et n'a pas été reproduit.
4. **Runs finaux (headless 17:08:08, fenêtré 17:08:42)** : même script final, `24/24` dans les deux.

### Headless vs fenêtré (runs finaux)

| | Headless (17:08:09–17:08:40) | Fenêtré (17:08:43–17:09:15) |
|--|--|--|
| `DisplayServer` | `headless` | `Windows` |
| Monde prêt | 0,5 s (t = 6,9 s) | 0,5 s (t = 8,4 s) |
| Durée jusqu'à `DONE` | 26,3 s | 29,3 s |
| Corps dans `thing` | 135 | 137 |
| Attachables génériques (`flat=false`) | 113 | 115 |
| raklap / szelveny / ornements `attachable0x` / tournevis | 2 / 3 / 6 / 10 | 2 / 3 / 6 / 10 |
| Véhicule testé | `Car01` | `StartCar` |
| `A` / `B` | `Cigi_4` / `RevolverAmmo` | `Cigi_4` / `RevolverAmmo` |
| Angle 3.1 (pose conservée) | 0,0396° | 0,0396° |
| `y·n` 3.5 (Flat explicite) | 1,00000 | 1,00000 |
| `y·n` 3.8 (raklap) | 1,00000 | 1,00000 |
| Résultat | PASS 24/24 | PASS 24/24 |

Les deux runs ont été arrêtés par `Stop-Process` après `DONE` (le jeu ne se ferme pas seul). Le contenu du monde de départ varie d'un lancement à l'autre (135–139 corps, 6–7 ornements `attachable0x`, `Car01` ou `StartCar`) ; les checks ne dépendent pas de ces compteurs (seuils : ≥ 3 corps, ≥ 1 natif par catégorie, sinon `SKIP`, aucun `SKIP` ici).

### Extraits bruts — `attach_ev_test.txt` (headless final)

```text
BOOT t=0.0s engine=4.8-stable (official) display=headless headless=true pid=12940
INFO monde pret apres 0.5s t=6.9s tld_things=/root/TldWorld/Items bodies_thing=135
INFO 2.0 inventaire: total=135 meta_thing=135 avec_attachable=135 nommes_Attachable=125 nommes_Stuck=10 skeleton=0
PASS 2.1 corps dans le groupe thing: total=135
PASS 2.2 objets non-skeleton sans Attachable: count=0 []
PASS 2.3 Attachable generiques (sits=true rigid=true, hors raklap/szelveny) tous flat=false: n=113 non_conformes=0 []
PASS 2.4 raklap natifs (sits=true rigid=true flat=true): n=2 non_conformes=0 []
PASS 2.5 szelveny natifs (sits=true rigid=true flat=false): n=3 non_conformes=0 []
PASS 2.6 ornements attachable0x natifs (sits=false): n=6 non_conformes=0 []
PASS 2.7 tournevis: noeud Stuck present, aucun Attachable en plus: n=10 non_conformes=0 []
INFO 3.0 selection A=Cigi_4 mass=0.050 path='res://assets/items/pickupable/cigi/cigi.tscn' pos=(0.310,11.823,-2.590) y.dot(n)=-0.9234 freeze=false | B=RevolverAmmo mass=0.338 path='res://assets/items/pickupable/ammo/revolver_ammo/revolver_ammo.tscn' pos=(-6.178,15.707,-1.602) freeze=false | attendu: A generique flat=false sits=true rigid=true
PASS 3.1 pose conservee (defaut, sans arg snap): attached=true target='Car01' attendu='Car01' freeze=true | angle_b0_b1=0.0396 deg (<0.5 attendu) | dist_au_point_vise=0.0522 m (<2.5) dist_rel_vehicule=0.0522 | b0={x=(-0.346,0.004,0.938) y=(-0.012,-1.000,-0.000) z=(0.938,-0.011,0.346)} | b0.pos=(0.310,11.823,-2.590) | b1={x=(-0.346,0.004,0.938) y=(-0.012,-1.000,-0.000) z=(0.938,-0.011,0.346)} | b1.pos=(-3.079,12.846,-2.714) | v_rot=0.0000 deg v_move=0.0000 m | flat=false
PASS 3.2 save_data: keys=[&"target", &"point", &"basis", "local_basis"] target='Car01' point=(-0.213809, 1.288338, -0.480078) point_type=true basis_type=true local_basis_type=true ang(basis_saved,b0)=0.0396 deg
PASS 3.3 detach: attached=false freeze=false target=''
PASS 3.4 load_data (restauration): attached=true target='Car01' attendu='Car01' freeze=true
PASS 3.4b orientation restauree = basis_saved: angle(basis_saved, A.basis)=0.1813 deg | angle_relatif_vehicule=0.0885 deg (<0.5 attendu) | v_rot=0.0791 deg | basis_saved={x=(-0.346,0.004,0.938) y=(-0.012,-1.000,-0.000) z=(0.938,-0.011,0.346)} | A.basis={x=(-0.346,0.005,0.938) y=(-0.015,-1.000,-0.000) z=(0.938,-0.014,0.346)}
PASS 3.5 Flat explicite (snap=0): attached=true freeze=true | y.dot(n)=1.00000 (>0.98 attendu) angle_y_n=0.000 deg | dot_rel_vehicule=1.00000 v_rot=0.0000 deg | angle(b0, basis_flat)=170.468 deg (les modes different) | y=(0.250,0.921,0.300) y_flat=(0.250,0.921,0.300)
PASS 3.6 objet -> objet (defaut): A=Cigi_4 B=RevolverAmmo attached=true target='Items/RevolverAmmo' attendu='Items/RevolverAmmo' freeze=true | angle_rel_objet=0.0000 deg (<0.5 attendu) angle_vs_b0=71.5807 deg | B.freeze=false
PASS 3.7 monde statique (defaut): attached=true target='' freeze=true | deplacement_sur_0.5s=0.00000 m (<0.05 attendu) | pos=(-6.176,16.458,-1.671) point_vise=(-6.147,16.486,-1.639)
PASS 3.7b monde statique: orientation conservee angle=0.0000 deg (<0.5 attendu) | b_pre={x=(-0.998,-0.061,0.029) y=(0.067,-0.914,0.399) z=(0.003,0.400,0.916)} | b={x=(-0.998,-0.061,0.029) y=(0.067,-0.914,0.399) z=(0.003,0.400,0.916)}
PASS 3.7c etat final de A apres detach: attached=false freeze=false target=''
INFO 3.8 etat initial raklap R=outside_Raklap_1 pos=(3.408,11.368,-4.607) basis={x=(-0.000,0.000,-1.000) y=(0.757,0.653,-0.000) z=(0.653,-0.757,-0.000)} attached=false freeze=false flat=true
PASS 3.8 regression raklap (defaut=Flat): attached=true target='Car01' attendu='Car01' freeze=true | y.dot(n)=1.00000 (>0.98 attendu) angle_y_n=0.000 deg | dot_rel_vehicule=1.00000 v_rot=0.0000 deg | angle(avant,apres)=38.242 deg | R.basis={x=(0.269,0.232,-0.935) y=(0.250,0.921,0.300) z=(0.930,-0.315,0.190)}
PASS 3.8b raklap detache: immediat attached=false target='' freeze=false | apres 0.5s attached=false freeze=false carry_frozen=false parked_in='' freeze_mode=1 pos=(-3.087,12.479,-2.729)
PASS 3.9 controleur tld_attach.gd: trouves=1 | noeud=/root/TldWorld/Attach script=res://addons/tld_items/tld_attach.gd _snap={ true: 0, false: 1 } (_snap={true:0,false:1} -> true) methode__switch=true
PASS 3.9b etat initial _snap du controleur = {true: 0 (SNAP_FLAT), false: 1 (SNAP_CLOSEST)}: true
RESULT: PASS (24/24 checks, 0 skipped)
DONE
```

### Extraits bruts — `attach_ev_test.txt` (fenêtré final, lignes clés)

```text
BOOT t=0.0s engine=4.8-stable (official) display=Windows headless=false pid=20988
INFO monde pret apres 0.5s t=8.4s tld_things=/root/TldWorld/Items bodies_thing=137
INFO 2.0 inventaire: total=137 meta_thing=137 avec_attachable=137 nommes_Attachable=127 nommes_Stuck=10 skeleton=0
PASS 2.3 Attachable generiques (sits=true rigid=true, hors raklap/szelveny) tous flat=false: n=115 non_conformes=0 []
PASS 3.1 pose conservee (defaut, sans arg snap): attached=true target='StartCar' attendu='StartCar' freeze=true | angle_b0_b1=0.0396 deg (<0.5 attendu) | dist_au_point_vise=0.0522 m (<2.5) dist_rel_vehicule=0.0522 | b0={x=(-0.346,0.004,0.938) y=(-0.012,-1.000,-0.000) z=(0.938,-0.011,0.346)} | b0.pos=(0.310,11.836,-2.590) | b1={x=(-0.346,0.004,0.938) y=(-0.012,-1.000,-0.000) z=(0.938,-0.011,0.346)} | b1.pos=(-17.619,12.810,8.743) | v_rot=0.0000 deg v_move=0.0000 m | flat=false
PASS 3.4b orientation restauree = basis_saved: angle(basis_saved, A.basis)=0.1119 deg | angle_relatif_vehicule=0.0791 deg (<0.5 attendu) | v_rot=0.0000 deg | ...
PASS 3.5 Flat explicite (snap=0): attached=true freeze=true | y.dot(n)=1.00000 (>0.98 attendu) angle_y_n=0.000 deg | dot_rel_vehicule=1.00000 v_rot=0.0000 deg | angle(b0, basis_flat)=168.639 deg (les modes different) | y=(0.250,0.921,0.300) y_flat=(0.250,0.921,0.300)
PASS 3.6 objet -> objet (defaut): A=Cigi_4 B=RevolverAmmo attached=true target='Items/RevolverAmmo' attendu='Items/RevolverAmmo' freeze=true | angle_rel_objet=0.0000 deg (<0.5 attendu) angle_vs_b0=178.4472 deg | B.freeze=false
PASS 3.7 monde statique (defaut): attached=true target='' freeze=true | deplacement_sur_0.5s=0.00000 m (<0.05 attendu) | pos=(-6.206,16.395,-1.560) point_vise=(-6.232,16.430,-1.589)
PASS 3.8 regression raklap (defaut=Flat): attached=true target='StartCar' attendu='StartCar' freeze=true | y.dot(n)=1.00000 (>0.98 attendu) angle_y_n=0.000 deg | dot_rel_vehicule=1.00000 v_rot=0.0000 deg | angle(avant,apres)=38.006 deg | R.basis={x=(0.267,0.232,-0.935) y=(0.250,0.921,0.300) z=(0.931,-0.314,0.188)}
PASS 3.8b raklap detache: immediat attached=false target='' freeze=false | apres 0.5s attached=false freeze=false carry_frozen=false parked_in='' freeze_mode=1 pos=(-17.627,12.541,8.709)
PASS 3.9 controleur tld_attach.gd: trouves=1 | noeud=/root/TldWorld/Attach script=res://addons/tld_items/tld_attach.gd _snap={ true: 0, false: 1 } (_snap={true:0,false:1} -> true) methode__switch=true
RESULT: PASS (24/24 checks, 0 skipped)
DONE
```

### Logs et absence d'erreurs

- `godot.log`, stdout et stderr des deux runs finaux : **aucune** ligne `SCRIPT ERROR`, `ERROR`, `Parse Error`, `Failed to instantiate`, ni aucune mention d'erreur `tld_attach` / `tld_start_items` / `tld_attachable`. Uniquement les 3 `WARNING` d'UID `car04_*` habituels (identiques au démarrage normal), dans `godot.log` et stderr. (stdout ne contient aucun WARNING.)
- `mod_loader.log` (headless 17:08:09, accents du fichier d'origine réécrits en clair) :

```text
[17:08:09] [INFO] Analyse de 2 dossier(s) de mods dans C:/Users/Chris/AppData/Roaming/TLD/mods
[17:08:09] [INFO] Mod 'attach_ev_test' trouvé : 'Attach Everything Test' v1.1.0 (load_order=100, dépendances : aucune, entrée : main.gd)
[17:08:09] [INFO] Mod 'attach_everything' trouvé : 'Attach Everything' v1.1.0 (load_order=20, dépendances : aucune, entrée : aucune)
[17:08:09] [INFO] Ordre de chargement résolu : attach_everything, attach_ev_test
[17:08:09] [INFO] Mod 'attach_everything' : PCK monté 'mod.pck' (C:/Users/Chris/AppData/Roaming/TLD/mods/attach_everything/mod.pck)
[17:08:09] [INFO] Mod 'attach_everything' (Attach Everything v1.1.0) chargé [1/2]
[17:08:09] [INFO] Mod 'attach_ev_test' : entrée 'main.gd' chargée (nœud 'Mod_attach_ev_test')
[17:08:09] [INFO] Mod 'attach_ev_test' (Attach Everything Test v1.1.0) chargé [2/2]
[17:08:10] [INFO] 2 mod(s) chargé(s) sur 2 dossier(s)
```

Le run fenêtré montre les mêmes lignes à 17:08:43–17:08:45 (copie brute : `mod_loader_log_windowed.log`).

- Le loader annonce `Attach Everything v1.1.0` (lu dans `mod.json`) et monte `mod.pck` avant le chargement du monde ; l'inventaire prouve à l'exécution que la surcharge de `tld_start_items.gdc` est active (113/115 Attachables génériques à `flat=false`, `sits=true`, `rigid=true`, zéro `flat=true` hors raklap). Le contrôleur `/root/TldWorld/Attach` porte le script `res://addons/tld_items/tld_attach.gd` avec `_snap = {true: 0, false: 1}` initial (identique avant/après surcharge) ; la surcharge de `tld_attach.gdc` (remise à zéro `SNAP_FLAT` dans `_switch`) est vérifiée hors jeu par diff des décompilations et embarquée dans le même `mod.pck` monté.

### Nettoyage et restauration

- Sauvegarde fraîche `E:\godot\work\attach_ev\backup_v11\` (17:02:06) : `saves\` (14 fichiers), `settings.cfg` (`da89515c…602af`, 420 octets), `override.cfg` (`84b7b48d…ee2a`, 65 octets), `manifest_saves.sha256`, `state_before.txt`.
- `settings.cfg` : `[game] skip_main_menu=true` ajouté pour les runs ; le jeu l'a réécrit pendant les runs (`world_seed` 318120 → 644394, `last_start_cars` modifié) ; restauré depuis `backup_v11` → SHA-256 `da89515c027b1061b36674df13df2ef30e6379d504a01001677ec12a234602af`, 420 octets, plus de section `[game]`, `world_seed=318120`, `last_start_cars=["bus02_full", "car03_full"]`.
- `saves\` : contenu remplacé par `backup_v11\saves` → 14 fichiers, 14/14 SHA-256 identiques au manifeste.
- `override.cfg` : inchangé (`84b7b48d692f205da8f01cf39a9d0898cf10e3f1a41dbe630b009ccac982ee2a`, 65 octets, identique au backup).
- `mods\attach_ev_test` supprimé ; `mods\` ne contient plus que `attach_everything` avec les 5 SHA-256 inchangés : `mod.json` `a5a3c7854ed262516a49bbe0e186649afc17139cf8f380fb7a2fa9697f4f0697`, `mod.pck` `74452b369c3822f3768d3478d84b9a23adce1f48bcc0de449c59bda9dae5dfc4`, `README.md` `dfd49a20cc6642ebd27aec0252a607763648cde42411c90d95b8a9c9a36092dd`, `src\addons\tld_items\tld_attach.gd` `b87529b065289ce9a02ce206093e337d35d24475de3c55a358bb939a91c47cbb`, `src\addons\tld_items\tld_start_items.gd` `daebed73ca38711d57a3ac3e6b8a1db570b4bf097d69da4e43b5cae5d6ecda1b`.
- Logs de test supprimés de `%APPDATA%\TLD\logs` : `attach_ev_test.txt`, `attach_ev_inventory_v11.txt`, `godot.log`, `mod_loader.log` et les archives datées des runs (`godot2026-12-28T17.*.log`). La rotation Godot (5 fichiers) avait déjà évincé les archives antérieures (16:51–16:56) au fil des 5 lancements ; `logs\` est vide après nettoyage. `loading_log.txt`, `perf_log.txt`, `jerk_log.txt`, `shaders_baked.txt` (racine `%APPDATA%\TLD`) sont réécrits par le jeu à chaque lancement, comme d'habitude.
- Aucun processus `TheLongDrive` restant à 17:09:44. Dossier temporaire `gdcheck_v11` (vérification syntaxique hors jeu) supprimé. Rapport de vérification : `test_out_v11\verification_nettoyage.txt` (= `evidence/attach_ev/v11/verification_nettoyage.txt`).
- Non modifiés : `mods\attach_everything`, dossier de jeu, `E:\godot\work\extract`, `E:\godot\work\game-src`.

### Limites

- Le test appelle directement les méthodes du composant (`attach_to`, `detach`, `save_data`, `load_data`) avec les arguments du gameplay ; il ne simule pas l'appui sur **G** (`tld_grab`), ni sur **RShift+R** : la sélection par défaut est couverte (appel sans `snap`, et `_snap = {true: 0, false: 1}` initial), mais le cycle Closest → Origin → Flat → Closest de la surcharge `tld_attach.gd` n'est vérifié que par la décompilation, pas par une entrée clavier.
- 3.1–3.7 déroulent la séquence sur un seul objet `A` (`Cigi_4`) et un seul `B` (`RevolverAmmo`) ; un seul raklap (`outside_Raklap_1`) pour 3.8. Le monde de départ ne contient aucun squelette (`skeleton = 0`) ; les 6 objets `ATTACH_AT_START` restent natifs (`sits=false`, déjà attachés).
- L'incident 3.8b du premier run fenêtré (re-gel par le système cargo de `StartCar`) n'a pas été reproduit dans les runs finaux ; il illustre que le `freeze` d'un objet lâché sur un véhicule peut être repris par le gameplay natif, indépendamment du mod.

### Preuves

`docs/evidence/attach_ev/v11/` : `attach_ev_test_headless.txt`, `attach_ev_test_windowed.txt`, `attach_ev_test_headless_run1_scriptbug_frozen.txt`, `attach_ev_test_headless_run2.txt`, `attach_ev_test_windowed_run1_FAIL_3.8b.txt`, `inventory_headless_v11.txt`, `inventory_windowed_v11.txt`, `inventory_summary_v11.txt`, `godot_log_headless.log`, `godot_log_windowed.log`, `mod_loader_log_headless.log`, `mod_loader_log_windowed.log`, `stdout_headless.txt`, `stderr_headless.txt`, `stdout_windowed.txt`, `stderr_windowed.txt`, `verification_nettoyage.txt`, `etat_avant.txt`, `attach_ev_test_main.gd`, `attach_ev_test_mod.json`. Bruts complets des runs : `E:\godot\work\attach_ev\test_out_v11\` ; scripts : `run_one_v11.ps1`, `v11_backup.ps1`, `v11_restore.ps1` dans `E:\godot\work\attach_ev\`.
---

## Passe 3 — v1.2.0 : correctif collision roue (objet attaché sur une roue)

Exécutée le 2026-12-28 : sauvegarde `backup_v12` à 17:18:29, runs headless n°1 17:21:36–17:22:06, headless n°2 (final) 17:24:30–17:24:58, fenêtré 17:25:13–17:25:44 (heure locale), nettoyage vérifié à 17:26:09.

**Résultat : `RESULT: PASS (24/24 checks, 0 skipped)` en headless (run n°2, script final) comme en fenêtré.** Un premier run headless avec le script de test initial (sans réveil du véhicule) a donné `FAIL (22/23)` sur le seul check 4.2 : cause identifiée dans `vehicle.gd` (voiture endormie → `_wheels()` non appelé), script de test corrigé, run n°1 conservé comme preuve (voir « Incident du run headless n°1 »).

### Objectif

Bug rapporté sur les versions précédentes : un objet générique attaché (**G**) **sur une roue** d'un véhicule faisait « s'envoler » la voiture. Cause : les roues sont des raycasts (`vehicle.gd::_wheels(dt)`, `PhysicsRayQueryParameters3D` de masque `WORLD | PROPS | VEHICLES`, `exclude = _ray_exclude`). Un objet attaché (couche `PROPS`) posé sur le moyeu d'une roue était donc touché par le rayon de cette roue → pris pour le sol à distance ~0 → compression maximale → force de ressort énorme → le véhicule était éjecté.

La v1.2.0 doit : (1) faire que le véhicule porteur ignore l'objet attaché dans ses raycasts de roues/pose, (2) ne plus mettre l'objet en collision avec le véhicule porteur (y compris quand l'attache vise une pièce du véhicule, ex. `veh.ghost`), (3) ne rien changer au reste (objet toujours solide `PROPS|INTERACT` pour le monde, attache normale hors roue, détachement qui nettoie tout).

### Correctif testé (v1.2.0, installée dans `%APPDATA%\TLD\mods\attach_everything`)

- `mod.json` v1.2.0 (`b3883fcc2cb3d0b333c97f9e1cef191d3ad7f5758c742e8c6cd9e1fa2c5c1ded`, 936 o), `mod.pck` (`f5137cdeae36f871215a47026b7c73a4d63c45c96db4b41b894038b35b49caf5`, 45 268 o) surcharge **trois** scripts : `tld_start_items.gd` et `tld_attach.gd` (inchangés depuis la v1.1.0) + le nouveau `addons/tld_items/tld_attachable.gd` (`383cf2ae95f70c473ddc40c790d7b3f9a84eceba360efaf5233a712227a77d44`, 20 272 o). `mod_loader.log` confirme le montage du PCK et `Attach Everything v1.2.0`.
- Dans `tld_attachable.gd` surchargé :
  - `_carrier_vehicle(on)` (nouvelle fonction statique) : remonte les parents de `on` jusqu'à trouver un nœud `Vehicle` ;
  - `_keep_off(on)` (appelé avec la cible d'attache et avec `_far`) ajoute en plus : une exception de collision entre le corps et le véhicule porteur quand `on` n'est pas le véhicule lui-même, et `body.get_rid()` à la fin de `veh._ray_exclude` s'il n'y est pas déjà ;
  - `_touch_again(on)` retire `body.get_rid()` de `veh._ray_exclude` et retire l'exception ajoutée avec le véhicule porteur.
- Vérifié à l'exécution par le test (check 2.4) : les 139 (headless) / 140 (fenêtré) nœuds `Attachable`/`Stuck` de la scène portent `res://addons/tld_items/tld_attachable.gd` et exposent bien `_carrier_vehicle` et `_keep_off` (méthodes absentes de la version vanilla) → la surcharge v1.2.0 est active.

### Méthode

Même principe que les passes 1 et 2 : mod de test temporaire `attach_ev_test` (`main.gd`, `extends Node`, load_order 100) écrit chaque ligne dans `user://logs/attach_ev_test.txt` (flush) et l'inventaire dans `user://logs/attach_ev_inventory_v12.txt` ; `[game] skip_main_menu=true` ajouté temporairement à `settings.cfg` ; lancements avec le lien dur `tld_sandbox\TheLongDrive.exe`. Script complet dans les preuves (`attach_ev_test_main.gd`).

1. Attente du monde : `tld_things` + ≥ 20 corps du groupe `thing` (poll 0,5 s, max 150 s), stabilisation 5 s, log du nom de scène (`TldWorld`).
2. Inventaire (groupe `thing`) : total, squelettes, corps non-squelette sans `Attachable` (attendu 0) ; `Attachable` génériques (enfant `Attachable`, script `tld_attachable.gd`, `sits=true` et `rigid=true`, hors raklap/szelveny par le chemin `thing[0]`) tous `flat=false` (attendu 0 non conforme) ; comptage raklap / szelveny / ornements `attachable0x` / tournevis ; contrôle 2.4 des méthodes `_carrier_vehicle` et `_keep_off`.
3. Véhicule : premier nœud du groupe `vehicle` ayant un tableau `wheels` avec ≥ 1 roue `mounted == true` (`Car01` en headless, `StartCar` en fenêtré ; `Bike01` aussi présent, ignoré car premier véhicule à roues montées = `Car01`/`StartCar`). Log du nom, `wheels.size()`, de chaque roue (index, `mounted`, `contact`, `global_position`, `ground_body`) et de `veh.ghost` (`Ghost`, `AnimatableBody3D`, `top_level=true`, couche 32, chemin `<Véhicule>/Ghost`). Stabilité initiale mesurée sur 0,5 s (rot / déplacement / vitesse).
4. `A` = objet générique libre : non gelé, non attaché, hors `/parts/`, masse ≤ 5 kg, hors véhicule ; choix déterministe = le plus léger (puis ordre alphabétique) → `Kezdolevel` (0,020 kg, `res://assets/items/buildings/kezdolevel/kezdolevel.tscn`, `sits=true rigid=true flat=false`, couche 10, masque 23) dans les trois runs.
5. **Test 1 – attache SUR la roue** : `A_att.attach_to(veh, wp, UP)` sans argument `snap` (défaut CLOSEST), `wp = wheel.global_position` de la première roue montée. Attente 0,6 s ; check 4.1 ; **réveil du véhicule** (voir ci-dessous) puis 4.2 / 4.3 / 4.4 ; stabilité 2,0 s échantillonnée **à chaque frame physique** (4.5) ; 4.6 = `collision_layer`/`collision_mask` de `A` + `intersect_shape` (sphère r = 0,35 m, masque `PROPS`, max 32, sans exclusion) centrée sur `A.global_position`.
6. **Test 2 – détachement** : `detach()`, attente 0,6 s, réveil, checks 5.1–5.3.
7. **Test 3 – attache via une pièce du véhicule** : `A_att.attach_to(veh.ghost, wp, UP)` (objet placé sur la roue, cible = `Ghost`) ; attente 0,6 s ; 6.1, 6.2 ; réveil ; 6.3 ; stabilité 1,2 s (6.4) ; `detach()`, attente 0,6 s, réveil, 6.5.
8. **Test 4 – attache normale hors roue** : `A_att.attach_to(veh, veh.global_position + Vector3(0, 1.9, 0), UP)` ; attente 1,0 s ; réveil ; 7.1 ; stabilité 1,0 s (7.2) ; `detach()`, attente 0,5 s, réveil ; 7.3, 7.4.
9. Seuils de stabilité (4.5, 6.4, 7.2) : `deplacement < 0,30 m` ET `rotation < 3,0°` ET `max_vitesse < 1,0 m/s` ET `max_vitesse_y < 0,6 m/s` (mesurés sur `veh.global_position` / `veh.global_basis` / `veh.linear_velocity` / `veh.angular_velocity` à chaque frame physique). `wheel.ground_body` de toutes les roues est relevé à chaque échantillon pour vérifier qu'aucune roue ne prend `A` pour le sol.

**Réveil du véhicule et échantillonnage par frame (ajouts du script final, run n°2 et fenêtré).** Dans `vehicle.gd`, `_physics_process` appelle `_park(dt)` **avant** `_wheels(dt)` ; or `_park` retourne `true` tant que le véhicule dort (`sleeping == true`, ce qui arrive ~0,5 s après le spawn, la condition `_may_sleep()` étant vraie pour un véhicule droit à l'arrêt). Tant que le véhicule dort, `_wheels()` n'est **pas** appelé : aucun rayon de roue n'est lancé et `_wheel_q.exclude` n'est pas rechargé (de plus, l'affectation `_wheel_q.exclude = _ray_exclude` copie le tableau typé : `is_same` = faux, observé). Le script final met donc `veh.sleeping = false` juste après chaque attache (et après chaque détachement) : `_park` laisse alors `_wheels()` tourner ~0,5 s (le temps que `_rest_t` dépasse 0,5 s et que le véhicule se rendorme seul), ce qui reproduit la condition réelle du bug (véhicule simulé) et permet de vérifier que les rayons de roues, réellement lancés pendant cette fenêtre (`frames_eveille` = 28 à 63 selon les fenêtres), ignorent `A`. Comme `_wheels()` réaffecte `_wheel_q.exclude = _ray_exclude` au début de **chaque** appel avant de lancer le moindre rayon (ligne 2050 de `vehicle.gd`), la copie n'est jamais en retard au moment où un rayon part. La stabilité est échantillonnée à chaque frame physique (~60 Hz) plutôt que toutes les 0,1 s.

### Incident du run headless n°1 (script initial sans réveil)

- Run n°1 (17:21:36, `Car01`, 139 corps, 117 génériques, `A = Kezdolevel`) : `RESULT: FAIL (22/23 checks, 0 skipped)` — seul échec : `FAIL 4.2 ... _ray_exclude is_Array=true taille=2 contient_A.rid=true elements=[RID(25005299597456), RID(45878840656167)] | _wheel_q.exclude: taille=1 contient_A.rid=false meme_instance_que__ray_exclude=false elements=[RID(25005299597456)]`.
- Diagnostic : véhicule **endormi** pendant tout le Test 1 (`_wheel_q` montrait encore la copie de l'ancien `_ray_exclude`, faite au dernier appel de `_wheels()` avant l'endormissement) ; `_ray_exclude`, lui, contenait bien le RID de `A`. Dans ce même run, 6.3 et 7.1 passaient avec `_wheel_q.exclude taille=2 contient_A.rid=true` : entre-temps le véhicule avait été réveillé par la chute de `A` détaché et `_wheels()` avait rechargé `_wheel_q.exclude` depuis `_ray_exclude` (qui contenait `A`). Autrement dit, quand les rayons de roues sont lancés, ils excluent bien `A` ; le FAIL venait de l'hypothèse du script de test (que `_wheels()` tourne en permanence), pas du mod. Sortie brute conservée : `attach_ev_test_headless_run1_car_asleep_4.2.txt` (+ logs `*_run1.*`), ancien script : `attach_ev_test_main_run1.gd`.
- Conséquence : dans le run n°1, le scénario du bug n'était pas réellement exercé (aucun rayon de roue lancé pendant l'attache sur la roue). Le script final (réveil) l'exerce : 28 frames éveillées (headless) / 63 (fenêtré) pendant la fenêtre 4.5, avec `A` toujours sur le moyeu de la roue.

### Résultat — tableau PASS/FAIL (script final)

| # | Vérification | Critère | Headless run n°2 17:24:30 (`Car01`, `WheelFL`) | Fenêtré 17:25:13 (`StartCar`, `Wheel0`) |
|---|--------------|---------|-----------------------------------------------|------------------------------------------|
| 2.1 | Inventaire | ≥ 20 corps dans `thing` | PASS (139) | PASS (140) |
| 2.2 | Inventaire | 0 objet non-squelette sans Attachable | PASS (0) | PASS (0) |
| 2.3 | Flags | Attachables génériques (`sits=true rigid=true`, hors raklap/szelveny) tous `flat=false` | PASS (116/116, 0 non conforme) | PASS (118/118, 0 non conforme) |
| 2.4 | Surcharge v1.2.0 | nœuds `tld_attachable.gd` avec `_carrier_vehicle` et `_keep_off` | INFO : 139/139 et 139/139 | INFO : 140/140 et 140/140 |
| 3.0 | Sélection | véhicule à roues montées, roue, `A` générique libre, `ghost` présent | PASS (`Car01`, 4/4 roues, `WheelFL`, `Kezdolevel` 0,020 kg, 87 candidats, `Ghost`) | PASS (`StartCar`, 4/4 roues, `Wheel0`, `Kezdolevel`, 88 candidats, `Ghost`) |
| 4.1 | Attache sur la roue | `attached=true`, `target_path` = chemin du véhicule, `freeze=true`, `A` sur la roue (écart < 1 m) | PASS (`Car01`, freeze_mode 1, écart 0,1751 m) | PASS (`StartCar`, freeze_mode 1, écart 0,1752 m) |
| **4.2** | **Raycasts** | `veh._ray_exclude` est un Array contenant le RID de `A` ; véhicule éveillé : `veh._wheel_q.exclude` contient aussi le RID de `A` | **PASS** — `_ray_exclude` taille 2, `A.rid` présent (`[RID(24988119728272), RID(41184441401541)]`) ; `_wheel_q.exclude` taille 2, `A.rid` présent (`is_same`=false : copie rechargée par `_wheels()`) | **PASS** — `_ray_exclude` taille 3, `A.rid` présent (`[RID(89335319756944), RID(164875204559230), RID(165059888152954)]`) ; `_wheel_q.exclude` taille 3, `A.rid` présent |
| 4.3 | Exceptions | `A.get_collision_exceptions()` contient le RID du véhicule | PASS (n=1 : `Car01`) | PASS (n=1 : `StartCar`) |
| 4.4 | Roues ≠ sol | aucune roue avec `ground_body == A` (instantané, véhicule éveillé) | PASS (4 roues en contact, 0 prenant `A` ; `ground_body` = `Collider(StaticBody3D)`) | PASS (4 roues en contact, 0 prenant `A` ; `Collider(StaticBody3D)`) |
| **4.5** | **Stabilité voiture 2,0 s** | déplacement < 0,30 m, rotation < 3,0°, `max_vitesse` < 1,0 m/s, `max_vitesse_y` < 0,6 m/s | **PASS** — déplacement **0,0027 m**, rotation **0,1679°**, `max_vitesse` **0,0168 m/s**, `max_vitesse_y` **0,0166 m/s**, `max_omega` 0,0155 rad/s (121 échantillons, 28 frames éveillées) | **PASS** — déplacement **0,0022 m**, rotation **0,0685°**, `max_vitesse` **0,1633 m/s**, `max_vitesse_y` **0,1633 m/s**, `max_omega` 0,0163 rad/s (120 échantillons, 63 frames éveillées) |
| 4.4b | Roues ≠ sol pendant 4.5 | 0 prélèvement `ground_body == A` sur toutes les roues et toutes les frames | PASS (0) | PASS (0) |
| 4.6 | `A` reste un solide | `collision_layer == 10`, `collision_mask == 0`, `intersect_shape` (sphère 0,35 m, masque PROPS) trouve `A` | PASS (layer 10 = avant, mask 0, avant 23 ; résultats=1 : `Kezdolevel(RigidBody3D)[A]` ; exceptions=1 ; freeze=true) | PASS (layer 10, mask 0, avant 23 ; résultats=1 : `Kezdolevel(RigidBody3D)[A]` ; exceptions=1 ; freeze=true) |
| 5.1 | Détachement | `attached=false`, `freeze=false` | PASS | PASS |
| 5.2 | Nettoyage raycasts | `_ray_exclude` sans RID de `A` (+ `_wheel_q.exclude` sans `A` après réveil) | PASS (`_ray_exclude` taille 1 : `[RID(24988119728272)]` ; `_wheel_q.exclude` taille 1, sans `A`) | PASS (`_ray_exclude` taille 2 : `[RID(89335319756944), RID(165059888152954)]` ; `_wheel_q.exclude` taille 2, sans `A`) |
| 5.3 | Nettoyage exceptions | `A` n'a plus d'exception avec le véhicule | PASS (n=0) | PASS (n=0) |
| 6.1 | Attache via `veh.ghost` | `attached=true`, `target_path` = chemin de `Ghost`, `freeze=true` | PASS (`Car01/Ghost`, freeze=true ; `A` près de la roue, `ghost.pos` au centre du véhicule : écart 1,2340 m) | PASS (`StartCar/Ghost`, freeze=true ; écart 1,1803 m) |
| **6.2** | **Exceptions (pièce + véhicule)** | exceptions de `A` contiennent `Ghost` ET le véhicule | **PASS** (n=2 : `["Ghost(AnimatableBody3D)", "Car01(RigidBody3D)"]`) | **PASS** (n=2 : `["Ghost(AnimatableBody3D)", "StartCar(RigidBody3D)"]`) |
| 6.3 | `_ray_exclude` via pièce | `veh._ray_exclude` contient le RID de `A` (+ `_wheel_q.exclude`) | PASS (taille 2, `A.rid` présent ; `_wheel_q.exclude` taille 2, `A.rid` présent) | PASS (taille 3, `A.rid` présent ; `_wheel_q.exclude` taille 3, `A.rid` présent) |
| **6.4** | **Stabilité voiture 1,2 s** | mêmes seuils | **PASS** — déplacement **0,0077 m**, rotation **0,5338°**, `max_vitesse` **0,0490 m/s**, `max_vitesse_y` **0,0442 m/s**, `max_omega` 0,1041 rad/s (72 échantillons, 42 frames éveillées ; 0 roue prenant `A`, 6.4b) | **PASS** — déplacement **0,0004 m**, rotation **0,0000°**, `max_vitesse` **0,0018 m/s**, `max_vitesse_y` **0,0018 m/s**, `max_omega` 0,0013 rad/s (72 échantillons, 28 frames éveillées ; 0 roue prenant `A`, 6.4b) |
| 6.5 | Détachement après ghost | `_ray_exclude` sans `A`, exceptions sans véhicule ni `Ghost`, `attached=false`, `freeze=false` | PASS (`_wheel_q.exclude` taille 1 sans `A`, exceptions n=0) | PASS (`_wheel_q.exclude` taille 2 sans `A`, exceptions n=0) |
| 7.1 | Attache normale hors roue | `attached=true`, cible = véhicule, `freeze=true`, `A.rid` dans `_ray_exclude` et `_wheel_q.exclude`, exception avec le véhicule | PASS (`_ray_exclude` taille 2 avec `A`, exception n=1 `Car01`, `A` rel. véhicule `(-0,028 ; 1,895 ; -0,159)`) | PASS (`_ray_exclude` taille 3 avec `A`, exception n=1 `StartCar`, `A` rel. véhicule `(-0,044 ; 1,898 ; 0,098)`) |
| 7.2 | Stabilité voiture 1,0 s | mêmes seuils | PASS — déplacement **0,0000 m**, rotation **0,0000°**, `max_vitesse` **0,0044 m/s**, `max_vitesse_y` **0,0034 m/s**, `max_omega` 0,0018 rad/s (61 échantillons, 25 frames éveillées) | PASS — déplacement **0,0024 m**, rotation **0,0791°**, `max_vitesse` **0,0145 m/s**, `max_vitesse_y` **0,0143 m/s**, `max_omega` 0,0234 rad/s (61 échantillons, 10 frames éveillées) |
| 7.3 | Détachement après attache normale | rid absent de `_ray_exclude` et `_wheel_q.exclude`, exception absente, `attached=false`, `freeze=false` | PASS (`_ray_exclude` taille 1, `_wheel_q.exclude` taille 1, exceptions n=0) | PASS (`_ray_exclude` taille 2, `_wheel_q.exclude` taille 2, exceptions n=0) |
| 7.4 | État final de `A` | détaché (`attached=false`, `freeze=false`, `target=''`) | PASS | PASS |

- 24 checks (2.1–2.3, 3.0, 4.1–4.6 + 4.4b, 5.1–5.3, 6.1–6.5 + 6.4b, 7.1–7.4), 0 skipped, dans les deux runs finaux.

### Valeurs mesurées — extraits bruts

Headless run n°2 (`Car01`, `A = Kezdolevel`, `RID A = 41184441401541` d'après 4.2/5.2) :

```text
INFO 2.0 inventaire: total=139 skeleton=0 avec_attachable=139 nommes_Attachable=129 nommes_Stuck=10 | raklap=2 szelveny=3 ornements_attachable0x=7 tournevis=10
PASS 2.3 Attachable generiques (sits=true rigid=true, hors raklap/szelveny) tous flat=false: n=116 non_conformes=0 []
INFO 2.4 surcharge tld_attachable v1.2.0: noeuds_attachable=139 script_avec__carrier_vehicle=139 script_avec__keep_off=139 script_ex='res://addons/tld_items/tld_attachable.gd'
INFO 3.0 vehicules du groupe vehicle: n=2 ["Car01(RigidBody3D, wheels=4, montees=4, sleeping=true)", "Bike01(RigidBody3D, wheels=2, montees=2, sleeping=true)"]
INFO 3.0 vehicule retenu=Car01(RigidBody3D) pos=(-3.529,11.525,-2.500) mass=734.0 freeze=false sleeping=true wheels=4 montees=4 ghost=Ghost(AnimatableBody3D) path='Car01/Ghost' rid=RID(39200166510747) top_level=true layer=32
INFO 3.0 roues de Car01: n=4 | [0]WheelFL mounted=true contact=true pos=(-2.458,11.227,-3.142) ground_body=Collider(StaticBody3D) ; [1]WheelFR mounted=true contact=true pos=(-2.458,11.227,-1.858) ground_body=Collider(StaticBody3D) ; [2]WheelRL mounted=true contact=true pos=(-4.874,11.227,-3.094) ground_body=Collider(StaticBody3D) ; [3]WheelRR mounted=true contact=true pos=(-4.874,11.227,-1.907) ground_body=Collider(StaticBody3D)
INFO stabilite initiale: rot=0.0000 deg deplacement=0.0000 m (0.5s) vvel=0.0045 m/s omega=0.0048 rad/s sleeping=true pos=(-3.529,11.525,-2.500)
PASS 3.0 vehicule=Car01(RigidBody3D) wheels=4 montees=4 sleeping=true | roue=WheelFL pos=(-2.458,11.227,-3.142) | A=Kezdolevel mass=0.020 path='res://assets/items/buildings/kezdolevel/kezdolevel.tscn' pos=(-23.665,12.015,3.318) freeze=false layer=10 mask=23 att={name=Attachable sits=true rigid=true flat=false attached=false target=''} | candidats=87 | ghost ok
INFO TEST 1 attache de A=Kezdolevel sur la roue WheelFL du vehicule Car01: A_att.attach_to(veh, (-2.458,11.227,-3.142), UP) sans arg snap (defaut CLOSEST) t=12.9s
INFO TEST 1 apres 0.6s (vehicule encore endormi, avant reveil): veh.sleeping=true _ray_exclude=[RID(24988119728272), RID(41184441401541)] | _wheel_q.exclude: taille=1 contient_A.rid=false
PASS 4.1 attache sur la roue: attached=true target='Car01' attendu='Car01' freeze=true | A.pos=(-2.517,11.089,-3.052) roue.pos=(-2.458,11.227,-3.142) ecart=0.1751 m (<1.0 attendu) A_rel_vehicule=(-0.552,-0.460,-1.001) | freeze_mode=1
INFO TEST 1 reveil vehicule Car01: sleeping_avant=true sleeping_apres=false (...)
PASS 4.2 le vehicule ignore A dans ses raycasts (vehicule eveille, _wheels() actif): _ray_exclude is_Array=true taille=2 contient_A.rid=true elements=[RID(24988119728272), RID(41184441401541)] | _wheel_q.exclude: taille=2 contient_A.rid=true meme_instance_que__ray_exclude=false elements=[RID(24988119728272), RID(41184441401541)]
PASS 4.3 exceptions de collision de A: n=1 contient_veh(rid)=true veh=Car01(RigidBody3D) liste=["Car01(RigidBody3D)"]
PASS 4.4 aucune roue ne prend A pour le sol (instantane, vehicule eveille sleeping=false): roues_en_contact=4 roues_avec_ground_body==A: 0 [] | ... ground_body=Collider(StaticBody3D) (x4)
PASS 4.5 stabilite voiture 2.0s (attache sur la roue): deplacement=0.0027 m (<0.30: true) rotation=0.1679 deg (<3.0: true) max_vitesse=0.0168 m/s (<1.0: true) max_vitesse_y=0.0166 m/s (<0.6: true) | max_omega=0.0155 rad/s dy_final=0.0019 m dy_min=0.0000 m dy_max=0.0022 m | duree=2.01s echantillons=121 frames_eveille=28 dt_max=0.021 | p0=(-3.528,11.525,-2.500) p1=(-3.527,11.527,-2.500) | roues_prenant_A=0
PASS 4.4b aucune roue n'a pris A pour le sol pendant la fenetre de 2.0s: prelevements_roue_ground_body==A=0 | ...
PASS 4.6 A reste un solide pour le reste: collision_layer=10 (attendu 10=PROPS|INTERACT: true; avant attache=10) collision_mask=0 (attendu 0: true; avant=23) | intersect_shape sphere r=0.35 masque=PROPS(2) centre=A.pos=(-2.516,11.088,-3.052): resultats=1 contient_A=true colliders=["Kezdolevel(RigidBody3D)[A]"] | exceptions(A).size=1 | freeze=true
PASS 5.1 detachement: attached=false freeze=false target='' pos=(-2.402,10.935,-3.052)
PASS 5.2 _ray_exclude ne contient plus A.rid: is_Array=true contient_A.rid=false taille=1 elements=[RID(24988119728272)] | _wheel_q.exclude contient_A.rid=false (taille=1)
PASS 5.3 exceptions de collision de A sans veh: n=0 contient_veh=false liste=[]
INFO TEST 3 attache de A=Kezdolevel sur veh.ghost=Ghost(AnimatableBody3D) path='Car01/Ghost' rid=RID(39200166510747): A_att.attach_to(ghost, (-2.458,11.227,-3.142), UP) sans arg snap t=16.2s
PASS 6.1 attache via veh.ghost: attached=true target='Car01/Ghost' attendu='Car01/Ghost' freeze=true | A.pos=(-2.405,11.301,-3.042) ghost.pos=(-3.466,11.521,-2.452) ecart=1.2340 m
PASS 6.2 exceptions de collision de A: n=2 contient_ghost=true contient_veh=true ghost=Ghost(AnimatableBody3D) veh=Car01(RigidBody3D) liste=["Ghost(AnimatableBody3D)", "Car01(RigidBody3D)"]
PASS 6.3 _ray_exclude du vehicule contient A.rid (vehicule eveille): is_Array=true contient_A.rid=true taille=2 elements=[RID(24988119728272), RID(41184441401541)] | _wheel_q.exclude contient_A.rid=true (taille=2)
PASS 6.4 stabilite voiture 1.2s (attache via veh.ghost): deplacement=0.0077 m (<0.30: true) rotation=0.5338 deg (<3.0: true) max_vitesse=0.0490 m/s (<1.0: true) max_vitesse_y=0.0442 m/s (<0.6: true) | max_omega=0.1041 rad/s dy_final=0.0041 m dy_min=0.0000 m dy_max=0.0068 m | duree=1.20s echantillons=72 frames_eveille=42 dt_max=0.021 | p0=(-3.466,11.522,-2.454) p1=(-3.466,11.526,-2.460) | roues_prenant_A=0
PASS 6.4b aucune roue n'a pris A pour le sol pendant la fenetre 6.4: prelevements_roue_ground_body==A=0 | ...
PASS 6.5 detach apres attache via ghost: _ray_exclude is_Array=true contient_A.rid=false | _wheel_q.exclude contient_A.rid=false (taille=1) | exceptions sans veh=true sans ghost=true (n=0 liste=[]) | attached=false freeze=false target=''
INFO TEST 4 attache normale de A=Kezdolevel sur Car01 hors roue: A_att.attach_to(veh, (-3.582,13.520,-2.402), UP) sans arg snap t=18.7s
PASS 7.1 attache normale (hors roue) a veh.pos+(0,1.9,0)=(-3.582,13.520,-2.402): attached=true target='Car01' attendu='Car01' freeze=true | _ray_exclude is_Array=true contient_A.rid=true taille=2 | exceptions n=1 contient_veh=true liste=["Car01(RigidBody3D)"] | _wheel_q.exclude contient_A.rid=true (taille=2) | A.pos=(-3.188,13.402,-2.469) rel_veh=(-0.088,1.865,-0.353)
PASS 7.2 stabilite voiture 1.0s (attache normale hors roue): deplacement=0.0095 m (<0.30: true) rotation=0.6429 deg (<3.0: true) max_vitesse=0.0384 m/s (<1.0: true) max_vitesse_y=0.0363 m/s (<0.6: true) | max_omega=0.0584 rad/s dy_final=-0.0061 m dy_min=-0.0064 m dy_max=0.0003 m | duree=1.01s echantillons=61 frames_eveille=25 dt_max=0.021 | p0=(-3.512,11.531,-2.393) p1=(-3.514,11.525,-2.386) | roues_prenant_A=0
PASS 7.3 detach apres attache normale: _ray_exclude is_Array=true contient_A.rid=false taille=1 | _wheel_q.exclude contient_A.rid=false (taille=1) | exceptions sans veh=true (n=0 liste=[]) | attached=false freeze=false target=''
PASS 7.4 etat final de A (detache): attached=false freeze=false target='' pos=(-3.196,12.292,-2.443)
RESULT: PASS (24/24 checks, 0 skipped)
DONE
```

Fenêtré (`StartCar`, `A = Kezdolevel`, `RID A = 164875204559230` d'après 4.2/5.2) :

```text
INFO 2.0 inventaire: total=140 skeleton=0 avec_attachable=140 nommes_Attachable=130 nommes_Stuck=10 | raklap=2 szelveny=3 ornements_attachable0x=6 tournevis=10
PASS 2.3 Attachable generiques (sits=true rigid=true, hors raklap/szelveny) tous flat=false: n=118 non_conformes=0 []
INFO 3.0 vehicules du groupe vehicle: n=2 ["StartCar(RigidBody3D, wheels=4, montees=4, sleeping=false)", "Bike01(RigidBody3D, wheels=2, montees=2, sleeping=true)"]
INFO 3.0 vehicule retenu=StartCar(RigidBody3D) pos=(-3.868,11.447,-2.497) mass=760.0 freeze=false sleeping=false wheels=4 montees=4 ghost=Ghost(AnimatableBody3D) path='StartCar/Ghost' rid=RID(147738285048160) top_level=true layer=32
INFO 3.0 roues de StartCar: n=4 | [0]Wheel0 mounted=true contact=true pos=(-4.756,11.246,-3.190) ground_body=Collider(StaticBody3D) ; [1]Wheel1 ... pos=(-2.381,11.246,-3.185) ground_body=Collider(StaticBody3D) ; [2]Wheel2 ... pos=(-4.760,11.246,-1.817) ground_body=Collider(StaticBody3D) ; [3]Wheel3 ... pos=(-2.385,11.246,-1.812) ground_body=Collider(StaticBody3D)
INFO stabilite initiale: rot=0.0000 deg deplacement=0.0004 m (0.5s) vvel=0.0039 m/s omega=0.0021 rad/s sleeping=true pos=(-3.868,11.446,-2.497)
PASS 3.0 vehicule=StartCar(RigidBody3D) wheels=4 montees=4 sleeping=true | roue=Wheel0 pos=(-4.756,11.246,-3.190) | A=Kezdolevel mass=0.020 ... | candidats=88 | ghost ok
INFO TEST 1 apres 0.6s (vehicule encore endormi, avant reveil): veh.sleeping=true _ray_exclude=[RID(89335319756944), RID(164875204559230), RID(165059888152954)] | _wheel_q.exclude: taille=1 contient_A.rid=false
PASS 4.1 attache sur la roue: attached=true target='StartCar' attendu='StartCar' freeze=true | A.pos=(-4.815,11.108,-3.100) roue.pos=(-4.756,11.246,-3.190) ecart=0.1752 m (<1.0 attendu) A_rel_vehicule=(-0.601,-0.326,0.953) | freeze_mode=1
PASS 4.2 le vehicule ignore A dans ses raycasts (vehicule eveille, _wheels() actif): _ray_exclude is_Array=true taille=3 contient_A.rid=true elements=[RID(89335319756944), RID(164875204559230), RID(165059888152954)] | _wheel_q.exclude: taille=3 contient_A.rid=true meme_instance_que__ray_exclude=false elements=[RID(89335319756944), RID(164875204559230), RID(165059888152954)]
PASS 4.3 exceptions de collision de A: n=1 contient_veh(rid)=true veh=StartCar(RigidBody3D) liste=["StartCar(RigidBody3D)"]
PASS 4.4 aucune roue ne prend A pour le sol (instantane, vehicule eveille sleeping=false): roues_en_contact=4 roues_avec_ground_body==A: 0 [] | ... ground_body=Collider(StaticBody3D) (x4)
PASS 4.5 stabilite voiture 2.0s (attache sur la roue): deplacement=0.0022 m (<0.30: true) rotation=0.0685 deg (<3.0: true) max_vitesse=0.1633 m/s (<1.0: true) max_vitesse_y=0.1633 m/s (<0.6: true) | max_omega=0.0163 rad/s dy_final=0.0021 m dy_min=-0.0118 m dy_max=0.0041 m | duree=2.00s echantillons=120 frames_eveille=63 dt_max=0.025 | p0=(-3.868,11.446,-2.497) p1=(-3.867,11.448,-2.497) | roues_prenant_A=0
PASS 4.4b aucune roue n'a pris A pour le sol pendant la fenetre de 2.0s: prelevements_roue_ground_body==A=0 | ...
PASS 4.6 A reste un solide pour le reste: collision_layer=10 (attendu 10=PROPS|INTERACT: true; avant attache=10) collision_mask=0 (attendu 0: true; avant=23) | intersect_shape sphere r=0.35 masque=PROPS(2) centre=A.pos=(-4.815,11.111,-3.100): resultats=1 contient_A=true colliders=["Kezdolevel(RigidBody3D)[A]"] | exceptions(A).size=1 | freeze=true
PASS 5.1 detachement: attached=false freeze=false target='' pos=(-4.819,11.106,-3.124)
PASS 5.2 _ray_exclude ne contient plus A.rid: is_Array=true contient_A.rid=false taille=2 elements=[RID(89335319756944), RID(165059888152954)] | _wheel_q.exclude contient_A.rid=false (taille=2)
PASS 5.3 exceptions de collision de A sans veh: n=0 contient_veh=false liste=[]
INFO TEST 3 attache de A=Kezdolevel sur veh.ghost=Ghost(AnimatableBody3D) path='StartCar/Ghost' rid=RID(147738285048160): A_att.attach_to(ghost, (-4.756,11.246,-3.190), UP) sans arg snap t=17.2s
PASS 6.1 attache via veh.ghost: attached=true target='StartCar/Ghost' attendu='StartCar/Ghost' freeze=true | A.pos=(-4.811,11.116,-3.126) ghost.pos=(-3.868,11.446,-2.497) ecart=1.1803 m
PASS 6.2 exceptions de collision de A: n=2 contient_ghost=true contient_veh=true ghost=Ghost(AnimatableBody3D) veh=StartCar(RigidBody3D) liste=["Ghost(AnimatableBody3D)", "StartCar(RigidBody3D)"]
PASS 6.3 _ray_exclude du vehicule contient A.rid (vehicule eveille): is_Array=true contient_A.rid=true taille=3 elements=[RID(89335319756944), RID(165059888152954), RID(164875204559230)] | _wheel_q.exclude contient_A.rid=true (taille=3)
PASS 6.4 stabilite voiture 1.2s (attache via veh.ghost): deplacement=0.0004 m (<0.30: true) rotation=0.0000 deg (<3.0: true) max_vitesse=0.0018 m/s (<1.0: true) max_vitesse_y=0.0018 m/s (<0.6: true) | max_omega=0.0013 rad/s dy_final=0.0003 m dy_min=0.0000 m dy_max=0.0004 m | duree=1.20s echantillons=72 frames_eveille=28 dt_max=0.023 | p0=(-3.868,11.446,-2.497) p1=(-3.868,11.446,-2.497) | roues_prenant_A=0
PASS 6.4b aucune roue n'a pris A pour le sol pendant la fenetre 6.4: prelevements_roue_ground_body==A=0 | ...
PASS 6.5 detach apres attache via ghost: _ray_exclude is_Array=true contient_A.rid=false | _wheel_q.exclude contient_A.rid=false (taille=2) | exceptions sans veh=true sans ghost=true (n=0 liste=[]) | attached=false freeze=false target=''
INFO TEST 4 attache normale de A=Kezdolevel sur StartCar hors roue: A_att.attach_to(veh, (-3.747,13.316,-2.527), UP) sans arg snap t=19.7s
PASS 7.1 attache normale (hors roue) a veh.pos+(0,1.9,0)=(-3.747,13.316,-2.527): attached=true target='StartCar' attendu='StartCar' freeze=true | _ray_exclude is_Array=true contient_A.rid=true taille=3 | exceptions n=1 contient_veh=true liste=["StartCar(RigidBody3D)"] | _wheel_q.exclude contient_A.rid=true (taille=3) | A.pos=(-3.857,13.344,-2.564) rel_veh=(-0.044,1.898,0.098)
PASS 7.2 stabilite voiture 1.0s (attache normale hors roue): deplacement=0.0024 m (<0.30: true) rotation=0.0791 deg (<3.0: true) max_vitesse=0.0145 m/s (<1.0: true) max_vitesse_y=0.0143 m/s (<0.6: true) | max_omega=0.0234 rad/s dy_final=-0.0022 m dy_min=-0.0022 m dy_max=0.0000 m | duree=1.02s echantillons=61 frames_eveille=10 dt_max=0.028 | p0=(-3.736,11.448,-2.518) p1=(-3.737,11.446,-2.517) | roues_prenant_A=0
PASS 7.3 detach apres attache normale: _ray_exclude is_Array=true contient_A.rid=false taille=2 | _wheel_q.exclude contient_A.rid=false (taille=2) | exceptions sans veh=true (n=0 liste=[]) | attached=false freeze=false target=''
PASS 7.4 etat final de A (detache): attached=false freeze=false target='' pos=(-3.860,12.425,-2.562)
RESULT: PASS (24/24 checks, 0 skipped)
DONE
```

Lecture :

- **Scénario du bug (4.x)** : `A` est posé sur le moyeu de la roue (`WheelFL` / `Wheel0` ; écart 0,175 m entre l'origine de `A` et le moyeu = `|hang_at|`, le point de contact de `A` étant amené sur le moyeu), le véhicule est éveillé et `_wheels()` lance ses rayons pendant 28 (headless) / 63 (fenêtré) frames de la fenêtre 4.5. Les 4 roues restent en contact avec le vrai sol (`Collider(StaticBody3D)`), aucune ne voit `A` (`ground_body == A` : 0 sur l'instantané et 0 sur tous les échantillons), la voiture ne bouge quasiment pas (déplacement ≤ 0,003 m, rotation ≤ 0,17°, vitesse max ≤ 0,17 m/s, vitesse verticale max ≤ 0,17 m/s — seuils 0,30 m / 3,0° / 1,0 m/s / 0,6 m/s). `_ray_exclude` contient le RID de `A` dès l'attache (même véhicule endormi) et `_wheel_q.exclude` le contient dès que `_wheels()` tourne ; `A` a une exception de collision avec le véhicule.
- **Détachement (5.x)** : `_ray_exclude` revient à sa taille d'origine (1 élément headless / 2 fenêtré, l'entrée préexistante du véhicule ; fenêtré `StartCar` a une entrée `_ray_exclude` supplémentaire propre au véhicule, présente avant et après), `_wheel_q.exclude` est rechargé sans `A`, plus aucune exception, `A` libéré (`freeze=false`).
- **Pièce du véhicule (6.x)** : cible = `veh.ghost` (`Ghost`, `AnimatableBody3D`, enfant `top_level` du véhicule) ; `A` est bien sur la roue (écart ~1,2 m du `Ghost` qui est au centre du véhicule) ; `A` reçoit **deux** exceptions (`Ghost` et le véhicule) ; `veh._ray_exclude` et `_wheel_q.exclude` contiennent `A` → les rayons de roues du véhicule porteur ignorent `A` même quand l'attache vise une pièce ; stabilité conservée (déplacement ≤ 0,008 m, rotation ≤ 0,54°, vitesse max ≤ 0,05 m/s) ; le détachement retire tout (y compris l'exception avec le véhicule).
- **Régression hors roue (7.x)** : l'attache normale sur le toit/caisse (`veh.pos + (0 ; 1,9 ; 0)`) ajoute toujours `A` à `_ray_exclude`/`_wheel_q.exclude` et l'exception avec le véhicule, la voiture reste stable (déplacement ≤ 0,003 m, rotation ≤ 0,08°, vitesse max ≤ 0,02 m/s), et le détachement nettoie tout.
- **Solide pour le reste (4.6)** : `A` garde `collision_layer = 10` (`PROPS | INTERACT`, identique à avant l'attache), passe à `collision_mask = 0` pendant l'attache (comportement vanilla), et une sphère de requête `PROPS` centrée sur `A` le trouve bien (`Kezdolevel(RigidBody3D)[A]`) : il reste un solide pour le reste du monde.

### Headless vs fenêtré (script final)

| | Headless run n°2 (17:24:30–17:24:58) | Fenêtré (17:25:13–17:25:44) |
|--|--|--|
| `DisplayServer` | `headless` | `Windows` |
| Monde prêt | 0,5 s (t = 7,2 s) | 0,5 s (t = 8,3 s) |
| Arrêt après `DONE` | 23,2 s après lancement (process tué par `Stop-Process`) | 25,3 s (process tué par `Stop-Process` après `CloseMainWindow` sans effet) |
| Corps dans `thing` | 139 | 140 |
| Attachables génériques (`flat=false`) | 116 | 118 |
| raklap / szelveny / ornements `attachable0x` / tournevis | 2 / 3 / 7 / 10 | 2 / 3 / 6 / 10 |
| Véhicule testé | `Car01` (4 roues) | `StartCar` (4 roues) |
| `A` / roue | `Kezdolevel` (0,020 kg) / `WheelFL` | `Kezdolevel` (0,020 kg) / `Wheel0` |
| `_ray_exclude` avant attache | 1 entrée (RID du véhicule) | 2 entrées (RID du véhicule + 1 RID propre à `StartCar`) |
| 4.5 déplacement / rotation / vitesses max | 0,0027 m / 0,1679° / 0,0168 m/s (y 0,0166) | 0,0022 m / 0,0685° / 0,1633 m/s (y 0,1633) |
| 4.5 frames éveillées | 28 / 121 | 63 / 120 |
| 6.4 déplacement / rotation / vitesses max | 0,0077 m / 0,5338° / 0,0490 m/s (y 0,0442) | 0,0004 m / 0,0000° / 0,0018 m/s (y 0,0018) |
| 7.2 déplacement / rotation / vitesses max | 0,0000 m / 0,0000° / 0,0044 m/s (y 0,0034) | 0,0024 m / 0,0791° / 0,0145 m/s (y 0,0143) |
| Résultat | **PASS 24/24** | **PASS 24/24** |

Le contenu du monde de départ varie d'un lancement à l'autre (139–140 corps, 6–7 ornements `attachable0x`, `Car01` ou `StartCar`, entrées `_ray_exclude` préexistantes 1 ou 2) ; les checks n'en dépendent pas (seuils : ≥ 20 corps, ≥ 1 générique, véhicule à roues montées). Les deux runs ont été arrêtés par `Stop-Process` après `DONE` (le jeu ne se ferme pas seul).

### Logs et absence d'erreurs

- `godot.log`, stdout et stderr des runs finaux headless n°2 et fenêtré (et du run n°1) : **aucune** ligne `SCRIPT ERROR`, `Parse Error`, `ERROR`, `Failed to instantiate`, ni erreur `tld_attach` / `tld_attachable` / `tld_start_items`. Uniquement les 3 `WARNING` d'UID `car04_*` habituels (identiques au démarrage normal), dans `godot.log` et stderr. Aucun avertissement de script lié au mod de test.
- `mod_loader.log` (headless 17:24:30–17:24:31 ; le fenêtré montre les mêmes lignes à 17:25:14–17:25:15, seuls les horodatages changent) :

```text
[17:24:30] [INFO] Analyse de 2 dossier(s) de mods dans C:/Users/Chris/AppData/Roaming/TLD/mods
[17:24:30] [INFO] Mod 'attach_ev_test' trouvé : 'Attach Everything Test' v1.2.0 (load_order=100, dépendances : aucune, entrée : main.gd)
[17:24:30] [INFO] Mod 'attach_everything' trouvé : 'Attach Everything' v1.2.0 (load_order=20, dépendances : aucune, entrée : aucune)
[17:24:30] [INFO] Ordre de chargement résolu : attach_everything, attach_ev_test
[17:24:30] [INFO] Mod 'attach_everything' : PCK découverts automatiquement : mod.pck
[17:24:30] [INFO] Mod 'attach_everything' : PCK monté 'mod.pck' (C:/Users/Chris/AppData/Roaming/TLD/mods/attach_everything/mod.pck)
[17:24:30] [INFO] Mod 'attach_everything' (Attach Everything v1.2.0) chargé [1/2]
[17:24:30] [INFO] Mod 'attach_ev_test' : entrée 'main.gd' chargée (nœud 'Mod_attach_ev_test')
[17:24:30] [INFO] Mod 'attach_ev_test' (Attach Everything Test v1.2.0) chargé [2/2]
[17:24:31] [INFO] 2 mod(s) chargé(s) sur 2 dossier(s)
```

- (accents du fichier d'origine réécrits en clair ; les copies brutes sont dans les preuves).

### Nettoyage et restauration

- Sauvegarde fraîche `E:\godot\work\attach_ev\backup_v12\` (17:18:29) : `saves\` (14 fichiers), `settings.cfg` (`da89515c…602af`, 420 o), `override.cfg` (`84b7b48d…ee2a`, 65 o), `manifest_saves.sha256`, `manifest_mod_attach_everything.sha256`, `state_before.txt`. Aucun processus `TheLongDrive` au départ (l'utilisateur ne jouait pas).
- `settings.cfg` : `[game] skip_main_menu=true` ajouté pour les runs (448 o, `b2fc11ce…`), réécrit par le jeu pendant les runs (486 o) ; restauré depuis `backup_v12` → SHA-256 `da89515c027b1061b36674df13df2ef30e6379d504a01001677ec12a234602af`, 420 o, plus de section `[game]`, `world_seed=318120`, `last_start_cars=["bus02_full", "car03_full"]`.
- `saves\` : contenu remplacé par `backup_v12\saves` → 14 fichiers, 14/14 SHA-256 identiques au manifeste.
- `override.cfg` : inchangé (`84b7b48d692f205da8f01cf39a9d0898cf10e3f1a41dbe630b009ccac982ee2a`, 65 o).
- `mods\attach_ev_test` supprimé ; `mods\` ne contient plus que `attach_everything`, 6 fichiers, SHA-256 inchangés (identiques au manifeste) : `mod.json` `b3883fcc…`, `mod.pck` `f5137cdeae36f871215a47026b7c73a4d63c45c96db4b41b894038b35b49caf5`, `README.md` `6231118b…`, `src\addons\tld_items\tld_attach.gd` `b87529b0…`, `tld_attachable.gd` `383cf2ae…`, `tld_start_items.gd` `daebed73…`.
- Logs de test supprimés de `%APPDATA%\TLD\logs` (dossier vide avant le test, il l'est redevenu) : `attach_ev_test.txt`, `attach_ev_inventory_v12.txt`, `godot.log`, `mod_loader.log`, archives `godot2026-12-28T17.24.30.log` et `godot2026-12-28T17.25.13.log`. `loading_log.txt`, `perf_log.txt`, `jerk_log.txt`, `shaders_baked.txt` sont réécrits par le jeu à chaque lancement, comme d'habitude.
- Aucun processus `TheLongDrive` restant à 17:26:09. Rapport de vérification : `test_out_v12\verification_nettoyage.txt` (= `evidence/attach_ev/v12/verification_nettoyage.txt`).
- Non modifiés : `mods\attach_everything`, dossier de jeu (`tld_sandbox` = lien dur seulement), `E:\godot\work\extract`, `E:\godot\work\game-src`.

### Limites

- Le test appelle directement les méthodes du composant (`attach_to` sans argument `snap`, `detach`) avec les mêmes arguments que le gameplay ; il ne simule pas l'appui sur **G** (`tld_grab`) ni sur **RShift+R**. Le scénario est celui du bug (objet générique attaché sur le moyeu d'une roue d'un véhicule éveillé).
- Un seul objet `A` (`Kezdolevel`, 0,020 kg) et un seul véhicule par run (`Car01` / `StartCar`), une seule roue cible (`WheelFL` / `Wheel0`), un seul `ghost` par véhicule ; les 4 roues sont néanmoins surveillées à chaque échantillon. L'objet choisi est le plus léger des candidats (le bug ne dépend pas de la masse : le rayon voyait l'objet comme sol, la force vient du ressort du véhicule) ; un objet plus lourd n'a pas été testé séparément.
- Le réveil du véhicule est forcé par le script de test (`veh.sleeping = false`) car, véhicule endormi, `_park()` court-circuite `_wheels()` et aucun rayon n'est lancé ; c'est la condition pour que le correctif soit réellement exercé. En jeu, dès que le véhicule est simulé (conduite, poussée, joueur à proximité qui le réveille), `_wheels()` réaffecte `_wheel_q.exclude = _ray_exclude` avant chaque tir : le comportement mesuré ici (frames éveillées) est celui du jeu.
- La stabilité est mesurée sur des fenêtres de 1,0–2,0 s ; un effet différé au-delà n'est pas couvert. Le véhicule se rendort seul après ~0,5 s de calme (`_park`), ce qui est le comportement normal.

### Preuves

`docs/evidence/attach_ev/v12/` : `attach_ev_test_headless.txt` (run n°2 final), `attach_ev_test_windowed.txt`, `attach_ev_test_headless_run1_car_asleep_4.2.txt` (+ `godot_log_headless_run1.log`, `stdout_headless_run1.txt`, `stderr_headless_run1.txt`, `mod_loader_log_headless_run1.log`, `attach_ev_test_main_run1.gd`), `inventory_headless_v12.txt`, `inventory_windowed_v12.txt`, `inventory_summary_v12.txt`, `godot_log_headless.log`, `godot_log_windowed.log`, `mod_loader_log_headless.log`, `mod_loader_log_windowed.log`, `stdout_headless.txt`, `stderr_headless.txt`, `stdout_windowed.txt`, `stderr_windowed.txt`, `verification_nettoyage.txt`, `etat_avant.txt`, `attach_ev_test_main.gd`, `attach_ev_test_mod.json`, `run_one_v12.ps1`, `v12_backup.ps1`, `v12_restore.ps1`. Bruts complets des runs : `E:\godot\work\attach_ev\test_out_v12\` ; sauvegarde : `E:\godot\work\attach_ev\backup_v12\`.

## Passe 4 — v1.3.0 : attache aux ouvrants (porte, coffre, capot…)

Exécutée le 2026-12-28 : sauvegarde `backup_v13` à 18:01:01, run headless n°1 18:02:56–18:03:24, run headless n°2 (final) 18:06:19–18:06:48, run fenêtré 18:06:54–18:07:25, restauration vérifiée à 18:12:22 (heure locale).

**Résultat : `RESULT: PASS (23/23 checks, 0 skipped)` en headless (run n°2, script final) comme en fenêtré.** Un premier run headless sans les métadonnées de test `no_cargo`/`never_parked` a donné `FAIL (20/23)` sur 5.detach, 5.cleanup et 6.detach : cause identifiée dans le code du jeu (cargo du véhicule qui gère tout objet lâché à l'intérieur de la voiture), pas dans le mod — voir « Incident du run headless n°1 ».

### Objectif

La v1.3.0 doit faire qu'un objet attaché à un **ouvrant** de véhicule (`VehicleOpening` : porte, coffre, capot, hayon, toit ouvrant, trappe, bouchon de réservoir…) **suit l'ouvrant** quand il s'ouvre et se ferme, tout en gardant les protections de la v1.2.0 (le véhicule porteur ignore l'objet : pas d'exception manquante, `_ray_exclude` du véhicule contient le RID de l'objet, l'objet reste un solide pour le reste du monde) et sans rien casser de l'attache classique sur la caisse du véhicule.

### Correctif testé (v1.3.0, installé dans `%APPDATA%\TLD\mods\attach_everything`)

- `mod.json` v1.3.0 (`f74a5116d40a88d50f446a47cb71fb382bde4eced720c8e74e22ceab79753b9f`, 1 171 o), `mod.pck` (`f48d7a461cc202deea6caa29ff1fe0d28d239d3726e13f40b0e2eea94f5cc643`, 46 900 o) surchargeant trois scripts : `tld_start_items.gd` (`daebed73…`, inchangé), `tld_attach.gd` (`d6373ed3…`, 9 062 o) et `tld_attachable.gd` (`14eae9fa…`, 21 041 o). `mod_loader.log` des deux runs confirme le montage du PCK et `Attach Everything v1.3.0`.
- Dans `tld_attach.gd` : `_unhandled_input` calcule `anchor = _opening_of(hit.collider, hit, from, -cam.global_basis.z)` puis retombe sur `_anchor_of(hit.collider)` si `null`. `_opening_of(collider, hit, from, dir) -> Node3D` (statique) retrouve le `Vehicle` (collider = Vehicle, ou `ghost`/`cargo` d'un véhicule, ou ancêtre `Vehicle`), passe le rayon en repère véhicule, et renvoie le `VehicleOpening` monté de `veh.openings` dont `ray_hit(lfrom, ldir)` tombe à moins de 0,5 m du paramètre d'impact (`hit_t = (inv*hit.position - lfrom).dot(ldir) / ldir.length_squared()`), sinon `null`.
- Dans `tld_attachable.gd` : `attach_to` accepte un `VehicleOpening` comme cible (`path` = chemin de l'ouvrant, `point` = position locale à l'ouvrant) ; `_keep_off_anchor(anchor)` ajoute l'exception de collision avec le véhicule porteur et le RID de l'objet dans `veh._ray_exclude` (appelé depuis `_attach` quand `_target` n'est pas un `PhysicsBody3D`, et dans `_physics_process` lors de la re-résolution `elif sits: _keep_off_anchor(_target)`) ; `_touch_again` / `_touch_again_later` / `_detach` gèrent les cibles `Node` (retrait de l'exception et du RID de `_ray_exclude`, `_carrier_vehicle(on)`).

### Méthode

Même principe que les passes précédentes : mod de test temporaire `attach_ev_test` (`main.gd`, `extends Node`, load_order 100) écrivant chaque ligne dans `user://logs/attach_ev_test.txt` (flush) et la sortant aussi sur stdout ; `[game] skip_main_menu=true` ajouté temporairement à `settings.cfg` (528 o, `86de0fe2…`) ; lancements avec le lien dur `tld_sandbox\TheLongDrive.exe`. Script complet dans les preuves (`attach_ev_test_main.gd`, `f3c8b7f0…`, 33 607 o).

1. Attente du monde (`tld_things` + ≥ 20 corps du groupe `thing`, poll 0,5 s, max 150 s), stabilisation 5 s, log de la scène (`TldWorld`).
2. Contrôleur `Attach` : trouvé par parcours de l'arbre (script `res://addons/tld_items/tld_attach.gd`) → `/root/TldWorld/Attach`, script exposant bien `_opening_of` (14 méthodes).
3. Véhicule et ouvrant : premier nœud du groupe `vehicle` ayant un tableau `openings` avec ≥ 1 ouvrant `mounted` dont `boxes()` n'est pas vide. Log de chaque ouvrant (index, `title`, `name`, `mounted`, `open_angle`, `axis`, `amount`, chemin, boxes). `idx` = premier ouvrant monté (`DoorFl` en headless, `Frdoor` en fenêtré), `center = op.global_transform * (boxes()[0][1] as Transform3D).origin` ; `idx2` = deuxième ouvrant monté (`DoorFr` / `Fldoor`).
4. **Test 1 — `_opening_of`** : 1.a collider `veh` + rayon vertical descendant sur `center` (`from = center + (0, 1.5, 0)`, `hit = {position: center}`) → doit renvoyer `op` ; 1.b idem avec `veh.ghost` ; 1.c négatif : `far = veh.global_position + (50, 50, 50)` → `null` ; 1.d négatif : collider = autre objet libre du groupe `thing` (`RevolverAmmo` dans les deux runs) → `null` ; 1.e 2e ouvrant monté : rayon sur le centre de sa boîte → doit renvoyer cet ouvrant. Appel `attach_node.call("_opening_of", …)` essayé en premier (fonctionne via l'instance, voie retenue) ; repli `attach_script.call("_opening_of", …)` prévu sinon. Un diagnostic `op.ray_hit(lfrom, ldir)` vs `hit_t` est loggé (la géométrie visible de l'ouvrant peut être à quelques cm du centre de la boîte de collision).
5. **Test 2 — attache réelle à l'ouvrant** : `A` = objet générique libre (groupe `thing`, enfant `Attachable` avec `sits=true`, non gelé, non attaché, hors `/parts/`, masse ≤ 5 kg, hors véhicule ; choix déterministe = le plus léger puis ordre alphabétique → `Kezdolevel`, 0,020 kg, `sits=true rigid=true flat=false`). `A_att.attach_to(op, center, UP)` sans argument `snap` (défaut CLOSEST). Après 0,7 s : 2.a `attached=true`, `target_path == op_path`, `freeze=true` ; 2.b exception de collision `veh` + RID de `A` dans `veh._ray_exclude` ; 2.c `rel0 = op.global_transform.affine_inverse() * A.global_transform` (log).
6. **Test 3 — ouverture** : `veh.set_opening(idx, 1.0, false, true)` ; après 1,6 s : 3.a `op.amount > 0,8` et rotation de l'ouvrant > 10° ; 3.b `rel1 = inv(op) * A` ≈ `rel0` (angle < 0,5° ET distance < 0,03 m) ; 3.c `A` a bougé de > 0,03 m, `attached` toujours vrai, cible inchangée, exception `veh` et RID dans `_ray_exclude` toujours là ; 3.d stabilité du véhicule : déplacement < 0,25 m, rotation < 3°.
7. **Test 4 — fermeture** : `veh.set_opening(idx, 0.0, false, true)` ; après 1,6 s : 4.a `op.amount < 0,2` ; 4.b `rel2 ≈ rel0` (mêmes seuils) ; 4.c `attached=true`, cible `op_path`.
8. **Test 5 — persistance** : `d = A_att.save_data()` (5.save : Dictionary avec `target == op_path`, `point`, `basis`, `local_basis`) ; `detach()` + instantané synchrone puis 0,6 s → 5.detach (`attached=false`, `freeze=false`, plus d'exception `veh`, RID absent de `_ray_exclude`) ; `load_data(d)` + 2,2 s → 5.load (`attached=true`, `target_path == d.target`, `rel3 ≈ rel0` : angle < 0,5°, position < 0,05 m, exception `veh` et RID dans `_ray_exclude`) ; `detach()` + 0,6 s → 5.cleanup (tout nettoyé).
9. **Test 6 — régression attache caisse** : `A_att.attach_to(veh, veh.global_position + (0, 1.9, 0), UP)` ; après 0,8 s : 6.attach (`attached=true`, `target_path == chemin du véhicule`, exception `veh`, RID dans `_ray_exclude`) et 6.stab (déplacement < 0,25 m, rotation < 3°) ; `detach()` + 0,6 s → 6.detach (nettoyé, état final de `A` : détaché).
10. **Métadonnées de test sur `A`** (ajout du script final, voir incident) : `A.set_meta(&"no_cargo", true)` et `A.set_meta(&"never_parked", true)` — drapeaux que le jeu lui-même lit dans `vehicle.gd::_find_cargo` et `vehicle_cargo.gd::_scan` pour les objets qui ne doivent jamais devenir du chargement. Ils n'influencent ni le mod ni l'ouvrant ; ils empêchent seulement le système de cargo du véhicule de s'approprier `A` pendant les 0,6 s qui suivent un détachement à l'intérieur de la voiture.

### Incident du run headless n°1 (interférence du cargo du jeu)

- Run n°1 (18:02:56, `Car01`, `DoorFl`, 137 corps, 89 candidats, `A = Kezdolevel`, RID `45178760986912`, sans les métadonnées) : `RESULT: FAIL (20/23 checks, 0 skipped)`. Checks en échec : 5.detach, 5.cleanup, 6.detach.
  - 5.detach : `attached=false freeze=true target='' | exceptions n=2 ["Car01(RigidBody3D)", "Car01(RigidBody3D)"] | _ray_exclude taille=1 contient_A.rid=false [RID(25005299597456)] | A.pos=(-3.277,11.491,-2.976)` (l'instantané synchrone n'existait pas encore dans le script n°1).
  - 5.cleanup : même état (`freeze=true`, exceptions n=2, RID absent de `_ray_exclude`).
  - 6.detach : `attached=false freeze=false target='' | _ray_exclude taille=1 sans A | exceptions n=2 ["Car01", "Car01"]` — l'exception en double laissée par le run empêche le nettoyage complet (`remove_collision_exception_with` ne retire qu'une occurrence).
- Diagnostic (code du jeu, non modifié) : l'objet détaché est à l'intérieur de la voiture ; `vehicle.gd::_find_cargo` (appelé par `VehicleCargo._scan` quand le véhicule dort) ajoute l'objet à `_in_cargo` et fait `b.add_collision_exception_with(self)` (vehicle.gd:2724) ; `VehicleCargo._park` (vehicle_cargo.gd:223) le gèle (`freeze=true`, `freeze_mode=KINEMATIC`, metas `parked_in`/`carry_frozen`) et ajoute une 2e exception avec le véhicule après `REST_TIME = 0.35 s`. C'est le comportement normal du jeu pour tout objet libre posé dans une voiture. Le mod, lui, avait bien tout nettoyé : `attached=false`, `target_path=""`, `_ray_exclude` sans le RID de `A`, `freeze` relâché — preuve : l'instantané synchrone du script final juste après `detach()` montre `exceptions n=0, _ray_exclude taille=1 sans A, attached=false, freeze=false`.
- Correction du script de test : poser `no_cargo` + `never_parked` sur `A` (drapeaux du jeu, cf. méthode §10) pour que le cargo du véhicule n'adopte pas l'objet de test pendant la mesure. Run n°1 conservé comme preuve (`attach_ev_test_headless_run1_incident_cargo.txt`, ancien script `attach_ev_test_main_run1.gd`, logs `*_run1*`).

### Résultat — tableau PASS/FAIL (script final)

| # | Vérification | Critère | Headless run n°2 18:06:19 (`Car01`, `DoorFl`) | Fenêtré 18:06:54 (`StartCar`, `Frdoor`) |
|---|--------------|---------|----------------------------------------------|------------------------------------------|
| 2.0 | Contrôleur `Attach` | script `tld_attach.gd`, `_opening_of` déclaré | PASS (`/root/TldWorld/Attach`, 14 méthodes) | PASS (idem) |
| 3.0 | Sélection | véhicule avec ouvrant monté + `A` générique libre | PASS (`Car01`, 9 ouvrants montés, `DoorFl` « Front left door », `idx2=1 DoorFr`, `Kezdolevel` 0,020 kg, 92 candidats, `ghost` présent) | PASS (`StartCar`, 6 ouvrants montés, `Frdoor` « Door », `idx2=1 Fldoor`, `Kezdolevel` 0,020 kg, 91 candidats, `ghost` présent) |
| **1.a** | `_opening_of` collider `veh` | renvoie `op` (même instance) | **PASS** — `DoorFl`, `id_match=true` ; diag `ray_hit=1.4182` vs `hit_t=1.5000`, \|diff\|=0,0818 m | **PASS** — `Frdoor`, `id_match=true` ; diag `ray_hit=1.3521` vs `hit_t=1.5000`, \|diff\|=0,1479 m |
| **1.b** | `_opening_of` collider `veh.ghost` | renvoie `op` | **PASS** — `DoorFl`, `id_match=true` (même diag 0,0818 m) | **PASS** — `Frdoor`, `id_match=true` (0,1479 m) |
| **1.c** | Négatif : rayon loin du véhicule | `null` | **PASS** — `null` (`far=(46.471,61.531,47.500)`) | **PASS** — `null` (`far=(31.924,61.467,58.963)`) |
| **1.d** | Négatif : collider autre objet | `null` | **PASS** — collider `RevolverAmmo` → `null` | **PASS** — collider `RevolverAmmo` → `null` |
| **1.e** | 2e ouvrant monté | renvoie `op2` | **PASS** — `DoorFr` (`idx2=1`), `id_match=true`, diag \|diff\|=0,0941 m | **PASS** — `Fldoor` (`idx2=1`), `id_match=true`, diag \|diff\|=0,1480 m |
| 2.a | Attache à l'ouvrant | `attached=true`, `target_path=Car…/Door…`, `freeze=true` | PASS — `target_path='Car01/DoorFl'`, `freeze=true` (`freeze_mode=1`), `_target==op` vrai, écart `A`/op 0,5109 m | PASS — `target_path='StartCar/Frdoor'`, `freeze=true` (`freeze_mode=1`), `_target==op` vrai, écart 0,5771 m |
| 2.b | Exceptions + `_ray_exclude` | exception `veh` ; RID de `A` dans `veh._ray_exclude` | PASS — exceptions n=1 `["Car01(RigidBody3D)"]` ; `_ray_exclude` taille 2 avec `RID(41081362186437)` | PASS — exceptions n=1 `["StartCar(RigidBody3D)"]` ; `_ray_exclude` taille 2 avec `RID(153313152598292)` |
| 2.c | Pose relative `rel0` | loggée | INFO — origin `(0.152,0.064,0.483)`, basis_y `(0.000,0.930,-0.368)`, basis_z `(0.000,0.368,0.930)` | INFO — origin `(0.018,-0.068,-0.573)`, basis_y `(-0.009,0.929,-0.369)`, basis_z `(-0.004,0.369,0.929)` |
| **3.a** | Ouverture | `amount > 0,8` ; rotation ouvrant > 10° | **PASS** — `amount=1.0000`, **angle ouvrant 63,0254°** (attendu 63,0254°) | **PASS** — `amount=1.0000`, **angle ouvrant 60,0172°** (attendu 60,0000°) |
| **3.b** | `A` suit l'ouvrant | angle(rel0, rel1) < 0,5° ; dist < 0,03 m | **PASS** — **0,00000°** et **0,00000 m** | **PASS** — **0,00000°** et **0,00000 m** |
| 3.c | Mouvement réel + protections | `A` bouge > 0,03 m ; `attached=true` ; cible, exception, RID toujours là | PASS — déplacement **0,5303 m** ; `attached=true` ; `Car01/DoorFl` ; exceptions n=1 `[Car01]` ; `_ray_exclude` taille 2 avec `A` | PASS — déplacement **0,5740 m** ; `attached=true` ; `StartCar/Frdoor` ; exceptions n=1 `[StartCar]` ; `_ray_exclude` taille 2 avec `A` |
| 3.d | Stabilité véhicule (1,6 s) | déplacement < 0,25 m ; rotation < 3° | PASS — 0,0014 m ; 0,0885° (v 0,0046 m/s, ω 0,0105 rad/s, sleeping=true) | PASS — 0,0019 m ; 0,0685° (v 0,0055 m/s, ω 0,0025 rad/s, sleeping=true) |
| 4.a | Fermeture | `amount < 0,2` | PASS — `amount=0.0000` (angle résiduel 0,1371°) | PASS — `amount=0.0000` (angle résiduel 0,0791°) |
| 4.b | `A` suit la fermeture | angle < 0,5° ; dist < 0,03 m | PASS — **0,00000°** et **0,00000 m** | PASS — **0,00000°** et **0,00000 m** |
| 4.c | État après fermeture | `attached=true`, cible `op_path` | PASS — `Car01/DoorFl` | PASS — `StartCar/Frdoor` |
| 5.save | `save_data()` | Dictionary, `target == op_path`, `point`, `basis`, `local_basis` | PASS — `target='Car01/DoorFl'`, `point=(0.152008,-0.075124,0.538599)`, `basis`/`local_basis` présents | PASS — `target='StartCar/Frdoor'`, `point=(0.019408,-0.207526,-0.517418)`, `basis`/`local_basis` présents |
| 5.detach | Détachement | `attached=false`, `freeze=false`, plus d'exception `veh`, RID absent de `_ray_exclude` | PASS — instantané synchrone : `attached=false freeze=false target='' exceptions n=0 _ray_exclude taille=1 sans A` ; à 0,6 s : identique | PASS — instantané synchrone propre ; à 0,6 s : `attached=false freeze=false target='' exceptions n=0 _ray_exclude taille=1 sans A` |
| 5.load | `load_data(d)` | `attached=true`, `target_path == d.target`, `rel3 ≈ rel0` (< 0,5° ; < 0,05 m), exception + RID | PASS — `attached=true`, `Car01/DoorFl`, `freeze=true` ; **0,00000° / 0,00000 m** ; exceptions n=1 `[Car01]` ; `_ray_exclude` taille 2 avec `A` | PASS — `attached=true`, `StartCar/Frdoor`, `freeze=true` ; **0,00000° / 0,00000 m** ; exceptions n=1 `[StartCar]` ; `_ray_exclude` taille 3 avec `A` |
| 5.cleanup | Détachement final | tout nettoyé | PASS — `attached=false freeze=false target='' exceptions n=0 _ray_exclude taille=1 sans A` | PASS — `attached=false freeze=false target='' exceptions n=0 _ray_exclude taille=2 sans A` |
| 6.attach | Régression attache caisse | `attached=true`, cible = véhicule, `freeze=true`, exception `veh`, RID dans `_ray_exclude` | PASS — `target_path='Car01'`, `freeze=true`, exceptions n=1 `[Car01]`, `_ray_exclude` taille 2 avec `A` ; `A` rel. véhicule `(-0.090,1.758,0.010)` | PASS — `target_path='StartCar'`, `freeze=true`, exceptions n=1 `[StartCar]`, `_ray_exclude` taille 3 avec `A` ; `A` rel. véhicule `(0.087,1.740,0.021)` |
| 6.stab | Stabilité véhicule (0,8 s) | déplacement < 0,25 m ; rotation < 3° | PASS — 0,0000 m ; 0,0000° | PASS — 0,0000 m ; 0,0000° |
| 6.detach | Détachement après caisse | nettoyé, `A` détaché | PASS — `attached=false freeze=false target='' exceptions n=0 _ray_exclude taille=1 sans A` | PASS — `attached=false freeze=false target='' exceptions n=0 _ray_exclude taille=2 sans A` |

- 23 checks (2.0, 3.0, 1.a–1.e, 2.a–2.b, 3.a–3.d, 4.a–4.c, 5.save, 5.detach, 5.load, 5.cleanup, 6.attach, 6.stab, 6.detach), 0 skipped, dans les deux runs finaux (2.c est un log INFO).

### Valeurs mesurées — extraits bruts

Headless run n°2 (`Car01`, `DoorFl`, `A = Kezdolevel`, `RID A = RID(41081362186437)`) :

```text
INFO 3.0 vehicules du groupe vehicle: n=2 ["Car01(RigidBody3D, openings=9, montees=9, sleeping=true)", "Bike01(RigidBody3D, openings=0, montees=0, sleeping=true)"]
INFO 3.0 ouvrant[0] title='Front left door' name='DoorFl' class=Node3D mounted=true open_angle=-1.100 axis=(0.0, 1.0, 0.0) amount=0.000 target=0.000 path='Car01/DoorFl' boxes=1 ["size=(0.253,0.961,0.853) pos=(0.062,0.201,0.421)"]
INFO 3.0 ouvrant[4] title='Hood' name='Hood' ... ; ouvrant[5] title='Engine lid' name='Trunk' ... ; ouvrant[8] title='Fuel cap' name='FuelCap' open_angle=1.603 ...
INFO 3.0 retenu: veh=Car01(RigidBody3D) pos=(-3.529,11.531,-2.500) sleeping=true openings=9 montees_avec_boxes=[0, 1, 2, 3, 4, 5, 6, 7, 8] | idx=0 op='DoorFl' path='Car01/DoorFl' title='Front left door' | boxes_op[0]=size=(0.253,0.961,0.853) pos_loc=(0.062,0.201,0.421) center=(-3.313,11.698,-3.164) | idx2=1 | ghost=Ghost(AnimatableBody3D) path='Car01/Ghost'
INFO 1.a _opening_of fonctionne via attach_node.call (instance) (voie 'instance' retenue pour la suite)
PASS 1.a ... -> DoorFl(Node3D) path='Car01/DoorFl' | ... id_match=true | diag op.ray_hit=1.4182 hit_t=1.5000 |diff|=0.0818 (tolerance 0.5)
PASS 1.b collider=veh.ghost Ghost(AnimatableBody3D) path='Car01/Ghost' ... -> DoorFl(Node3D) ... id_match=true | diag op.ray_hit=1.4182 hit_t=1.5000 |diff|=0.0818 (tolerance 0.5)
PASS 1.c negatif: collider=veh Car01 hit.pos=far=(46.471,61.531,47.500) from=(46.471,63.531,47.500) dir=(0.000,-1.000,0.000) -> null (attendu null)
PASS 1.d negatif: collider=autre objet 'RevolverAmmo' (RigidBody3D) hit.pos=center=(-3.313,11.698,-3.164) from=(-3.313,13.198,-3.164) -> null (attendu null)
PASS 1.e 2e ouvrant monte idx2=1 path='Car01/DoorFr' title='Front right door' centre2=(-3.313,11.698,-1.837) ... -> DoorFr(Node3D) path='Car01/DoorFr' | id_match=true | diag op.ray_hit=1.4059 hit_t=1.5000 |diff|=0.0941 (tolerance 0.5)
PASS 3.0 A=Kezdolevel mass=0.020 path='res://assets/items/buildings/kezdolevel/kezdolevel.tscn' pos=(-23.665,11.895,3.318) freeze=false rid=RID(41081362186437) att={name=Attachable sits=true rigid=true flat=false attached=false target=''} methodes_attach_to_detach=true metas_test=[no_cargo=true, never_parked=true]
PASS 2.a attache a l'ouvrant: attached=true target_path='Car01/DoorFl' attendu='Car01/DoorFl' freeze=true (freeze_mode=1) | _target=DoorFl(Node3D) path='Car01/DoorFl' (_target==op: true) | A.pos=(-3.372,11.559,-3.074) op.pos=(-2.887,11.507,-3.226) ecart=0.5109 m | hang_at=(0.0, -0.15, 0.0) point(op local)=(0.152008, -0.075124, 0.538599)
PASS 2.b exceptions de collision de A: n=1 contient_veh(rid)=true veh=Car01(RigidBody3D) liste=["Car01(RigidBody3D)"] | veh._ray_exclude: is_Array=true taille=2 contient_A.rid=true elements=[RID(24988119728272), RID(41081362186437)]
INFO 2.c pose relative a l'ouvrant rel0 = ... origin=(0.152,0.064,0.483) basis_x=(1.000,-0.000,-0.000) basis_y=(0.000,0.930,-0.368) basis_z=(0.000,0.368,0.930) | A.pos_attache=(-3.372,11.559,-3.074)
PASS 3.a ouverture: op.amount=1.0000 (>0.8: true) op.target=1.00 | angle_ouvrant=63.0254 deg (>10: true) attendu open_angle*amount=-63.0254 deg | op.pos=(-2.885,11.506,-3.226)
PASS 3.b A suit l'ouvrant: rel1 vs rel0 -> angle(rel0.basis, rel1.basis)=0.00000 deg (<0.5: true) distance(rel0.origin, rel1.origin)=0.00000 m (<0.03: true)
PASS 3.c A a suivi le mouvement: A.pos_attache=(-3.372,11.559,-3.074) A.pos_ouvert=(-3.242,11.562,-3.588) deplacement=0.5303 m (>0.03: true) | attached=true target='Car01/DoorFl' | exceptions n=1 contient_veh=true | _ray_exclude: taille=2 contient_A.rid=true [RID(24988119728272), RID(41081362186437)]
PASS 3.d stabilite vehicule pendant l'ouverture (1.6s): deplacement=0.0014 m (<0.25: true) rotation=0.0885 deg (<3.0: true) | vvel=0.0046 m/s omega=0.0105 rad/s sleeping=true
PASS 4.a fermeture: op.amount=0.0000 (<0.2: true) op.target=0.00 | angle_ouvrant_restant=0.1371 deg
PASS 4.b A suit la fermeture: rel2 vs rel0 -> angle=0.00000 deg (<0.5: true) distance=0.00000 m (<0.03: true)
PASS 4.c apres fermeture: attached=true target_path='Car01/DoorFl' attendu='Car01/DoorFl' | A.pos=(-3.369,11.561,-3.071)
PASS 5.save save_data: Dictionary=true target==op_path (true) point=true basis=true local_basis=true | target='Car01/DoorFl' point=(0.152008, -0.075124, 0.538599) basis={...} local_basis={...}
INFO 5 etat immediat apres A_att.detach() (synchrone, sans attente): attached=false freeze=false target='' | exceptions n=0 contient_veh=false liste=[] | _ray_exclude: taille=1 contient_A.rid=false [RID(24988119728272)]
PASS 5.detach 0.6s apres detach: attached=false freeze=false target='' | exceptions n=0 sans_veh=true liste=[] | _ray_exclude: taille=1 contient_A.rid=false | A.pos=(-3.369,11.554,-2.965) | metas A: parked_in=false carry_frozen=false riding_on=false sleeping=false
PASS 5.load apres load_data: attached=true target_path='Car01/DoorFl' freeze=true | rel3 vs rel0: angle=0.00000 deg (<0.5: true) distance=0.00000 m (<0.05: true) | exceptions n=1 contient_veh=true ["Car01(RigidBody3D)"] | _ray_exclude: taille=2 contient_A.rid=true [RID(24988119728272), RID(41081362186437)]
PASS 5.cleanup apres detach final: attached=false freeze=false target='' | exceptions n=0 sans_veh=true | _ray_exclude: taille=1 contient_A.rid=false
PASS 6.attach attache caisse: attached=true target_path='Car01' attendu='Car01' freeze=true | exceptions n=1 contient_veh=true ["Car01(RigidBody3D)"] | _ray_exclude: taille=2 contient_A.rid=true | A.pos=(-3.574,13.291,-2.589) rel_veh=(-0.090,1.758,0.010)
PASS 6.stab stabilite vehicule pendant l'attache caisse (0.8s): deplacement=0.0000 m (<0.25: true) rotation=0.0000 deg (<3.0: true) | vvel=0.0000 m/s omega=0.0000 rad/s sleeping=true
PASS 6.detach detach apres attache caisse: attached=false freeze=false target='' | _ray_exclude: taille=1 contient_A.rid=false [RID(24988119728272)] | exceptions n=0 sans_veh=true | etat final A: name=Attachable sits=true rigid=true flat=false attached=false target=''
RESULT: PASS (23/23 checks, 0 skipped)
DONE
```

Fenêtré (`StartCar`, `Frdoor`, `A = Kezdolevel`, `RID A = RID(153313152598292)`) :

```text
INFO 3.0 vehicules du groupe vehicle: n=2 ["StartCar(RigidBody3D, openings=6, montees=6, sleeping=true)", "Bike01(RigidBody3D, openings=0, montees=0, sleeping=true)"]
INFO 3.0 ouvrant[0] title='Door' name='Frdoor' class=Node3D mounted=true open_angle=1.047 axis=(0.0, 1.0, 0.0) amount=0.000 target=0.000 path='StartCar/Frdoor' boxes=1 ["size=(0.150,0.994,1.283) pos=(0.107,0.069,-0.635)"]
INFO 3.0 ouvrant[1] title='Door' name='Fldoor' ... ; ouvrant[2] title='Hood' name='Hood' open_angle=-1.571 ... ; ouvrant[3] title='Trunk' name='Trunk' open_angle=-1.571 ...
INFO 3.0 retenu: veh=StartCar(RigidBody3D) pos=(-18.076,11.467,8.963) sleeping=true openings=6 ... | idx=0 op='Frdoor' path='StartCar/Frdoor' title='Door' | boxes_op[0]=size=(0.150,0.994,1.283) pos_loc=(0.107,0.069,-0.635) center=(-18.426,11.732,8.131) | idx2=1 | ghost=Ghost(AnimatableBody3D) path='StartCar/Ghost'
PASS 1.a ... -> Frdoor(Node3D) path='StartCar/Frdoor' | id_match=true | diag op.ray_hit=1.3521 hit_t=1.5000 |diff|=0.1479 (tolerance 0.5)
PASS 1.b collider=veh.ghost Ghost(AnimatableBody3D) path='StartCar/Ghost' ... -> Frdoor ... id_match=true | diag 0.1479
PASS 1.c negatif: ... hit.pos=far=(31.924,61.467,58.963) ... -> null (attendu null)
PASS 1.d negatif: collider=autre objet 'RevolverAmmo' (RigidBody3D) ... -> null (attendu null)
PASS 1.e 2e ouvrant monte idx2=1 path='StartCar/Fldoor' ... -> Fldoor(Node3D) path='StartCar/Fldoor' | id_match=true | diag op.ray_hit=1.3520 hit_t=1.5000 |diff|=0.1480 (tolerance 0.5)
PASS 2.a attache a l'ouvrant: attached=true target_path='StartCar/Frdoor' attendu='StartCar/Frdoor' freeze=true (freeze_mode=1) | _target==op: true | A.pos=(-18.485,11.594,8.041) op.pos=(-19.059,11.648,8.024) ecart=0.5771 m | hang_at=(0.0, -0.15, 0.0) point(op local)=(0.019408, -0.207526, -0.517418)
PASS 2.b exceptions de collision de A: n=1 contient_veh(rid)=true veh=StartCar(RigidBody3D) liste=["StartCar(RigidBody3D)"] | veh._ray_exclude: is_Array=true taille=2 contient_A.rid=true elements=[RID(89335319756944), RID(153313152598292)]
INFO 2.c pose relative a l'ouvrant rel0: origin=(0.018,-0.068,-0.573) basis_x=(1.000,0.010,0.000) basis_y=(-0.009,0.929,-0.369) basis_z=(-0.004,0.369,0.929)
PASS 3.a ouverture: op.amount=1.0000 ... | angle_ouvrant=60.0172 deg (>10: true) attendu open_angle*amount=60.0000 deg | op.pos=(-19.061,11.649,8.024)
PASS 3.b A suit l'ouvrant: rel1 vs rel0 -> angle=0.00000 deg (<0.5: true) distance=0.00000 m (<0.03: true)
PASS 3.c A a suivi le mouvement: A.pos_attache=(-18.485,11.594,8.041) A.pos_ouvert=(-18.758,11.593,7.536) deplacement=0.5740 m (>0.03: true) | attached=true target='StartCar/Frdoor' | exceptions n=1 contient_veh=true | _ray_exclude: taille=2 contient_A.rid=true
PASS 3.d stabilite vehicule pendant l'ouverture (1.6s): deplacement=0.0019 m (<0.25: true) rotation=0.0685 deg (<3.0: true) | vvel=0.0055 m/s omega=0.0025 rad/s sleeping=true
PASS 4.a fermeture: op.amount=0.0000 (<0.2: true) | angle_ouvrant_restant=0.0791 deg
PASS 4.b A suit la fermeture: rel2 vs rel0 -> angle=0.00000 deg (<0.5: true) distance=0.00000 m (<0.03: true)
PASS 4.c apres fermeture: attached=true target_path='StartCar/Frdoor' attendu='StartCar/Frdoor' | A.pos=(-18.490,11.595,8.041)
PASS 5.save save_data: ... target='StartCar/Frdoor' point=(0.019408, -0.207526, -0.517418) basis={...} local_basis={...}
INFO 5 etat immediat apres A_att.detach(): attached=false freeze=false target='' | exceptions n=0 contient_veh=false | _ray_exclude: taille=1 contient_A.rid=false [RID(89335319756944)]
PASS 5.detach 0.6s apres detach: attached=false freeze=false target='' | exceptions n=0 sans_veh=true | _ray_exclude: taille=1 contient_A.rid=false | A.pos=(-18.375,10.937,8.060) | metas A: parked_in=false carry_frozen=false riding_on=false sleeping=false
PASS 5.load apres load_data: attached=true target_path='StartCar/Frdoor' freeze=true | rel3 vs rel0: angle=0.00000 deg distance=0.00000 m | exceptions n=1 contient_veh=true ["StartCar(RigidBody3D)"] | _ray_exclude: taille=3 contient_A.rid=true [RID(89335319756944), RID(153313152598292), RID(153497836192011)]
PASS 5.cleanup apres detach final: attached=false freeze=false target='' | exceptions n=0 sans_veh=true | _ray_exclude: taille=2 contient_A.rid=false [RID(89335319756944), RID(153497836192011)] | A.pos=(-18.478,11.089,7.975)
PASS 6.attach attache caisse: attached=true target_path='StartCar' attendu='StartCar' freeze=true | exceptions n=1 contient_veh=true ["StartCar(RigidBody3D)"] | _ray_exclude: taille=3 contient_A.rid=true | A.pos=(-18.105,13.209,8.893) rel_veh=(0.087,1.740,0.021)
PASS 6.stab stabilite vehicule pendant l'attache caisse (0.8s): deplacement=0.0000 m (<0.25: true) rotation=0.0000 deg (<3.0: true) | vvel=0.0000 m/s omega=0.0000 rad/s sleeping=true
PASS 6.detach detach apres attache caisse: attached=false freeze=false target='' | _ray_exclude: taille=2 contient_A.rid=false [RID(89335319756944), RID(153497836192011)] | exceptions n=0 sans_veh=true | etat final A: attached=false target=''
RESULT: PASS (23/23 checks, 0 skipped)
DONE
```

Run n°1 (incident, extrait) :

```text
FAIL 5.detach apres detach: attached=true freeze=false target='' | exceptions n=2 sans_veh=false liste=["Car01(RigidBody3D)", "Car01(RigidBody3D)"] | _ray_exclude: is_Array=true taille=1 contient_A.rid=false elements=[RID(25005299597456)] | A.pos=(-3.277,11.491,-2.976)
INFO 5 chargement: A_att.load_data(d) t=17.1s (A.pos avant=(-3.277,11.491,-2.976) freeze=true)
PASS 5.load apres load_data: attached=true target_path='Car01/DoorFl' ... rel3 vs rel0: angle=0.00000 deg distance=0.00000 m | exceptions n=1 ... | _ray_exclude: taille=2 contient_A.rid=true
FAIL 5.cleanup apres detach final: attached=true freeze=false target='' | exceptions n=2 sans_veh=false liste=["Car01(RigidBody3D)", "Car01(RigidBody3D)"] | _ray_exclude: taille=1 contient_A.rid=false | A.pos=(-3.277,11.490,-2.979)
PASS 6.attach ... exceptions n=2 contient_veh=true liste=["Car01(RigidBody3D)", "Car01(RigidBody3D)"] | _ray_exclude: taille=2 contient_A.rid=true
FAIL 6.detach detach apres attache caisse: attached=true freeze=true target='' | _ray_exclude: taille=1 contient_A.rid=false | exceptions n=2 sans_veh=false ... | etat final A: attached=false target=''
RESULT: FAIL (20/23 checks, 0 skipped)
```

(rappel : dans le script n°1, les libellés `attached=%s freeze=%s` affichaient la valeur des conditions `attached == false` / `freeze == false` ; dans le run n°1, `attached=true` signifie donc `A_att.attached == false` (détaché) et `freeze=false` signifie `A.freeze == true` (regelé par le cargo). Le script final affiche les valeurs réelles.)

### Lecture

- **Résolution de l'ouvrant (1.x)** : `_opening_of` retrouve bien l'ouvrant visé par le rayon, que le collider soit le véhicule (`Car01`/`StartCar`) ou son `Ghost`, et ce pour le 1er comme pour le 2e ouvrant monté (instance identique à celle de `veh.openings[i]`). Les deux négatifs (rayon à 50 m, collider = autre objet `RevolverAmmo`) renvoient `null`. L'écart mesuré entre le `ray_hit` de l'ouvrant (géométrie visible) et le centre de la boîte de collision est de 0,08–0,15 m, bien sous la tolérance de 0,5 m.
- **Attache à l'ouvrant (2.x)** : `attach_to(op, center, UP)` (défaut CLOSEST) écrit `target_path = "Car01/DoorFl"` / `"StartCar/Frdoor"` (le chemin de l'ouvrant, pas celui du véhicule), `_target` est l'ouvrant, `A` est gelé (`freeze_mode=1` KINEMATIC), reçoit l'exception de collision avec le véhicule porteur et son RID est ajouté à `veh._ray_exclude` — comme pour une pièce de véhicule en v1.2.0.
- **Ouverture / fermeture (3.x, 4.x)** : l'ouvrant s'ouvre de 63,03° (porte avant gauche de `Car01`, `open_angle=-1.10 rad`) / 60,02° (`Frdoor` de `StartCar`, `open_angle=1.047 rad`), `A` se déplace réellement de 0,53 m / 0,57 m, et sa pose relative à l'ouvrant (`inv(op.global_transform) * A.global_transform`) est **inchangée au chiffre près** : 0,00000° et 0,00000 m en ouverture comme en fermeture, dans les deux runs. `A` (rigide, `rigid=true`) suit donc l'ouvrant de façon rigide. Le véhicule ne bouge pas pendant l'opération (≤ 0,002 m, ≤ 0,09°).
- **Persistance (5.x)** : `save_data()` renvoie `{target = "Car01/DoorFl" | "StartCar/Frdoor", point, basis, local_basis}` ; après `detach()` l'état est propre dès l'appel synchrone (attached=false, freeze=false, 0 exception, RID retiré de `_ray_exclude`) et 0,6 s plus tard ; `load_data(d)` ré-attache l'objet à l'ouvrant avec la **même pose relative** (0,00000° / 0,00000 m), rétablit l'exception véhicule et le RID dans `_ray_exclude` ; le détachement final nettoie tout.
- **Régression caisse (6.x)** : inchangée par rapport à la v1.2.0 — `attach_to(veh, …)` vise le véhicule (`Car01`/`StartCar`), exception + RID dans `_ray_exclude`, stabilité parfaite, détachement propre.

### Headless vs fenêtré (script final)

| | Headless run n°2 (18:06:19–18:06:48) | Fenêtré (18:06:54–18:07:25) |
|--|--|--|
| `DisplayServer` | `headless` | `Windows` |
| Monde prêt | 0,5 s (t = 7,5 s) | 0,5 s (t = 8,9 s) |
| Arrêt après `DONE` | 23,2 s après lancement (process tué par `Stop-Process`) | 25,3 s (process tué par `Stop-Process` après `CloseMainWindow` sans effet) |
| Corps dans `thing` | 139 | 135 |
| Candidats `A` | 92 | 91 |
| Véhicule / ouvrant | `Car01` / `DoorFl` (9 ouvrants : 4 portes, capot, capot moteur, 2 pare-soleil, bouchon) | `StartCar` / `Frdoor` (6 ouvrants : 2 portes, capot, coffre, 2 pare-soleil) |
| `A` | `Kezdolevel` (0,020 kg), RID `41081362186437` | `Kezdolevel` (0,020 kg), RID `153313152598292` |
| `_ray_exclude` avant attache | 1 entrée (RID du véhicule) | 2 entrées (RID du véhicule + 1 RID propre à `StartCar`) |
| Angle ouvrant mesuré | 63,0254° (attendu 63,0254°) | 60,0172° (attendu 60,0000°) |
| Écart rel0/rel1/rel2/rel3 | 0,00000° / 0,00000 m (3, 4, 5) | 0,00000° / 0,00000 m (3, 4, 5) |
| 3.d déplacement / rotation véhicule | 0,0014 m / 0,0885° | 0,0019 m / 0,0685° |
| 6.stab déplacement / rotation véhicule | 0,0000 m / 0,0000° | 0,0000 m / 0,0000° |
| Résultat | **PASS 23/23** | **PASS 23/23** |

Comme pour les passes précédentes, le contenu du monde varie d'un lancement à l'autre (`Car01`/`StartCar`, 9 ou 6 ouvrants, 135–139 corps) ; les checks n'en dépendent pas.

### Logs et absence d'erreurs

- `mod_loader.log` (headless 18:06:19–18:06:21 ; fenêtré 18:06:55–18:06:56, seuls les horodatages changent) :

```text
[18:06:19] [INFO] Analyse de 2 dossier(s) de mods dans C:/Users/Chris/AppData/Roaming/TLD/mods
[18:06:19] [INFO] Mod 'attach_ev_test' trouvé : 'Attach Everything Test' v1.3.0 (load_order=100, dépendances : aucune, entrée : main.gd)
[18:06:19] [INFO] Mod 'attach_everything' trouvé : 'Attach Everything' v1.3.0 (load_order=20, dépendances : aucune, entrée : aucune)
[18:06:19] [INFO] Ordre de chargement résolu : attach_everything, attach_ev_test
[18:06:19] [INFO] Mod 'attach_everything' : PCK découverts automatiquement : mod.pck
[18:06:19] [INFO] Mod 'attach_everything' : PCK monté 'mod.pck' (C:/Users/Chris/AppData/Roaming/TLD/mods/attach_everything/mod.pck)
[18:06:19] [INFO] Mod 'attach_everything' (Attach Everything v1.3.0) chargé [1/2]
[18:06:19] [INFO] Mod 'attach_ev_test' : entrée 'main.gd' chargée (nœud 'Mod_attach_ev_test')
[18:06:19] [INFO] Mod 'attach_ev_test' (Attach Everything Test v1.3.0) chargé [2/2]
[18:06:21] [INFO] 2 mod(s) chargé(s) sur 2 dossier(s)
```

- `godot.log` / stdout / stderr du run **headless n°2** : **aucune** ligne `SCRIPT ERROR`, `Parse Error`, `ERROR` ni `Failed to instantiate` ; uniquement les 3 `WARNING` d'UID `car04_*` habituels.
- Run **fenêtré** et run **headless n°1** : une seule ligne `ERROR`, identique dans les deux, au démarrage du monde (avant tout test) :
  `ERROR: Error calling deferred method: 'Node(tld_fluids.gd)::_fill_random': Cannot convert argument 1 from Object to Object.`
  Elle vient du script de base du jeu `res://addons/tld_items/tld_fluids.gd` (non surchargé par le mod) : `_loot_added()` programme `_fill_random.call_deferred(n, BEER | t)` sur un nœud de loot aléatoire (bouteille/bidon) qui est libéré avant l'exécution différée pendant la génération du monde (course interne au jeu, aléatoire selon le loot tiré). Elle est **intermittente** : absente du run headless n°2 et d'un lancement de contrôle headless sans mod de test (18:07:43, seul `attach_everything` v1.3.0 chargé, `baseline_sans_test_mod_godot.log` : 0 erreur, 3 UID warnings). Aucune erreur `tld_attach` / `tld_attachable` / `tld_start_items` ni aucune erreur de script liée au mod de test dans aucun run.

### Événements externes pendant la passe (hors test)

- **18:02** — `attach_everything.zip` (65 804 o, `14b27662…`) est supprimé de `%APPDATA%\TLD\mods` par l'utilisateur (corbeille : origine `C:\Users\Chris\AppData\Roaming\TLD\mods`, supprimé le 28/12/2026 à 18:02, `$RMH56T0.zip`, SHA-256 vérifié identique). Il était présent au backup de 18:01:01 ; il manque déjà dans `mod_loader.log` du run n°1 (18:02:56). Aucune commande du test ne l'a touché ; il n'a pas été restauré (suppression volontaire de l'utilisateur ; le dossier `mods\attach_everything`, lui, est intact).
- **18:08:08–18:11:39** — l'application `TLD-Vibe-Loader-Manager.exe` (déjà lancée depuis 17:41:28) démarre le **vrai jeu** (`C:\Program Files (x86)\Steam\…\TheLongDrive.exe`) pendant le test de contrôle headless sans mod de test. Ce jeu lance avec le `settings.cfg` encore porteur de `skip_main_menu=true` mais avec `mods\attach_ev_test` déjà retiré (seul `attach_everything` v1.3.0 chargé). Il est resté ouvert jusqu'à 18:11:39 puis s'est fermé (aucun fichier `saves\` modifié, aucun autosave créé ; `settings.cfg` réécrit par le jeu, 566 o, `90e2991b…`). Le processus n'a pas été tué ; la restauration a attendu sa fermeture. Conséquence : le run de contrôle « sans mod de test » a dû être interrompu après ~25 s (sa sortie `godot.log` = `baseline_sans_test_mod_godot.log`, 1 995 o, 0 erreur).

### Nettoyage et restauration

- Sauvegarde fraîche `E:\godot\work\attach_ev\backup_v13\` (18:01:01) : `saves\` (16 fichiers), `settings.cfg` (`ca73f15f…`, 500 o), `override.cfg` (`84b7b48d…`, 65 o), `logs\` (4 fichiers), `manifest_saves.sha256`, `manifest_mods.sha256`, `manifest_logs.sha256`, `state_before.txt`. Aucun processus `TheLongDrive` au départ.
- `settings.cfg` : `[game] skip_main_menu=true` ajouté pour les runs (528 o, `86de0fe2…`), réécrit par les lancements (dont la session « vrai jeu » du manager) ; restauré depuis `backup_v13` → SHA-256 `ca73f15f15a56dcb1485191d780a4e42ea3f6744efeee4147e74714ed5947a3c`, 500 o, pas de section `[game]`, `world_seed=436125`, `last_start_cars=["bus02_full", "car03_full", "car05_full", "car09full", "car06_full"]`.
- `saves\` : contenu remplacé par `backup_v13\saves` → **16 fichiers, 16/16 SHA-256 identiques** au manifeste.
- `override.cfg` : inchangé (`84b7b48d692f205da8f01cf39a9d0898cf10e3f1a41dbe630b009ccac982ee2a`, 65 o).
- `mods\attach_ev_test` supprimé (déplacé hors de `mods` avant le contrôle baseline, copie conservée dans `test_out_v13\_hold_attach_ev_test`) ; `mods\` ne contient plus que `attach_everything`, **6 fichiers, 6/6 SHA-256 inchangés** (`mod.json` `f74a5116…`, `mod.pck` `f48d7a46…`, `README.md` `ee81841a…`, `tld_attach.gd` `d6373ed3…`, `tld_attachable.gd` `14eae9fa…`, `tld_start_items.gd` `daebed73…`). L'archive `attach_everything.zip` présente au backup n'est plus là (suppression utilisateur à 18:02, cf. ci-dessus), non restaurée.
- `logs\` restauré à l'identique du backup (les 4 fichiers d'avant le test : `godot.log` `95fd96c3…`, `godot2026-12-28T17.44.23.log` `816314c7…`, `godot2026-12-28T17.45.00.log` `745a8e1e…`, `mod_loader.log` `b03ea016…`) : tous les journaux du test (`attach_ev_test.txt`, `godot.log`, `mod_loader.log`, archives `godot2026-12-28T18.0*.log`) ont disparu avec la restauration. `jerk_log.txt`, `loading_log.txt`, `perf_log.txt`, `shaders_baked.txt` à la racine de `%APPDATA%\TLD` sont réécrits par le jeu à chaque lancement, comme d'habitude.
- Aucun processus `TheLongDrive` restant à 18:12:22. Rapport de vérification : `test_out_v13\verification_nettoyage.txt` (= `evidence/attach_ev/v13/verification_nettoyage.txt`).
- Non modifiés : `mods\attach_everything`, dossier de jeu (`tld_sandbox` = lien dur seulement), `E:\godot\work\extract`, `E:\godot\work\game-src`. Un troisième lancement headless de contrôle (sans mod de test, 18:07:43–18:08:13) a été tué par `Stop-Process` à ~30 s.

### Limites

- Le test appelle directement `attach_to` (sans argument `snap`, défaut CLOSEST), `detach`, `save_data` / `load_data` et `vehicle.set_opening(i, 1.0 | 0.0, false, true)` (la même méthode que le gameplay utilise pour ouvrir/fermer une porte) ; il ne simule pas l'appui sur **G** ni sur **RShift+R**, ni l'animation `follow=true` (traction continue à la souris) — seule la cinématique `tick()` vers `target` avec `swing_speed` est exercée.
- Un seul ouvrant par run est réellement utilisé pour l'attache (la 1re porte montée trouvée : `DoorFl` / `Frdoor`) ; le 2e ouvrant (`DoorFr` / `Fldoor`) ne sert qu'au check 1.e. Les capots, coffres, hayon, bouchon et pare-soleil sont présents dans `veh.openings` (9 / 6 ouvrants montés, loggés) et `_opening_of` ne fait aucune distinction entre eux (même code, même `ray_hit`), mais un capot (axe X, `Hood`) ou un coffre (`Trunk`, `Engine lid`) n'a pas été testé séparément en ouverture/fermeture. L'objet testé est `A = Kezdolevel` (0,020 kg, `rigid=true`).
- `_opening_of` est testé avec un rayon vertical synthétique sur le centre de la boîte de collision (tolérance 0,5 m, écart mesuré 0,08–0,15 m) et avec les vrais `collider` `veh` / `veh.ghost` ; pas de test avec `veh.cargo` comme collider.
- Les métadonnées `no_cargo` / `never_parked` posées sur `A` suppriment l'adoption de l'objet par le cargo du véhicule après détachement à l'intérieur de la voiture (comportement normal du jeu, cf. incident) ; en jeu réel, un objet détaché dans l'habitacle est parké par le véhicule, sans lien avec le mod.
- Comme en v1.2.0, la stabilité du véhicule est mesurée sur des fenêtres de 0,8–1,6 s ; un effet différé au-delà n'est pas couvert.

### Preuves

`docs/evidence/attach_ev/v13/` : `attach_ev_test_headless.txt` (run n°2 final), `attach_ev_test_windowed.txt`, `attach_ev_test_headless_run1_incident_cargo.txt` (+ `godot_log_headless_run1.log`, `stdout_headless_run1.txt`, `stderr_headless_run1.txt`, `mod_loader_log_headless_run1.log`, `attach_ev_test_main_run1.gd`), `godot_log_headless.log`, `godot_log_windowed.log`, `mod_loader_log_headless.log`, `mod_loader_log_windowed.log`, `stdout_headless.txt`, `stderr_headless.txt`, `stdout_windowed.txt`, `stderr_windowed.txt`, `baseline_sans_test_mod_godot.log`, `baseline_sans_test_mod_stdout.txt`, `baseline_sans_test_mod_stderr.txt`, `verification_nettoyage.txt`, `etat_avant.txt`, `synthese_v13.txt`, `attach_ev_test_main.gd`, `attach_ev_test_mod.json`, `run_one_v13.ps1`, `v13_backup.ps1`, `v13_restore.ps1`, `add_skip_main_menu.ps1`. Bruts complets des runs : `E:\godot\work\attach_ev\test_out_v13\` ; sauvegarde : `E:\godot\work\attach_ev\backup_v13\`.

---

## Passe 5 — v1.3.1 + v1.3.2 + v1.3.3 : reset du mode d'accroche, suivi fluide des ouvrants, ceinture collisions

### Objectif des 3 correctifs

- **v1.3.1** (`tld_attach.gd`, `_reset_snap`) : pour les objets génériques `flat = false`, le mode choisi avec RShift+R (Closest point / Origin / Flat) ne vaut que pour l'attache en cours ; après l'appui sur G, `_snap[false]` revient à `SNAP_CLOSEST` (1). Les `flat = true` (raklap) ne sont pas touchés.
- **v1.3.2** (`tld_attachable.gd`, `_render_target_xf`, `_anchor_track`) : un objet attaché à un ouvrant (`VehicleOpening`, non interpolé par le moteur) suit la voiture de façon fluide à l'écran ; la transform d'affichage est recomposée à partir de la transform interpolée du véhicule porteur × transform locale de l'ouvrant interpolée entre les deux derniers ticks physiques.
- **v1.3.3** (`tld_attachable.gd`, `_keep_off_tick`, `_ignore_vehicle`, métas `no_cargo`/`never_parked`) : tant qu'un objet est attaché à un véhicule, l'exception de collision avec le véhicule, son RID dans `_ray_exclude` et son gel sont réaffirmés à chaque tick physique ; les métas `no_cargo`/`never_parked` sont posées à l'attache et retirées au détachement si elles n'existaient pas avant.

### Construction, empaquetage, installation

- `pack_mod.ps1` : `Compiled: 3 script(s)`, `Files: 6`, `mod.pck` 48 916 o, SHA-256 `bffb214fa46ea625a33ea50fe0b34a3f5fc4d0fc82fbd3536619cc335353e3a4`.
- `gdre_tools --headless --list-files=mod.pck` : 6 entrées (`tld_attach.gd.remap/.gdc`, `tld_attachable.gd.remap/.gdc`, `tld_start_items.gd.remap/.gdc`).
- Roundtrip (`work/attach_ev/v133/rt/`) : extraction `Verified 6 files, no errors detected!`, décompilation des 3 `.gdc` OK, code hors commentaires/vides : `tld_attach.gd` 238/238, `tld_attachable.gd` 606/606, `tld_start_items.gd` 481/481, **0 diff** chacun.
- Sources : `tld_start_items.gd` 21 380 o `daebed73…` (inchangé), `tld_attach.gd` 9 487 o `6d8b16f8…` (inchangé), `tld_attachable.gd` 24 404 o `8bbf3f1c…` (v1.3.3, 790 lignes : 606 code + 18 commentaires) ; `mod.json` 1 659 o `5477b3da…` (version 1.3.3) ; `README.md` 14 293 o `54601791…`.
- Installation dans `%APPDATA%\TLD\mods\attach_everything\` (aucun processus TheLongDrive à 19:01:45) : 6 fichiers copiés, SHA-256 installés = dépôt pour les 6 (mod.json `5477b3da…`, mod.pck `bffb214f…`, README `54601791…`, tld_attach `6d8b16f8…`, tld_attachable `8bbf3f1c…`, tld_start_items `daebed73…`) ; `override.cfg` 65 o `84b7b48d…` (inchangé) ; `mod_loader\mod_loader.gd` 23 691 o (`cda8a581…`) intact. L'installation remplace la v1.3.0 (mod.json `f74a5116…`, mod.pck `f48d7a46…`, tld_attach `d6373ed3…`, tld_attachable `14eae9fa…`, README `ee81841a…`, `state_before.txt`).
- Sauvegarde préalable : `work/attach_ev/backup_v133\` (18 fichiers `saves`, 5 fichiers `logs`, `settings.cfg` 514 o `874fd330…`, `override.cfg`, manifestes, `state_before.txt`).

### Vérification runtime : NON EXÉCUTÉE (processus utilisateur)

- Avant de déposer le mod de test temporaire `mods\attach_ev_test133\` et de modifier `settings.cfg` (`[game] skip_main_menu=true`), le contrôle `Get-Process TheLongDrive` a détecté le vrai jeu de l'utilisateur : PID 30368, `C:\Program Files (x86)\Steam\steamapps\common\The Long Drive\TheLongDrive.exe`, lancé à 19:06:23 (pas par cette passe). Attente de 90 s (poll 5 s) : toujours présent à 19:11. Conformément à la consigne, **le test runtime a été sauté** : aucun fichier de test écrit dans `%APPDATA%\TLD`, `settings.cfg` inchangé (`874fd330…`), `override.cfg` `84b7b48d…`, `mods\` ne contient que `attach_everything`, `mod_loader.gd` intact. Aucun processus tué.
- Script de test prêt (compile en bytecode 4.8.0 sans erreur) : `work/attach_ev/v133/attach_ev_test133/main.gd` + `mod.json` (`Attach Test 133`, load_order 100). Il couvre : 1. monde (`tld_things`, ≥ 20 corps `thing`, stabilisation 5 s) ; 2. `_snap` == {true: 0, false: 1} + `has_method("_reset_snap")` ; 3. `_reset_snap` sur `Ag` (`flat == false`) et sur `Ak` (`flat == true`, `sits == true`) ; 4. attache sur un ouvrant (`open_angle != 0`) : attached, `target_path == path(op)`, `freeze`, exception avec `veh`, RID dans `veh._ray_exclude`, métas `no_cargo`/`never_parked`, angle de pose < 0,5° ; 5. robustesse `_keep_off_tick` : simulation hostile (`veh.remove_collision_exception_with(A)`, `_ray_exclude.erase(rid)`, `A.freeze = false`, `A.linear_velocity = (1,1,1)`), 6 frames plus tard exceptions / `_ray_exclude` / gel rétablis, puis `_wheel_q` non nul avec le RID de A dans `exclude` ; 6. fluidité : poussée de la voiture ~1,5 s (`linear_velocity += dir * 4 * dt`), 45 frames d'affichage échantillonnées dans `_process` (priorité 1000, après `Attachable` priorité 50) avec `max_err_new < 0,01 m`, `stutter_act == 0`, `stutter_old` en information, min/max de `Engine.get_physics_interpolation_fraction()`, fps idle moyen ; détachement et vérification des métas/exceptions/`_ray_exclude` ; RESULT + DONE.
- Écart prévu par la consigne : si `stutter_old == 0` et `frac` constant / fps ≈ 60 en headless, relancer le même test en fenêtré.

### Événement externe (session réelle de l'utilisateur)

- Le vrai jeu a été lancé par l'utilisateur à 19:06:23 (PID 30368) après l'installation. Lecture seule des logs : `mod_loader.log` 19:06:24 → `Mod 'attach_everything' trouvé : 'Attach Everything' v1.3.3`, `PCK monté 'mod.pck'`, `Mod 'attach_everything' (Attach Everything v1.3.3) chargé [1/1]`. `godot.log` (31 lignes) : 3 UID warnings de baseline (×2, car04) et 1 `ERROR: Lambda capture at index 0 was freed. Passed "null" instead.` (aucune erreur de parsing ni de script sur les fichiers du mod). Aucun processus tué. Au contrôle de 19:12, la session avait écrit un nouveau couple de sauvegarde `2026-12-28-1911.save/.jpg` (20 fichiers dans `saves\` au lieu des 18 de la sauvegarde, les 18 fichiers d'origine intacts) — fait par le jeu de l'utilisateur, pas par cette passe ; aucune restauration de `saves\` n'a donc été faite.

### Preuves

`docs\evidence\attach_ev\v133\` : `rt_out.txt`, `install_out.txt`, `state_before.txt`, `manifest_saves.sha256`, `manifest_logs.sha256`, `manifest_mods_before.sha256`, `settings.cfg.bak`, `override.cfg.bak`, `attach_ev_test133_main.gd`, `attach_ev_test133_mod.json`, `mod_loader_log_session_utilisateur_1906.log`, `godot_log_session_utilisateur_1906.log`, `verification_nettoyage.txt`, `synthese_v133.txt`. Bruts : `E:\godot\work\attach_ev\v133\`, `backup_v133\` (restauration inutile : `settings.cfg` et `override.cfg` intacts, aucun fichier de test déposé).

---

## Passe 7 — v1.3.4 : mains vides, G détache l'objet attaché le plus proche du centre de l'écran

*(La passe 6 — v1.4.0, rejetée par l'utilisateur — a été retirée de ce rapport ; voir docs/attach-everything.md § v1.4.0 et docs/evidence/attach_ev/v140/.)*

### Objectif

- **v1.3.4** (`tld_attach.gd` ; `tld_attachable.gd` et `tld_start_items.gd` inchangés vs v1.3.3) : en jeu, mains vides (aucun objet tenu par `_held_attachable()` et `Interactor.held == null`), l'appui sur **G** (`tld_grab`) détache l'objet attaché (`attached == true`, groupe `tld_attachable`) dont la boîte englobante monde est la plus proche du rayon de visée de la caméra, sans avoir à viser exactement son centre. Constantes : `DETACH_REACH = 2.8` m, `DETACH_ANGLE = 0.26` rad (~14,9°). Boîte = union des `MeshInstance3D` visibles et des `CollisionShape3D` enfants non désactivés ; distance boîte-rayon par projections alternées (`_box_closest`, 10 itérations, seuil 0,0005 m) ; sélection dans l'ordre du groupe avec mise à jour incrémentale (`angle < best - 0.01` rad, ou à ±0,01 rad `along` plus petit). Minimal : pas de HUD, pas d'aim assist, pas de nœud `Usable`, aucun marqueur v1.4.0 (`AEDetach`, groupe `ae_attached`).
- Le détachement lui-même réutilise `Attachable.detach()` de la v1.3.3 (`attached = false`, `freeze = false`, restauration couche/masque, retrait des métas `no_cargo` / `never_parked` et de l'exception de collision + RID dans `veh._ray_exclude`).

### Méthode

- Mod de test temporaire `attach_ev_test134` (`Attach Test 134` v1.3.4, load_order 100, entrée `main.gd` 59 369 o `A778465F…`, `mod.json` 142 o `E607979D…`), déposé dans `%APPDATA%\TLD\mods\attach_ev_test134\` avec `[game] skip_main_menu=true` ajouté à `settings.cfg` (555 o `B8C3FB2D…` → 583 o `4FE88332…`, préfixe identique, 28 octets ajoutés `[game]<LF><LF>skip_main_menu=true<LF>`).
- Run headless unique (`TheLongDrive.exe --headless` du bac à sable, lien dur), PID 20832, 19:52:58 → `DONE` en 21,3 s, process arrêté par `Stop-Process` (PID propre) ; aucun processus `TheLongDrive` étranger pendant le run (`FOREIGN_PROCESSES_DURING_RUN=0`).
- Le test couvre : monde prêt et 5 s de stabilisation (T0.a), véhicule + ouvrant monté + face extérieure validée par raycast physique (T0.b), présence de `_detach_from_ray` / `_detach_nearest` et constantes lues par `get_script_constant_map()` (T0.c), marqueurs v1.3.3 `_reset_snap` / `_opening_of` / `_snap` (T0.d), choix des objets `A` et `B` (T0.e) ; attache de `A` sur l'ouvrant et absence de marqueurs v1.4.0 (T1.a–d) ; sélecteur pur `_detach_from_ray` : rayon œil → centre A (T2.a), limite d'angle (T2.b), limite de portée (T2.c), sens opposé (T2.d), œil proche à 0,50 m (T2.e) ; deux objets attachés A et B, rayons biaisés et rayon milieu (T3.a–d) ; **caméra réelle** `_detach_nearest()` (T4.a) ; détachement par la voie G `_detach_from_ray` → `detach()` : état, métas, exceptions, `_ray_exclude`, chute, collision (T5.0, T5.a–d) ; re-attache et détachement de B puis A (T6.a–d) ; porte `_unhandled_input` (T7.a, SKIP) ; 3e cycle, `_reset_snap`, détachement G final (T8.a–c). Référence de sélection recalculée par le test avec la même règle et les mêmes constantes ; tout résultat « fragile » (marge < 0,002 rad ou 0,01 m) est SKIP et jamais PASS/FAIL.

### Résultats (run 1, `RESULT: PASS (31/31 checks, 1 skipped)`)

| ID | Résultat | Valeurs clés brutes |
|---|---|---|
| T0.a | PASS | `tld_things=/root/TldWorld/Items` `bodies=136` `scene=TldWorld` stabilisation 5 s à `t=12.5s` |
| T0.b | PASS | `Car01` (`RigidBody3D`), ouvrant `'DoorFl'` titre `'Front left door'`, `open_angle=-1.100` ; `normal=(0.0001,-0.0000,-1.0000)` `face_pt=(-3.3128,11.7264,-3.2903)` ; boîte `(0.2535,0.9609,0.8531)` `h1=0.4805 h2=0.4266` ; rayon de vérification → `Car01` `dist=1.300` ; cohérence repère local `0.000000` |
| T0.c | PASS | `Attach` (`res://addons/tld_items/tld_attach.gd`) ; `_detach_from_ray=true _detach_nearest=true` ; `DETACH_REACH=2.8` `DETACH_ANGLE=0.26` (lus via `get_script_constant_map`, 6 clés) |
| T0.d | PASS | `_reset_snap=true _opening_of=true _snap={true: 0, false: 1}` |
| T0.e | PASS | 92 candidats ; `A=Kezdolevel` 0,020 kg `'…/kezdolevel/kezdolevel.tscn'` `box0 size=(0.1176,0.3021,0.2000)` `layer=10 mask=23` ; `B=Cigi` 0,050 kg `'…/cigi/cigi.tscn'` `box0 size=(0.0648,0.0213,0.0862)` |
| T1.a–d | PASS | `attached=true` `target_path='Car01/DoorFl'` `A.pos=(-3.3717,11.5882,-3.2003)` `freeze=true layer=10 mask=0` ; `AEDetach=null` `enfants AEDetach*=0` `ae_attached=false` ; `no_cargo=true never_parked=true` (avant : `false/false`) ; boîte A `size=(0.1176,0.3021,0.2000)` |
| T2.a | PASS | œil `face_pt+normal*1.30=(-3.3127,11.7264,-4.5903)` → `Attachable` de `Kezdolevel` ; `angle=0.0000rad(0.00deg) along=1.398 perp=0.000` `unambig=true` ; 7 attachés, 1 seul dans le cône |
| T2.b | PASS | rayon tourné de `+0.3900 rad (+22.35 deg)` : `angle(A)=0.2810 rad (16.10 deg) > 0.26` → `_detach_from_ray=null` |
| T2.c | PASS | œil `face_pt+normal*4.00=(-3.3125,11.7264,-7.2903)` : `along(A)=4.0928 m > 2.80` → `null` |
| T2.d | PASS | direction opposée `-dA` → `null` (0 attaché dans le cône) |
| T2.e | PASS | œil `centre A+normal*0.5=(-3.3716,11.5882,-3.7003)` dir `-normal` → `Attachable` de `Kezdolevel`, `angle=0.0000rad(0.00deg) along=0.500 perp=0.000` |
| T3.a | PASS | `B=Cigi` attaché (`essai retenu t1+`, `dt=0.430`) `B.attached=true`, `dist(centreA,centreB)=0.5604 m` (0,45–1,4 attendu) |
| T3.b | PASS | rayon biaisé B 0,75 / A 0,25 → `Attachable` de `Cigi` ; attendu `angle=0.0836rad(4.79deg) along=1.438 perp=0.120` (A : `0.1940rad`, `along=1.267`) |
| T3.c | PASS | rayon biaisé A 0,75 / B 0,25 → `Attachable` de `Kezdolevel` ; attendu `angle=0.0000rad(0.00deg) along=1.391 perp=0.000` |
| T3.d | PASS | rayon milieu `(-0.0370,0.1021,0.9941)` → `Kezdolevel` (attendu, plus petit angle) ; `angle=0.0923rad(5.29deg) along=1.285 perp=0.119` vs B `0.1852rad along=1.418` `unambig=true` |
| T4.a | PASS (non SKIP) | caméra réelle `Player/CameraRig/@Camera3D@521` `pos=(-3.3127,11.7264,-4.5903)` `dir=(-0.0421,-0.0988,0.9942)` `residu cam vs centre A=0.0198 deg` `dist(cam, centreA)=1.3981 m` `dist(cam, face_pt)=1.3000 m` → `_detach_nearest()=Attachable` de `Kezdolevel` (attendu A ; B `0.4044rad`, rejeté angle) |
| T5.0 | PASS | `_detach_from_ray(eye=(-3.3127,11.7264,-4.5903), dir=dA)` → `Attachable` de `Kezdolevel` (`angle=0.0000` `along=1.398`) |
| T5.a | PASS | après `detach()` + 0,9 s : `attached=false freeze=false target_path=''` ; `pos avant=(-3.3717,11.5882,-3.2003)` `après=(-3.2566,10.9691,-3.3408)` |
| T5.b | PASS | `no_cargo=false never_parked=false` ; exceptions A→veh `false` (`n=0`) ; `veh._ray_exclude` est un Array, ne contient pas le RID de A |
| T5.c | PASS | A bouge : `delta=0.6452 m` `vel_max=2.8987 m/s` ; B intact `attached=true` |
| T5.d | PASS | `layer=10` (avant 10), `mask=23` (avant 23, bits WORLD=1 et PROPS=2) ; après détachement `_detach_from_ray` → `null` |
| T6.a | PASS | re-attache A (2e cycle) `attached=true target_path='Car01/DoorFl'` `A.pos=(-3.2519,11.7199,-3.3402)` `freeze=true` |
| T6.b | PASS | `_detach_from_ray` vers centre B → `Attachable` de `Cigi` (`attendu angle=0.0000rad along=1.404`, A `0.3031rad`) |
| T6.c | PASS | `B.attached=false B.freeze=false B.delta_pos=0.0502 m` ; `A.attached=true` |
| T6.d | PASS | `_detach_from_ray` → A + `detach()` : `A.attached=false B.attached=false` `A.freeze=false B.freeze=false` |
| T7.a | SKIP | porte tenue de `_unhandled_input` (`tld_grab` + `Core.mouse_should_be_captured()`) non testable en headless (souris non capturée, aucun event injecté) — seule case non exécutée |
| T8.a | PASS | re-attache A (3e cycle) `attached=true A.no_cargo=true never_parked=true` |
| T8.b | PASS | `_snap[false]` forcé à 0 → après `_reset_snap(A_att)` : `1` (CLOSEST), `_snap[true]=0`, `_snap={true: 0, false: 1}` |
| T8.c | PASS | `attached=false freeze=false no_cargo=false never_parked=false`, exceptions `false`, `_ray_exclude` sans RID A, `layer=10 mask=23 delta_pos=0.7499 m` |
| **T99** | **PASS** | `RESULT: PASS (31/31 checks, 1 skipped)` puis `DONE` |

### Logs et absence d'erreurs

- `mod_loader.log` (19:52:58–19:53:00) : `Mod 'attach_ev_test134' trouvé : 'Attach Test 134' v1.3.4 (load_order=100, … entrée : main.gd)`, `Mod 'attach_everything' trouvé : 'Attach Everything' v1.3.4 (load_order=20, …)`, ordre `attach_everything, attach_ev_test134`, `PCK monté 'mod.pck' (…/mods/attach_everything/mod.pck)`, `Attach Everything v1.3.4 chargé [1/2]`, `attach_ev_test134 : entrée 'main.gd' chargée (nœud 'Mod_attach_ev_test134')`, `2 mod(s) chargé(s) sur 2 dossier(s)`.
- `godot.log` / stderr : **0** `SCRIPT ERROR`, **0** `ERROR`, **0** `Parse Error`, **0** `Failed to load`, **0** `Lambda capture` ; uniquement les 3 `WARNING` d'UID `car04_*` de baseline (l'erreur différée `tld_fluids.gd::_fill_random` n'est pas apparue dans ce run). Aucune mention de `tld_attach.gd`, `tld_attachable.gd`, `_detach_`, `AEDetach` dans une ligne d'erreur (les seules occurrences de `attach_ev_test134` sont les 4 lignes de chargement du mod loader).
- Le fichier `logs\godot.log` sur disque s'arrête au milieu de la ligne T8.b (`…_snap[f`, 14 747 o) : le process a été arrêté par `Stop-Process -Force` 3 s après `DONE` et le tampon final de Godot n'a pas été vidé ; la sortie complète est dans `run1_stdout.txt` (14 481 o, 62 lignes) et le rapport du test dans `attach_ev_test134.txt` (12 103 o, 45 lignes, `RESULT` + `DONE`).

### Nettoyage et restauration

- Sauvegarde fraîche `E:\godot\work\attach_ev\backup_v134\` (19:52:48, aucun processus TheLongDrive) : `saves\` (20 fichiers), `logs\` (6 fichiers, dont `godot.log` 3 430 o et `mod_loader.log` 1 006 o du run 19:33:39 avec la v1.4.0), `settings.cfg` (= `.bak`) 555 o `B8C3FB2D…`, `override.cfg` 65 o `84B7B48D…`, `mod_loader_before\mod_loader.gd` 23 691 o `CDA8A581…`, `installed_before\` = v1.3.3 (6 fichiers), `manifest_backup_v134_sha256.txt`, `state_before.txt`.
- Installation v1.3.4 (19:52:52, 0 processus) : arbre `mods\attach_everything\` resynchronisé depuis le dossier de travail → **6 fichiers, 6/6 SHA-256 identiques** (`mod.json` 1 799 o `678F6378…`, `mod.pck` 51 028 o `ECE0552C…`, `README.md` 16 327 o `3749965D…`, `tld_attach.gd` 12 175 o `E7736E0C…`, `tld_attachable.gd` 24 404 o `8BBF3F1C…`, `tld_start_items.gd` 21 380 o `DAEBED73…`), 0 extra, aucun dossier `alapok_character`, `override.cfg` et `mod_loader.gd` inchangés.
- Après le run : `mods\attach_ev_test134` supprimé ; `saves\`, `settings.cfg`, `override.cfg`, `logs\` restaurés à l'identique du backup. Vérifications finales (`verification_nettoyage.txt`) : `settings.cfg` 555 o `B8C3FB2D…` (sans `[game]`, `menu_p_gone`/`drive_keys_copied` conservés ; 598 o `9B81A218…` après réécriture par le run), `override.cfg` `84B7B48D…`, `mod_loader.gd` `CDA8A581…`, `saves` 20/20, `logs` 6/6 (plus de `attach_ev_test134.txt`), `mods\` ne contient que `attach_everything` = v1.3.4 (6/6), `backup_mod_v133` intact (6/6 + `NOTE.txt` `29fb22fd…` + manifeste `3ad05369…`), 0 processus `TheLongDrive`/godot/runner restant. Le mod v1.3.4 n'est pas retiré (restauration = l'ancienne v1.3.3 non appliquée, choix de la consigne).
- Réécrits par le run headless et non restaurés (hors périmètre) : `loading_log.txt` (110 013 o), `shaders_baked.txt` (26 o) ; `perf_log.txt` et `jerk_log.txt` non modifiés depuis 19:35 / 19:06.

### Limites

- La touche **G** elle-même (`_unhandled_input`) n'est pas simulée en headless (T7.a SKIP) : la porte `held == null` + `Interactor.held == null` est vérifiée par lecture du code (`tld_attach.gd` lignes 204–212 : `_held_attachable() == null`, `it == null or it.get("held") == null`, puis `_detach_nearest()` → `detach()` + `set_input_as_handled()`). Le test exerce `_detach_from_ray`, `_detach_nearest` (caméra réelle) et `detach()`, pas l'événement clavier ni `Core.mouse_should_be_captured()`.
- Un seul ouvrant (`Car01/DoorFl`) et un seul couple d'objets (`A=Kezdolevel`, `B=Cigi`) testés ; les cas de marge fragile sont volontairement SKIP par la référence du test (aucun ici : tous `unambig=true`).
- Le fichier `godot.log` sur disque étant tronqué par l'arrêt forcé, l'absence d'erreur est vérifiée sur `run1_stdout.txt`/`run1_stderr.txt` (complets) et sur la partie écrite de `godot.log`.

### Preuves

`docs/evidence/attach_ev/v134/` : `run1_attach_ev_test134.txt`, `run1_runner_output.txt`, `run1_godot.log`, `run1_mod_loader.log`, `run1_stdout.txt`, `run1_stderr.txt`, `run1_stdout_final.txt`, `run1_stderr_final.txt`, `backup_v134.ps1`, `install_v134.ps1`, `setup_test_v134.ps1`, `run_test_v134.ps1`, `cleanup_v134.ps1`, `backup_out.txt`, `install_out.txt`, `setup_out.txt`, `state_before.txt`, `manifest_backup_v134_sha256.txt`, `verification_nettoyage.txt`, `synthese_v134.txt`, `attach_ev_test134_main.gd`, `attach_ev_test134_mod.json`. Bruts : `E:\godot\work\attach_ev\v134\` ; sauvegarde : `E:\godot\work\attach_ev\backup_v134\`.

