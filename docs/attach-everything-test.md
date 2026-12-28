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