> **Mise à jour 01/01/2027** : version **1.4.0** = compatibilité avec la mise à jour du jeu du
> 31/12/2026 (`tld_start_items.gd`, `tld_attach.gd`, `tld_attachable.gd` refusionnés à 3 voies sur
> les sources du jeu du 31/12 ; aucune nouvelle fonctionnalité par rapport à la 1.3.4). Le numéro
> 1.4.0 est réutilisé : la « v1.4.0 » rejetée mentionnée ci-dessous (aim assist + E Detach) n'a
> jamais été publiée.

> **Note (mise à jour, 28/12/2026)** : la v1.4.0 (aim assist sur les objets attachés + action `E Detach`) a été rejetée par l'utilisateur. La v1.3.3 a été sauvegardée dans `work\attach_ev\backup_mod_v133\` avant toute modification. La **v1.3.4** (= v1.3.3 + « mains vides, G détache l'objet attaché le plus proche du centre de l'écran ») est la version en service dans le dossier de travail `tld-mod-loader/mods/attach_everything/` (cette passe ne modifie pas `%APPDATA%\TLD`). Les fichiers v1.4.0 sont archivés dans `work\attach_ev\v140\rejected\` ; la section v1.4.0 ci-dessous est conservée pour mémoire seulement.

# Attach Everything — documentation technique

Mod **Attach Everything** (v1.3.4, `tld-mod-loader/mods/attach_everything/`) : portage Godot pour TLD Vibe-Loader du mod Unity de Kuri *Mount Anything Everywhere*.
Objectif : permettre d'attacher n'importe quel objet n'importe où, avec sauvegarde de l'attache, comme le fait le mod Unity d'origine.

---

## Partie 1 — Le mod Unity d'origine

Source analysée : `Kuri_AttachEverything.dll` décompilé (`work/attach_everything/src/Kuri_AttachEverything.decompiled.cs`).

### Identité

- Classe `MountAnythingEverywhere.MountAnythingEverywhere : Mod` (assembly `Kuri_AttachEverything.dll`, `AssemblyTitle "ExampleMod"`).
- `ID => "MountAnythingEverywhere"`, `Name => "Mount Anything Everywhere"`, `Author => "Kuri"`, `Version => "2.11"`.
- `UseAssetsFolder => false`, `LoadInMenu => true`, `LoadInDB => true`.
- Classe imbriquée `mountEverythere : MonoBehaviour` (le nom volontairement mal orthographié est celui du code d'origine), avec les champs `isAttach`, `tachscript` (`attachablescript`), `ID`, `debug_find`, `debug_find_Upd`, `carSel`, `posOnce`.

### `dbLoad()`

```
foreach (GameObject val in itemdatabase.d.items):
    flag  = val.GetComponent<mountEverythere>() == null
    flag2 = val.name.ToLower().Contains("utanfuto")
    if (flag && !flag2) val.AddComponent<mountEverythere>();
```

Pour chaque objet de la base (`itemdatabase.d.items`), le mod ajoute le composant `mountEverythere` s'il n'en a pas déjà et si le nom de l'objet ne contient pas « utanfuto » (remorques hongroises, exclues volontairement).

### `mountEverythere.Start()`

```
tosaveitemscript val = gameObject.GetComponent<tosaveitemscript>() ;  // TryGetComponent
if (val == null || gameObject.GetComponent<attachablescript>() != null) return;
if (val.attachable != null) gameObject.CopyComponent<attachablescript>(val.attachable);
if (val.attachable == null) {
    var component = itemdatabase.d.graklap.GetComponent<attachablescript>();
    if (!gameObject.TryGetComponent<attachablescript>(out tachscript))
        gameObject.CopyComponent<attachablescript>(component);
    tachscript = gameObject.GetComponent<attachablescript>();
    gameObject.GetComponent<pickupable>().attach = tachscript;
    val.attachable = tachscript;
}
```

Au démarrage de chaque objet :

- s'il a déjà un `attachablescript`, on ne fait rien ;
- si `tosaveitemscript.attachable` est renseigné (attache sauvegardée), le composant est recréé par copie de celui-ci ;
- sinon (cas normal), le composant `attachablescript` est copié depuis `itemdatabase.d.graklap` (la palette / raklap), puis assigné à `pickupable.attach` et à `tosaveitemscript.attachable` pour la sauvegarde.

L'outil `extensions.extension` (classe statique, constante `bindingFlags = DeclaredOnly | Instance | Public | NonPublic`) fournit `GetCopyOf<T>(this Component comp, T other)` et `CopyComponent<T>(this GameObject go, T toAdd)` : `CopyComponent` ajoute un composant du même type que `toAdd` puis `GetCopyOf` recopie toutes les propriétés inscriptibles et tous les champs (publics et privés, y compris les types de base jusqu'à `MonoBehaviour`, en évitant les propriétés `Obsolete` et les doublons `shared*` ; pour `Rigidbody`, `inertiaTensor` est ignoré).

### Effet en jeu

Tout objet devient « attachable » comme la palette : on tient l'objet, on appuie sur **G** (*Attach*) pour l'attacher là où l'on regarde, et l'attache est sauvegardée (`tosaveitemscript.attachable`). Les remorques (`utanfuto`) sont exclues.

---

## Partie 2 — Le portage Godot (The Long Drive 4.8 / TLD Vibe-Loader)

### Le système d'attache natif

Deux scripts GDScript du jeu implémentent déjà tout le mécanisme :

- **`res://addons/tld_items/tld_attachable.gd`** — nœud `Attachable`, enfant du `RigidBody3D` de l'objet (nom `Attachable` dans `_init`, placé dans les groupes `saveable`, `tld_attachable` et `origin_shift`). Propriétés exportées / réglables : `rigid` (l'objet reste orienté comme la cible), `sits` (l'objet se pose sur la surface, mode « posé » ou « suspendu » via `hang_at`), `flat` (mode de snap par défaut : `SNAP_FLAT` si vrai, sinon `SNAP_CLOSEST`), `attached`, `target_path`, `point`. En jeu, `attach_to(on, at, normal, snap, hit)` puis `_attach(path, local, basis)` figent le corps (`freeze`, `FREEZE_MODE_KINEMATIC`), le lient à la cible (`attached_to`), gèrent collision et déplacement (`sits` → `_keep_off`, `_underside`), et répliquent en réseau (`_attach_remote`). État sauvegardé : `save_data()` renvoie `{target, point, basis[, local_basis]}` si `attached`, `load_data()` retire l'attache si pas de `point` ou rappelle `_attach` en différé.
- **`res://addons/tld_items/tld_attach.gd`** — logique joueur (nœud du joueur). Pendant qu'un objet tenu possède un enfant `Attachable`, le HUD affiche les aides : `tld_grab` (« Attach »), `tld_reload` (collision On/Off), `tld_snap_point` (Snap point : `SNAPS = ["Flat", "Closest point", "Origin"]` → `SNAP_FLAT = 0`, `SNAP_CLOSEST = 1`, `SNAP_ORIGIN = 2`). **G** (`tld_grab`) lâche l'objet et appelle `att.attach_to(_anchor_of(hit.collider), hit.position, hit.normal, snap, hit)`. **RShift+R** (`tld_snap_point` / `Controls.SNAP`) fait défiler le mode de snap : `_switch` calcule `s = int(_snap[f]) + 1` puis, si `s > ATTACHABLE.SNAP_ORIGIN` (2), repart à `SNAP_FLAT` (0) quand `flat = true` ou à `SNAP_CLOSEST` (1) quand `flat = false` (cycle vanille : Flat → Closest point → Origin → Flat pour `flat = true` ; Closest point ↔ Origin pour `flat = false`). Le mod surcharge ce script pour que le cycle passe toujours par `Flat` (voir « Les patchs exacts »). **R** (`tld_reload`) bascule `touching` (collision de l'objet tenu).

### Comment les objets reçoivent leur Attachable

`res://addons/tld_items/tld_start_items.gd`, fonction statique `make_prop(parent, item, save_name) -> RigidBody3D` (~lignes 224-476 dans l'original, 224-497 dans la version patchée) : c'est LE constructeur de tous les corps d'objets (chargement du monde, `tld_things._make` pour les sauvegardes, butin, objets du menu). Cas particuliers du script d'origine :

- `raklap.tscn` → `Attachable` avec `rigid = true`, `sits = true` (+ `tld_pallet.gd`) ;
- `szelveny.tscn` → `Attachable` avec `rigid = true`, `sits = true`, `flat = false` ;
- fichiers `attachable0*` → `Attachable` par défaut (ornements suspendus, `sits = false`) ;
- `screwdriver.tscn` → `Attachable` nommé `Stuck`, `rigid = true` (+ `tld_stack.gd`) ;
- `ATTACH_AT_START = ["Doggyandi", "Kolbasz_1", "wunderturd2", "Wunderbaum", "wunderLongikorn", "wundergk"]` → `Attachable` par défaut puis `at.call("_attach", "", FloatingOrigin.to_world_of(body, body.global_position), body.global_basis)` (attachés au monde dès le départ).

### Ce que fait le mod en plus (v1.1.0)

Pour chaque corps d'objet sans `Attachable` (voir ci-dessus), le bloc ajouté dans `make_prop` crée le nœud et règle `rigid = true`, `sits = true`, `flat = false`. `flat = false` est le cœur de la v1.1.0 : le mode de snap par défaut devient `SNAP_CLOSEST` (**Closest point**), donc l'objet **garde l'orientation dans laquelle le joueur le tient** ; son point le plus proche du rayon vient simplement se poser sur le point visé (voir « Les patchs exacts »). Les objets natifs (`raklap`, `szelveny`, `attachable0x`, `Stuck`, `ATTACH_AT_START`) ne sont pas touchés.

La v1.2.0 ajoute un troisième script surchargé, `tld_attachable.gd`, pour corriger la collision d'un objet attaché avec le véhicule porteur (voir « Correctif v1.2.0 — collision avec la roue / le véhicule porteur »).

La v1.3.0 étend `tld_attach.gd` et `tld_attachable.gd` aux **ouvrants de véhicule** (`VehicleOpening` : portes, coffre, capot, hayon, toit ouvrant, trappe…) : un objet attaché à un ouvrant suit désormais son mouvement quand il s'ouvre ou se ferme (voir « v1.3.0 — attache aux ouvrants »).

### Pourquoi une surcharge PCK et pas un mod GDScript pur

`tld_things._make` appelle `Maker.make_prop(...)`, puis applique les données sauvegardées des enfants : pour chaque chemin `path` de `d`, `var n = b.get_node_or_null(NodePath(path))` et si `n` a `load_data`, `n.call("load_data", d[path])`. Le nœud `Attachable` (groupe `saveable`) doit donc **déjà exister quand `make_prop` rend la main** ; un mod GDScript pur qui ajouterait le composant après coup (sur les nœuds déjà créés) ne serait pas là au moment de la restauration, et les attaches sauvegardées seraient perdues. La solution est donc de surcharger `tld_start_items.gd` via un PCK (`mod.pck`) qui remplace le script compilé par une version patchée.

### Les patchs exacts

Demande utilisateur à l'origine de la v1.1.0 : « quand j'attache ça ne garde pas la position dans laquelle je l'ai présenté ». Trois scripts sont surchargés par `mod.pck`, tous copiés verbatim de `work/game-src/addons/tld_items/` (tabs, LF, UTF-8 sans BOM). Depuis la v1.4.0, un quatrième script est surchargé : `res://addons/alapok_character/interactor.gd` (copie verbatim de `work/game-src/addons/alapok_character/interactor.gd`), décrit dans la section « v1.4.0 — interaction : aim assist sur les objets attachés + E Detach ». Les sections ci-dessous décrivent l'état **v1.3.0** (pour les trois scripts d'origine) : `tld_start_items.gd` est inchangé depuis la v1.1.0 ; `tld_attach.gd` cumule le correctif de cycle Flat (v1.1.0) et l'ancrage sur les ouvrants (v1.3.0) ; `tld_attachable.gd` cumule le correctif véhicule porteur (v1.2.0) et le support des cibles `VehicleOpening` (v1.3.0).

#### 1. `tld_start_items.gd`

Copie verbatim de `work/game-src/addons/tld_items/tld_start_items.gd` (607 lignes, 20 212 octets) avec **un seul ajout** dans `make_prop`, juste après l'appel `at.call("_attach", ...)` du bloc `ATTACH_AT_START` et juste avant le `return body` final (nouvelles lignes 476-496 ; `return body` passe de la ligne 476 à la ligne 497) :

```gdscript
	# --- Attach Everything (mod TLD Vibe-Loader) ---
	# Tout objet sans Attachable en reçoit un, réglé comme celui du raklap
	# (rigid + sits + flat=false) : on peut alors l'attacher n'importe où avec G,
	# et l'attache est sauvegardée/restaurée comme pour les objets d'origine.
	# flat=false → le mode de snap par défaut devient SNAP_CLOSEST : l'objet
	# garde l'orientation dans laquelle on le tient, et son point le plus proche
	# vient toucher le point visé (SNAP_FLAT, lui, réaligne l'objet sur la surface).
	# Les objets qui ont déjà leur propre Attachable (raklap, szelveny,
	# ornements attachable0x, tournevis « Stuck », objets ATTACH_AT_START) sont laissés tels quels.
	if body.get_node_or_null(^"Attachable") == null and not ATTACH_AT_START.has(save_name) and ResourceLoader.exists(ATTACHABLE):
		var has_attach: bool = false
		for ch in body.get_children():
			if ch.is_in_group(&"tld_attachable") or ch.get_script() == load(ATTACHABLE):
				has_attach = true
				break
		if not has_attach:
			var ae: Node = (load(ATTACHABLE) as GDScript).new()
			ae.set("rigid", true)
			ae.set("sits", true)
			ae.set("flat", false)
			body.add_child(ae)
```

Le reste du fichier est identique octet pour octet à l'original (lignes 1-475 et 497-628 identiques ; 21 lignes insérées au total, soit par rapport à la v1.0.0 la ligne `ae.set("flat", false)` et 3 lignes de commentaire en plus).

`flat = false` → le mode de snap par défaut (vanille) devient `SNAP_CLOSEST` : l'objet garde l'orientation dans laquelle on le tient, et le point le plus proche de l'objet vient toucher le point visé.

#### 2. `tld_attach.gd`

Copie verbatim de `work/game-src/addons/tld_items/tld_attach.gd` (243 lignes, 7 299 octets) avec **une seule ligne modifiée** dans `_switch` (ligne 86) et une ligne de commentaire ajoutée juste au-dessus (v1.1.0), plus les ajouts v1.3.0 pour l'ancrage sur les ouvrants (décrits après le bloc `_switch`).

Avant (ligne 86) :

```gdscript
			s = ATTACHABLE.SNAP_FLAT if f else ATTACHABLE.SNAP_CLOSEST
```

Après (lignes 86-87) :

```gdscript
			# Attach Everything : le cycle passe toujours par Flat (ex. flat=false : Closest -> Origin -> Flat -> Closest)
			s = ATTACHABLE.SNAP_FLAT
```

Pourquoi : avec `flat = false`, le script vanille ne fait défiler que `CLOSEST ↔ ORIGIN` (le repli de bouclage `SNAP_FLAT if f else SNAP_CLOSEST` renvoie `SNAP_CLOSEST` quand `f` est faux), donc `SNAP_FLAT` deviendrait inatteignable pour les objets du mod. En fixant `s = ATTACHABLE.SNAP_FLAT` dans ce repli :

- objets du mod (`flat = false`) : `_snap[f]` part de `SNAP_CLOSEST` (1) → 2 (`ORIGIN`) → repli à 0 (`FLAT`) → 1... soit **Closest point → Origin → Flat → Closest point** ;
- objets d'origine `flat = true` (raklap, szelveny) : partent de `SNAP_FLAT` (0) → 1 (`CLOSEST`) → 2 (`ORIGIN`) → repli à 0 (`FLAT`), soit exactement le cycle natif d'avant : aucun changement pour eux.

Le reste de `_switch` (`s = int(_snap[f]) + 1`, `if s > ATTACHABLE.SNAP_ORIGIN:`, `_snap[f] = s`) est identique à l'original.

Ajouts v1.3.0 — dans `_unhandled_input`, branche de la touche **G** (l'ancre passe par `_opening_of` puis retombe sur `_anchor_of`) :

```gdscript
	it.call("drop")
	# Attach Everything (v1.3.0) : si le rayon touche un ouvrant (porte, coffre, capot, hayon,
	# toit ouvrant, trappe...), on s'ancre sur l'ouvrant lui-meme pour que l'objet suive son mouvement.
	var anchor: Node3D = _opening_of(hit.collider, hit, from, - cam.global_basis.z)
	if anchor == null:
		anchor = _anchor_of(hit.collider)
	if att.get("sits") == true:
		att.call("attach_to", anchor, hit.position, hit.normal, int(_snap[bool(att.get("flat"))]), hit)
		return
	att.call("attach_to", anchor, hit.position, hit.normal)
```

et helper statique `_opening_of`, ajouté à la fin du fichier après `_anchor_of` :

```gdscript
static func _opening_of(collider: Object, hit: Dictionary, from: Vector3, dir: Vector3) -> Node3D:
	# Attach Everything (v1.3.0) : cherche l'ouvrant (VehicleOpening) du vehicule touche dont la
	# geometrie est traversee par le rayon au meme endroit que le point d'impact (tolerance 0.5 m).
	if not hit.has("position"):
		return null
	var c: Node = collider as Node
	if c == null or not c.is_inside_tree():
		return null
	var veh: Vehicle = c as Vehicle
	if veh == null:
		for v in c.get_tree().get_nodes_in_group(&"vehicle"):
			if v is Vehicle and ((v as Vehicle).ghost == collider or (v as Vehicle).cargo == collider):
				veh = v as Vehicle
				break
	if veh == null:
		var up: Node = c
		while up != null:
			if up is Vehicle:
				veh = up as Vehicle
				break
			up = up.get_parent()
	if veh == null:
		return null
	var inv: Transform3D = veh.global_transform.affine_inverse()
	var lfrom: Vector3 = inv * from
	var ldir: Vector3 = inv.basis * dir
	var hit_local: Vector3 = inv * (hit.position as Vector3)
	var hit_t: float = (hit_local - lfrom).dot(ldir) / maxf(ldir.length_squared(), 1e-06)
	var best: VehicleOpening = null
	var best_d: float = 0.5
	for o: VehicleOpening in veh.openings:
		if not o.mounted:
			continue
		var t: float = o.ray_hit(lfrom, ldir)
		if t == INF:
			continue
		var dd: float = absf(t - hit_t)
		if dd < best_d:
			best_d = dd
			best = o
	return best
```

Note : la constante `0.000001` de la tolérance est écrite `1e-06` dans le source v1.3.0 car GDRE décompile ce littéral flottant sous la forme `1e-06` (le roundtrip est ainsi exactement identique, 0 différence).

Le reste du fichier (HUD `SNAPS = ["Flat", "Closest point", "Origin"]`, collision **R**, miroirs) est identique à l'original. Le fichier patché v1.3.0 fait 293 lignes (233 lignes de code + 5 lignes de commentaire), 9 062 octets, SHA-256 `d6373ed3c8cd6cde5f7fdf7865f6ee4b7b6a18109fb76d711bb0cec8bb74df6e`.

#### 3. `tld_attachable.gd` (correctifs v1.2.0, v1.3.0 et v1.3.2)

Copie verbatim de `work/game-src/addons/tld_items/tld_attachable.gd` (658 lignes, 19 076 octets, SHA-256 `87addfaf4058f001c37937f422354cb3cc3b9e689b7239cf9cef33550b268cdc`) avec **les correctifs v1.2.0, v1.3.0 et v1.3.2** : par rapport à l'original, 29 lignes ajoutées en v1.2.0 (dont 6 lignes de commentaire), 18 lignes en v1.3.0 (dont 2 lignes de commentaire) puis 40 lignes en v1.3.2 (dont 5 lignes de commentaire), soit **745 lignes (570 lignes de code + 13 lignes de commentaire) et 22 639 octets**, SHA-256 `9a8928b3eafe1d50b111856d065ee69aaba9277f6125c3b3c674813af3c660cb`. Le reste du fichier est identique octet pour octet à l'original.

Helper `_carrier_vehicle`, ajouté juste avant `_keep_off` :

```gdscript
# Attach Everything (v1.2.0) : remonte la hiérarchie jusqu'au véhicule porteur (Vehicle)
# s'il existe, pour que ses raycasts de roues/pose et son corps ignorent l'objet attaché.
static func _carrier_vehicle(on: Node) -> Node:
	var n: Node = on
	while n != null:
		if n is Vehicle:
			return n
		n = n.get_parent()
	return null
```

Dans `_keep_off(on: PhysicsBody3D)`, juste après la ligne vanille `body.add_collision_exception_with(on)` :

```gdscript
	# Attach Everything (v1.2.0) : le véhicule porteur ignore l'objet attaché dans ses
	# raycasts de roues/pose (_ray_exclude), et l'objet n'entre pas en collision avec
	# le véhicule même si la cible est l'une de ses pièces.
	var veh: Node = _carrier_vehicle(on)
	if veh != null:
		if veh != on and veh is PhysicsBody3D:
			body.add_collision_exception_with(veh as PhysicsBody3D)
		var ex: Variant = veh.get(&"_ray_exclude")
		if ex is Array and not (ex as Array).has(body.get_rid()):
			(ex as Array).append(body.get_rid())
```

Ajout v1.3.0, juste après `_keep_off` (cible « ouvrant », non physique) :

```gdscript
# Attach Everything (v1.3.0) : cible « ouvrant » (VehicleOpening : porte, coffre, capot...) —
# pas un corps physique. On exclut le vehicule porteur (collision + raycasts) comme pour une piece.
func _keep_off_anchor(anchor: Node3D) -> void :
	var veh: Node = _carrier_vehicle(anchor)
	if veh == null:
		return
	if veh is PhysicsBody3D and not body.get_collision_exceptions().has(veh as PhysicsBody3D):
		body.add_collision_exception_with(veh as PhysicsBody3D)
	var ex: Variant = veh.get(&"_ray_exclude")
	if ex is Array and not (ex as Array).has(body.get_rid()):
		(ex as Array).append(body.get_rid())
```

Au tout début de `_touch_again(on: Node)` (avant le bloc `_in_cargo` existant, conservé inchangé) :

```gdscript
	# Attach Everything (v1.2.0) : retire l'exclusion des raycasts de roues et l'exception avec le véhicule porteur.
	var veh: Node = _carrier_vehicle(on)
	if veh != null:
		var ex: Variant = veh.get(&"_ray_exclude")
		if ex is Array:
			(ex as Array).erase(body.get_rid())
		if veh != on and veh is PhysicsBody3D:
			body.remove_collision_exception_with(veh as PhysicsBody3D)
```

et, à la fin de `_touch_again`, la ligne vanille `body.remove_collision_exception_with(on)` est remplacée par :

```gdscript
	if on is PhysicsBody3D:
		body.remove_collision_exception_with(on as PhysicsBody3D)
```

Autres adaptations v1.3.0 (cible `VehicleOpening`, qui n'est pas un `PhysicsBody3D`) :

- `attach_to` : `if (on is RigidBody3D or on is AnimatableBody3D or on is VehicleOpening) and is_instance_valid(on):` ;
- `_attach` (bloc `sits`) : après `if _target is PhysicsBody3D: _keep_off(_target as PhysicsBody3D)` → `elif _target != null: _keep_off_anchor(_target)` ;
- `_physics_process` (re-résolution de la cible rechargée) : après `if sits and _target is PhysicsBody3D: _keep_off(_target as PhysicsBody3D)` → `elif sits: _keep_off_anchor(_target)` ;
- `_detach` : `if sits and body and _target != null and is_instance_valid(_target):` puis `_touch_again(_target)` (sans cast) ;
- `_touch_again_later` : `var on: = ref.get_ref() as Node`.

Note : dans `_keep_off_anchor`, le test de présence utilise `body.get_collision_exceptions().has(veh as PhysicsBody3D)` (cette méthode renvoie des nœuds `PhysicsBody3D`, pas des RID).

Ajout v1.3.2 (suivi fluide des cibles non interpolées) : variables `_anchor_loc_prev`, `_anchor_loc_now`, `_anchor_loc_ok` (remises à `false` dans `_attach` et `_detach`), appel `_anchor_track()` dans `_physics_process` (branche `rigid`, après `_keep_rel(tx)`), ligne `_process` `var on: = _target.get_global_transform_interpolated() if _target.is_physics_interpolated() else _target.global_transform` remplacée par `var on: Transform3D = _render_target_xf()`, et deux fonctions ajoutées juste après `_keep_rel` :

```gdscript
# Attach Everything (v1.3.2) : une cible non interpolee par le moteur (VehicleOpening : les
# VehicleMount sont en PHYSICS_INTERPOLATION_MODE_OFF) doit quand meme suivre la voiture de
# facon fluide a l'ecran. On recompose a l'affichage : transform interpolee du vehicule porteur
# x transform locale de l'ouvrant (interpolee entre les deux derniers ticks physique).
func _render_target_xf() -> Transform3D:
	if _target.is_physics_interpolated():
		return _target.get_global_transform_interpolated()
	if _anchor_loc_ok:
		var veh: Node3D = _carrier_vehicle(_target) as Node3D
		if veh != null and veh.is_inside_tree():
			var vt: Transform3D = veh.get_global_transform_interpolated() if veh.is_physics_interpolated() else veh.global_transform
			var loc: Transform3D = _anchor_loc_prev.interpolate_with(_anchor_loc_now, Engine.get_physics_interpolation_fraction())
			return vt * loc
	return _target.global_transform


func _anchor_track() -> void :
	if _target == null or not is_instance_valid(_target) or _target.is_physics_interpolated():
		_anchor_loc_ok = false
		return
	var veh: Node3D = _carrier_vehicle(_target) as Node3D
	if veh == null:
		_anchor_loc_ok = false
		return
	var loc: Transform3D = veh.global_transform.affine_inverse() * _target.global_transform
	if _anchor_loc_ok:
		_anchor_loc_prev = _anchor_loc_now
	else:
		_anchor_loc_prev = loc
		_anchor_loc_ok = true
	_anchor_loc_now = loc
```

### Équivalences avec l'original Unity

| Unity (`Kuri_AttachEverything`) | Portage Godot |
|---|---|
| `itemdatabase.d.graklap` (palette) comme modèle d'`attachablescript` | `raklap.tscn` → `Attachable` `rigid = true`, `sits = true` (mêmes réglages pour tous les objets, + `flat = false` pour les objets du mod afin qu'ils gardent la pose tenue) |
| `mountEverythere` ajouté à chaque objet de `itemdatabase.d.items` | bloc dans `make_prop`, appliqué à chaque corps d'objet (monde, sauvegardes, butin, menu) |
| Objets ayant déjà un `attachablescript` laissés tels quels | Objets ayant déjà un enfant `Attachable`, membre du groupe `tld_attachable`, ou portant le script `tld_attachable.gd` (ex. tournevis `Stuck`) : ignorés |
| `pickupable.attach = tachscript` et `tosaveitemscript.attachable = tachscript` | `Attachable` dans le groupe `saveable` (`_ready`), sauvegardé/restauré par `tld_things` via `save_data`/`load_data` |
| Nom contenant « utanfuto » (remorques) exclu | Véhicules et remorques ne passent pas par `make_prop` : exclus de fait |
| Copie de composant par réflexion (`CopyComponent`/`GetCopyOf`) | Instanciation directe du script `tld_attachable.gd` et réglage de `rigid`/`sits`/`flat` |

## v1.3.0 — attache aux ouvrants (portes, coffre, capot…)

### Problème

Un objet attaché à une porte, un coffre, un capot ou tout autre ouvrant de véhicule restait solidaire de la **caisse** : `tld_attach._anchor_of` renvoie toujours le nœud `Vehicle` (collider du véhicule, de son `ghost` ou de son `cargo`), jamais le `VehicleOpening` visé. Or les ouvrants sont des nœuds `VehicleOpening` (enfants du `Vehicle`, listés dans `vehicle.openings`) dont `pose()` déplace le nœud (`transform = xform_at(amount)`, rotation autour de `axis` de `open_angle * amount`) quand ils s'ouvrent ou se ferment. Leurs boîtes de collision sont des formes portées par le corps du `Vehicle` (`VehicleMount.add_box` / `update_shapes`), donc le rayon d'attache touche le collider `Vehicle` à la position courante de l'ouvrant, sans jamais désigner l'ouvrant lui-même.

### Solution

- **`tld_attach._opening_of(collider, hit, from, dir)`** (nouveau helper statique, appelé dans `_unhandled_input` sur la touche **G** avant `_anchor_of`) :
  - retrouve le `Vehicle` du collider touché (collider lui-même, sinon `ghost`/`cargo` du groupe `vehicle`, sinon premier ancêtre `Vehicle`) ; retourne `null` si le collider n'appartient pas à un véhicule ou si `hit` n'a pas de `position` ;
  - passe le rayon dans le repère du véhicule comme `vehicle.aim_of` : `inv = veh.global_transform.affine_inverse()`, `lfrom = inv * from`, `ldir = inv.basis * dir` (ici `from = cam.global_position`, `dir = -cam.global_basis.z`) ; calcule la distance paramétrique du point d'impact `hit_t = (inv * hit.position - lfrom).dot(ldir) / maxf(ldir.length_squared(), 1e-06)` ;
  - pour chaque `VehicleOpening` monté (`o.mounted`) de `veh.openings`, appelle `o.ray_hit(lfrom, ldir)` (distance `t` dans le même repère, `INF` si le rayon ne traverse pas l'ouvrant) et garde l'ouvrant dont `absf(t - hit_t)` est le plus petit, dans la **tolérance de 0,5 m** ;
  - dans `_unhandled_input`, l'ancre devient cet ouvrant (`anchor`), sinon `_anchor_of(hit.collider)` comme avant ; `anchor` est passé à `att.attach_to(...)` (avec `snap` et `hit` pour les objets `sits`).
- **`tld_attachable.attach_to`** accepte désormais `VehicleOpening` comme cible : `if (on is RigidBody3D or on is AnimatableBody3D or on is VehicleOpening) and is_instance_valid(on):` → `path = current_scene.get_path_to(on)` et `local = on.to_local(p)`. Tout le suivi natif d'`Attachable` s'applique alors à l'ouvrant, car il est déjà générique pour tout `Node3D` : `_pivot() = _target.to_global(point)`, `_local_basis = _target.global_basis.orthonormalized().inverse() * b` (corps `rigid`), `_physics_process` recalcule `body.global_transform = _placed(_target.global_basis.orthonormalized() * _local_basis, _pivot())`, `_process` interpole sur `_target.global_transform` / `get_global_transform_interpolated()`. Quand `VehicleOpening.pose()` déplace l'ouvrant, l'objet attaché suit donc son mouvement (rotation autour de l'axe de la porte, du capot, etc.).
- **Collision / rayons du véhicule porteur** : un `VehicleOpening` n'est pas un corps physique, donc `_keep_off` (qui exige un `PhysicsBody3D`) ne s'applique pas. Le helper **`_keep_off_anchor(anchor: Node3D)`** remonte au véhicule porteur via `_carrier_vehicle(anchor)` (désormais typé `Node`) et applique le même traitement qu'une pièce : exception de collision entre le corps attaché et le `Vehicle` (sans doublon, via `body.get_collision_exceptions().has(veh as PhysicsBody3D)`) et ajout du RID du corps à `_ray_exclude` du véhicule (rayons des roues / pose / sortie de siège). Il est appelé dans `_attach` (bloc `sits`, `elif _target != null: _keep_off_anchor(_target)`) et dans `_physics_process` à la re-résolution d'une cible rechargée (`elif sits: _keep_off_anchor(_target)`).
- **Détachement / reliaison** : `_touch_again(on: Node)` accepte une cible quelconque ; il retire le RID de `_ray_exclude`, retire l'exception avec le véhicule si `veh != on and veh is PhysicsBody3D`, garde la logique `_in_cargo` inchangée, et ne pose plus d'exception avec `on` que si `on is PhysicsBody3D`. `_detach` appelle `_touch_again(_target)` pour toute cible valide d'un objet `sits` (`if sits and body and _target != null and is_instance_valid(_target):`), `_touch_again_later` prend un `Node`, et `_keep_off` garde son exception véhicule conditionnée à `veh != on and veh is PhysicsBody3D`.
- Le reste du mécanisme (snap Closest point / Origin / Flat, HUD, RShift+R, R, sauvegarde) est inchangé ; aucun script du jeu n'est modifié en plus des trois déjà surchargés.

### Persistance

`save_data()` stocke `target = target_path`, c'est-à-dire le chemin de l'ouvrant relatif à `current_scene` (les `VehicleOpening` sont des enfants du `Vehicle` définis dans sa scène), avec `point` (position locale dans l'ouvrant) et `basis`/`local_basis`. Au chargement, `load_data()` rappelle `_attach` en différé : `get_tree().current_scene.get_node_or_null(target_path)` retrouve l'ouvrant du véhicule restauré (le `Vehicle` réapplique `pose()` à ses ouvrants dans `_ready`), le corps est replacé par `_pivot()` selon la pose courante de l'ouvrant, puis `_keep_off_anchor` réapplique l'exclusion du véhicule porteur (dès `_attach`, et de nouveau dans `_physics_process` si la cible n'était pas encore résolue). Une sauvegarde antérieure (v1.2.0 ou avant, cible = véhicule ou pièce) reste valide : l'objet est simplement rattaché à la caisse.

### Limites

- **Ouvrants uniquement** : seuls les `VehicleOpening` du véhicule sont reconnus par `_opening_of` (portes, coffre, capot, hayon, toit ouvrant, pare-soleil, trappe à carburant…). Les couvercles d'objets (`tld_lid.gd`, ex. porte de frigo) et les portes du monde (`Door`, déjà suivies nativement car `AnimatableBody3D`) ne sont pas concernés.
- **Sélection heuristique** : un ouvrant est retenu si sa géométrie (`ray_hit`, avec `exact_aim` sur les maillages visibles, sinon ses boîtes `_boxes`) est traversée par le rayon à moins de 0,5 m du point d'impact. Un rayon qui touche une paroi de caisse à moins de 0,5 m devant un ouvrant monté choisit donc l'ouvrant ; un ouvrant démonté (`mounted = false`) n'est jamais choisi ; un ouvrant sans maillage ni boîte (`ray_hit == INF`) est ignoré et l'attache retombe sur le véhicule.
- **Typage** : `_opening_of` exige que le collider touché soit dans l'arbre (`is_inside_tree()`, toujours vrai pour un collider d'`intersect_ray`) et s'appuie sur les `class_name` `Vehicle` et `VehicleOpening` du projet 4.8 (comme `Vehicle` déjà utilisé en v1.2.0). Aucun test de méthode dynamique n'est nécessaire : `openings`, `mounted`, `ray_hit` existent dans `vehicle.gd` / `vehicle_mount.gd` / `vehicle_opening.gd` 4.8.
- **Ouvrant démonté après attache** : si la pièce-ouvrant est retirée (`set_mounted(false)` → `visible = false`), `_with_it` masque l'objet attaché (comme pour toute cible invisible) et met sa couche à 0 ; il réapparaît si l'ouvrant est remonté, et se détache si le nœud ouvrant disparaît (`_physics_process` → `_target` introuvable → `detach()` après le délai de grâce).
- **Runtime non testé ici** : l'ouverture/fermeture réelle en jeu (pose `pose()`, interpolation, sauvegarde/rechargement) reste à valider après installation ; cette version est uniquement compilée et vérifiée par roundtrip.

### Preuves de compilation et d'empaquetage (v1.3.0)

- **PCK** : `mod.pck` (46 900 octets, SHA-256 `f48d7a461cc202deea6caa29ff1fe0d28d239d3726e13f40b0e2eea94f5cc643`) compilé par GDRE (3 scripts, bytecode 4.8.0) et empaqueté par `pack_mod.ps1` ; il contient exactement 6 fichiers (vérifié par `gdre_tools.exe --headless --list-files=mod.pck`) :
  `res://addons/tld_items/tld_attach.gd.remap`, `res://addons/tld_items/tld_attach.gdc`, `res://addons/tld_items/tld_attachable.gd.remap`, `res://addons/tld_items/tld_attachable.gdc`, `res://addons/tld_items/tld_start_items.gd.remap` et `res://addons/tld_items/tld_start_items.gdc`.
- **Sources** :
  - `tld_start_items.gd` : 21 380 octets, 628 lignes, SHA-256 `daebed73ca38711d57a3ac3e6b8a1db570b4bf097d69da4e43b5cae5d6ecda1b` (inchangé depuis la v1.1.0) ;
  - `tld_attach.gd` : 9 062 octets, 293 lignes (233 lignes de code + 5 lignes de commentaire), SHA-256 `d6373ed3c8cd6cde5f7fdf7865f6ee4b7b6a18109fb76d711bb0cec8bb74df6e` ;
  - `tld_attachable.gd` : 21 041 octets, 705 lignes (539 lignes de code + 8 lignes de commentaire), SHA-256 `14eae9fa2374f96bcece6bb5427d7b1425ee72668fadaab17d555774124e0c13`.
- **`mod.json`** : version `1.3.0`, description mise à jour (ouvrants + véhicule porteur), 1 171 octets, SHA-256 `f74a5116d40a88d50f446a47cb71fb382bde4eced720c8e74e22ceab79753b9f`.
- **Roundtrip depuis le PCK** (`work/attach_ev/v13/rt/`) : les 6 fichiers extraits (`--extract`) puis les trois `.gdc` décompilés (`--decompile --bytecode=4.8.0`) donnent, après retrait des commentaires et lignes vides, **0 différence** avec les trois sources :
  - `tld_attach.gd` : 233 lignes de code de part et d'autre, 0 différence (le source compte 5 lignes de commentaire) ;
  - `tld_attachable.gd` : 539 lignes de code de part et d'autre, 0 différence (8 lignes de commentaire dans le source) ;
  - `tld_start_items.gd` : 481 lignes de code de part et d'autre, 0 différence (9 lignes de commentaire dans le source).

---

## v1.3.1 — le mode RShift+R ne persiste plus

### Problème constaté

Retour utilisateur sur la v1.3.0 : « la position ne reste pas comme je la présente ». Le dictionnaire `_snap` de `tld_attach.gd` (`{true: SNAP_FLAT, false: SNAP_CLOSEST}` au départ) garde le mode choisi avec **RShift+R** pour toute la session. Pour un objet générique (`flat = false`), le cycle est **Closest point (1) → Origin (2) → Flat (0) → Closest point** ; si l'utilisateur laisse le mode sur **Flat**, l'attache suivante réaligne l'objet sur la normale de la surface (~90°), et sur **Origin** elle le place au point d'impact : la pose tenue n'est plus conservée. Reproduction et analyse : `docs/attach-everything-repro.md`.

### Correctif

- `tld_attach.gd` : nouvelle fonction `_reset_snap(att)` appelée dans `_unhandled_input` (touche **G**) après chaque attache réussie (branche `sits == true` et branche `else`). Elle remet `_snap[false] = ATTACHABLE.SNAP_CLOSEST` **uniquement** si `bool(att.get("flat")) == false` (objets génériques, szelveny).
- Pour ces objets, le mode choisi avec RShift+R ne vaut donc que pour **l'attache en cours** : l'attache suivante repart en Closest point (l'objet garde l'orientation dans laquelle on le tient).
- Les `Attachable` `flat = true` (raklap) ne sont pas touchés : `_snap[true]` garde sa valeur (comportement d'origine, Flat → Closest point → Origin, choix persistant).
- Ce qui reste : si l'on appuie sur RShift+R juste avant G, ce mode s'applique bien à **cette** attache (Origin ou Flat) ; il est simplement oublié après.
- `mod.json` (version `1.3.1`, description), `README.md` (note dans « Utilisation ») et ces docs sont mis à jour ; `tld_start_items.gd` et `tld_attachable.gd` sont inchangés.

### Preuves de compilation et d'empaquetage (v1.3.1)

- **PCK** : `mod.pck` (47 028 octets, SHA-256 `58770da1c3930de3602c38b2b8a373eb24aba3af85ffe7f27308c3c8eaa97f9c`) compilé par GDRE (3 scripts, bytecode 4.8.0, `Compiled: 3 script(s)`) et empaqueté par `pack_mod.ps1` (`Files: 6`) ; `gdre_tools.exe --headless --list-files=mod.pck` liste exactement les 6 mêmes entrées que la v1.3.0 : `res://addons/tld_items/tld_attach.gd.remap`, `tld_attach.gdc`, `tld_attachable.gd.remap`, `tld_attachable.gdc`, `tld_start_items.gd.remap`, `tld_start_items.gdc`.
- **Sources** :
  - `tld_start_items.gd` : 21 380 octets, 628 lignes, SHA-256 `daebed73ca38711d57a3ac3e6b8a1db570b4bf097d69da4e43b5cae5d6ecda1b` (inchangé, identique v1.3.0) ;
  - `tld_attach.gd` : 9 487 octets, 300 lignes (238 lignes de code + 8 lignes de commentaire), SHA-256 `6d8b16f84c6515332e2ec25c5129287048df78c8677c4153b1fe4a32e7f08e05` (UTF-8 sans BOM, fins de ligne LF, tabulations) ;
  - `tld_attachable.gd` : 21 041 octets, 705 lignes (539 lignes de code + 8 lignes de commentaire), SHA-256 `14eae9fa2374f96bcece6bb5427d7b1425ee72668fadaab17d555774124e0c13` (inchangé, identique v1.3.0).
- **`mod.json`** : version `1.3.1`, description complétée (1 326 octets, 8 lignes), SHA-256 `d6a48c4da0828c02dba29378334183058ffece717426eb0be36cb6ae8d37e4f2`.
- **`README.md`** : 11 063 octets, 79 lignes, SHA-256 `ce279357481824195820aa5abc293086410183f7a6eebae9bdb43560cc9b86e4`.
- **Roundtrip depuis le PCK** (`work/attach_ev/v131/rt/`) : extraction OK (`Verified 6 files, no errors detected!`, 6 fichiers extraits), décompilation des trois `.gdc` (`--decompile --bytecode=4.8.0`) OK ; après retrait des commentaires et lignes vides, **0 différence** avec les trois sources :
  - `tld_attach.gd` : 238 lignes de code de part et d'autre, 0 différence (le source compte 8 lignes de commentaire) ;
  - `tld_attachable.gd` : 539 lignes de code de part et d'autre, 0 différence (8 lignes de commentaire) ;
  - `tld_start_items.gd` : 481 lignes de code de part et d'autre, 0 différence (9 lignes de commentaire).
- **Vérification runtime headless** : reportée à la passe combinée v1.3.2 (le jeu de l'utilisateur était ouvert pendant la passe v1.3.1 ; v1.3.1 n'a pas été installée dans `%APPDATA%\TLD` et aucun test runtime n'a été lancé). Détails : `work/attach_ev/v131/NOTES_v131.md`.

---

## v1.3.2 — suivi fluide des objets attachés aux ouvrants

### Symptôme

Retour utilisateur : en **conduisant** avec un objet attaché à une porte, un coffre, un capot ou tout autre ouvrant d'un véhicule, l'objet **saccade** (il avance par petits pas, ~60 Hz) au lieu de suivre la voiture de façon fluide.

### Cause

- Pour une cible « ouvrant », `_target` est un `VehicleOpening` (enfant du `Vehicle`, nœud `VehicleMount`). `VehicleMount._ready()` met `physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF` : `_target.is_physics_interpolated()` est donc `false`.
- Dans `_process` (image d'affichage), la ligne vanille `var on: = _target.get_global_transform_interpolated() if _target.is_physics_interpolated() else _target.global_transform` utilisait alors la transform globale **brute** de l'ouvrant, mise à jour une seule fois par tick physique (60 Hz), tandis que la voiture elle-même est interpolée par le moteur à chaque image. L'objet attaché avançait par paliers → saccade visible en roulant.
- Pour une cible `Vehicle` ou un corps physique, `is_physics_interpolated()` est `true` → `get_global_transform_interpolated()` → suivi déjà fluide (inchangé).

### Correctif (`tld_attachable.gd`)

- Nouvelles variables `_anchor_loc_prev`, `_anchor_loc_now`, `_anchor_loc_ok` (remises à `false` dans `_attach` et `_detach`).
- `_anchor_track()` (appelé dans `_physics_process`, branche `rigid`, après `_keep_rel(tx)`) : pour une cible non interpolée, calcule la transform **locale** de l'ouvrant dans le repère du véhicule porteur (`_carrier_vehicle`) : `loc = veh.global_transform.affine_inverse() * _target.global_transform`. `_anchor_loc_now` = pose de l'ouvrant pour le tick courant, `_anchor_loc_prev` = tick précédent (l'`Attachable` a `process_physics_priority = 100` : le véhicule a déjà été mis à jour dans le tick).
- `_render_target_xf()` (appelé par `_process`, remplace la ligne vanille) :
  - cible interpolée par le moteur → `_target.get_global_transform_interpolated()` (comportement d'origine) ;
  - sinon (`_anchor_loc_ok`) → `vt * loc`, où `vt` est la transform interpolée du véhicule porteur (`veh.get_global_transform_interpolated()`) et `loc` la transform locale de l'ouvrant interpolée entre `_anchor_loc_prev` et `_anchor_loc_now` avec `Engine.get_physics_interpolation_fraction()` (même fraction que le moteur, donc même horloge) ; repli sur `_target.global_transform` si le véhicule porteur est absent ou si la cible n'est pas encore suivie.
  - Ouvrant immobile (porte fermée ou grande ouverte) : `prev == now` → l'objet suit exactement l'interpolation de la voiture. Ouvrant en mouvement (porte qui bascule) : la transform locale est interpolée aussi.
- Portée : seule la transform d'affichage (`_process`) change ; `_physics_process` (physique, `_keep_rel`, collision, sauvegarde) et les cibles `Vehicle` / corps restent inchangés. `Engine.get_physics_interpolation_fraction()` était déjà utilisé dans `_process` pour les objets non `rigid` (`_basis_was.slerp(_basis, ...)`) ; `Transform3D.interpolate_with` est l'API standard de Godot 4.

### Preuves de compilation et d'empaquetage (v1.3.2)

- **PCK** : `mod.pck` (47 924 octets, SHA-256 `b8dfacef6d49417f378669ec1ca381a342634b0d26dd5df1449498a5198fc8e6`) compilé par GDRE (3 scripts, bytecode 4.8.0, `Compiled: 3 script(s)`) et empaqueté par `pack_mod.ps1` (`Files: 6`) ; `gdre_tools.exe --headless --list-files=mod.pck` liste exactement les 6 mêmes entrées que la v1.3.1 : `res://addons/tld_items/tld_attach.gd.remap`, `tld_attach.gdc`, `tld_attachable.gd.remap`, `tld_attachable.gdc`, `tld_start_items.gd.remap`, `tld_start_items.gdc`.
- **Sources** :
  - `tld_start_items.gd` : 21 380 octets, 628 lignes, SHA-256 `daebed73ca38711d57a3ac3e6b8a1db570b4bf097d69da4e43b5cae5d6ecda1b` (inchangé, identique v1.3.1) ;
  - `tld_attach.gd` : 9 487 octets, 300 lignes (238 lignes de code + 8 lignes de commentaire), SHA-256 `6d8b16f84c6515332e2ec25c5129287048df78c8677c4153b1fe4a32e7f08e05` (inchangé, identique v1.3.1, contient `_reset_snap`) ;
  - `tld_attachable.gd` : 22 639 octets, 745 lignes (570 lignes de code + 13 lignes de commentaire), SHA-256 `9a8928b3eafe1d50b111856d065ee69aaba9277f6125c3b3c674813af3c660cb` (UTF-8 sans BOM, fins de ligne LF, tabulations).
- **`mod.json`** : version `1.3.2`, description complétée (1 456 octets, 8 lignes), SHA-256 `08f792cbb453944d9101361cbc3a9efe23aa7152e5df14e2caea588b1a2187da`.
- **`README.md`** : 12 350 octets, 83 lignes, SHA-256 `f1a1b20972975acf3ed94dba9bae11b04c19e249a8bdff8be46ef69a01c23e1d`.
- **Roundtrip depuis le PCK** (`work/attach_ev/v132/rt/`) : extraction OK (`Verified 6 files, no errors detected!`, 6 fichiers extraits), décompilation des trois `.gdc` (`--decompile --bytecode=4.8.0`) OK ; après retrait des commentaires et lignes vides, **0 différence** avec les trois sources :
  - `tld_attach.gd` : 238 lignes de code de part et d'autre, 0 différence (le source compte 8 lignes de commentaire) ;
  - `tld_attachable.gd` : 570 lignes de code de part et d'autre, 0 différence (13 lignes de commentaire dans le source) ;
  - `tld_start_items.gd` : 481 lignes de code de part et d'autre, 0 différence (9 lignes de commentaire dans le source).
- **Non testé en runtime ici** : compilation, empaquetage et roundtrip uniquement (pas d'installation ni de lancement du jeu dans cette passe) ; le rendu fluide en jeu reste à confirmer visuellement.

---

## v1.3.3 — ceinture et bretelles : collisions véhicule / objet attaché

### Symptôme

Retour utilisateur en jeu réel : la voiture « s'envole » encore lorsqu'un objet est attaché à une porte (ou à une autre partie), alors que les tests headless précédents ne reproduisaient pas le problème. Autrement dit, dans certaines conditions de jeu, l'exception de collision avec le véhicule ou l'exclusion des raycasts de roues posées en v1.2.0 / v1.3.0 ne reste pas active pendant toute la durée de l'attache : un autre système du jeu peut retirer l'exception de collision (`remove_collision_exception_with`), enlever le RID du corps de `_ray_exclude`, ou dégeler le corps attaché.

### Correctif (`tld_attachable.gd`)

- Nouvelles variables `_had_no_cargo` et `_had_never_parked` : état des métas `no_cargo` / `never_parked` sur le corps juste avant l'attache.
- `_ignore_vehicle(veh)` : si `veh` est un `PhysicsBody3D`, réaffirme l'exception de collision entre le corps attaché et `veh` (`add_collision_exception_with` si elle est absente) et s'assure que le RID du corps figure dans `veh._ray_exclude` (ajout sans doublon).
- `_keep_off_tick()` : appelé en **première instruction de la branche `if rigid:`** de `_physics_process`, à chaque tick physique tant que l'objet est attaché :
  - pour la cible `_target` : remonte au véhicule porteur (`_carrier_vehicle`) et appelle `_ignore_vehicle` ;
  - pour le corps du bas `_far` (objet posé sur un autre objet déjà attaché au véhicule) : réaffirme l'exception avec `_far` et applique `_ignore_vehicle` au véhicule porteur de `_far` ;
  - si le corps n'est plus gelé (`not body.freeze`) : le regèle en mode cinématique (`FREEZE_MODE_KINEMATIC`), remet `freeze = true` et annule `linear_velocity` / `angular_velocity`.
  Un objet tenu (`carried_by`) est détaché avant (le `detach()` de `_physics_process` précède la branche `rigid`), il n'est donc jamais regelé à tort.
- `_attach` : avant `_link()`, mémorise `_had_no_cargo = body.has_meta(&"no_cargo")` et `_had_never_parked = body.has_meta(&"never_parked")` puis pose `no_cargo = true` et `never_parked = true` sur le corps : tant que l'objet est attaché, il est ignoré par la détection cargo (`vehicle.gd::_find_cargo`, `vehicle_cargo.gd`) et par le parking (`save_transform.gd`), qui ne peuvent donc plus le dégeler ni le « garer » sous la voiture.
- `_detach` : dans `if body:`, après `remove_meta(&"carry_layers")`, retire `no_cargo` / `never_parked` uniquement si l'objet ne les avait pas avant l'attache (l'état antérieur est restauré).
- `tld_attach.gd` et `tld_start_items.gd` sont inchangés.

### Effet attendu

- Même si un système du jeu retire l'exception de collision, sort le RID de `_ray_exclude` ou dégèle le corps pendant l'attache, `_keep_off_tick` rétablit l'état protecteur au tick physique suivant : la roue ne peut plus prendre l'objet attaché pour le sol plus d'un tick, et l'objet reste solidaire de sa cible.
- Les métas `no_cargo` / `never_parked` empêchent en amont les systèmes cargo / parking de toucher à l'objet attaché.

### Preuves de compilation et d'empaquetage (v1.3.3)

- **PCK** : `mod.pck` (48 916 octets, SHA-256 `bffb214fa46ea625a33ea50fe0b34a3f5fc4d0fc82fbd3536619cc335353e3a4`) compilé par GDRE (3 scripts, bytecode 4.8.0, `Compiled: 3 script(s)`) et empaqueté par `pack_mod.ps1` (`Files: 6`) ; `gdre_tools.exe --headless --list-files=mod.pck` liste exactement les 6 mêmes entrées que la v1.3.2 : `res://addons/tld_items/tld_attach.gd.remap`, `tld_attach.gdc`, `tld_attachable.gd.remap`, `tld_attachable.gdc`, `tld_start_items.gd.remap`, `tld_start_items.gdc`.
- **Sources** :
  - `tld_start_items.gd` : 21 380 octets, 628 lignes, SHA-256 `daebed73ca38711d57a3ac3e6b8a1db570b4bf097d69da4e43b5cae5d6ecda1b` (inchangé, identique v1.3.2) ;
  - `tld_attach.gd` : 9 487 octets, 300 lignes (238 lignes de code + 8 lignes de commentaire), SHA-256 `6d8b16f84c6515332e2ec25c5129287048df78c8677c4153b1fe4a32e7f08e05` (inchangé, identique v1.3.2, contient `_reset_snap`) ;
  - `tld_attachable.gd` : 24 404 octets, 790 lignes (606 lignes de code + 18 lignes de commentaire), SHA-256 `8bbf3f1ce1b5c67d28d23899eb064f9edbeebb2b4fc8afa8e29df3d66390ad7f` (UTF-8 sans BOM, fins de ligne LF, tabulations ; +45 lignes par rapport à la v1.3.2 : 36 de code, 5 de commentaire, 4 vides).
- **`mod.json`** : version `1.3.3`, description complétée (1 659 octets, 8 lignes), SHA-256 `5477b3dad0e415fdb75115f8effeff48735c572df1769c9e05143dc469882ae3`.
- **`README.md`** : 14 293 octets, 93 lignes, SHA-256 `546017910373d1302fb8818a5470342ce16d710eeee9bb7efe3c7d4f5eae6fb9`.
- **Roundtrip depuis le PCK** (`work/attach_ev/v133/rt/`) : extraction OK (`Verified 6 files, no errors detected!`, 6 fichiers extraits), décompilation des trois `.gdc` (`--decompile --bytecode=4.8.0`) OK ; après retrait des commentaires et lignes vides, **0 différence** avec les trois sources :
  - `tld_attach.gd` : 238 lignes de code de part et d'autre, 0 différence (8 lignes de commentaire dans le source) ;
  - `tld_attachable.gd` : 606 lignes de code de part et d'autre, 0 différence (18 lignes de commentaire dans le source, dont 5 nouvelles) ;
  - `tld_start_items.gd` : 481 lignes de code de part et d'autre, 0 différence (9 lignes de commentaire dans le source).
- **Installation** : les 6 fichiers ont été copiés dans `%APPDATA%\TLD\mods\attach_everything\` (qui contenait la v1.3.0) et vérifiés identiques au dépôt (SHA-256) ; `override.cfg` intact (65 octets, `84b7b48d692f205da8f01cf39a9d0898cf10e3f1a41dbe630b009ccac982ee2a`).
- **Vérification runtime (passe combinée v1.3.1 + v1.3.2 + v1.3.3)** : **non exécutée** — le vrai jeu de l'utilisateur (`C:\Program Files (x86)\Steam\steamapps\common\The Long Drive\TheLongDrive.exe`, PID 30368, lancé à 19:06:23) était ouvert pendant toute la fenêtre d'attente de 90 s ; le test headless n'a donc pas été lancé et aucun fichier de test n'a été déposé dans `%APPDATA%\TLD`. Le script de test est prêt (`work/attach_ev/v133/attach_ev_test133/main.gd`, compile sans erreur en bytecode 4.8.0). Détails : `docs/attach-everything-test.md` (Passe 5).
- **Session réelle de l'utilisateur** : le `mod_loader.log` de 19:06:24 indique `Mod 'attach_everything' (Attach Everything v1.3.3) chargé [1/1]` — la v1.3.3 est la version active dans la partie en cours.

---

## v1.3.4 — mains vides : G détache l'objet attaché le plus proche du centre de l'écran

### Problème

Une fois un objet attaché (voiture, mur, sol, autre objet), il n'existait aucun moyen direct de le détacher sans le reprendre : avec les mains vides, la touche **G** (`tld_grab`) ne faisait rien (le flux d'attache de `tld_attach.gd::_unhandled_input` sortait dès que `_held_attachable()` était `null`). La v1.4.0 (aim assist + `E Detach`) a été rejetée ; la demande est un geste minimal : **mains vides, G détache l'objet attaché le plus proche du centre de l'écran**.

### Solution

Uniquement dans `src/addons/tld_items/tld_attach.gd` (le reste de la v1.3.3 est conservé tel quel ; `tld_attachable.gd` et `tld_start_items.gd` inchangés) :

- **Constantes (lignes 10-11)** : `DETACH_REACH: = 2.8` (portée en mètres le long du rayon) et `DETACH_ANGLE: = 0.26` (demi-angle du cône, ~15°).
- **`_unhandled_input` (lignes 204-212)** : quand `held == null` (mains vides) et que l'interacteur ne tient rien (`it == null or it.get("held") == null`), appelle `_detach_nearest()` ; si un objet est trouvé, `target.call("detach")` puis `set_input_as_handled()`. Le reste de la fonction (flux d'attache G avec objet en main, rayon caméra, `_opening_of`, `attach_to`, `_reset_snap`) est inchangé.
- **`_detach_nearest()` (lignes 313-317)** : caméra 3D du viewport → `_detach_from_ray(cam.global_position, - cam.global_basis.z.normalized())`.
- **`_detach_from_ray(eye, dir)` (lignes 320-344)** : parcourt le groupe `tld_attachable`, ne garde que les nœuds `attached == true` dont le `body` est un `RigidBody3D` valide et dans l'arbre ; calcule la boîte englobante monde `_attached_box(body)` puis le point de cette boîte le plus proche du rayon `_box_closest(box, eye, d)` → `(along, perp)` ; garde `0.05 <= along <= DETACH_REACH` et `atan2(perp, along) <= DETACH_ANGLE` ; choisit le plus petit angle (à 0,01 rad près, le plus proche le long du rayon).
- **`_attached_box(b)` (lignes 347-364, statique)** : AABB monde fusionnée des `MeshInstance3D` visibles avec mesh (`mi.global_transform * mi.get_aabb()`, descendants inclus) et des `CollisionShape3D` actifs (`cs.global_transform * cs.shape.get_debug_mesh().get_aabb()`). Boîte de taille nulle → objet ignoré.
- **`_box_closest(box, eye, dir)` (lignes 367-381, statique)** : projections alternées (10 itérations, arrêt à 0,0005) entre le rayon de visée `eye + dir * s` et l'AABB : `p = eye + dir * s`, `q = clamp(p, box)`, `s = (q - eye).dot(dir)` ; retourne `Vector2(along, perp)` où `along` = distance le long du rayon du point de la boîte le plus proche et `perp` = distance perpendiculaire au rayon. Si le rayon traverse la boîte, le point convergé est dans la boîte et `perp ≈ 0` (l'objet peut donc ne pas être exactement sous le réticule, ou être masqué par la carrosserie : aucun raycast physique n'est fait).

```gdscript
const DETACH_REACH: = 2.8
const DETACH_ANGLE: = 0.26

# dans _unhandled_input :
	var held: = _held_attachable()
	if held == null:
		# Attach Everything (v1.3.4) : mains vides, G detache l'objet attache le plus proche du centre de l'ecran.
		if it == null or it.get("held") == null:
			var target: = _detach_nearest()
			if target != null:
				target.call("detach")
				get_viewport().set_input_as_handled()
		return

# Attach Everything (v1.3.4) : mains vides, G detache l'objet attache dont la boite est la plus proche du
# centre de l'ecran (rayon de visee), dans la portee DETACH_REACH et un cone DETACH_ANGLE (~15 deg).
func _detach_nearest() -> Node:
	var cam: = get_viewport().get_camera_3d()
	if cam == null:
		return null
	return _detach_from_ray(cam.global_position, - cam.global_basis.z.normalized())


func _detach_from_ray(eye: Vector3, dir: Vector3) -> Node:
	var d: = dir.normalized()
	var best: Node = null
	var best_ang: = DETACH_ANGLE
	var best_along: = INF
	for a: Node in get_tree().get_nodes_in_group(&"tld_attachable"):
		if bool(a.get("attached")) == false:
			continue
		var b: = a.get("body") as RigidBody3D
		if b == null or not is_instance_valid(b) or not b.is_inside_tree():
			continue
		var box: = _attached_box(b)
		if box.size.length_squared() < 1e-10:
			continue
		var hit: = _box_closest(box, eye, d)
		if hit.x < 0.05 or hit.x > DETACH_REACH:
			continue
		var ang: = atan2(hit.y, hit.x)
		if ang > DETACH_ANGLE:
			continue
		if best == null or ang < best_ang - 0.01 or (ang <= best_ang + 0.01 and hit.x < best_along):
			best = a
			best_ang = ang
			best_along = hit.x
	return best


static func _attached_box(b: RigidBody3D) -> AABB:
	var box: = AABB()
	var first: = true
	for n in b.find_children("*", "MeshInstance3D", true, false):
		var mi: = n as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var bb: = mi.global_transform * mi.get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	for c in b.get_children():
		var cs: = c as CollisionShape3D
		if cs == null or cs.shape == null or cs.disabled:
			continue
		var cb: = cs.global_transform * cs.shape.get_debug_mesh().get_aabb()
		box = cb if first else box.merge(cb)
		first = false
	return box


static func _box_closest(box: AABB, eye: Vector3, dir: Vector3) -> Vector2:
	var s: = (box.get_center() - eye).dot(dir)
	var q: = box.get_center()
	for i in 10:
		var p: = eye + dir * s
		q = Vector3(clampf(p.x, box.position.x, box.end.x), clampf(p.y, box.position.y, box.end.y), clampf(p.z, box.position.z, box.end.z))
		var ns: = (q - eye).dot(dir)
		if absf(ns - s) < 0.0005:
			s = ns
			break
		s = ns
	var v: = q - eye
	var along: = v.dot(dir)
	var perp: = (v - dir * along).length()
	return Vector2(along, perp)
```

### Comportement

- **Mains vides, G** (`tld_grab`) : détache l'objet attaché éligible dont la boîte est la plus proche du centre de l'écran (typiquement celui qui est visé, même s'il n'est pas exactement sous le réticule ou s'il est masqué par la carrosserie / un ouvrant), dans un rayon de 2,8 m et un cône de 0,26 rad (~14,9°) autour du rayon de la caméra. Détachement par le chemin normal (`target.call("detach")` → `Attachable.detach()` → `_detach()`, `_touch_again`, restauration collision / masque / gel, retrait de `no_cargo` / `never_parked` posés en v1.3.3).
- **G avec un objet en main** : attache comme avant (inchangé).
- **Aucun objet attaché dans la portée et le cône** : rien ne se passe (pas de `set_input_as_handled`, l'événement reste disponible).
- Départage : angle strictement plus petit (marge 0,01 rad) ; à angle équivalent, `along` le plus petit (objet le plus proche).

### Ce qui n'est PAS fait (choix minimal demandé)

- Pas de prompt HUD, pas de nouvelle action : aucun changement de l'`Interactor` ni du HUD.
- Pas d'aim assist, pas d'action `Usable`, pas de touche E.
- `tld_attachable.gd` et `tld_start_items.gd` inchangés vs v1.3.3 ; le PCK contient toujours exactement 3 scripts (aucun `alapok_character/interactor.gd`, dossier `src\addons\alapok_character` absent).

### Limites

- **Main occupée = Attach** : objet en main (ou `Interactor.held` non nul), G attache ; le détachement par G ne s'applique que mains vides.
- **Pas de test d'occlusion** : la boîte de l'objet est comparée au rayon sans raycast ; un objet attaché hors du champ mais dans le cône de 15° et à moins de 2,8 m peut être détaché avant un autre pourtant visible (c'est l'angle de la boîte qui départage).
- **Boîte englobante** (meshes visibles + colliders) : un objet allongé (boîte large) a un angle minimal plus petit qu'attendu ; un objet sans mesh ni collider est ignoré.
- **Portée / cône fixes** : 2,8 m et 0,26 rad ne dépendent pas de l'objet ; un objet attaché plus loin n'est pas détachable par G (le reprendre à la main reste possible comme avant, ou le comportement natif du raklap).
- **Plusieurs objets** : seul le meilleur candidat est détaché par appui (pas de détachement en chaîne) ; un nouvel appui sur G détache le suivant.
- **Non testé en jeu ici** : compilation, empaquetage et roundtrip uniquement ; le ressenti en jeu (choix de l'objet, distance) reste à valider en runtime.

### Preuves de compilation et d'empaquetage (v1.3.4)

- **Sauvegarde préalable de la v1.3.3** : `work\attach_ev\backup_mod_v133\` (6 fichiers + `manifest_sha256.txt` + `NOTE.txt`, copie vérifiée identique aux SHA-256 d'origine).
- **PCK** : `mod.pck` (51 028 octets, SHA-256 `ece0552c7f58e3b64955c5f340a193f37d87d976147bde2897223bbc284450a7`) compilé par GDRE (3 scripts, bytecode 4.8.0, `Compiled: 3 script(s)`) et empaqueté par `pack_mod.ps1` (`Files: 6`) ; `gdre_tools.exe --headless --list-files=mod.pck` liste exactement les 6 entrées : `res://addons/tld_items/tld_attach.gd.remap`, `tld_attach.gdc`, `tld_attachable.gd.remap`, `tld_attachable.gdc`, `tld_start_items.gd.remap`, `tld_start_items.gdc`.
- **Sources** :
  - `tld_start_items.gd` : 21 380 octets, 628 lignes, SHA-256 `daebed73ca38711d57a3ac3e6b8a1db570b4bf097d69da4e43b5cae5d6ecda1b` (inchangé, identique v1.3.3) ;
  - `tld_attach.gd` : 12 175 octets, 381 lignes (308 lignes de code + 11 lignes de commentaire + 62 vides), SHA-256 `e7736e0cbbba90cee984aa52542738081e74f67a019e3fd67a1a1a60f5723a2a` (UTF-8 sans BOM, fins de ligne LF, tabulations ; +81 lignes par rapport à la v1.3.3 : 70 de code, 3 de commentaire, 8 vides) ;
  - `tld_attachable.gd` : 24 404 octets, 790 lignes (606 lignes de code + 18 lignes de commentaire), SHA-256 `8bbf3f1ce1b5c67d28d23899eb064f9edbeebb2b4fc8afa8e29df3d66390ad7f` (inchangé, identique v1.3.3).
- **`mod.json`** : version `1.3.4`, description complétée (1 799 octets, 8 lignes), SHA-256 `678f6378c6cb832c9c7df08e440765f7426ee0219d384c7cf3aad7bc2949effd`.
- **`README.md`** : 16 327 octets, 103 lignes, SHA-256 `3749965d030ab7eb8dfb19a6fa8c0fb57ef5fe6d23436150da251c92a35a0312`.
- **Roundtrip depuis le PCK** (`work/attach_ev/v134/rt/`) : extraction OK (`Verified 6 files, no errors detected!`, 6 fichiers extraits), décompilation des trois `.gdc` (`--decompile --bytecode=4.8.0`) OK ; après retrait des commentaires et lignes vides, **0 différence** avec les trois sources :
  - `tld_attach.gd` : 308 lignes de code de part et d'autre, 0 différence (11 lignes de commentaire dans le source) ;
  - `tld_attachable.gd` : 606 lignes de code de part et d'autre, 0 différence (18 lignes de commentaire dans le source) ;
  - `tld_start_items.gd` : 481 lignes de code de part et d'autre, 0 différence (9 lignes de commentaire dans le source).
- **Installation / runtime** : non effectués dans cette passe (aucune écriture dans `%APPDATA%\TLD`, aucun lancement du jeu) ; notes de passe : `work/attach_ev/v134/NOTES_v134.md`.

---

## v1.4.0 — interaction : aim assist sur les objets attachés + E Detach

### Problème

Retour utilisateur en jeu réel : un objet attaché sur une carrosserie ou un ouvrant de voiture (ex. un grattoir à givre sur le capot ou le coffre) affiche la commande d'ouverture du véhicule (« Open the … ») au lieu de sa propre interaction. Le rayon de visée de l'`Interactor` (`_update_target`, `PhysicsUtil.raycast_dir`) traverse le petit collider de l'objet — ou l'objet est enfoncé dans la carrosserie — et touche d'abord la boîte de collision du véhicule ou de l'ouvrant : `found` devient `_usable_from(hit.collider)` du véhicule, jamais l'objet attaché. Par ailleurs, un objet attaché n'offre aucune action `Usable` : seule la reprise **F** (Pick up) ou le comportement natif du raklap permettait de le décrocher.

### Solution

Deux ajouts complémentaires :

1. **Aim assist dans l'`Interactor`** — quatrième script surchargé : `res://addons/alapok_character/interactor.gd`, copie verbatim de `work/game-src/addons/alapok_character/interactor.gd` (1 152 lignes, 36 348 octets) avec un seul ajout : 2 constantes, 2 fonctions et 2 lignes dans `_update_target`.
2. **Action `Usable` « Detach » sur l'objet attaché** — dans `tld_attachable.gd` : tant que l'objet est attaché, un nœud `Usable` nommé `AEDetach` est enfant du corps ; **E** affiche `Detach` et détache l'objet sur place, **F** reste `Pick up` (méta `pick_up_parent`).

### Correctif (`tld_attachable.gd`)

- **Constantes et variables (lignes 70-76)** : `AE_DETACH_NAME = &"AEDetach"`, `AE_USABLE = preload("res://addons/alapok_character/usable.gd")`, `_box: AABB`, `_box_ok: bool`, `_detach_use: Node`.
- **`_ready()` (lignes 104-105)** : le bloc existant qui parcourt les `MeshInstance3D` du corps mémorise désormais la boîte englobante locale : `_box = box`, `_box_ok = not first`, juste après le calcul de `_com`.
- **`ae_box() -> AABB`** (lignes 109-135) : renvoie `_box` si `_box_ok`, sinon la recalcule — `AABB` fusionnée des meshes (`_rel(mi) * mi.get_aabb()`, même parcours que `_ready`), et si le corps n'a aucun mesh, des `CollisionShape3D` (`cs.transform * cs.shape.get_debug_mesh().get_aabb()`) — puis la mémorise. `AABB()` (taille nulle) si rien n'est trouvé.
- **`_detach_usable_add()`** (lignes 138-153) : crée un `Usable` (`AE_USABLE.new()`), le nomme `AEDetach`, règle `mode = Usable.Mode.PRESS`, `text = "Detach"`, `cooldown = 0.25`, `enabled = true`, `saveable = false`, `accept_held_key = false`, pose la méta `pick_up_parent = true`, connecte le signal `used` à `_on_detach_used`, l'ajoute comme enfant du corps. Idempotent (retourne si `_detach_use` est déjà valide).
- **`_detach_usable_remove()`** (lignes 156-162) : retire l'enfant (`remove_child`) puis `queue_free()` ; `_detach_use = null`.
- **`_on_detach_used(_by: Node)`** (lignes 165-167) : `if attached: detach()` — le détachement passe par le chemin normal (`detach()` → `_detach()`, `_touch_again`, restauration collision/masque/gel, `_link`, restauration `no_cargo` / `never_parked`).
- **`_attach`** : `add_to_group(&"ae_attached")` juste après `attached = true` (ligne 233) ; `_detach_usable_add()` à la toute fin, après `_link()` (ligne 273).
- **`_detach`** : `remove_from_group(&"ae_attached")` juste après `attached = false` (ligne 455) ; `_detach_usable_remove()` dans `if body:`, juste après `body.remove_meta(&"carry_layers")` (ligne 473).
- Le reste du script est identique à la v1.3.3.

### Correctif (`interactor.gd`)

- **Constantes** (lignes 366-367) : `AE_MARGIN = 0.08` (tolérance de 8 cm autour de la boîte), `AE_SUNK = 0.2` (20 cm derrière le point d'impact vanilla).
- **`_ae_attached(eye, dir, hit) -> Node`** (lignes 370-405), appelée dans `_update_target()` :
  - retourne `null` si le joueur tient un objet (`held != null`) : mains vides uniquement ;
  - `d_hit` = distance du point d'impact vanilla à l'œil (`INF` si `hit` est vide ou sans `position`) ; `far = minf(reach, d_hit + AE_SUNK)` : l'objet doit être touché dans la portée et au plus 20 cm derrière le point d'impact vanilla (ce qui couvre un objet enfoncé dans la carrosserie dont le collider est traversé) ;
  - parcourt le groupe `ae_attached`, ignore les nœuds non attachés (`attached`), sans `body` valide / hors arbre / tenu, portant la méta `carried_by` ou sans `ae_box()` ; récupère `box = ae_box()` (repli : cube de 24 cm centré, `Vector3(-0.12, -0.12, -0.12)` / `0.24`, si `box.size.length_squared() < 1e-08`) ;
  - `_ae_box_t(box, b.global_transform, eye, dir, AE_MARGIN)` teste le rayon dans le repère local du corps contre la boîte élargie de `margin` (méthode des slabs, `tmin / llen` pour revenir en unités monde) ; garde la plus petite distance `t` parmi celles `<= far` ;
  - `_usable_from(best_b)` : la cible renvoyée est le `Usable` `AEDetach` (ou à défaut l'objet lui-même) ; `null` si aucun ;
  - **siège** : si le joueur est assis (`controller.mode == SEATED`, `controller.seat` valide) et que l'objet n'est pas dans le véhicule du siège (`_in_vehicle`), la règle de portée vanilla s'applique : `_reached_out(eye, eye + dir * best_t)` doit être vrai, sinon `null`.
- **`_ae_box_t(box, xf, o, d, margin) -> float`** (lignes 408-439, statique) : passe le rayon dans le repère local (`xf.affine_inverse()`), `INF` si la direction locale est nulle ou si le rayon manque la boîte, sinon distance monde `tmin / llen`.
- **`_update_target()`** (lignes 614-616) : juste après le bloc `SEATED` et juste avant `if held != null and found is RigidBody3D and not found.has_method("interact") and not found.has_method("use_press"):` :

```gdscript
	var assisted: Node = _ae_attached(ray[0], (ray[1] as Vector3).normalized(), hit)
	if assisted != null:
		found = assisted
```

  L'objet attaché visé remplace donc `found` (le collider du véhicule / de l'ouvrant) ; la suite vanilla s'exécute inchangée : `hose_pinned` (si le groupe existe), `aim_thin` (seulement si `found == null`), `aim_mesh` (groupe du véhicule, qui peut encore écraser `found`), filtres `outside_only` / `_lid_over`, puis la règle `SEATED` finale (déjà satisfaite par le test de `_ae_attached`, même critère `_reached_out`).
- Le reste du script est identique à l'original vanilla.

### Comportement en jeu

- **Mains vides**, viser un objet attaché (même collé sur une portière, un capot, un coffre) : le HUD affiche `E  Detach` sur l'objet ; `E` appelle `Usable.start()` → signal `used` → `detach()` : l'objet se décroche sur place et retombe sous la physique normale (collision/masque restaurés, gel levé, `_touch_again` retire le RID de `_ray_exclude` et l'exception avec le véhicule).
- **`F  Pick up`** reste disponible : le `Usable` porte `pick_up_parent = true`, la branche `action_pick_up` de l'`Interactor` (`target is Usable and target.has_meta(&"pick_up_parent") and target.get_parent() is RigidBody3D and _can_carry(...)`) appelle `pick_up(parent)` ; la reprise pose `carried_by` sur le corps, ce qui détache l'objet via `tld_attachable._physics_process` (`if body.has_meta(&"carried_by"): detach()`).
- L'action `AEDetach` n'existe que sur un objet attaché : créée dans `_attach`, supprimée dans `_detach` ; `saveable = false` (jamais sauvegardée ni restaurée) ; `accept_held_key = false` (pas de déclenchement en maintenant E) ; `cooldown = 0.25` s. Même quand le rayon vanilla touche directement le collider du corps, `_usable_from(body)` renvoie déjà le premier enfant `Usable` du corps, donc `E Detach` fonctionne aussi sans aim assist.
- **Portée** : le groupe `ae_attached` est alimenté par `tld_attachable._attach` — tous les objets avec `Attachable` (génériques du mod, raklap, szelveny, `ATTACH_AT_START`, tournevis `Stuck`) en bénéficient, quel que soit leur `flat`.
- **En voiture (siège)** : un objet dont le corps porte `attached_to` == véhicule du siège (`_in_vehicle`) reste ciblable sans test de portée ; sinon `_reached_out` s'applique (un objet attaché à un ouvrant a `attached_to` = l'ouvrant, pas le véhicule : il doit être atteignable).

### Limites

- **20 cm derrière le point d'impact** : un objet caché derrière une paroi fermée éloignée du point d'impact vanilla (ex. au fond d'un coffre fermé, ou de l'autre côté d'une portière) n'est pas atteint ; le rayon doit traverser la boîte de l'objet élargie de 8 cm.
- **Mains vides uniquement** : en tenant un objet, l'aim assist est inactif (`_ae_attached` retourne `null` immédiatement).
- **Priorité** : l'aim assist s'applique après le calcul vanilla de `found` et avant `hose_pinned` / `aim_thin` / `aim_mesh` ; `aim_mesh` (groupe du véhicule) peut encore reprendre la main. Les filtres `outside_only` / `_lid_over` s'appliquent ensuite à la cible assistée (le `Usable` `AEDetach`, dont le parent est le corps — sans `outside_only`).
- **Autre `Usable` déjà présent sur le corps** : `_usable_from` (vanilla) renvoie le **premier** enfant `Usable` du corps ; si un objet attaché porte déjà un autre `Usable` enfant, c'est lui qui sera ciblé plutôt que `AEDetach`.
- **`preload` de `usable.gd`** : `tld_attachable.gd` fait `preload("res://addons/alapok_character/usable.gd")` et type `Usable` ; ces deux éléments existent dans le PCK de base du jeu 4.8 (le script vanilla `interactor.gd` référence déjà `Usable`). Si une mise à jour du jeu déplaçait `usable.gd`, le preload échouerait.
- **Boîte englobante** : `ae_box()` utilise les meshes (`MeshInstance3D`, AABB locale de chaque mesh), sinon les colliders ; un objet sans mesh ni collider retombe sur un cube de 24 cm dans l'`Interactor`. Une boîte large (objet allongé) rend la zone de ciblage plus large que l'objet réel.
- **Non testé en jeu ici** : compilation, empaquetage et roundtrip uniquement ; le ressenti en jeu (ciblage, appui E, retombée, reprise F) reste à valider en runtime.

### Preuves de compilation et d'empaquetage (v1.4.0)

- **PCK** : `mod.pck` (84 312 octets, SHA-256 `afaeecf82b55305e68d271a17eba1c0f6ad8a1f986b01f7cbf19f3fa891a8f8f`) compilé par GDRE (4 scripts, bytecode 4.8.0, `Compiled: 4 script(s)`) et empaqueté par `pack_mod.ps1` (`Files: 8`) ; `gdre_tools.exe --headless --list-files=mod.pck` liste exactement 8 entrées : `res://addons/alapok_character/interactor.gd.remap`, `res://addons/alapok_character/interactor.gdc`, `res://addons/tld_items/tld_attach.gd.remap`, `res://addons/tld_items/tld_attach.gdc`, `res://addons/tld_items/tld_attachable.gd.remap`, `res://addons/tld_items/tld_attachable.gdc`, `res://addons/tld_items/tld_start_items.gd.remap`, `res://addons/tld_items/tld_start_items.gdc`.
- **Sources** :
  - `tld_start_items.gd` : 21 380 octets, 628 lignes, SHA-256 `daebed73ca38711d57a3ac3e6b8a1db570b4bf097d69da4e43b5cae5d6ecda1b` (inchangé, identique v1.3.3) ;
  - `tld_attach.gd` : 9 487 octets, 300 lignes (238 lignes de code + 8 lignes de commentaire), SHA-256 `6d8b16f84c6515332e2ec25c5129287048df78c8677c4153b1fe4a32e7f08e05` (inchangé, identique v1.3.3) ;
  - `tld_attachable.gd` : 26 498 octets, 864 lignes (668 lignes de code + 22 lignes de commentaire), SHA-256 `cbd1762b04b8dee4b48673598debb57812412a8a3300dd0946c2f719db4654fc` (UTF-8 sans BOM, fins de ligne LF, tabulations ; +74 lignes par rapport à la v1.3.3 : 62 de code, 4 de commentaire, 8 vides) ;
  - `interactor.gd` : 38 780 octets, 1 233 lignes (934 lignes de code + 2 lignes de commentaire), SHA-256 `f2374845c60253dcb2b0e1e095a352091eb9bcdb69985adda41800ec5622f542` (copie de l'original 1 152 lignes, 36 348 octets, SHA-256 `f623c4e653db551cd8d7c068efb3e04177589a989d1c4f9dce5bfff86726427a` + 81 lignes : 73 de code, 2 de commentaire, 6 vides).
- **Écarts de forme par rapport au patch nominal** (nécessaires au roundtrip 0 différence) : signatures `-> void :` (espace avant les deux-points, style du fichier ; GDRE décompile toujours `-> void :`) ; `AE_SUNK: = 0.2` (GDRE décompile `0.20` en `0.2`) ; le `preload` de `usable.gd` et le typage `Usable` compilent et se décompilent tels quels (repli `load()` inutile).
- **`mod.json`** : version `1.4.0`, description complétée (1 889 octets, 8 lignes), SHA-256 `c7a82ec6a8e3370e38839fa742d140e22b8211481218d09d308e0212aecdd33d`.
- **`README.md`** : 18 609 octets, 108 lignes, SHA-256 `4f3c7722707e916ec2a1500ff309e46687f6aa6eb06afd712954847684d61805`.
- **Roundtrip depuis le PCK** (`work/attach_ev/v140/rt/`) : extraction OK (`Verified 8 files, no errors detected!`, 8 fichiers extraits), décompilation des quatre `.gdc` (`--decompile --bytecode=4.8.0`) OK ; après retrait des commentaires et lignes vides, **0 différence** avec les quatre sources :
  - `interactor.gd` : 934 lignes de code de part et d'autre, 0 différence (2 lignes de commentaire dans le source) ;
  - `tld_attach.gd` : 238 lignes de code de part et d'autre, 0 différence (8 lignes de commentaire) ;
  - `tld_attachable.gd` : 668 lignes de code de part et d'autre, 0 différence (22 lignes de commentaire) ;
  - `tld_start_items.gd` : 481 lignes de code de part et d'autre, 0 différence (9 lignes de commentaire).
- **Installation / runtime** : non effectués dans cette passe (aucune installation dans `%APPDATA%\TLD`, aucun lancement du jeu) ; le test en jeu est décrit dans `docs/attach-everything-test.md`.

---

## Correctif v1.2.0 — collision avec la roue / le véhicule porteur

### Symptôme rapporté

En attachant un objet à une voiture près d'une roue (ou sur une roue / une pièce de la voiture), la voiture s'envole dès que la physique tourne : l'objet attaché et la roue semblent « collisionner » sans cesse.

### Cause réelle

- Dans `work/game-src/addons/alapok_vehicle/vehicle.gd`, les roues ne sont pas des corps physiques en contact : `_wheels(dt)` (ligne 1991 et suivantes) lance pour chaque roue un raycast de suspension avec la requête persistante `_wheel_q` :
  - `collision_mask = Layers.WORLD | Layers.PROPS | Layers.VEHICLES` (ligne 2048) ;
  - `exclude = _ray_exclude` (ligne 2050), tableau initialisé à `[get_rid()]` (ligne 289, le véhicule lui-même) auquel les pièces du véhicule ajoutent leur propre RID. Le raycast distant `q2` (lignes 2076-2078) et le rayon de `exit_position` (lignes 411-412) utilisent le même `_ray_exclude`. `_wheel_q.exclude` est réaffecté à `_ray_exclude` à chaque appel de `_wheels()` : un RID ajouté au tableau est donc vu au plus tard à l'image physique suivante.
- Quand le rayon touche un collider (`hit_body`), il est traité comme le sol : `dist`, `compression`, `contact`, `ground_normal`, `ground_body` (lignes 2084-2095), puis les forces de suspension et de grip en découlent.
- Côté mod, `tld_attachable._attach` fige l'objet attaché (`freeze`, `FREEZE_MODE_KINEMATIC`, `collision_mask = 0`) mais, pour un `Attachable` `sits`, lui laisse sa couche `PROPS | INTERACT` (`body.collision_layer = _layers if _layers != 0 else Layers.PROPS | Layers.INTERACT`). Un objet attaché près d'une roue reste donc sur la couche `PROPS`, à portée du rayon de suspension, et son RID n'est pas dans `_ray_exclude` : le `_keep_off` vanille ne pose qu'une exception de collision ponctuelle entre le corps attaché et la cible directe (`body.add_collision_exception_with(on)`). La roue prend l'objet pour le sol : la suspension se comprime, le grip pousse, le véhicule est éjecté — boucle de rétroaction ressort/grip.
- Par ailleurs, si la cible d'attache est une pièce du véhicule (et non le nœud `Vehicle` lui-même), l'exception vanille ne lie le corps qu'à cette pièce : l'objet reste collisionnable avec le corps `Vehicle` et ses autres pièces.

### Correctif (`tld_attachable.gd` surchargé)

- `_carrier_vehicle(on)` remonte les parents de la cible jusqu'au `Vehicle` ancêtre (retourne `null` si la cible n'appartient pas à un véhicule).
- `_keep_off(on)` (appelé pour la cible `sits` dans `_attach`, pour la cible rechargée dans `_physics_process`, et pour le corps du bas `_far` dans `_link`) ajoute en plus :
  - le RID du corps attaché au tableau `_ray_exclude` du véhicule porteur (sans doublon) : les rayons des roues, le rayon distant et le rayon de sortie de siège ne voient plus l'objet ;
  - une exception de collision entre le corps attaché et le véhicule lui-même quand la cible est une de ses pièces (`veh != on`) ; l'exception avec `on` reste posée par la ligne vanille.
- `_touch_again(on)` (appelé au détachement `_detach`, dans `_unlink` et par `_touch_again_later`) retire le RID de `_ray_exclude` du véhicule et l'exception avec le véhicule (`veh != on`), puis exécute le code vanille inchangé (bloc `_in_cargo` + `remove_collision_exception_with(on)`).
- Comme `_link` / `_unlink` passent par `_keep_off` / `_touch_again`, les exceptions « éloignées » (`_far`) bénéficient du même traitement.

### Effet

- L'objet attaché garde sa couche `PROPS | INTERACT` et son masque `0` : ses collisions avec les autres objets, le joueur et le monde sont inchangées ; seul le véhicule porteur l'ignore (collision directe + raycasts de roues / pose / sortie de siège).
- Le correctif est dans le script commun `tld_attachable.gd` : il s'applique à tous les `Attachable` avec `sits = true` (palettes, étagères, objets génériques du mod) attachés à un véhicule ou à l'une de ses pièces, ainsi qu'aux objets rechargés depuis une sauvegarde (la cible restaurée passe par `_keep_off` dans `_physics_process`).
- Aucune modification de `vehicle.gd` n'est nécessaire.

### Autres raycasts / requêtes de `vehicle.gd` examinés (lecture seule, aucun changement)

- `exit_position` (lignes 403-421) : le rayon vers le bas utilise `_ray_exclude` (l'objet attaché est donc ignoré), mais la requête de forme `intersect_shape` suivante (cylindre de sortie de siège, masque `WORLD | PROPS | VEHICLES`, sans exclusion ni filtre de corps gelés) peut encore voir l'objet attaché et décaler le point de sortie de siège ; en cas d'échec, le repli est le point au-dessus du toit. Sans boucle de rétroaction de physique.
- `_find_cargo` (lignes 2663-2725) : `intersect_shape` sur `Layers.PROPS` mais qui ignore les corps gelés (`b.freeze` sans meta `parked_in`) → un objet attaché (gelé) n'est pas compté comme chargement.
- `in_the_way` (ligne 993) : rayon sur `Layers.VEHICLE_CARGO` uniquement ; `_on_something_under_ground` (ligne 1941) : `Layers.WORLD` uniquement ; `_characters` (ligne 2271) : forme sur `Layers.CHARACTERS` ; rayons sièges / parties (lignes 631, 907) : `Layers.VEHICLES` (+ `VEHICLE_GHOST`) ; rayon de pose de pièce (ligne 962) : `WORLD | PROPS` sans exclusion, utilisé seulement pour l'installation de pièces (moteur). Aucun de ces rayons ne crée de boucle avec les roues.
- Le seul rayon qui prenait l'objet attaché près d'une roue pour le sol est `_wheels()` (`_wheel_q` et `q2`), corrigé par l'ajout du RID à `_ray_exclude`.

### Preuves de compilation et d'empaquetage (v1.2.0, historique)

- **Roundtrip de référence (script vanilla)** : le `tld_attachable.gd` vanille non modifié (19 076 octets, 658 lignes, SHA-256 `87addfaf4058f001c37937f422354cb3cc3b9e689b7239cf9cef33550b268cdc`) compilé par GDRE (`--compile --bytecode=4.8.0`) puis décompilé (`--decompile --bytecode=4.8.0`) dans `work/attach_ev/v12/baseline/` redonne un fichier de 19 076 octets **identique octet pour octet** à l'original (même SHA-256, 0 différence, 504 lignes non vides de part et d'autre). La décompilation de ce script est donc stable ; le fichier patché n'en diffère que par le correctif ci-dessus.
- **PCK** : `mod.pck` (45 268 octets) contient exactement 6 fichiers (vérifié par `gdre_tools.exe --headless --list-files=mod.pck`) :
  `res://addons/tld_items/tld_attach.gd.remap`, `res://addons/tld_items/tld_attach.gdc`, `res://addons/tld_items/tld_attachable.gd.remap`, `res://addons/tld_items/tld_attachable.gdc`, `res://addons/tld_items/tld_start_items.gd.remap` et `res://addons/tld_items/tld_start_items.gdc`.
  SHA-256 : `f5137cdeae36f871215a47026b7c73a4d63c45c96db4b41b894038b35b49caf5`.
- **Sources** :
  - `tld_start_items.gd` : 21 380 octets, 628 lignes, SHA-256 `daebed73ca38711d57a3ac3e6b8a1db570b4bf097d69da4e43b5cae5d6ecda1b` (inchangé depuis la v1.1.0) ;
  - `tld_attach.gd` : 7 379 octets, 244 lignes, SHA-256 `b87529b065289ce9a02ce206093e337d35d24475de3c55a358bb939a91c47cbb` (inchangé depuis la v1.1.0) ;
  - `tld_attachable.gd` (patché v1.2.0) : 20 272 octets, 687 lignes (525 lignes de code + 6 lignes de commentaire), SHA-256 `383cf2ae95f70c473ddc40c790d7b3f9a84eceba360efaf5233a712227a77d44`.
- **`mod.json`** : version `1.2.0`, description mise à jour (correctif roue / véhicule porteur), SHA-256 `b3883fcc2cb3d0b333c97f9e1cef191d3ad7f5758c742e8c6cd9e1fa2c5c1ded`.
- **Roundtrip depuis le PCK** : les 6 fichiers extraits (`--extract`) puis les trois `.gdc` décompilés (`--decompile --bytecode=4.8.0`) donnent, après retrait des commentaires et lignes vides, **0 différence** avec les trois sources :
  - `tld_attach.gd` : 191 lignes de code de part et d'autre, 0 différence (le source compte 1 ligne de commentaire en plus) ;
  - `tld_start_items.gd` : 481 lignes de code de part et d'autre, 0 différence (9 lignes de commentaire en plus dans le source) ;
  - `tld_attachable.gd` : 525 lignes de code de part et d'autre, 0 différence (6 lignes de commentaire en plus dans le source).

### Preuves de compilation et d'empaquetage (v1.1.0, historique)

- **Roundtrip de référence** : le `tld_attach.gd` vanille non modifié (7 299 octets) compilé par GDRE (`--compile --bytecode=4.8.0`) puis décompilé (`--decompile --bytecode=4.8.0`) dans `work/attach_ev/v11/baseline/` redonne un fichier de 7 299 octets **identique octet pour octet** à l'original (0 différence). La décompilation de ce script est donc stable ; le fichier patché n'en diffère que par notre ligne.
- **PCK** : `mod.pck` (27 288 octets) contient exactement 4 fichiers :
  `res://addons/tld_items/tld_attach.gd.remap`, `res://addons/tld_items/tld_attach.gdc`, `res://addons/tld_items/tld_start_items.gd.remap` et `res://addons/tld_items/tld_start_items.gdc` (vérifié par `gdre_tools.exe --headless --list-files=mod.pck`).
  SHA-256 : `74452b369c3822f3768d3478d84b9a23adce1f48bcc0de449c59bda9dae5dfc4`.
- **Sources patchés** :
  - `tld_start_items.gd` : 21 380 octets, 628 lignes, SHA-256 `daebed73ca38711d57a3ac3e6b8a1db570b4bf097d69da4e43b5cae5d6ecda1b` ;
  - `tld_attach.gd` : 7 379 octets, 244 lignes, SHA-256 `b87529b065289ce9a02ce206093e337d35d24475de3c55a358bb939a91c47cbb`.
- **Roundtrip depuis le PCK** : les 4 fichiers extraits (`--extract`) puis les deux `.gdc` décompilés (`--decompile --bytecode=4.8.0`) donnent :
  - `tld_attach.gd` : 191 lignes de code (le source patché en compte 191 lignes de code + 1 ligne de commentaire) ; après retrait des commentaires et lignes vides, **0 différence** ; le texte brut ne diffère que par la ligne de commentaire ajoutée (GDRE ne conserve pas les commentaires dans le bytecode) ;
  - `tld_start_items.gd` : 481 lignes de code (le source patché en compte 481 lignes de code + 9 lignes de commentaire) ; après retrait des commentaires et lignes vides, **0 différence** ; le texte brut ne diffère que par les lignes de commentaire du bloc.

### Limites et risques

- **Conflit de surcharge** : tout autre mod qui surcharge `addons/tld_items/tld_start_items.gd`, `addons/tld_items/tld_attach.gd` ou `addons/tld_items/tld_attachable.gd` écrasera ce patch ou sera écrasé selon l'ordre de chargement (`load_order = 20`).
- **Dépendance aux scripts du jeu** : le patch suit la version 4.8 de `tld_start_items.gd`, `tld_attach.gd` et `tld_attachable.gd` ; une mise à jour du jeu modifiant ces fichiers rendrait le PCK obsolète (il faudrait re-patcher la nouvelle version). Le loader charge le PCK par-dessus les fichiers du jeu. Pour `_carrier_vehicle`, `vehicle.gd` doit exposer le champ `_ray_exclude` (tableau) et le `Vehicle` rester un `PhysicsBody3D` (c'est le cas en 4.8 ; si le champ disparaissait, `veh.get(&"_ray_exclude")` renvoie `null` et seul le test `ex is Array` échoue sans erreur, mais l'exclusion des rayons ne s'appliquerait plus).
- **Portée du correctif v1.2.0** : il repose sur la lecture du code de `vehicle.gd` (`_wheels`, `_ray_exclude`) ; le comportement réel en jeu (attache sur/sous une roue, sur une pièce, dans une pente, avec plusieurs objets attachés au même véhicule) reste à valider en runtime. Limites connues : `exit_position` peut encore voir un objet attaché via sa requête de forme (sans boucle de physique), et un objet attaché à une cible qui n'est pas un `Vehicle` (ex. un autre objet posé sur la voiture) n'exclut pas le véhicule sauf si sa cible est sous le `Vehicle` ; en revanche `_link` pose `_far` sur le corps du bas, ce qui couvre ce cas lorsque la cible est elle-même attachée au véhicule.
- **Nouveau comportement par défaut** : avec `flat = false`, l'objet attaché garde la pose tenue (but de la v1.1.0) ; pour l'aligner à plat contre la surface, il faut passer en mode **Flat** avec RShift+R (le cycle passe désormais toujours par Flat, y compris pour ces objets). Les objets natifs `flat = true` (raklap, szelveny) gardent exactement leur cycle d'origine (Flat → Closest point → Origin).
- **Physique non testée en runtime ici** : objets très lourds (bed 120 kg, etc.), gros volumes, objets plats ou de forme complexe, collisions pendant l'attache ; le comportement dépend entièrement du système natif `Attachable` (qui gère déjà le raklap). Le mod n'ajoute aucun code de physique.
- **Objets déjà attachables** : les ornements `attachable0x` et `ATTACH_AT_START` gardent leurs réglages d'origine (`flat = true`, et `sits = false` pour les ornements).
- **Sauvegardes** : les attaches créées avec le mod sont stockées comme celles du raklap ; sans le mod, ces données sont simplement ignorées au chargement (l'objet reste au sol / à sa place).
