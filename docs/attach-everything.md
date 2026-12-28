# Attach Everything — documentation technique

Mod **Attach Everything** (v1.2.0, `tld-mod-loader/mods/attach_everything/`) : portage Godot pour TLD Vibe-Loader du mod Unity de Kuri *Mount Anything Everywhere*.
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

### Pourquoi une surcharge PCK et pas un mod GDScript pur

`tld_things._make` appelle `Maker.make_prop(...)`, puis applique les données sauvegardées des enfants : pour chaque chemin `path` de `d`, `var n = b.get_node_or_null(NodePath(path))` et si `n` a `load_data`, `n.call("load_data", d[path])`. Le nœud `Attachable` (groupe `saveable`) doit donc **déjà exister quand `make_prop` rend la main** ; un mod GDScript pur qui ajouterait le composant après coup (sur les nœuds déjà créés) ne serait pas là au moment de la restauration, et les attaches sauvegardées seraient perdues. La solution est donc de surcharger `tld_start_items.gd` via un PCK (`mod.pck`) qui remplace le script compilé par une version patchée.

### Les patchs exacts

Demande utilisateur à l'origine de la v1.1.0 : « quand j'attache ça ne garde pas la position dans laquelle je l'ai présenté ». Trois scripts sont surchargés par `mod.pck`, tous copiés verbatim de `work/game-src/addons/tld_items/` (tabs, LF, UTF-8 sans BOM). Les deux premiers datent de la v1.1.0 ; le troisième (`tld_attachable.gd`) est le correctif v1.2.0 (roue / véhicule porteur).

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

Copie verbatim de `work/game-src/addons/tld_items/tld_attach.gd` (243 lignes, 7 299 octets) avec **une seule ligne modifiée** dans `_switch` (ligne 86) et une ligne de commentaire ajoutée juste au-dessus.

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

Le reste de `_switch` (`s = int(_snap[f]) + 1`, `if s > ATTACHABLE.SNAP_ORIGIN:`, `_snap[f] = s`) et tout le reste du fichier (HUD `SNAPS = ["Flat", "Closest point", "Origin"]`, attache **G**, collision **R**, miroirs) sont identiques à l'original. Le fichier patché fait 244 lignes, 7 379 octets.

#### 3. `tld_attachable.gd` (correctif v1.2.0)

Copie verbatim de `work/game-src/addons/tld_items/tld_attachable.gd` (658 lignes, 19 076 octets, SHA-256 `87addfaf4058f001c37937f422354cb3cc3b9e689b7239cf9cef33550b268cdc`) avec **un seul correctif** : 29 lignes ajoutées (dont 6 lignes de commentaire), soit 687 lignes et 20 272 octets. Le reste du fichier est identique octet pour octet à l'original.

Helper `_carrier_vehicle`, ajouté juste avant `_keep_off` :

```gdscript
# Attach Everything (v1.2.0) : remonte la hiérarchie jusqu'au véhicule porteur (Vehicle)
# s'il existe, pour que ses raycasts de roues/pose et son corps ignorent l'objet attaché.
static func _carrier_vehicle(on: PhysicsBody3D) -> Node:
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
		if veh != on:
			body.add_collision_exception_with(veh as PhysicsBody3D)
		var ex: Variant = veh.get(&"_ray_exclude")
		if ex is Array and not (ex as Array).has(body.get_rid()):
			(ex as Array).append(body.get_rid())
```

Au tout début de `_touch_again(on: PhysicsBody3D)` (avant le bloc `_in_cargo` existant, conservé inchangé avec le `body.remove_collision_exception_with(on)` final) :

```gdscript
	# Attach Everything (v1.2.0) : retire l'exclusion des raycasts de roues et l'exception avec le véhicule porteur.
	var veh: Node = _carrier_vehicle(on)
	if veh != null:
		var ex: Variant = veh.get(&"_ray_exclude")
		if ex is Array:
			(ex as Array).erase(body.get_rid())
		if veh != on:
			body.remove_collision_exception_with(veh as PhysicsBody3D)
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

### Preuves de compilation et d'empaquetage (v1.2.0)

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
