extends Node3D














const SCENE: = "res://addons/tld_items/start_items_clean.tscn"
const ATTACHABLE: = "res://addons/tld_items/tld_attachable.gd"
const STACK: = "res://addons/tld_items/tld_stack.gd"
const SAVE_TRANSFORM: = "res://addons/alapok_save/save_transform.gd"
const FIT: = preload("res://addons/tld_items/tld_thing_shapes.gd")
const GROUPS: = ["outside", "OnWell"]
const TOYS: = ["Toy1", "Toy2"]


const YARD: = Rect2(-12.5, -13.0, 22.0, 20.0)

const V: = preload("res://addons/tld_items/tld_values.gd")

static var MASS: Dictionary = V.of("items", "kg", {
	"exhaustbow": 3.5, "screwdriver": 0.15, 
	"beer": 0.5, "beer2": 0.5, "cigi": 0.05, "szelveny": 3.0, "kiflike": 0.1, "zsemle": 0.1, 
	"kolbasz": 0.4, "szalonna": 0.5, "csoki": 0.1, "linzer": 0.05, "szifon": 1.0, "vodor": 1.5, "barrel": 20.0, "bed": 120.0, 
	"szanko": 8.0, "raklap": 15.0, "box": 8.0, "benzineskanna": 3.0, "oilcan": 2.0, 
	"trophy": 3.0, "trophy_stark": 3.0, "magnum": 1.2, "légpuska": 3.0, "katana": 1.2, 
	"sulyzo": 5.0, "gold": 12.0, "tirefelni": 12.0, "bus01tirefelni": 30.0, 
	"bustiregumi": 25.0, "car07tiregumi": 8.0, "car07tiredisztarcsa": 1.0, "bike01tire": 4.0, 
	"bicyclewheel": 2.5, "bicyclewheelrear": 3.0, 
	"ujtv": 10.0, "c64": 2.0, "palack": 6.0, "deszka": 4.0, "station_door": 18.0, "hand": 0.5, "polip": 1.0, 
	"broom": 1.0, "leszivocso": 0.5, "musicbox": 1.0, "clock": 0.5, "radio": 2.0, 
	"magazin": 0.2, "legycsapo": 0.1, "távcso": 0.8, "tapemeasurecenti": 0.3, 
	"regizseblampa": 0.5, "kezdolevel": 0.02, 
}, "+")

@export var toy_seed: = 0

const THINGS: = "res://addons/tld_items/tld_things.gd"
const KEY: = "StartStuff"

var _give: = []
var _named: = {}


func _ready() -> void :
	if not ResourceLoader.exists(SCENE):
		push_warning("tld_start_items: %s is missing" % SCENE)
		return
	var things: Node3D = (load(THINGS) as GDScript).call("of", self)
	if things and bool(things.call("may_fill", KEY)):
		things.call("add", all(), KEY)



func all() -> Array:
	_give = []
	_named = {}
	var root: = (load(SCENE) as PackedScene).instantiate() as Node3D
	root.name = "Source"
	add_child(root)
	var toy: String = TOYS[absi(toy_seed) % TOYS.size()]
	var gen: Object = _generator()
	for c in root.get_children():
		var n: = c as Node3D
		if n == null:
			continue
		if str(n.name) in GROUPS or str(n.name) in TOYS:
			if str(n.name) in TOYS and str(n.name) != toy:
				continue
			for g in n.get_children():
				if g is Node3D:
					_put(g, "%s_%s" % [n.name, g.name], gen)
		else:
			_put(n, str(n.name), gen)
	root.free()
	_szopol()
	_csinger_fill()
	_chairs()
	_basket()
	return _give


func _put(item: Node3D, named: String, gen: Object) -> void :
	var id: = _clean_name(named)
	var xf: = item.global_transform

	var local: = to_local(xf.origin)
	if gen and not YARD.has_point(Vector2(local.x, local.z)):
		xf.origin.y += _ground(gen, xf.origin) - global_position.y
	var how: = {}
	if named.begins_with("Kezdolevel"):
		how.post = local
	if item.scene_file_path.ends_with("leszivocso/leszivocso.tscn"):
		how.hang = true
	_record(item.scene_file_path, id, xf, how)


func _record(scene: String, id: String, xf: Transform3D, how: = {}) -> void :
	var n: = 1
	var first: = id
	while _named.has(id):
		n += 1
		id = "%s_no%d" % [first, n]
	_named[id] = true
	how.meta = {"cargo_home": FloatingOrigin.to_world_of(self, xf.origin)}
	var liquid: Dictionary = (load("res://addons/tld_items/tld_fluids.gd") as GDScript).call("start_liquid", id)
	if not liquid.is_empty():
		how.meta["liquid"] = liquid
	_give.append((load(THINGS) as GDScript).call("of", self).call("fresh", id, scene, xf, how))




const SZOPOL: = "res://assets/items/pickupable/szopol69/szopol69.tscn"
const SZOPOL_AT: = Vector3(-1.75, 0.875, 0.72)

func _szopol() -> void :
	if ResourceLoader.exists(SZOPOL):
		_record(SZOPOL, "Szopol69", global_transform * Transform3D(Basis(Vector3.UP, PI), SZOPOL_AT))






const CSINGER_XF: = Transform3D(Basis(Vector3.UP, - PI * 0.5), Vector3(2.12, 0.01, -1.05))
const CSINGER_FOOD: = ["food/kolbasz/kolbasz", "food/szalonna/szalonna", "food/zsemle/zsemle", 
	"food/kiflike/kiflike", "food/csoki/csoki", "food/linzer/linzer", "cans/beer/beer"]

const CSINGER_SHELVES: = [[0.861, -0.28, -0.02], [1.214, -0.28, -0.02]]
const CSINGER_BOTTOM: = [0.015, -0.3, 0.26]
const CSINGER_SCREWDRIVERS: = 10
const PICKUPABLE: = "res://assets/items/pickupable/"

func _csinger_fill() -> void :
	var rng: = RandomNumberGenerator.new()
	rng.seed = hash(toy_seed * 31 + 7717)
	var k: = 0
	for shelf: Array in CSINGER_SHELVES:
		for i in rng.randi_range(3, 5):
			var kind: String = CSINGER_FOOD[rng.randi() % CSINGER_FOOD.size()]

			var x: = rng.randf_range(0.1, 0.48) * (1.0 if rng.randf() < 0.5 else -1.0)
			var at: = Vector3(x, float(shelf[0]) + 0.06, rng.randf_range(float(shelf[1]), float(shelf[2])))
			k += 1
			_csinger_put(PICKUPABLE + kind + ".tscn", "%s_%d" % [kind.get_file().capitalize().replace(" ", ""), 900 + k], 
				at, rng.randf() * TAU, shelf)
	for i in CSINGER_SCREWDRIVERS:
		var at: = Vector3(rng.randf_range(-0.48, 0.48), CSINGER_BOTTOM[0] + 0.03 + i * 0.012, 
			rng.randf_range(float(CSINGER_BOTTOM[1]), float(CSINGER_BOTTOM[2])))
		_csinger_put(PICKUPABLE + "ammo/screwdriver/screwdriver.tscn", "Screwdriver_%d" % (900 + i), at, rng.randf() * TAU)



const CSINGER_INSIDE: = Rect2(-0.53, -0.34, 1.06, 0.42)

func _csinger_put(scene: String, save_name: String, at: Vector3, turn: float, shelf: Array = []) -> void :
	if not ResourceLoader.exists(scene):
		return
	var item: = (load(scene) as PackedScene).instantiate() as Node3D
	item.name = save_name + "Model"
	add_child(item)
	var lay: = Basis()
	var vb: = _visual_box(item)
	if vb.size.y > maxf(vb.size.x, vb.size.z) * 1.3:
		lay = Basis(Vector3.RIGHT, PI * 0.5)
		turn = PI * 0.5 + (turn - PI) * 0.08
	var rot: = Basis(Vector3.UP, turn) * lay
	if not shelf.is_empty():

		var off: = Transform3D(rot) * vb
		var r: = CSINGER_INSIDE
		if off.size.x > r.size.x or off.size.z > r.size.y:
			item.free()
			return
		at.y = float(shelf[0]) - off.position.y + 0.004
		at.x = clampf(at.x, r.position.x - off.position.x, r.end.x - off.end.x)
		at.z = clampf(at.z, r.position.y - off.position.z, r.end.y - off.end.z)
	item.free()
	_record(scene, save_name, global_transform * CSINGER_XF * Transform3D(rot, at))




const Chair: = preload("res://addons/tld_items/tld_chair.gd")
const CHAIR_XF: = Transform3D(Basis(Vector3.UP, -1.361), Vector3(-0.207, 0.03, -2.2))

func _chairs() -> void :
	_record(Chair.SCENE, "szek1_1", global_transform * CHAIR_XF)



const BASKET: = "res://assets/items/pickupable/parts/bike01/bike01_kosar/bike01_kosar.tscn"
const BASKET_XF: = Transform3D(Basis(Vector3.UP, 0.5), Vector3(1.0, 2.76, -0.6))

func _basket() -> void :
	_record(BASKET, "Basket_attic", global_transform * BASKET_XF)





static func into_post(b: RigidBody3D, at: Vector3) -> bool:
	for h in b.get_tree().get_nodes_in_group(&"tld_house"):
		var house: Node3D = h.get("_house")
		var homes: Dictionary = h.get("_home") if h.get("_home") is Dictionary else {}
		var post: = house.get_node_or_null(^"Post") as Node3D if house else null
		if post == null or not homes.has("Post"):
			continue
		var off: Vector3 = at - (homes["Post"] as Vector3)
		b.global_position = house.global_transform * (post.position + off)
		b.reset_physics_interpolation()
		return true
	return false




const Food: = preload("res://addons/tld_items/tld_food.gd")
const FOOD_BITES: = ["kolbasz", "szalonna", "zsemle", "kiflike", "csoki", "linzer"]



const LID_PIVOTS: = ["DoorRot", "FridgeDoor", "FreezerDoor"]




static func _in_cap(s: Node, item: Node) -> bool:
	var n: = s.get_parent()
	while n and n != item:
		if str(n.name).begins_with("TankCap"):
			return true
		n = n.get_parent()
	return false



static func magazine_cover(name_: String, n: int) -> int:
	var sd: int = (load("res://addons/tld_items/tld_seed.gd") as GDScript).get("active_seed")
	return absi(hash("%s|%d" % [name_, sd])) % n

const TIN_LOUD: = {"barrel": 1.0, "vodor": 0.5}
const DROP_GUNS: = ["revolver", "shotgun1", "shotgun2", "shotgun3", "geppityu", "bbgun"]


static func make_prop(parent: Node3D, item: Node3D, save_name: String, grown: = 1.0) -> RigidBody3D:
	var xf: = item.global_transform
	var body: = RigidBody3D.new()
	body.name = save_name
	body.collision_layer = Layers.PROPS | Layers.INTERACT
	body.collision_mask = Layers.WORLD | Layers.PROPS | Layers.CHARACTERS | Layers.VEHICLES
	body.continuous_cd = true
	body.set_meta(&"loose_layers", [body.collision_layer, body.collision_mask])
	parent.add_child(body)
	body.global_transform = Transform3D(xf.basis.orthonormalized(), xf.origin)
	var inv: = body.global_transform.affine_inverse()
	var grown_low: = 0.0
	if grown != 1.0:
		var low: = _low_of(item, inv)
		grown_low = low
		xf = body.global_transform * Transform3D(Basis.from_scale(Vector3.ONE * grown), Vector3(0.0, low * (1.0 - grown), 0.0)) * inv * xf
		item.global_transform = xf

	var shapes: Array[Array] = []
	for cs in item.find_children("*", "CollisionShape3D", true, false):
		var s: = cs as CollisionShape3D
		if s.shape == null or s.disabled or _under_area(s, item) or _in_cap(s, item):
			continue
		var baked: Array = _bake(s.shape, inv * s.global_transform)
		var nn: Node = s
		while nn and nn != item:
			if LID_PIVOTS.has(str(nn.name)):
				baked.append(str(nn.name))
				break
			nn = nn.get_parent()
		shapes.append(baked)

	var fit: Array = FIT.of(item.scene_file_path)
	if not fit.is_empty():
		if not FIT.adds(item.scene_file_path):
			shapes.clear()
		for f: Array in fit:
			shapes.append(f if grown == 1.0 else _bake(f[0], Transform3D(Basis.from_scale(Vector3.ONE * grown), Vector3(0.0, grown_low * (1.0 - grown), 0.0))))

	for o in item.find_children("*", "CollisionObject3D", true, false):
		if is_instance_valid(o):
			o.get_parent().remove_child(o)
			o.free()
	item.get_parent().remove_child(item)


	if item.scene_file_path != "":
		item.name = (load(item.scene_file_path) as PackedScene).get_state().get_node_name(0)
	body.add_child(item)
	item.transform = inv * xf
	var box: = _visual_box(body)



	if item.scene_file_path.ends_with("melee/katana/katana.tscn") and box.size != Vector3.ZERO:
		shapes.clear()
	if shapes.is_empty():
		if box.size == Vector3.ZERO:
			body.free()
			return null
		var bs: = BoxShape3D.new()
		bs.size = box.size.max(Vector3.ONE * 0.02)
		shapes.append([bs, Transform3D(Basis(), box.get_center())])
	for i in shapes.size():
		var cs: = CollisionShape3D.new()
		cs.name = "Shape%d" % i
		cs.shape = shapes[i][0]
		cs.transform = shapes[i][1]
		if shapes[i].size() > 2:
			cs.set_meta(&"lid", shapes[i][2])
		body.add_child(cs)
	body.mass = _mass_of(save_name, _visual_box(body, true))

	for f: String in FOOD_BITES:
		if save_name.to_lower().contains(f):
			Food.set_stage(body, 0)
			break
	if item.scene_file_path.ends_with("food/kolbasz/kolbasz.tscn"):
		if not body.has_meta(&"staged"):
			Food.set_stage(body, 0)
		body.add_child((load("res://addons/tld_items/tld_sausage.gd") as GDScript).new())
	if ResourceLoader.exists(SAVE_TRANSFORM):
		var st: Node = (load(SAVE_TRANSFORM) as GDScript).new()
		st.set("free_if_not_saved", true)
		body.add_child(st)

	if not item.scene_file_path.contains("/parts/"):
		for pv: String in LID_PIVOTS:
			if body.find_child(pv, true, false) == null:
				continue
			var lid: = Node3D.new()
			lid.name = "Lid" if pv == "DoorRot" else "Lid" + pv
			lid.set_script(load("res://addons/tld_items/tld_lid.gd"))
			body.add_child(lid)
			lid.call("setup", body, pv)

	if item.scene_file_path.ends_with("pickupable/box/box.tscn"):
		body.add_to_group(&"tld_breakable")

	if item.scene_file_path.ends_with("pickupable/wc/wc.tscn"):
		body.add_to_group(&"tld_breakable")
		body.set_meta(&"tld_wc", true)



	if item.scene_file_path.ends_with("pickupable/deszka_hosszu/deszka_hosszu.tscn"):
		body.set_meta(&"never_parked", true)

	if item.scene_file_path.ends_with("bigger/fridge/fridge.tscn"):
		body.add_child((load("res://addons/tld_items/tld_fridge_hold.gd") as GDScript).new())


	if item.scene_file_path.ends_with("pickupable/raklap/raklap.tscn") and ResourceLoader.exists(ATTACHABLE):
		var pa: Node = (load(ATTACHABLE) as GDScript).new()
		pa.set("rigid", true)
		pa.set("sits", true)
		body.add_child(pa)
		var pl: = Node.new()
		pl.set_script(load("res://addons/tld_items/tld_pallet.gd"))
		body.add_child(pl)


	if item.scene_file_path.ends_with("pickupable/szelveny/szelveny.tscn") and ResourceLoader.exists(ATTACHABLE):
		var ba: Node = (load(ATTACHABLE) as GDScript).new()
		ba.set("rigid", true)
		ba.set("sits", true)
		ba.set("flat", false)
		body.add_child(ba)

	if _is_glued(item.scene_file_path) and ResourceLoader.exists(ATTACHABLE):
		var ga: Node = (load(ATTACHABLE) as GDScript).new()
		ga.set("rigid", true)
		ga.set("sits", true)
		ga.set("flat", false)
		ga.set("on_mirror", false)
		body.add_child(ga)

	if (item.scene_file_path.get_file().begins_with("attachable0") or item.scene_file_path.get_file() in ["camodo.tscn", "spycakes.tscn", "tomato.tscn", "polip.tscn"]) and ResourceLoader.exists(ATTACHABLE):
		body.add_child((load(ATTACHABLE) as GDScript).new())



	if item.scene_file_path.ends_with("pickupable/magazin/magazin.tscn"):
		var covers: = ["magazin01_1979", "magazin02_1978", "magazin03_1977", "magazin04_1977", "magazin05_1977", 
			"magazin06_1976", "magazin07_1979", "magazin08_1974"]
		var paths: Array = covers.map( func(c: String) -> String: return "res://assets/items/pickupable/magazin/%s.tres" % c)
		var cover: = _cover(paths, magazine_cover(save_name, covers.size()))
		var cube: = body.find_child("Cube", true, false) as MeshInstance3D
		if cube and cover:
			cube.set_surface_override_material(0, cover)

	if item.scene_file_path.contains("/parts/"):
		var ap: Dictionary = preload("res://addons/tld_items/tld_found_parts.gd").info(item.scene_file_path)
		if not ap.is_empty():
			if str(ap.type) in ["tyre", "wheel"]:
				var ty: = preload("res://addons/tld_items/tld_tyres.gd")
				ap.merge(ty.found_levels(save_name, str(ap.type)))
				if not bool(ap.get("tyre", true)):
					ap.erase("tyre_level")
				ty.dress(body, ap)
			elif str(ap.type).contains("coolant"):
				var rad: = preload("res://addons/tld_items/tld_radiator.gd")
				ap["engine_load"] = {level = rad.found_level(save_name)}
				rad.dress_found(body, int(ap.engine_load.level))
			elif str(ap.type) in ["tld_car03tank", "tld_car12tank"]:
				var tk: = preload("res://addons/tld_items/tld_radiator.gd")
				ap["engine_load"] = {level = tk.found_level(save_name), fuel = 0.0}
				tk.dress_found(body, int(ap.engine_load.level))
			var pk: String = preload("res://addons/tld_items/tld_car_types.gd").part_key(str(ap.get("type", "")))
			if pk != "":
				ap["vary"] = preload("res://addons/tld_items/tld_car_types.gd").look_code(pk, {}, absi(hash(save_name)))
				preload("res://addons/tld_items/tld_car_types.gd").dress(item, pk, ap.vary)
			body.set_meta(&"as_part", ap)
	if item.scene_file_path.contains("/mirrors/bike01_"):
		preload("res://addons/tld_items/tld_car_mirrors.gd").dress_loose(item)

	if item.scene_file_path.ends_with("parts/clock/clock.tscn"):
		var ck: = Node.new()
		ck.name = "Clock"
		ck.set_script(load("res://addons/tld_items/tld_clock.gd"))
		body.add_child(ck)
		ck.call("setup", body)


	if item.scene_file_path.contains("pickupable/cans/"):
		body.set_meta(&"carry_level", true)

	if item.scene_file_path.ends_with("cans/vodor/vodor.tscn") and ResourceLoader.exists(BUCKET):
		var bk: = Node3D.new()
		bk.set_script(load(BUCKET))
		body.add_child(bk)

	if item.scene_file_path.ends_with("lights/ujtv/ujtv.tscn") and ResourceLoader.exists(TV):
		var tv: = Node3D.new()
		tv.name = "TV"
		tv.set_script(load(TV))
		body.add_child(tv)




	if item.scene_file_path.ends_with("ammo/screwdriver/screwdriver.tscn") and ResourceLoader.exists(ATTACHABLE):
		var st: Node = (load(ATTACHABLE) as GDScript).new()
		st.name = "Stuck"
		st.set("rigid", true)
		body.add_child(st)
		if ResourceLoader.exists(STACK):
			body.add_child((load(STACK) as GDScript).new())
	if item.scene_file_path.ends_with("pickupable/turd/turd.tscn"):
		preload("res://addons/tld_items/tld_turd.gd").dress(body, hash(save_name))
		body.add_child((load("res://addons/tld_items/tld_turd_string.gd") as GDScript).new())

	if item.scene_file_path.ends_with("pickupable/cigi/cigi.tscn"):
		preload("res://addons/tld_items/tld_smoking.gd").dress_pack(body)

	if item.scene_file_path.ends_with("pickupable/metal_detector/metal_detector.tscn"):
		var md: = Node.new()
		md.name = "DetectorWorks"
		md.set_script(load("res://addons/tld_items/tld_metal_detector.gd"))
		body.add_child(md)
		var mc: = Carryable.new()
		mc.name = "Carryable"
		mc.use_rotation = true
		mc.rotation_degrees = Vector3(-8, 0, 0)
		mc.screen_point = Vector2(0.58, 0.8)
		mc.depth = 0.7
		body.add_child(mc)

	if item.scene_file_path.ends_with("cleaning/paint_spray/paint_spray.tscn"):
		preload("res://addons/tld_items/tld_spray_paint.gd").dress(body, parent)

	if item.scene_file_path.ends_with("pickupable/szifon/szifon.tscn"):
		preload("res://addons/tld_items/tld_soda.gd").dress(body, parent)

	if item.scene_file_path.ends_with("lights/regizseblampa/regizseblampa.tscn"):
		var fl: = Node.new()
		fl.name = "FlashlightWorks"
		fl.set_script(load("res://addons/tld_items/tld_flashlight.gd"))
		body.add_child(fl)
		var fc: = Carryable.new()
		fc.name = "Carryable"
		fc.use_rotation = true
		fc.rotation_degrees = Vector3.ZERO
		body.add_child(fc)

	if item.scene_file_path.ends_with("pickupable/tape_measure_centi/tape_measure_centi.tscn"):
		var tp: = Node3D.new()
		tp.set_script(load("res://addons/tld_items/tld_tape.gd"))
		body.add_child(tp)
		var tc: = Carryable.new()
		tc.name = "Carryable"
		tc.use_rotation = true
		tc.rotation_degrees = Vector3.ZERO
		body.add_child(tc)


	if item.scene_file_path.ends_with("melee/katana/katana.tscn") or item.scene_file_path.ends_with("melee/crowbar/crowbar.tscn"):
		body.set_meta(&"impact_sounds", ["res://Audio/swordrop1.ogg"])


	if DROP_GUNS.has(item.scene_file_path.get_file().get_basename()) and item.scene_file_path.contains("pickupable/firearm/"):
		body.set_meta(&"impact_sounds", ["res://Audio/weapondrop1.ogg", "res://Audio/weapondrop2.ogg"])
		body.set_meta(&"impact_let_go", true)

	var tin: = item.scene_file_path.get_file().get_basename()
	if item.scene_file_path.contains("pickupable/cans/") and TIN_LOUD.has(tin):
		body.set_meta(&"impact_sounds", preload("res://addons/tld_items/tld_impacts.gd").PARTS)
		body.set_meta(&"impact_let_go", true)
		body.set_meta(&"impact_volume", TIN_LOUD[tin])

	if item.scene_file_path.ends_with("pickupable/ballfocilabda/ballfocilabda.tscn"):
		var pm: = PhysicsMaterial.new()
		pm.bounce = 0.8
		pm.friction = 0.6
		body.physics_material_override = pm
		body.mass = 0.43
		body.linear_damp = 0.05
		body.angular_damp = 0.4

		body.set_meta(&"impact_sounds", ["res://Audio/ballbounce1.ogg", "res://Audio/ballbounce2.ogg", 
			"res://Audio/ballbounce3.ogg", "res://Audio/ballbounce4.ogg"])


	if save_name == "magnum" and not body.has_meta(&"fa_chambers"):
		body.set_meta(&"fa_chambers", [true, true, true, true, true, true])

	if item.scene_file_path.ends_with("bigger/bed/bed.tscn") and ResourceLoader.exists(BED_SEATS):
		var bs: = Node3D.new()
		bs.name = "BedSeats"
		bs.set_script(load(BED_SEATS))
		body.add_child(bs)
		bs.call("setup", body)

	if item.scene_file_path.ends_with("pickupable/barnelenne/barnelenne.tscn") and ResourceLoader.exists(BED_SEATS):
		var ss: = Node3D.new()
		ss.name = "BedSeats"
		ss.set_script(load(BED_SEATS))
		body.add_child(ss)
		ss.call("setup_stool", body)

	if (item.scene_file_path.get_file() in ["wc.tscn", "faszek.tscn"] or item.scene_file_path.ends_with("_rear_seat.tscn"))\
	and ResourceLoader.exists(BED_SEATS):
		var ts: = Node3D.new()
		ts.name = "BedSeats"
		ts.set_script(load(BED_SEATS))
		body.add_child(ts)
		ts.call("setup_seats", body, float((ts.get("SEAT_UP") as Dictionary).get(item.scene_file_path.get_file(), 0.0)))

	if item.scene_file_path.ends_with("pickupable/szek1/szek1.tscn"):
		preload("res://addons/tld_items/tld_chair.gd").dress(body)

	if ATTACH_AT_START.has(save_name) and ResourceLoader.exists(ATTACHABLE) and not body.has_node(^"Attachable"):
		body.add_child((load(ATTACHABLE) as GDScript).new())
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
	return body






static func hang_up(body: RigidBody3D) -> void :
	var at: = body.get_node_or_null(^"Attachable")
	if ATTACH_AT_START.has(str(body.name)) and at and body.is_inside_tree():
		at.call("_attach", "", FloatingOrigin.to_world_of(body, body.global_position), body.global_basis)




const GLUED: = ["rail/rail.tscn", "waterlevel_vizmertek/waterlevel_vizmertek.tscn", "hand/hand.tscn", 
	"melee/leg/leg.tscn", "lights/pump_kin/pump_kin.tscn"]

static func _is_glued(scene: String) -> bool:
	return scene.trim_prefix("res://assets/items/pickupable/") in GLUED\
	or preload("res://addons/tld_items/tld_found_parts.gd").stays(scene)




const ATTACH_AT_START: = ["Doggyandi", "Kolbasz_1", "wunderturd2", "Wunderbaum", "wunderLongikorn", "wundergk"]


const BED_SEATS: = "res://addons/tld_items/tld_bed_seats.gd"
const TV: = "res://addons/tld_items/tld_tv.gd"
const BUCKET: = "res://addons/tld_items/tld_bucket.gd"




static func _cover(paths: Array, pick: int) -> Material:
	for i in paths.size():
		var path: String = paths[(pick + i) % paths.size()]
		var m: = load(path) as Material if ResourceLoader.exists(path) else null
		if m is ShaderMaterial and (m as ShaderMaterial).get_shader_parameter(&"albedo_texture") is Texture2D:
			return m
	return null


static func _under_area(n: Node, stop: Node) -> bool:
	var p: = n.get_parent()
	while p and p != stop:
		if p is Area3D:
			return true
		p = p.get_parent()
	return false



static func _bake(shape: Shape3D, t: Transform3D) -> Array:
	var s: = t.basis.get_scale().abs()
	var b: = t.basis.orthonormalized()
	var out: Shape3D = shape
	if shape is BoxShape3D:
		var o: = BoxShape3D.new()
		o.size = (shape as BoxShape3D).size * s
		out = o
	elif shape is SphereShape3D:
		var o: = SphereShape3D.new()
		o.radius = (shape as SphereShape3D).radius * maxf(s.x, maxf(s.y, s.z))
		out = o
	elif shape is CapsuleShape3D:
		var o: = CapsuleShape3D.new()
		o.radius = (shape as CapsuleShape3D).radius * maxf(s.x, s.z)
		o.height = maxf((shape as CapsuleShape3D).height * s.y, o.radius * 2.0 + 0.001)
		out = o
	elif shape is CylinderShape3D:
		var o: = CylinderShape3D.new()
		o.radius = (shape as CylinderShape3D).radius * maxf(s.x, s.z)
		o.height = (shape as CylinderShape3D).height * s.y
		out = o
	elif shape is ConvexPolygonShape3D or shape is ConcavePolygonShape3D:
		var src: PackedVector3Array = (shape as ConvexPolygonShape3D).points if shape is ConvexPolygonShape3D\
		else (shape as ConcavePolygonShape3D).get_faces()
		var pts: = PackedVector3Array()
		for p in src:
			pts.append(p * s)
		var o: = ConvexPolygonShape3D.new()
		o.points = pts
		out = o
	return [out, Transform3D(b, t.origin)]



static func _low_of(item: Node3D, inv: Transform3D) -> float:
	var low: = INF
	for cs in item.find_children("*", "CollisionShape3D", true, false):
		var s: = cs as CollisionShape3D
		if s.shape and not s.disabled and not _under_area(s, item) and not _in_cap(s, item):
			low = minf(low, ((inv * s.global_transform) * s.shape.get_debug_mesh().get_aabb()).position.y)
	return low if low < INF else 0.0




static func _visual_box(body: Node3D, all: = false) -> AABB:
	var inv: = body.global_transform.affine_inverse()
	var box: = AABB()
	var first: = true
	for v in body.find_children("*", "VisualInstance3D", true, false):
		var vi: = v as VisualInstance3D
		if vi.layers == 0 and not all:
			continue
		var a: = (inv * vi.global_transform) * vi.get_aabb()
		if first:
			box = a
			first = false
		else:
			box = box.merge(a)
	return box


static func _mass_of(save_name: String, box: AABB) -> float:
	var kind: = save_name
	for prefix: String in GROUPS + TOYS:
		if kind.begins_with(prefix + "_"):
			kind = kind.substr(prefix.length() + 1)
	kind = kind.to_lower()
	var parts: = kind.rsplit("_", true, 1)
	var made: = kind.rsplit("_", true, 3)
	if made.size() == 4 and made[1].begins_with("m") and made[1].substr(1).is_valid_int() and made[2].is_valid_int() and made[3].is_valid_int():
		kind = made[0]
	elif parts.size() == 2 and parts[1].is_valid_int():
		kind = parts[0]
	if MASS.has(kind):
		return MASS[kind]
	var bare: = kind
	while bare.length() > 1 and bare.right(1).is_valid_int():
		bare = bare.left(bare.length() - 1)
	if MASS.has(bare):
		return MASS[bare]
	var v: = box.size.x * box.size.y * box.size.z
	return clampf(v * 300.0, 0.2, 20.0)



static func _clean_name(s: String) -> String:
	var out: = ""
	for ch in s:
		if ch == " " or ch == "(" or ch == ")":
			if not out.ends_with("_"):
				out += "_"
		else:
			out += ch
	return out.trim_suffix("_")


func _generator() -> Object:
	var terrain: = get_tree().get_first_node_in_group(&"alapok_terrain")
	return terrain.get("generator") if terrain else null


func _ground(gen: Object, p: Vector3) -> float:
	var w: = FloatingOrigin.to_world_of(self, p)
	var r: = 2.0
	var sum: = 0.0
	for dz: float in [ - r, 0.0, r]:
		for dx: float in [ - r, 0.0, r]:
			sum += float(gen.call("height", w.x + dx, w.z + dz))
	return FloatingOrigin.to_local_of(self, Vector3(w.x, sum / 9.0, w.z)).y
