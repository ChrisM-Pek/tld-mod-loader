extends Node
## Rocket Uzi (mod) - point d'entree TLD Vibe-Loader.
## Ajoute l'arme et deux chargeurs pleins dans la maison de depart, une fois par
## sauvegarde, sans surcharger tld_start_items.gd (l'API tld_things est utilisee
## directement, comme le fait tld_start_items : fresh() + add(list, cle)).
## La verification est refaite a intervalle regulier sur la scene courante :
##  - may_fill(cle) reste vrai tant que la cle n'est pas dans Things._done ;
##  - apres add(), la cle y est : plus aucun ajout (ni doublon apres chargement
##    d'une sauvegarde qui la contient) ;
##  - une sauvegarde ancienne sans la cle, ou une nouvelle partie, la fait
##    apparaitre une fois.

const Data = preload("res://addons/rocket_uzi/rocket_uzi_data.gd")
const POLL_INTERVAL := 0.2
const GUN_ID := "RocketUzi"

var _poll := 0.0
var _warned_missing := false


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(true)
	_log("Rocket Uzi: mod charge, attente de la maison de depart.")


func _process(delta: float) -> void :
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = POLL_INTERVAL
	_try_spawn()


func _try_spawn() -> void :
	var tree := get_tree()
	if tree == null:
		return
	var scene := tree.current_scene
	if scene == null or not is_instance_valid(scene):
		return
	if not scene.has_method("new_item"):
		return
	if scene.get("menu_mode") == true:
		return
	if scene.get_node_or_null(^"StartHouse") == null:
		return
	var things := scene.get_node_or_null(^"Items")
	var start_items := scene.get_node_or_null(^"StartItems") as Node3D
	if things == null or start_items == null:
		return
	if not things.has_method("may_fill") or not things.has_method("fresh") or not things.has_method("add"):
		return
	if not bool(things.call("may_fill", Data.START_KEY)):
		return
	if not ResourceLoader.exists(Data.SCENE):
		if not _warned_missing:
			_warned_missing = true
			_log("Rocket Uzi: scene de l'arme introuvable (%s), apparition en attente." % Data.SCENE, "WARN")
		return
	_warned_missing = false
	var frame := start_items.global_transform
	var list: Array = []
	var made := {}
	for def: Dictionary in Data.start_items():
		var item_id := str(def.get("id", ""))
		var scene_path := str(def.get("scene", ""))
		if scene_path != Data.SCENE and not ResourceLoader.exists(Data.MAG_SCENE):
			continue
		if not ResourceLoader.exists(scene_path):
			continue
		var pos: Vector3 = def.get("pos", Vector3.ZERO)
		var rot: Vector3 = def.get("rot", Vector3.ZERO)
		var basis := Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)))
		var xf := frame * Transform3D(basis, pos)
		var how := {"meta": (def.get("meta", {}) as Dictionary).duplicate(true)}
		list.append(things.call("fresh", item_id, scene_path, xf, how))
		made[item_id] = true
	if not made.has(GUN_ID) or list.is_empty():
		return
	things.call("add", list, Data.START_KEY)
	_log("Rocket Uzi: arme + chargeurs ajoutes dans la maison de depart (%d objets, StartItems frame %s)." % [list.size(), str(frame.origin)])


func _log(msg: String, level: String = "INFO") -> void :
	var ml := get_node_or_null(^"/root/ModLoader")
	if ml != null and ml.has_method("log"):
		ml.call("log", msg, level)
	else:
		print(msg)
