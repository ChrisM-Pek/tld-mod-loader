# Attach Everything — documentation technique

Mod **Attach Everything** (v1.1.0, `tld-mod-loader/mods/attach_everything/`) : portage Godot pour TLD Vibe-Loader du mod Unity de Kuri *Mount Anything Everywhere*.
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

### Pourquoi une surcharge PCK et pas un mod GDScript pur

`tld_things._make` appelle `Maker.make_prop(...)`, puis applique les données sauvegardées des enfants : pour chaque chemin `path` de `d`, `var n = b.get_node_or_null(NodePath(path))` et si `n` a `load_data`, `n.call("load_data", d[path])`. Le nœud `Attachable` (groupe `saveable`) doit donc **déjà exister quand `make_prop` rend la main** ; un mod GDScript pur qui ajouterait le composant après coup (sur les nœuds déjà créés) ne serait pas là au moment de la restauration, et les attaches sauvegardées seraient perdues. La solution est donc de surcharger `tld_start_items.gd` via un PCK (`mod.pck`) qui remplace le script compilé par une version patchée.

### Les patchs exacts

Demande utilisateur à l'origine de la v1.1.0 : « quand j'attache ça ne garde pas la position dans laquelle je l'ai présenté ». Deux scripts sont surchargés par `mod.pck`, tous deux copiés verbatim de `work/game-src/addons/tld_items/` (tabs, LF, UTF-8 sans BOM).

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

### Équivalences avec l'original Unity

| Unity (`Kuri_AttachEverything`) | Portage Godot |
|---|---|
| `itemdatabase.d.graklap` (palette) comme modèle d'`attachablescript` | `raklap.tscn` → `Attachable` `rigid = true`, `sits = true` (mêmes réglages pour tous les objets, + `flat = false` pour les objets du mod afin qu'ils gardent la pose tenue) |
| `mountEverythere` ajouté à chaque objet de `itemdatabase.d.items` | bloc dans `make_prop`, appliqué à chaque corps d'objet (monde, sauvegardes, butin, menu) |
| Objets ayant déjà un `attachablescript` laissés tels quels | Objets ayant déjà un enfant `Attachable`, membre du groupe `tld_attachable`, ou portant le script `tld_attachable.gd` (ex. tournevis `Stuck`) : ignorés |
| `pickupable.attach = tachscript` et `tosaveitemscript.attachable = tachscript` | `Attachable` dans le groupe `saveable` (`_ready`), sauvegardé/restauré par `tld_things` via `save_data`/`load_data` |
| Nom contenant « utanfuto » (remorques) exclu | Véhicules et remorques ne passent pas par `make_prop` : exclus de fait |
| Copie de composant par réflexion (`CopyComponent`/`GetCopyOf`) | Instanciation directe du script `tld_attachable.gd` et réglage de `rigid`/`sits`/`flat` |

### Preuves de compilation et d'empaquetage (v1.1.0)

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

- **Conflit de surcharge** : tout autre mod qui surcharge `addons/tld_items/tld_start_items.gd` ou `addons/tld_items/tld_attach.gd` écrasera ce patch ou sera écrasé selon l'ordre de chargement (`load_order = 20`).
- **Dépendance aux scripts du jeu** : le patch suit la version 4.8 de `tld_start_items.gd` et `tld_attach.gd` ; une mise à jour du jeu modifiant ces fichiers rendrait le PCK obsolète (il faudrait re-patcher la nouvelle version). Le loader charge le PCK par-dessus les fichiers du jeu.
- **Nouveau comportement par défaut** : avec `flat = false`, l'objet attaché garde la pose tenue (but de la v1.1.0) ; pour l'aligner à plat contre la surface, il faut passer en mode **Flat** avec RShift+R (le cycle passe désormais toujours par Flat, y compris pour ces objets). Les objets natifs `flat = true` (raklap, szelveny) gardent exactement leur cycle d'origine (Flat → Closest point → Origin).
- **Physique non testée en runtime ici** : objets très lourds (bed 120 kg, etc.), gros volumes, objets plats ou de forme complexe, collisions pendant l'attache ; le comportement dépend entièrement du système natif `Attachable` (qui gère déjà le raklap). Le mod n'ajoute aucun code de physique.
- **Objets déjà attachables** : les ornements `attachable0x` et `ATTACH_AT_START` gardent leurs réglages d'origine (`flat = true`, et `sits = false` pour les ornements).
- **Sauvegardes** : les attaches créées avec le mod sont stockées comme celles du raklap ; sans le mod, ces données sont simplement ignorées au chargement (l'objet reste au sol / à sa place).
