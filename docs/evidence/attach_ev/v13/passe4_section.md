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
