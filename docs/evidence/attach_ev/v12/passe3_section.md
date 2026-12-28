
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

- **Scénario du bug (4.x)** : `A` est posé sur le moyeu de la roue (`WheelFL` / `Wheel0`, écart 0,175 m = demi-hauteur de l'objet via `hang_at`), le véhicule est éveillé et `_wheels()` lance ses rayons pendant 28 (headless) / 63 (fenêtré) frames de la fenêtre 4.5. Les 4 roues restent en contact avec le vrai sol (`Collider(StaticBody3D)`), aucune ne voit `A` (`ground_body == A` : 0 sur l'instantané et 0 sur tous les échantillons), la voiture ne bouge quasiment pas (déplacement ≤ 0,003 m, rotation ≤ 0,17°, vitesse max ≤ 0,17 m/s, vitesse verticale max ≤ 0,17 m/s — seuils 0,30 m / 3,0° / 1,0 m/s / 0,6 m/s). `_ray_exclude` contient le RID de `A` dès l'attache (même véhicule endormi) et `_wheel_q.exclude` le contient dès que `_wheels()` tourne ; `A` a une exception de collision avec le véhicule.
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