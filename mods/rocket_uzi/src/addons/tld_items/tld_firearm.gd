extends Node



















const KILLS: = preload("res://addons/tld_items/tld_kills.gd")
const Controls: = preload("res://addons/tld_items/tld_controls.gd")
const Data: = preload("tld_gun_values.gd")
# --- Rocket Uzi (mod) ---
const RocketData: = preload("res://addons/rocket_uzi/rocket_uzi_data.gd")
const RocketBlast: GDScript = preload("res://addons/rocket_uzi/rocket_uzi_blast.gd")
const BULLET_HOLES: = preload("res://addons/tld_items/tld_bullet_holes.gd")
const ROOT: = "res://assets/items/pickupable/firearm/"
const AMMO_ROOT: = "res://assets/items/pickupable/ammo/"
const SND: = "res://assets/items/pickupable/firearm/_shared/"
const SOUNDS: = {
	"revolver": {shot = ROOT + "revolver/shot.ogg", close = SND + "bbgun_close.ogg", move = SND + "bbgun_move.ogg", 
		reload = SND + "bbgun_reload.ogg", turn = "res://assets/shared/sounds/teker.ogg"}, 
	"shotgun": {shot = SND + "shotgunsound.ogg", open = SND + "afw_shotgun_open.ogg", close = SND + "afw_shotgun_close.ogg", 
		reload = SND + "afw_shotgun_load.ogg"}, 
	"geppityu": {shot = "res://assets/shared/sounds/explosiob.ogg", open = SND + "bbgun_open.ogg", open_end = SND + "bbgun_close.ogg", 
		close = SND + "bbgun_close.ogg", move = SND + "bbgun_move.ogg", reload = SND + "bbgun_reload.ogg"}, 
}
const FALSE_SHOT: = "res://assets/shared/sounds/teker.ogg"
var HIT_FLESH: String = preload("res://addons/tld_items/tld_bullet_holes.gd").flesh_sound()
const HIT_SAND: = "res://assets/shared/sounds/blood01.ogg"
const HIT_HARD: = "res://assets/shared/sounds/collide06.ogg"
const HIT_GLASS: = "res://assets/shared/sounds/collide08.ogg"
const HOLD_TIME: = 0.25
const REACH: = 2.2
const RANGE: = 400.0
const RABBIT_PER_J: = 0.4 / 22.5
const WORKER_REVOLVER_J: = 722.6
const BORG_MG_BODY: = 7
const BORG_MG_HEAD: = 2
const WORKER_REVOLVER_HITS: = 3.0

const POSE: = {"revolver": Vector3(0.14, -0.17, -0.42), "rifle": Vector3(0.17, -0.19, -0.24)}
const POSE_R: = Vector3(0.1, -0.2, -0.36)
const TILT_R: = Vector3(0.45, 0.45, -0.35)

var player: Node3D

var _r_down: = false
var _r_time: = 0.0
var _r_moved: = 0.0
var _pulling: = false
var _last_pulling: = false
var _false_once: = false
var _look: = 0.0
var _snd: AudioStreamPlayer3D
var _move_snd: AudioStreamPlayer3D
var _flash: OmniLight3D

# --- Rocket Uzi multiplayer (mod) ---
var _rocket_seq := 0
var _rocket_ghosts := {}
var _rocket_launches := {}
var _rocket_exploded_ids := {}
var _rocket_fx_seen := {}
var _rocket_gc_t := 0.0
# --- Rocket Uzi multiplayer (mod) fin ---


func _ready() -> void :
	process_priority = 1000
	_snd = AudioStreamPlayer3D.new()
	_snd.unit_size = 4.0
	_snd.bus = &"Effects" if AudioServer.get_bus_index(&"Effects") >= 0 else &"Master"
	add_child(_snd)
	_move_snd = AudioStreamPlayer3D.new()
	_move_snd.unit_size = 2.0
	_move_snd.bus = _snd.bus
	add_child(_move_snd)
	Controls.define()
	var grip: Node = load("res://addons/tld_items/tld_shotgun_grip.gd").new()
	grip.name = "ShotgunGrip"
	add_child(grip)




func _interactor() -> Interactor:
	if not is_instance_valid(player):
		return null
	for c in player.get_children():
		if c is Interactor:
			return c
	return null



func _held() -> RigidBody3D:
	var it: = _interactor()
	if it == null or it.held == null or not is_instance_valid(it.held) or it.held_mode != Interactor.CarryMode.FIXED\
	or it.held.has_meta(&"climb_hidden"):
		return null
	return it.held if kind_of(it.held) != "" else null



# --- Rocket Uzi (mod) ---
# Arme a chargeur interchangeable : geppityu, ou tout schema declarant mag_swap.
static func _mag_kind(w: Dictionary) -> bool:
	return str(w.get("kind", "")) == "geppityu" or bool(w.get("mag_swap", false))


static func kind_of(b: Node) -> String:
	if b == null:
		return ""
	for c in b.get_children():
		var f: = str(c.scene_file_path)
		if f.begins_with(ROOT):
			var k: = f.get_file().get_basename()
			if Data.GUNS.has(k) or k == RocketData.KIND:  # --- Rocket Uzi (mod) ---

				return k
	return ""


static func _root(b: Node) -> Node3D:
	for c in b.get_children():
		if str(c.scene_file_path).begins_with(ROOT):
			return c as Node3D
	return null


static func ammo_kind(b: Node) -> String:
	if b == null:
		return ""
	for c in b.get_children():
		var f: = str(c.scene_file_path)
		if f.begins_with(AMMO_ROOT):
			var k: = f.get_file().get_basename()
			if Data.BOXES.has(k):
				return k
	return ""


func _w(b: Node) -> Dictionary:
	var k: = kind_of(b)
	if k == RocketData.KIND:  # --- Rocket Uzi (mod) ---
		return RocketData.WEAPON
	return Data.GUNS.get(k, {})


func _sounds(b: Node) -> Dictionary:
	var k: = kind_of(b)
	if k == RocketData.KIND:  # --- Rocket Uzi (mod) ---
		return RocketData.SOUNDS
	return SOUNDS.get("shotgun" if k.begins_with("shotgun") else k, {})



func wants_click() -> bool:
	return _held() != null




func _fr(b: Node) -> float:
	return float(b.get_meta(&"fa_fr", 0.0))

func _ammo(b: Node) -> int:
	var w: = _w(b)
	if w.get("kind") == "revolver":
		var n: = 0
		for x in _chambers(b):
			n += 1 if x else 0
		return n
	return int(b.get_meta(&"fa_ammo", 0))

func _chambers(b: Node) -> Array:
	var c: Variant = b.get_meta(&"fa_chambers") if b.has_meta(&"fa_chambers") else null
	if c is Array and (c as Array).size() == (_w(b).get("bullets", []) as Array).size():
		return c
	var a: = []
	a.resize((_w(b).get("bullets", []) as Array).size())
	a.fill(false)
	b.set_meta(&"fa_chambers", a)
	return a

func _has_mag(b: Node) -> bool:
	return bool(b.get_meta(&"fa_mag", false))


static func box_rounds(box: Node) -> int:
	if not box.has_meta(&"fa_rounds"):
		var a: Dictionary = Data.BOXES.get(ammo_kind(box), {})
		if a.is_empty():
			return 0
		var h: = absi(hash(str(box.name)))
		box.set_meta(&"fa_rounds", int(a.min_start) + h % maxi(1, int(a.max_start) - int(a.min_start) + 1))
	return int(box.get_meta(&"fa_rounds"))



func _fr_ok(b: Node, rule: Array) -> bool:
	var v: = _fr(b)
	match str(rule[0]):
		"eq": return is_equal_approx(v, float(rule[1]))
		"gt": return v > float(rule[1])
		"lt": return v < float(rule[1])
		"near": return absf(v - float(rule[1])) < float(rule[2])
	return false


func _can_shoot(b: Node) -> bool:
	return _fr_ok(b, _w(b).shoot)


func _can_load(b: Node) -> bool:
	return _fr_ok(b, _w(b).reload)




func _input(event: InputEvent) -> void :
	var b: = _held()
	if b == null or not Core.mouse_should_be_captured():


		_r_down = false
		_pulling = false
		return
	var w: = _w(b)
	if event.is_action_pressed(&"tld_reload", false):
		_r_down = true
		_r_time = 0.0
		_r_moved = 0.0
		get_viewport().set_input_as_handled()
	elif event.is_action_released(&"tld_reload"):
		_r_down = false
		if _r_time < HOLD_TIME and _r_moved < 12.0:
			_reload(b)
		get_viewport().set_input_as_handled()
	elif _r_down and event is InputEventMouseMotion and bool(w.breaks) and not _vr():
		var m: = (event as InputEventMouseMotion).relative
		_r_moved += m.length()
		var look: = Core.mouse_look((event as InputEventMouseMotion).screen_relative)
		var lx: = rad_to_deg(look.x)
		var ly: = rad_to_deg( - look.y)
		var pf: = lx if bool(w.use_x) else (ly if bool(w.use_y) else 0.0)
		_set_fr(b, clampf(_fr(b) + pf * float(w.fr_speed), 0.0, 1.0))
		get_viewport().set_input_as_handled()
	elif _r_down and w.get("kind") == "revolver" and (InputSetup.scroll(event) != 0\
	or event is InputEventMouseButton and event.is_pressed()):
		if InputSetup.scroll(event) != 0:
			_turn_cylinder(b, - InputSetup.scroll(event))
			get_viewport().set_input_as_handled()
	elif event.is_action(Controls.HAND):
		_pulling = event.is_pressed() and Core.mouse_should_be_captured()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"interact", false) and _can_load(b) and not _mag_kind(w):  # --- Rocket Uzi (mod) ---
		var box: = _box_in_view(b)
		if box and box_rounds(box) < int((Data.BOXES.get(ammo_kind(box), {}) as Dictionary).get("max", 0)) and _ammo(b) > 0:
			_unload(b, box)
			get_viewport().set_input_as_handled()


func _process(dt: float) -> void :
	_flush_state(dt)
	# --- Rocket Uzi multiplayer (mod) ---
	_rocket_gc_t -= dt
	if _rocket_gc_t <= 0.0:
		_rocket_gc_t = 2.0
		_prune_rocket_maps()
	# --- Rocket Uzi multiplayer (mod) fin ---


	if _flash and _flash.visible:
		_flash.light_energy = move_toward(_flash.light_energy, 0.0, dt * 40.0)
		_flash.visible = _flash.light_energy > 0.01
	var b: = _held()
	if b == null:
		_r_down = false
		_pulling = false
		_last_pulling = false
		if _move_snd.playing:
			_move_snd.stop()
		return
	if _r_down:
		_r_time += dt
		if is_instance_valid(player) and not _vr():
			player.set("look_locked", true)
	_trigger(b)
	_animate(b, dt)
	_pose(b, dt)
	_cylinder_tick(b, dt)



func _trigger(b: RigidBody3D) -> void :
	var w: = _w(b)
	if _pulling:
		var now: = Time.get_ticks_msec() / 1000.0
		if (bool(w.automatic) or not _last_pulling) and now - float(b.get_meta(&"fa_shot_t", -10.0)) >= float(w.min_shoot_time):
			_shoot(b)
	else:
		_false_once = false
	_last_pulling = _pulling




func _set_fr(b: RigidBody3D, v: float) -> void :
	var was: = _fr(b)
	if is_equal_approx(v, was):
		return
	b.set_meta(&"fa_fr", v)
	_fr_sounds(b, was, v)
	_send_state(b)


func _fr_sounds(b: Node3D, was: float, v: float) -> void :
	var s: = _sounds(b)
	if s.has("open") and was == 0.0 and v != 0.0:
		_play(s.open, b.global_position, -4.0)
	if s.has("open_end") and v == 1.0 and was != 1.0:
		_play(s.open_end, b.global_position, -4.0)
	if s.has("close") and v == 0.0 and was != 0.0:
		_play(s.close, b.global_position, -2.0)
	if s.has("move") and absf(v - was) > 0.0:
		if not _move_snd.playing:
			_move_snd.stream = load(s.move)
			_move_snd.pitch_scale = randf_range(0.9, 1.1)
			_move_snd.play()
		_move_snd.global_position = b.global_position
		_move_snd.volume_db = linear_to_db(clampf(absf(v - was) * 40.0, 0.05, 1.0))
		_move_snd.set_meta(&"until", Time.get_ticks_msec() + 100)




func _reload(b: RigidBody3D, from: Node3D = null) -> void :
	var w: = _w(b)
	if not _can_load(b):
		return
	var box: = from if from else _box_in_view(b)
	if box == null:
		box = _box_in_slots(b)
	if box == null:
		return
	if _mag_kind(w):  # --- Rocket Uzi (mod) ---
		_swap_mag(b, box)
		return
	if _ammo(b) >= int(w.ammo_max) or box_rounds(box) <= 0:
		return
	box.set_meta(&"fa_rounds", box_rounds(box) - 1)
	if w.get("kind") == "revolver":
		var c: = _chambers(b)
		for i in c.size():
			if not c[i]:
				c[i] = true
				break
		b.set_meta(&"fa_chambers", c)
	else:
		b.set_meta(&"fa_ammo", _ammo(b) + 1)
	_play(_sounds(b).get("reload", ""), b.global_position, -4.0)
	_send_state(b, true)
	_send_box(box)



func _unload(b: RigidBody3D, box: Node3D) -> void :
	var w: = _w(b)
	if w.get("kind") == "revolver":
		var c: = _chambers(b)
		for i in range(c.size() - 1, -1, -1):
			if c[i]:
				c[i] = false
				break
		b.set_meta(&"fa_chambers", c)
	else:
		b.set_meta(&"fa_ammo", _ammo(b) - 1)
	box.set_meta(&"fa_rounds", box_rounds(box) + 1)
	_play(_sounds(b).get("reload", ""), b.global_position, -4.0)
	_send_state(b, true)
	_send_box(box)




func _swap_mag(b: RigidBody3D, mag: Node3D) -> void :
	var had: = _has_mag(b)
	var left: = _ammo(b)
	b.set_meta(&"fa_ammo", box_rounds(mag))
	b.set_meta(&"fa_mag", true)
	var net: = get_node_or_null(^"/root/Net")
	var ent: = mag.get_node_or_null(^"NetEntity")
	if net and ent and bool(net.call("is_online")) and bool(net.call("is_server")):
		net.call("despawn", int(ent.get("net_id")))
	elif net and ent and bool(net.call("is_online")):
		_remove_remote.rpc_id(1, get_tree().current_scene.get_path_to(mag))
	else:
		mag.queue_free()
	if had:
		_drop_mag(b, left)
	_play(_sounds(b).get("reload", ""), b.global_position, -4.0)
	_send_state(b, true)


@rpc("any_peer", "call_remote", "reliable")
func _remove_remote(path: NodePath) -> void :
	var n: = get_tree().current_scene.get_node_or_null(path)
	var net: = get_node_or_null(^"/root/Net")
	var ent: = n.get_node_or_null(^"NetEntity") if n else null
	if net and ent and bool(net.call("is_server")):
		net.call("despawn", int(ent.get("net_id")))



func take_mag(b: RigidBody3D) -> RigidBody3D:
	if not _has_mag(b):
		return null
	var m: = _drop_mag(b, _ammo(b))
	if m:
		b.set_meta(&"fa_ammo", 0)
		b.set_meta(&"fa_mag", false)
		show_gun(b)
		_play(_sounds(b).get("reload", ""), b.global_position, -4.0)
		_send_state(b, true)
	return m


func _drop_mag(b: RigidBody3D, rounds: int) -> RigidBody3D:
	var g: = _root(b)
	var at: = g.get_node_or_null(NodePath(str(_w(b).get("mag_pos", "")))) as Node3D if g else null
	var xf: = at.global_transform if at else b.global_transform
	var path: = AMMO_ROOT + "geppityu_ammo/geppityu_ammo.tscn"
	if not ResourceLoader.exists(path):
		return null
	var scene: = get_tree().current_scene
	var body: RigidBody3D = scene.call("new_item", path, "geppityu_ammo", xf) if scene.has_method("new_item") else null
	if body:
		body.set_meta(&"fa_rounds", rounds)
	return body


func _box_in_view(b: RigidBody3D) -> Node3D:
	var n: = _seen(b)
	return n as Node3D if n and _fits(b, n) else null




func ammo_box_seen() -> Node:
	var it: = _interactor()
	var h: Variant = it.held if it else null
	if not is_instance_valid(h) or not h is RigidBody3D:
		return null
	var n: = _seen(h as RigidBody3D)
	return n if n and (ammo_kind(n) != "" or preload("res://addons/tld_items/tld_airgun.gd").is_box(n)) else null


func _seen(b: RigidBody3D) -> Node:
	var cam: = get_viewport().get_camera_3d()
	if cam == null or not is_instance_valid(player):
		return null
	var ray: = CharacterController.view_ray(player, cam)
	var from: Vector3 = ray[0]
	var q: = PhysicsRayQueryParameters3D.create(from, from + (ray[1] as Vector3) * REACH, Layers.PROPS | Layers.WORLD | Layers.INTERACT)
	var ex: Array[RID] = [b.get_rid()]
	if player is CollisionObject3D:
		ex.append((player as CollisionObject3D).get_rid())
	q.exclude = ex
	var hit: = player.get_world_3d().direct_space_state.intersect_ray(q)
	return null if hit.is_empty() else hit.collider as Node


func _box_in_slots(b: RigidBody3D) -> Node3D:
	var hud: = get_parent().get_node_or_null(^"Hud")
	if hud == null:
		return null
	for s in hud.get("slots"):
		if is_instance_valid(s) and s is Node and _fits(b, s as Node) and box_rounds(s as Node) > 0:
			return s as Node3D
	return null



func _fits(b: Node, box: Node) -> bool:
	var a: Dictionary = Data.BOXES.get(ammo_kind(box), {})
	return not a.is_empty() and int(a.type) == int(_w(b).ammo_type)




func _turn_cylinder(b: RigidBody3D, steps: int) -> void :
	b.set_meta(&"fa_cyl_q", int(b.get_meta(&"fa_cyl_q", 0)) + steps)
	_send_state(b)



func _cylinder_tick(b: RigidBody3D, dt: float) -> void :
	var w: = _w(b)
	if w.get("kind") != "revolver":
		return
	var queued: = int(b.get_meta(&"fa_cyl_q", 0))
	var t: = float(b.get_meta(&"fa_cyl_t", 0.0))
	if t <= 0.0 and queued != 0:
		var step: = 1 if queued > 0 else -1
		b.set_meta(&"fa_cyl_q", queued - step)
		b.set_meta(&"fa_cyl_dir", step)
		t = 1.0
		_play(_sounds(b).get("turn", ""), b.global_position, 0.0)
	if t > 0.0:
		t -= dt / (float(w.cyl_time) / clampf(absf(queued) + 1.0, 1.0, 5.0))
		if t <= 0.0:
			t = 0.0
			b.set_meta(&"fa_cyl", int(b.get_meta(&"fa_cyl", 0)) + int(b.get_meta(&"fa_cyl_dir", 1)))
		b.set_meta(&"fa_cyl_t", t)



func _selected(b: RigidBody3D) -> int:
	var g: = _root(b)
	var w: = _w(b)
	var pos: = g.get_node_or_null(NodePath(str(w.shoot_pos))) as Node3D if g else null
	if pos == null:
		return 0
	var best: = 0
	var d: = INF
	var bl: Array = w.bullets
	for i in bl.size():
		var n: = g.get_node_or_null(NodePath(str(bl[i]))) as Node3D
		if n:
			var dd: = n.global_position.distance_squared_to(pos.global_position)
			if dd < d:
				d = dd
				best = i
	return best




func _shoot(b: RigidBody3D) -> void :
	var w: = _w(b)
	if not _can_shoot(b):
		return
	var vr: = _vr()
	if vr:
		b.global_transform = vr.call("aimed", b.global_transform)
	var now: = Time.get_ticks_msec() / 1000.0
	b.set_meta(&"fa_shot_t", now)
	b.set_meta(&"fa_anim_t", now)
	var fired: = false
	match str(w.kind):
		"revolver":
			var c: = _chambers(b)
			var sel: = _selected(b)
			fired = bool(c[sel])
			c[sel] = false
			b.set_meta(&"fa_chambers", c)
			_turn_cylinder(b, 1)
		"geppityu", "rocket_uzi":  # --- Rocket Uzi (mod) : motif multiple ---
			fired = _has_mag(b) and _ammo(b) > 0
			if fired:
				b.set_meta(&"fa_ammo", _ammo(b) - 1)
		_:
			fired = _ammo(b) > 0
			if fired:
				b.set_meta(&"fa_ammo", _ammo(b) - 1)

	b.set_meta(&"fa_cond_ammo", _ammo(b) + (1 if fired else 0))
	var g: = _root(b)
	var muzzle: = g.get_node_or_null(NodePath(str(w.muzzle))) as Node3D if g else null
	var at: = muzzle.global_position if muzzle else b.global_position
	if not fired:
		if not _false_once:
			_false_once = true
			_play(FALSE_SHOT, at, -6.0)
			_fx_all(b, false)
		_send_state(b)
		return
	b.set_meta(&"fa_fired_t", now)
	_bang = _play(_sounds(b).get("shot", ""), at, linear_to_db(maxf(0.05, float(w.audio))))
	_muzzle_flash(at)
	_smoke(b, - cam_fwd())
	_fx_all(b, true, _muzzle_fire(b))
	_send_state(b)
	if str(w.kind) == RocketData.KIND:  # --- Rocket Uzi (mod) ---
		_fire_rocket(b)
		return
	var cam: = get_viewport().get_camera_3d()
	if cam == null:
		return
	var tipus: = int(w.ammo_type)
	var energy: = Data.energy(tipus)
	_knock = SHOTGUN_KNOCK_ALIVE if int(w.shot_count) > 1 else 1.0
	_fling = SHOTGUN_FLING
	_prop_knock = SHOTGUN_KNOCK if int(w.shot_count) > 1 else 1.0
	_struck.clear()
	if w.get("kind") == "revolver":

		var sg: Dictionary = Data.GUNS.shotgun1
		var sg_t: = int(sg.ammo_type)
		var sg_e: = Data.energy(sg_t)


		_knock = REVOLVER_KNOCK * SHOTGUN_KNOCK_ALIVE
		_fling = SHOTGUN_FLING * REVOLVER_KNOCK
		_prop_knock = REVOLVER_KNOCK * SHOTGUN_KNOCK * float(sg.shot_count) * sqrt(sg_e) / sqrt(maxf(energy, 1.0))
	_rock_by = ROCK_SHOTGUN / float(w.shot_count) if int(w.shot_count) > 1 else (ROCK_MG if str(w.kind) == "geppityu" else ROCK)
	_thrown.clear()
	var from: = cam.global_position
	var ahead: = - cam.global_basis.z
	if _vr():
		ahead = - b.global_basis.z.normalized()
		from = b.global_transform * Vector3(b.to_local(at).x, b.to_local(at).y, _grip(b, "RHPos", Vector3.ZERO).z)
	for s in int(w.shot_count):
		var dir: = ahead
		if int(w.shot_count) > 1:
			dir = (dir * 10.0 + _in_sphere() * float(w.spread)).normalized()
		_ray(b, from, dir, energy, s == 0)
	if not _struck.is_empty():
		_throw_struck(ahead, 1.0 / float(w.shot_count) if int(w.shot_count) > 1 else (MG_THROW if str(w.kind) == "geppityu" else REVOLVER_KNOCK))






# --- Rocket Uzi (mod) ---
# Lance une roquette depuis la camera (pas de hitscan, pas de _ray pour ce type).
# Les proprietes de rocket_uzi_rocket.gd sont renseignees avant add_child().
func _fire_rocket(b: RigidBody3D) -> void :
	var scene: = get_tree().current_scene
	var cam: = get_viewport().get_camera_3d()
	if scene == null or cam == null:
		return
	var dir: = (- cam.global_basis.z).normalized()
	var from: = cam.global_position + dir * RocketData.LAUNCH_OFFSET
	var ex: Array[RID] = [b.get_rid()]
	if player is CollisionObject3D:
		ex.append((player as CollisionObject3D).get_rid())
	_launch_rocket(cam.global_position, from, dir, ex)


# --- Rocket Uzi multiplayer (mod) ---
# Reseau : le tireur simule le vol et l'impact de sa roquette (autoritaire sur
# son projectile, comme les armes hitscan). L'hote (pair 1) est autoritaire
# pour les effets au sol de l'explosion (degats, poussees, vitres, cassables)
# et diffuse le FX d'explosion. Chaque pair voit la roquette (fantome visuel
# pour les autres) et le FX via le noeud Firearm present au meme chemin.
func _net_obj() -> Node :
	return get_node_or_null(^"/root/Net")


func _net_online() -> bool :
	var net := _net_obj()
	return net != null and bool(net.call("is_online"))


func _launch_rocket(cam_from: Vector3, from: Vector3, dir: Vector3, excluded: Array[RID]) -> Node3D :
	var scene := get_tree().current_scene
	if scene == null:
		return null
	var script: GDScript = load("res://addons/rocket_uzi/rocket_uzi_rocket.gd") as GDScript
	if script == null:
		return null
	_rocket_seq += 1
	var online := _net_online()
	var net := _net_obj()
	var peer := 0
	if online and net != null:
		peer = int(net.call("my_id"))
	var rid := ("%d:%d:%d" % [peer, Time.get_ticks_msec(), _rocket_seq]) if online else ("solo:%d" % _rocket_seq)
	var r: Node3D = script.new() as Node3D
	if r == null:
		return null
	r.set("ghost", false)
	r.set("rocket_id", rid)
	r.set("firearm_node", self)
	r.set("shooter_node", player if is_instance_valid(player) else null)
	r.set("excluded_rids", excluded)
	r.set("camera_from", cam_from)
	r.set("start_pos", from)
	r.set("direction", dir)
	r.name = "RocketUziRocket"
	scene.add_child(r)
	if online and net != null:
		var from_w := FloatingOrigin.to_world_of(self, from)
		if peer == 1:
			_record_rocket_launch(rid, from_w, dir, 1)
		_rocket_fire_remote.rpc(rid, from_w, dir, peer)
	return r


func _record_rocket_launch(rid: String, from_w: Vector3, dir: Vector3, shooter_peer: int) -> void :
	_rocket_launches[rid] = {"t_ms": Time.get_ticks_msec(), "from": from_w, "dir": dir, "shooter": shooter_peer}


func _drop_rocket_ghost(rid: String) -> void :
	var g: Variant = _rocket_ghosts.get(rid)
	_rocket_ghosts.erase(rid)
	if g != null and is_instance_valid(g):
		var n := g as Node
		if n != null:
			n.queue_free()


func _spawn_rocket_blast(at: Vector3, normal: Vector3, dir: Vector3, rid: String) -> void :
	var scene := get_tree().current_scene
	if scene == null:
		return
	var blast: Node3D = RocketBlast.new() as Node3D
	if blast == null:
		return
	blast.set("normal", normal)
	blast.set("blast_dir", dir)
	blast.set("radius", RocketData.BLAST_RADIUS)
	blast.set("blast_id", rid)
	blast.name = "RocketBlast"
	scene.add_child(blast)
	blast.global_position = at


func _apply_rocket_blast(at: Vector3, dir: Vector3, excluded: Array[RID] = []) -> void :
	var scene := get_tree().current_scene
	if scene == null or not is_instance_valid(scene):
		return
	var root3d := scene as Node3D
	if root3d == null:
		return
	var world := root3d.get_world_3d()
	if world == null:
		return
	var space := world.direct_space_state
	if space == null:
		return
	RocketBlast.apply_effects(scene, space, at, dir, excluded)


## Appele par la roquette non-fantome du pair tireur au moment de l'impact.
func _rocket_exploded(rid: String, at: Vector3, normal: Vector3, dir: Vector3) -> void :
	var now := Time.get_ticks_msec()
	if not _net_online():
		if _rocket_exploded_ids.has(rid):
			return
		_rocket_exploded_ids[rid] = now
		_apply_rocket_blast(at, dir, [])
		_spawn_rocket_blast(at, normal, dir, rid)
		_prune_rocket_maps()
		return
	var net := _net_obj()
	var me := int(net.call("my_id")) if net != null else 0
	if me == 1:
		_rocket_host_blast(rid, at, normal, dir, 1, true)
		return
	if _rocket_fx_seen.has(rid):
		return
	_rocket_fx_seen[rid] = now
	_spawn_rocket_blast(at, normal, dir, rid)
	_rocket_exploded_request.rpc_id(1, rid, FloatingOrigin.to_world_of(self, at), dir)
	_prune_rocket_maps()


## Hote : applique les effets au sol une seule fois, montre le FX et diffuse.
func _rocket_host_blast(rid: String, at: Vector3, normal: Vector3, dir: Vector3, shooter_peer: int, broadcast: bool) -> void :
	if _rocket_exploded_ids.has(rid):
		return
	var now := Time.get_ticks_msec()
	_rocket_exploded_ids[rid] = now
	_rocket_fx_seen[rid] = now
	_drop_rocket_ghost(rid)
	_apply_rocket_blast(at, dir, [])
	_spawn_rocket_blast(at, normal, dir, rid)
	if broadcast and _net_online():
		_rocket_blast_remote.rpc(rid, FloatingOrigin.to_world_of(self, at), dir, shooter_peer)
	_prune_rocket_maps()


@rpc("any_peer", "call_remote", "reliable")
func _rocket_fire_remote(rid: String, from_world: Vector3, dir: Vector3, shooter_peer: int) -> void :
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 0 or shooter_peer != sender:
		return
	if not _net_online():
		return
	if _rocket_exploded_ids.has(rid) or _rocket_fx_seen.has(rid) or _rocket_ghosts.has(rid):
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	var script: GDScript = load("res://addons/rocket_uzi/rocket_uzi_rocket.gd") as GDScript
	if script == null:
		return
	var from := FloatingOrigin.to_local_of(self, from_world)
	var d := dir.normalized()
	if d.length_squared() < 0.000001:
		d = Vector3.FORWARD
	var ex: Array[RID] = []
	var g: Node3D = script.new() as Node3D
	if g == null:
		return
	g.set("ghost", true)
	g.set("rocket_id", rid)
	g.set("firearm_node", null)
	g.set("shooter_node", null)
	g.set("excluded_rids", ex)
	g.set("camera_from", from)
	g.set("start_pos", from)
	g.set("direction", d)
	g.name = "RocketUziGhost"
	scene.add_child(g)
	_rocket_ghosts[rid] = g
	var net := _net_obj()
	if net != null and int(net.call("my_id")) == 1:
		_record_rocket_launch(rid, from_world, d, shooter_peer)
	_prune_rocket_maps()


@rpc("any_peer", "call_remote", "reliable")
func _rocket_exploded_request(rid: String, at_world: Vector3, dir: Vector3) -> void :
	var net := _net_obj()
	if net == null or not bool(net.call("is_online")):
		return
	if not bool(net.call("is_server")) and not bool(net.call("is_hosting")):
		return
	if _rocket_exploded_ids.has(rid):
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 0 or not rid.begins_with(str(sender) + ":"):
		return
	if _rocket_launches.has(rid):
		var info: Dictionary = _rocket_launches[rid]
		var t_ms := int(info.get("t_ms", 0))
		var elapsed := clampf(float(Time.get_ticks_msec() - t_ms) / 1000.0, 0.0, 8.0)
		var from_w: Vector3 = info.get("from", at_world)
		var max_d := RocketData.ROCKET_SPEED * elapsed + 12.0
		if from_w.distance_to(at_world) > max_d:
			var d := dir.normalized()
			if d.length_squared() < 0.000001:
				d = Vector3.FORWARD
			at_world = from_w + d * (RocketData.ROCKET_SPEED * elapsed + 2.0)
	var at := FloatingOrigin.to_local_of(self, at_world)
	_rocket_host_blast(rid, at, Vector3.UP, dir, sender, true)


@rpc("authority", "call_remote", "reliable")
func _rocket_blast_remote(rid: String, at_world: Vector3, dir: Vector3, shooter_peer: int) -> void :
	var net := _net_obj()
	if net == null or not bool(net.call("is_online")):
		return
	if int(net.call("my_id")) == 1:
		return
	_drop_rocket_ghost(rid)
	var now := Time.get_ticks_msec()
	if _rocket_fx_seen.has(rid) or _rocket_exploded_ids.has(rid):
		_rocket_exploded_ids[rid] = now
		_prune_rocket_maps()
		return
	_rocket_exploded_ids[rid] = now
	_rocket_fx_seen[rid] = now
	var at := FloatingOrigin.to_local_of(self, at_world)
	_spawn_rocket_blast(at, Vector3.UP, dir, rid)
	_prune_rocket_maps()


func _prune_rocket_maps() -> void :
	var now := Time.get_ticks_msec()
	for k: Variant in _rocket_ghosts.keys():
		var g: Variant = _rocket_ghosts[k]
		if g == null or not is_instance_valid(g) or (g is Node and (g as Node).is_queued_for_deletion()):
			_rocket_ghosts.erase(k)
	for k2: Variant in _rocket_exploded_ids.keys():
		if now - int(_rocket_exploded_ids[k2]) > 15000:
			_rocket_exploded_ids.erase(k2)
	for k3: Variant in _rocket_fx_seen.keys():
		if now - int(_rocket_fx_seen[k3]) > 15000:
			_rocket_fx_seen.erase(k3)
	for k4: Variant in _rocket_launches.keys():
		var info2: Variant = _rocket_launches[k4]
		if not (info2 is Dictionary) or now - int((info2 as Dictionary).get("t_ms", 0)) > 15000:
			_rocket_launches.erase(k4)
# --- Rocket Uzi multiplayer (mod) fin ---
# --- Rocket Uzi (mod) fin ---


const SHOTGUN_KNOCK: = 4.0
const SHOTGUN_KNOCK_ALIVE: = 3.0
const SHOTGUN_FLING: = 9.0
const REVOLVER_KNOCK: = 0.9
var _knock: = 1.0
var _fling: = SHOTGUN_FLING
var _prop_knock: = 1.0
var _thrown: = {}


func _in_sphere() -> Vector3:
	while true:
		var v: = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
		if v.length_squared() <= 1.0:
			return v
	return Vector3.ZERO


const SEATED: = preload("res://addons/tld_items/tld_seated_hit.gd")


func _ray(b: RigidBody3D, from: Vector3, dir: Vector3, energy: float, first: bool) -> void :
	var space: = player.get_world_3d().direct_space_state
	var ex: Array[RID] = [b.get_rid()]
	if player is CollisionObject3D:
		ex.append((player as CollisionObject3D).get_rid())
	ex.append_array(SEATED.own_open(player))
	var start: = from
	var end: = from + dir * RANGE
	var sat: Dictionary = SEATED.along(player, from, from + dir * RANGE, true)
	for i in 8:
		var q: = PhysicsRayQueryParameters3D.create(start, from + dir * RANGE, 
			Layers.WORLD | Layers.PROPS | Layers.VEHICLES | Layers.CHARACTERS | Layers.TRIGGERS)
		q.collide_with_areas = true
		q.exclude = ex
		var hit: = space.intersect_ray(q)
		if not sat.is_empty() and (hit.is_empty() or from.distance_to(hit.position as Vector3) >= float(sat.t)):
			end = sat.position
			_hit(sat.collider, sat.position, - dir, dir, energy)
			break
		if hit.is_empty():
			break
		var o: = hit.collider as Node
		var at: Vector3 = hit.position
		end = at
		if not sat.is_empty() and SEATED.of_vehicle(o, sat.vehicle):
			_mark_all(at, hit.normal, dir, 0.5 if int(_w(b).shot_count) > 1 else 1.0)
			ex.append((o as CollisionObject3D).get_rid())
			start = at
			end = from + dir * RANGE
			continue
		if o == null or o == player or player.is_ancestor_of(o) or (o is Area3D and not _is_flesh(o)):
			if o is CollisionObject3D:
				ex.append((o as CollisionObject3D).get_rid())
			start = at
			continue
		var through: = o.is_in_group(&"Glass") or o.is_in_group(&"Plant") or o.is_in_group(&"Cobweb")

		if not o.is_in_group(&"Plant") and not o.is_in_group(&"Cobweb"):
			_mark_all(at, hit.normal, dir, 0.5 if int(_w(b).shot_count) > 1 else 1.0)
		_hit(o, at, hit.normal, dir, energy)
		if not through:
			break
		ex.append((o as CollisionObject3D).get_rid())
		start = at
		end = from + dir * RANGE
	var glass: = get_tree().current_scene.get_node_or_null(^"Glass")
	if glass:
		glass.call("strike", from, end, 1.0, 0.25, 1)


func _is_flesh(o: Node) -> bool:
	var n: = o
	while n and n != get_tree().root:
		if n.has_method("hurt"):
			return true
		n = n.get_parent()
	return false


func _hit(o: Node, at: Vector3, normal: Vector3, dir: Vector3, energy: float) -> void :
	var net: = get_node_or_null(^"/root/Net")

	var ent = net.call("entity_of", o) if net else null
	if ent != null and int(ent.get("player_peer")) != 0 and o != player:
		var needs: = get_parent().get_node_or_null(^"Needs")
		if needs:
			needs.call("hit_player", int(ent.get("player_peer")), energy * Data.HP_A_JOULE, "a gun")
			var peer: = int(ent.get("player_peer"))

			var st: Variant = o.get("seat")
			var in_car: bool = is_instance_valid(st) and is_instance_valid(st.get("vehicle")) and not SEATED.in_open(st.get("vehicle"))
			if _knock > 1.0 and not in_car and not _thrown.has(peer) and needs.has_method("throw_off_peer"):
				_thrown[peer] = true
				var fling: = Vector3(dir.x, 0.0, dir.z).normalized() * _fling
				needs.call("throw_off_peer", peer, fling, 20.0, "a revolver" if _fling < SHOTGUN_FLING else "a shotgun")
		_hit_fx(HIT_FLESH, at, dir, 1.0)
		return

	var n: = o
	while n and n != get_tree().root and not n.has_method("shot"):
		n = n.get_parent()
	if n and n.has_method("shot"):

		var head: bool = n.has_method("is_head_hit") and bool(n.call("is_head_hit", at, dir))
		var gb: = _held()

		if head and _is_shotgun(gb) and n.has_method("blow_head"):
			n.call("blow_head", dir)
			_hit_fx(BULLET_HOLES.sound_for(n), at, dir, 2.0)
			return
		if gb and str(_w(gb).get("kind", "")) == "geppityu" and n.has_method("shot_hits"):
			n.call("shot_hits", dir * _knock, at, BORG_MG_BODY, BORG_MG_HEAD)
		else:
			n.call("shot", dir * _knock, at, energy / WORKER_REVOLVER_J * WORKER_REVOLVER_HITS)
		_hit_fx(BULLET_HOLES.sound_for(n), at, dir, 2.0 if head else 1.3)
		return

	var who: = o
	while who and who != get_tree().root and not who.has_method("hurt"):
		who = who.get_parent()
	if who and who != get_tree().root and who.has_method("hurt"):
		var amount: = energy * RABBIT_PER_J
		var e = net.call("entity_of", who) if net else null

		if (e == null or bool(e.call("is_local_owner"))) and _is_shotgun(_held()) and who.has_method("blow_head")\
		and who.has_method("is_head_hit") and bool(who.call("is_head_hit", at, dir)):
			KILLS.by = KILLS.ME
			who.call("blow_head", dir)
			KILLS.by = 0
			_hit_fx(HIT_FLESH, at, dir, 2.0)
			return
		if e == null or bool(e.call("is_local_owner")):
			KILLS.by = KILLS.ME
			who.call("hurt", amount, dir * 3.0 * _knock, 0.0)
			KILLS.by = 0
		else:
			_hurt_remote.rpc_id(1, get_path_to(who), amount, dir * 3.0 * _knock)
		_hit_fx(HIT_FLESH, at, dir, 1.0)
		return


	if o is RigidBody3D and _is_carcass(o):
		_struck.append(o)
		_hit_fx(BULLET_HOLES.sound_for(o), at, dir, 1.0)
		return
	if preload("res://addons/tld_items/tld_explosive.gd").hit(o):
		return

	if o.is_in_group(&"tld_breakable"):
		var br: = get_tree().current_scene.get_node_or_null(^"Breakables")
		if br:
			br.call("smash", o, dir * 2.0)
	var kind: = BULLET_HOLES.kind_at(o, at, dir)

	if o is Vehicle and not o.has_method("_dynamo"):
		_rock(o as Vehicle, dir)

	elif o is RigidBody3D:
		var grab: = get_parent().get_node_or_null(^"Grab")
		if grab and grab.has_method("_force"):
			var rb: = o as RigidBody3D
			grab.call("_force", rb, (dir * sqrt(energy) * 5.0 * _prop_knock).limit_length(rb.mass * 40.0), at - rb.global_position)
	var snd: = HIT_GLASS if o.is_in_group(&"Glass") else (HIT_SAND if o.is_in_group(&"alapok_terrain") or o.get_parent() and o.get_parent().is_in_group(&"alapok_terrain") else HIT_HARD)
	if kind == "metal":
		snd = BULLET_HOLES.metal_sound()
	elif kind == "glass":
		snd = HIT_GLASS
	_hit_fx(snd, at, dir, 0.0)






const CARCASS_THROW: = 6.5
const CARCASS_UP: = 0.35
const CARCASS_ROLL: = 2.0
const CARCASS_KG: = 80.0
const MG_THROW: = 0.2
var _struck: Array[RigidBody3D] = []

func _throw_struck(ahead: Vector3, a_round: float) -> void :
	var grab: = get_parent().get_node_or_null(^"Grab")
	var flat: = Vector3(ahead.x, 0.0, ahead.z)
	if grab == null or flat.length() < 0.01:
		_struck.clear()
		return
	var hard: = maxf(flat.length(), 0.3)
	flat = flat.normalized()
	var bodies: = []
	for b in _struck:
		if not is_instance_valid(b):
			continue
		var known: = false
		for g: Array in bodies:
			if (g[0] as Array).has(b):
				g[1] += 1
				known = true
				break
		if not known:
			bodies.append([_whole_body(grab, b), 1])
	_struck.clear()
	for g: Array in bodies:
		var parts: Array = g[0]
		var kg: = 0.0
		var mid: = Vector3.ZERO
		var v: = Vector3.ZERO
		for b: RigidBody3D in parts:
			kg += b.mass
			mid += b.global_position * b.mass
			v += b.linear_velocity * b.mass
		mid /= kg
		v /= kg
		var share: = minf(float(g[1]) * a_round, 1.0)
		var way: = (flat + Vector3.UP * CARCASS_UP).normalized()
		var most: = CARCASS_THROW * clampf(sqrt(CARCASS_KG / kg), 0.4, 1.0)

		var by: = minf(most * share * hard, maxf(most - v.dot(way), 0.0))
		if by < 0.01:
			continue
		var roll: = Vector3.UP.cross(flat) * CARCASS_ROLL * by / most
		for b: RigidBody3D in parts:
			var dv: = way * by + roll.cross(b.global_position - mid)
			grab.call("_force", b, (dv * b.mass).limit_length(190.0), Vector3.ZERO)



static func _whole_body(grab: Node, b: RigidBody3D) -> Array:
	var out: Array = [b]
	out.append_array(grab.call("_hanging_on", b))
	if out.size() > 1 or b.get_parent() == null:
		return out
	var joints: Array[Joint3D] = []
	for c in b.get_parent().get_children():
		if c is Joint3D:
			joints.append(c)
	var i: = 0
	while i < out.size():
		for j in joints:
			var one: = j.get_node_or_null(j.node_a) as RigidBody3D
			var two: = j.get_node_or_null(j.node_b) as RigidBody3D
			var other: RigidBody3D = two if one == out[i] else (one if two == out[i] else null)
			if other != null and not out.has(other):
				out.append(other)
		i += 1
	return out




const ROCK: = 55.0
const ROCK_SHOTGUN: = 75.0
const ROCK_MG: = 14.0
const ROCK_WAKE: = 0.08
const ROCK_MOST: = 0.12

var _rock_by: = ROCK

func _rock(car: Vehicle, dir: Vector3) -> void :
	var over: = Vector3.UP.cross(Vector3(dir.x, 0.0, dir.z)) * _rock_by
	_rock_here(car, over)
	var net: = get_node_or_null(^"/root/Net")
	if net and bool(net.call("is_online")):
		_rock_remote.rpc(get_path_to(car), over)


@rpc("any_peer", "call_remote", "unreliable")
func _rock_remote(path: NodePath, over: Vector3) -> void :
	var car: = get_node_or_null(path) as Vehicle
	if car and over.is_finite():
		_rock_here(car, over.limit_length(ROCK_SHOTGUN))



func _rock_here(car: Vehicle, over: Vector3) -> void :
	if car.freeze or not car.is_simulated_here() or over.length() < 0.001:
		return
	var st: = PhysicsServer3D.body_get_direct_state(car.get_rid())
	if st == null:
		return
	var turn: = st.inverse_inertia_tensor * over
	var way: = over.normalized()
	var room: = ROCK_MOST - car.angular_velocity.dot(way)
	var by: = turn.dot(way)
	if by <= 0.0 or room <= 0.0:
		return
	if car.sleeping and by > 0.01:
		by = maxf(by, ROCK_WAKE)
	car.sleeping = false
	car.angular_velocity += way * minf(by, room)

func _is_shotgun(gb: RigidBody3D) -> bool:
	return gb != null and is_instance_valid(gb) and int(_w(gb).get("shot_count", 1)) > 1

func _is_carcass(o: Node) -> bool:
	var n: = o
	for i in 6:
		if n == null or n == get_tree().current_scene:
			return false
		if n.is_in_group(&"tld_carcass"):
			return true
		n = n.get_parent()
	return false


@rpc("any_peer", "call_remote", "reliable")
func _hurt_remote(path: NodePath, amount: float, push: Vector3) -> void :
	var n: = get_node_or_null(path)
	if n and n.has_method("hurt"):
		KILLS.by = multiplayer.get_remote_sender_id()
		n.call("hurt", clampf(amount, 0.0, 50.0), push.limit_length(10.0), 0.0)
		KILLS.by = 0


func _hit_fx(sound: String, at: Vector3, dir: Vector3, blood: float) -> void :
	if blood > 0.0:
		_under_the_hit()
		BULLET_HOLES.hurt_fx(get_tree().current_scene as Node3D, sound, at, dir, blood)
	elif BULLET_HOLES.is_metal_sound(sound):
		_under_the_hit()
		BULLET_HOLES.hit_sound(get_tree().current_scene, sound, at)
	else:
		_play(sound, at, -2.0)
	var net: = get_node_or_null(^"/root/Net")
	if net and bool(net.call("is_online")):
		_hit_fx_remote.rpc(sound, FloatingOrigin.to_world_of(self, at), dir, blood)


@rpc("any_peer", "call_remote", "unreliable")
func _hit_fx_remote(sound: String, at_world: Vector3, dir: Vector3, blood: float) -> void :
	var at: = FloatingOrigin.to_local_of(self, at_world)
	if blood > 0.0:
		BULLET_HOLES.hurt_fx(get_tree().current_scene as Node3D, sound, at, dir, blood)
	elif BULLET_HOLES.is_metal_sound(sound):
		BULLET_HOLES.hit_sound(get_tree().current_scene, sound, at)
	else:
		_play(sound, at, -2.0)



func _mark_all(at: Vector3, normal: Vector3, dir: Vector3, caliber: float) -> void :
	BULLET_HOLES.mark(get_tree().current_scene, at, normal, dir, caliber)
	var net: = get_node_or_null(^"/root/Net")
	if net and bool(net.call("is_online")):
		_mark_remote.rpc(FloatingOrigin.to_world_of(self, at), normal, dir, caliber)


@rpc("any_peer", "call_remote", "unreliable")
func _mark_remote(at_world: Vector3, normal: Vector3, dir: Vector3, caliber: float) -> void :
	BULLET_HOLES.mark(get_tree().current_scene, FloatingOrigin.to_local_of(self, at_world), normal, dir, clampf(caliber, 0.1, 2.0))





const BARREL_X: = 0.011
var _smoke_node: Node3D
func _smoke(b: RigidBody3D, fwd: Vector3) -> void :
	if _smoke_node == null or not is_instance_valid(_smoke_node):
		_smoke_node = Node3D.new()
		_smoke_node.name = "GunSmoke"
		_smoke_node.set_script(load("res://addons/tld_items/tld_gun_smoke.gd"))
		get_tree().current_scene.add_child(_smoke_node)
	var w: = _w(b)
	var g: = _root(b)
	var muzzle: = g.get_node_or_null(NodePath(str(w.muzzle))) as Node3D if g else null
	if muzzle == null:
		_smoke_node.call("shot", b, Vector3.ZERO, fwd)
		return
	var barrel: = g.get_node_or_null(^"shotgun4/Barrel") as Node3D
	if barrel == null:
		_smoke_node.call("shot", muzzle, Vector3.ZERO, fwd)
		return
	var side: = -1 if _ammo(b) > 0 else 1
	_smoke_node.call("shot", barrel, barrel.global_transform.affine_inverse() * (muzzle.global_transform * Vector3(BARREL_X * side, 0.0, 0.0)), fwd, side)




var _fire_node: Node3D
func _muzzle_fire(b: RigidBody3D, nth: = 0) -> int:
	if str(_w(b).kind) != "geppityu":
		return 0
	var g: = _root(b)
	var mz: = g.get_node_or_null(NodePath(str(_w(b).muzzle))) as Node3D if g else null
	if mz == null:
		return 0
	if _fire_node == null or not is_instance_valid(_fire_node):
		_fire_node = Node3D.new()
		_fire_node.name = "MuzzleFire"
		_fire_node.set_script(load("res://addons/tld_items/tld_muzzle_fire.gd"))
		get_tree().current_scene.add_child(_fire_node)

	_flash.light_cull_mask = 4294967295 & ~ Layers.R_NO_PROBE
	return int(_fire_node.call("shot", b, mz, g.get_node_or_null(^"Recoil/ak47 01/metal") as MeshInstance3D, nth))


func cam_fwd() -> Vector3:
	var h: = _held()
	if h and _vr():
		return h.global_basis.z.normalized()
	var cam: = get_viewport().get_camera_3d()
	return cam.global_basis.z if cam else Vector3.BACK


func _muzzle_flash(at: Vector3) -> void :
	if _flash == null:
		_flash = OmniLight3D.new()
		_flash.light_color = Color(1.0, 0.8, 0.5)
		_flash.omni_range = 6.0
		_flash.layers = Layers.R_NO_PROBE
		get_tree().current_scene.add_child(_flash)
	_flash.global_position = at
	_flash.light_energy = 6.0
	_flash.light_cull_mask = 4294967295
	_flash.visible = true



func _fx_all(b: RigidBody3D, fired: bool, nth: = 0) -> void :
	var net: = get_node_or_null(^"/root/Net")
	if net and bool(net.call("is_online")):
		_shot_remote.rpc(get_path_to(b), fired, nth)


@rpc("any_peer", "call_remote", "unreliable")
func _shot_remote(path: NodePath, fired: bool, nth: = 0) -> void :
	var b: = get_node_or_null(path) as RigidBody3D
	if b == null:
		return
	var now: = Time.get_ticks_msec() / 1000.0
	b.set_meta(&"fa_anim_t", now)
	if fired:
		b.set_meta(&"fa_fired_t", now)
		_play(_sounds(b).get("shot", ""), b.global_position, linear_to_db(maxf(0.05, float(_w(b).audio))))
		var g: = _root(b)
		var mz: = g.get_node_or_null(NodePath(str(_w(b).muzzle))) as Node3D if g else null
		_muzzle_flash((mz if mz else b).global_position)
		_smoke(b, - (mz if mz else b).global_basis.z)
		_muzzle_fire(b, nth)
	else:
		_play(FALSE_SHOT, b.global_position, -6.0)
	show_gun(b)






func _animate(b: RigidBody3D, _dt: float) -> void :
	show_gun(b, _pulling)


static func show_gun(b: RigidBody3D, pulling: = false) -> void :
	var g: = _root(b)
	var k: = kind_of(b)
	var w: Dictionary = RocketData.WEAPON if k == RocketData.KIND else Data.GUNS.get(k, {})  # --- Rocket Uzi (mod) ---

	if g == null or w.is_empty():
		return
	var fr: = float(b.get_meta(&"fa_fr", 0.0))
	for br: Array in w.barrels:
		var n: = g.get_node_or_null(NodePath(str(br[0]))) as Node3D
		if n == null:
			continue
		var t: = _curve(br[4], fr) if not (br[4] as Array).is_empty() else fr
		var a: = (-1.0 if br[2] else 1.0) * lerpf(0.0, float(br[1]), t)
		var e: = Vector3(a if br[3] == "x" else 0.0, a if br[3] == "y" else 0.0, a if br[3] == "z" else 0.0)
		n.basis = _euler(e)
	for m: Array in w.moving:
		var n: = g.get_node_or_null(NodePath(str(m[0]))) as Node3D
		var n0: = g.get_node_or_null(NodePath(str(m[1]))) as Node3D
		var n1: = g.get_node_or_null(NodePath(str(m[2]))) as Node3D
		if n and n0 and n1:
			n.global_position = n0.global_position.lerp(n1.global_position, 1.0 - fr if m[3] else fr)
	var now: = Time.get_ticks_msec() / 1000.0
	var anim_t: = float(b.get_meta(&"fa_anim_t", -10.0))
	var fired_t: = float(b.get_meta(&"fa_fired_t", -10.0))
	for tr: Array in w.triggers:
		var n: = g.get_node_or_null(NodePath(str(tr[0]))) as Node3D
		if n == null:
			continue
		var lt: = fired_t if tr[2] else anim_t
		var f: = clampf((now - lt) / maxf(float(tr[1]), 0.001), 0.0, 1.0)
		if tr[3]:
			n.basis = Basis(Quaternion(_euler(_v(tr[4]))).slerp(Quaternion(_euler(_v(tr[5]))), _curve(tr[6], f)))
		if tr[7]:
			n.position = _pos(_v(tr[8])).lerp(_pos(_v(tr[9])), _curve(tr[10], f))


	var use: Array = []
	for c: Array in w.cond:
		if int(c[0]) == int(b.get_meta(&"fa_cond_ammo", int(b.get_meta(&"fa_ammo", 0)))):
			use = c[1]
	var tts: Array = w.trigger_triggers
	for i in tts.size():
		var n: = g.get_node_or_null(NodePath(str(tts[i][0]))) as Node3D
		if n == null:
			continue
		var on: = pulling and (use.is_empty() or (i < use.size() and bool(use[i])))
		var want: = Quaternion(_euler(_v(tts[i][2] if on else tts[i][1])))
		n.basis = Basis(Quaternion(n.basis.orthonormalized()).slerp(want, 0.35 if on else 0.2))
	var rc: Array = w.recoil
	var rn: = g.get_node_or_null(NodePath(str(rc[0]))) as Node3D
	if rn:
		var f: = clampf((now - fired_t) / maxf(float(rc[3]), 0.001), 0.0, 1.0)
		var c: = _curve(rc[4], f) if not (rc[4] as Array).is_empty() else (1.0 - f)
		rn.position = _pos(_v(rc[1])) * c
		rn.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(_euler(_v(rc[2]))), c))

	var shown: = int(b.get_meta(&"fa_ammo", 0))
	var bl: Array = w.get("bullets", [])
	var ch: Variant = b.get_meta(&"fa_chambers") if b.has_meta(&"fa_chambers") else null
	for i in bl.size():
		var n: = g.get_node_or_null(NodePath(str(bl[i]))) as Node3D
		if n:
			n.visible = (bool((ch as Array)[i]) if ch is Array and i < (ch as Array).size() else false)\
			if w.kind == "revolver" else shown > i
	if _mag_kind(w):  # --- Rocket Uzi (mod) ---
		var mag: = g.get_node_or_null(NodePath(str(w.get("mag", "")))) as Node3D
		if mag:
			mag.visible = bool(b.get_meta(&"fa_mag", false))
	if w.kind == "revolver":
		var cyl: = g.get_node_or_null(NodePath(str(w.cylinder))) as Node3D
		if cyl:
			var steps: = float(b.get_meta(&"fa_cyl", 0))
			var t: = float(b.get_meta(&"fa_cyl_t", 0.0))
			if t > 0.0:
				steps += float(b.get_meta(&"fa_cyl_dir", 1)) * (1.0 - t)

			cyl.basis = Basis(_pos(_v(w.cyl_axis)).normalized(), - deg_to_rad(float(w.cyl_angle) * steps))


static func _v(a: Variant) -> Vector3:
	var x: Array = a
	return Vector3(float(x[0]), float(x[1]), float(x[2]))




static func _euler(e: Vector3) -> Basis:
	return Basis(Vector3.UP, deg_to_rad( - e.y)) * Basis(Vector3.RIGHT, deg_to_rad( - e.x)) * Basis(Vector3.BACK, deg_to_rad(e.z))


static func _pos(p: Vector3) -> Vector3:
	return Vector3(p.x, p.y, - p.z)



static func _curve(keys: Array, t: float) -> float:
	if keys.is_empty():
		return 0.0
	if t <= float(keys[0][0]):
		return float(keys[0][1])
	for i in range(1, keys.size()):
		var k1: Array = keys[i]
		if t <= float(k1[0]):
			var k0: Array = keys[i - 1]
			var dt: = float(k1[0]) - float(k0[0])
			if dt <= 0.0:
				return float(k1[1])
			var s: = (t - float(k0[0])) / dt
			var m0: = float(k0[3]) * dt
			var m1: = float(k1[2]) * dt
			var s2: = s * s
			var s3: = s2 * s
			return (2.0 * s3 - 3.0 * s2 + 1.0) * float(k0[1]) + (s3 - 2.0 * s2 + s) * m0\
			+ (-2.0 * s3 + 3.0 * s2) * float(k1[1]) + (s3 - s2) * m1
	return float(keys[-1][1])



func _vr() -> Node:
	var v: = get_parent().get_node_or_null(^"VRHands")
	return v if v and bool(v.call("holds_weapons")) else null




func vr_lever(d: float) -> void :
	var b: = _held()
	if b and _r_down and bool(_w(b).breaks):
		_r_moved += 100.0
		_set_fr(b, clampf(_fr(b) + minf(d, 0.0), 0.0, 1.0))




func _pose(b: RigidBody3D, dt: float) -> void :
	var cam: = get_viewport().get_camera_3d()
	var g: = _root(b)
	var w: = _w(b)
	if cam == null or g == null:
		return
	_look = move_toward(_look, 1.0 if (_r_down or _fr(b) > 0.05) else 0.0, dt * 4.0)
	var aim: = Basis.IDENTITY
	var grip: = _grip(b, "RHPos", Vector3.ZERO)
	var t: = smoothstep(0.0, 1.0, _look)
	var base: Vector3 = POSE.revolver if w.kind == "revolver" else POSE.rifle
	var pos: = base.lerp(POSE_R, t)
	var turn: = Basis(Quaternion.IDENTITY.slerp(Quaternion(Basis.from_euler(TILT_R)), t))
	var gun_basis: = _hold_view(cam).basis * turn * aim.inverse()
	var xf: = Transform3D(gun_basis, _hold_view(cam) * pos - gun_basis * grip)
	var vr: = _vr()
	if vr:
		xf = vr.call("gun_frame", b, grip, _grip(b, "LHPos", Vector3.INF) if w.kind != "revolver" else Vector3.INF, xf)
	b.global_transform = xf
	var eye: Transform3D = _eye_xf(cam.global_transform)
	b.set_meta(&"carried_rel", eye.affine_inverse() * xf)
	_hands(b, grip)


func _rel(n: Node, to: Node) -> Transform3D:
	var t: = Transform3D.IDENTITY
	var cur: = n
	while cur != null and cur != to:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t


func _grip(b: Node3D, n: String, fallback: Vector3) -> Vector3:
	var gnode: = b.find_child(n, true, false) as Node3D
	return b.to_local(gnode.global_position) if gnode else fallback




func _hands(b: RigidBody3D, grip: Vector3) -> void :
	var loading: = _r_down or _fr(b) > 0.05
	var left: = _grip(b, "LHPosR" if loading else "LHPos", grip + Vector3(0, 0, -0.2))
	var gp: = get_parent().get_node_or_null(^"Grab/Grip")
	var poses: = {}
	if _w(b).kind == "revolver" and gp:


		var rv: = _revolver_hands(b)
		grip = b.to_local(rv.r[0])
		poses.r = rv.r.slice(1)
		var lh: Array = rv.l if not loading else _revolver_loading_hand(b)
		if not lh.is_empty():
			left = b.to_local(lh[0])
			poses.l = lh.slice(1)
	var left_busy: = _left_busy()
	for i in 2:
		if i == 0 and left_busy:
			continue
		var p: = grip if i == 1 else left
		CharacterStandIn.put_hand(player, i, b, p, b.to_global(p))
	if gp:
		gp.set("hands", 2)
		gp.set("poses", poses)
		gp.set("poses_frame", Engine.get_process_frames())







const RV_GRIP_MID: = Vector3(0.0, -0.016, 0.1)
const RV_GRIP_DOWN: = Vector3(0.0, -1.0, 0.42)
const RV_R_INDEX: = [0.2, 0.95, 0.75]
const RV_R_THUMB: = 0.35
const RV_R_THUMB_AT: = Vector3(-0.03, 0.06, 0.045)
const RV_R_INDEX_PULLED: = [0.32, 1.2, 0.95]
var _pull_k: = 0.0
const RV_R_WRAP: = [1.35, 1.45, 1.0]
const RV_L_WRAP: = [1.15, 1.25, 0.9]

func _revolver_hands(b: Node3D) -> Dictionary:
	var bb: = b.global_basis.orthonormalized()
	var down: = (bb * RV_GRIP_DOWN).normalized()
	var fwd: = - bb.z
	fwd = (fwd - down * fwd.dot(down)).normalized()
	var right: = bb.x
	var mid: = b.to_global(RV_GRIP_MID)

	var r_wrist: = mid + right * 0.03 - fwd * 0.065 + down * 0.012
	var r_f: = (fwd - right * 0.08).normalized()

	var l_wrist: = mid - right * 0.04 - fwd * 0.045 + down * 0.05
	var l_f: = (fwd + right * 0.25 + down * 0.2).normalized()
	_pull_k = lerpf(_pull_k, 1.0 if _pulling else 0.0, 0.35 if _pulling else 0.2)
	var index: = []
	for j in 3:
		index.append(lerpf(RV_R_INDEX[j], RV_R_INDEX_PULLED[j], _pull_k))
	var thumb_at: = mid + right * RV_R_THUMB_AT.x - down * RV_R_THUMB_AT.y + fwd * RV_R_THUMB_AT.z
	return {r = [r_wrist, r_f, - right, index, RV_R_WRAP, [thumb_at, RV_R_THUMB]], 
		l = [l_wrist, l_f, (right - down * 0.3).normalized(), RV_L_WRAP, RV_L_WRAP, 0.5]}




const RV_LOAD_WRIST: = Vector3(-0.06, -0.045, 0.0)
const RV_LOAD_CURL: = [1.2, 1.3, 0.9]

func _revolver_loading_hand(b: Node3D) -> Array:
	var g: = _root(b as RigidBody3D)
	var cyl: = g.get_node_or_null(NodePath(str(_w(b).get("cylinder", "")))) as Node3D if g else null
	if cyl == null:
		return []
	var c: = cyl.global_position
	var box: = AABB()
	var first: = true
	for mi in cyl.find_children("*", "MeshInstance3D", true, false):
		var a: = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		box = a if first else box.merge(a)
		first = false
	if not first:
		c = box.get_center()
	var bb: = b.global_basis.orthonormalized()
	var right: = bb.x
	var up: = bb.y
	var fwd: = - bb.z
	var wrist: = c + right * RV_LOAD_WRIST.x + up * RV_LOAD_WRIST.y + fwd * RV_LOAD_WRIST.z
	var fingers: = (right + fwd * 0.35).normalized()
	return [wrist, fingers, up, RV_LOAD_CURL, RV_LOAD_CURL, [c + up * 0.03 + fwd * 0.01, 0.3]]





var _sent_t: = 0.0
var _pending: RigidBody3D = null
var _pending_loud: = false

func _send_state(b: RigidBody3D, loud: = false) -> void :
	var net: = get_node_or_null(^"/root/Net")
	if net == null or not bool(net.call("is_online")):
		return
	_pending = b
	_pending_loud = _pending_loud or loud


func _flush_state(dt: float) -> void :
	_sent_t -= dt
	if _move_snd.playing and Time.get_ticks_msec() > int(_move_snd.get_meta(&"until", 0)):
		_move_snd.stop()
	if _pending == null or _sent_t > 0.0:
		return
	var b: = _pending
	_pending = null
	_sent_t = 0.05
	if is_instance_valid(b) and b.is_inside_tree():
		_state_remote.rpc(get_path_to(b), [_fr(b), int(b.get_meta(&"fa_ammo", 0)), _chambers(b) if _w(b).kind == "revolver" else [], 
			int(b.get_meta(&"fa_cyl", 0)) + int(b.get_meta(&"fa_cyl_q", 0)), _has_mag(b), _pending_loud])
	_pending_loud = false


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _state_remote(path: NodePath, s: Array) -> void :
	var b: = get_node_or_null(path) as RigidBody3D
	if b == null or s.size() < 6:
		return
	var was: = _fr(b)
	b.set_meta(&"fa_fr", clampf(float(s[0]), 0.0, 1.0))
	_fr_sounds(b, was, float(s[0]))
	b.set_meta(&"fa_ammo", int(s[1]))
	if (s[2] as Array).size() > 0:
		b.set_meta(&"fa_chambers", s[2])
	var cyl: = int(s[3])
	var have: = int(b.get_meta(&"fa_cyl", 0)) + int(b.get_meta(&"fa_cyl_q", 0))
	if cyl != have:
		b.set_meta(&"fa_cyl_q", int(b.get_meta(&"fa_cyl_q", 0)) + cyl - have)
	b.set_meta(&"fa_mag", bool(s[4]))
	if bool(s[5]):
		_play(_sounds(b).get("reload", ""), b.global_position, -4.0)
	show_gun(b)



func _send_box(box: Node3D) -> void :
	var net: = get_node_or_null(^"/root/Net")
	if net and bool(net.call("is_online")):
		_box_remote.rpc(get_path_to(box), box_rounds(box))


@rpc("any_peer", "call_remote", "reliable")
func _box_remote(path: NodePath, n: int) -> void :
	var box: = get_node_or_null(path)
	if box:
		box.set_meta(&"fa_rounds", clampi(n, 0, 1000))





func prompt_text() -> String:
	var b: = _held()
	if b == null:
		return ""
	var w: = _w(b)
	var box: = _box_in_view(b)
	var seen: = box != null
	if box == null:
		box = _box_in_slots(b)
	var tips: Array[String] = []
	if _vr() and w.kind != "geppityu":
		if _can_load(b):
			if _ammo(b) < int(w.ammo_max):
				tips.append("%s trigger at the chambers  Load a round (%d in the box)" % [_vr().call("free_name"), box_rounds(box)] if box and box_rounds(box) > 0 else "No ammo on you")
			if seen and _ammo(b) > 0:
				tips.append(Controls.hint("{interact}  Unload one"))
			tips.append("Flick right, or push it in  Close" if w.kind == "revolver" else "Swing up, or push it up  Close")
		else:
			tips.append(("%s trigger + pull  Open" if w.kind == "revolver" else "%s trigger + pull down  Open") % _vr().call("free_name"))
			if _fr(b) <= 0.0:
				tips.append(Controls.hint("{tld_hand}  Fire (%d loaded)") % _ammo(b))
		return "   ".join(tips)

	if seen and box_rounds(box) <= 0:
		tips.append("Empty")
		seen = false
		box = null
	if _mag_kind(w):  # --- Rocket Uzi (mod) ---
		if seen:
			tips.append(Controls.hint("{tld_reload}  Take the magazine"))
		elif box:
			tips.append(Controls.hint("{tld_reload}  Load magazine (%d rounds)") % box_rounds(box))
		if _has_mag(b) or not seen:
			tips.append(Controls.hint("{tld_hand}  Fire (%d)") % _ammo(b) if _has_mag(b) else Controls.hint("Look at a magazine and press {tld_reload} to load")\
			if not _vr() else "Hold a magazine at its place and let go of it")
		return "   ".join(tips)
	if _can_load(b):
		if seen and _ammo(b) < int(w.ammo_max):
			tips.append(Controls.hint("{tld_reload}  Take a bullet"))
		elif box and _ammo(b) < int(w.ammo_max):
			tips.append(Controls.hint("{tld_reload}  Load a round (%d in the box)") % box_rounds(box))
		elif box == null:
			tips.append(Controls.hint("Look at its ammo and press {tld_reload} to load"))
		if box and _ammo(b) > 0:
			tips.append(Controls.hint("{interact}  Unload one"))
		tips.append(Controls.hint("Hold {tld_reload} + %s  Close" % ("hand up" if _vr() else "mouse")))
	elif _fr(b) > 0.0:
		tips.append(Controls.hint("Hold {tld_reload} + %s  Open / close" % ("hand down / up" if _vr() else "mouse")))
	else:
		tips.append(Controls.hint("Hold {tld_reload} + %s  Open" % ("hand down" if _vr() else "mouse")) + (Controls.hint(", then {tld_reload} to take a bullet") if seen and _ammo(b) < int(w.ammo_max) else ""))
		tips.append(Controls.hint("{tld_hand}  Fire (%d loaded)") % _ammo(b))
	if w.kind == "revolver":
		tips.append(Controls.hint("Hold {tld_reload} + {scroll}  Turn cylinder"))
	return "   ".join(tips)




const TAIL_DOWN: = 8.0
var _bang: AudioStreamPlayer3D = null

func _under_the_hit() -> void :
	if not is_instance_valid(_bang) or not _bang.is_inside_tree():
		return
	var p: = _bang
	_bang = null
	var db: = p.volume_db
	var tw: = p.create_tween()
	tw.tween_interval(BULLET_HOLES.HIT_AFTER)
	tw.tween_property(p, "volume_db", db - TAIL_DOWN, 0.04)
	tw.tween_interval(0.35)
	tw.tween_property(p, "volume_db", db, 0.3)


func _play(path: String, at: Vector3, db: float) -> AudioStreamPlayer3D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	var p: = AudioStreamPlayer3D.new()
	p.stream = load(path)
	p.volume_db = db
	p.max_db = maxf(3.0, db + 3.0)
	p.unit_size = 6.0
	p.pitch_scale = randf_range(0.9, 1.1)
	p.bus = _snd.bus
	add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.play()
	return p




func _hold_view(cam: Camera3D) -> Transform3D:
	if player and player.has_method("carry_basis"):

		var at: = cam.global_position
		if player.has_method("eye_position"):
			var eye: Vector3 = player.call("eye_position")
			if eye.distance_to(at) > 0.5:
				at = eye
		return Transform3D(player.call("carry_basis"), at)
	return cam.global_transform


func _eye_xf(fallback: Transform3D) -> Transform3D:
	if player and player.has_method("carry_basis") and player.has_method("eye_position"):
		return Transform3D(player.call("carry_basis"), player.call("eye_position"))
	return fallback



func _left_busy() -> bool:
	var g: = get_parent().get_node_or_null(^"Grab")
	return g != null and bool(g.call("left_busy"))
