---

## Passe 7 — v1.3.4 : mains vides, G détache l'objet attaché le plus proche du centre de l'écran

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