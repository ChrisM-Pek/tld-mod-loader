# Attach Everything — test fonctionnel en jeu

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
