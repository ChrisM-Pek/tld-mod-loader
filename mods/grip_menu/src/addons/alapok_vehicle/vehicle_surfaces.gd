class_name VehicleSurfaces
## Surcharge du mod « Grip Menu » (2026-12-28) : table VANILLA en lecture seule + KINDS mutable
## pour le reglage a chaud des surfaces depuis le menu pause (VehicleSurfaces.info() lit KINDS).





















const VANILLA: = {
	"asphalt": {grip = 1.0, roll = 0.0, spray = 0.0, side = 1.0, spin = 0.95}, 
	"concrete": {grip = 0.95, roll = 0.0, spray = 0.0, side = 1.0, spin = 0.95}, 
	"wood": {grip = 0.8, roll = 0.0, spray = 0.0, side = 1.0, spin = 0.925}, 
	"metal": {grip = 0.7, roll = 0.0, spray = 0.0, side = 1.0, spin = 0.9}, 
	"rock": {grip = 0.85, roll = 0.0, spray = 0.1, side = 1.0, spin = 0.925}, 
	"gravel": {grip = 0.66, roll = 0.02, spray = 0.6, side = 0.9, spin = 0.875}, 
	"dirt": {grip = 0.7, roll = 0.015, spray = 0.5, side = 0.92, spin = 0.875}, 
	"grass": {grip = 0.6, roll = 0.015, spray = 0.3, side = 0.9, spin = 0.85}, 
	"sand": {grip = 0.36, roll = 0.035, spray = 1.0, side = 1.2, spin = 0.93}, 
	"mud": {grip = 0.34, roll = 0.07, spray = 0.8, side = 0.8, spin = 0.8}, 
	"snow": {grip = 0.3, roll = 0.035, spray = 0.7, side = 0.85, spin = 0.825}, 
	"ice": {grip = 0.1, roll = 0.0, spray = 0.0, side = 1.0, spin = 0.9}, 
}
static var KINDS: = {}


static func _static_init() -> void :
	KINDS = VANILLA.duplicate(true)


const DEFAULT: = "concrete"


const LAYERS: = {0: "grass", 1: "dirt", 2: "sand", 3: "gravel", 4: "rock", 5: "snow", 6: "dirt", 
	7: "sand", 8: "mud", 9: "grass", 10: "rock", 11: "rock"}


static func info(kind: String) -> Dictionary:
	return KINDS.get(kind, KINDS[DEFAULT])



static func at(collider: Object, pos: Vector3, tree: SceneTree) -> String:
	var n: = collider as Node
	var hops: = 0
	while n != null and hops < 3:
		if n.has_meta(&"surface"):
			return str(n.get_meta(&"surface"))
		if str(n.name) == "TerrainCollision":
			break
		n = n.get_parent()
		hops += 1
	var terrain: = tree.get_first_node_in_group(&"alapok_terrain") if tree else null
	if terrain and collider is Node and (terrain as Node).is_ancestor_of(collider as Node)\
	and terrain.has_method("ground_layer_at"):
		return LAYERS.get(int(terrain.call("ground_layer_at", pos)), "dirt")
	return DEFAULT
