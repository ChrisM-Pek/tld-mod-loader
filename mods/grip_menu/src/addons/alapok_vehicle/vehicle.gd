class_name Vehicle
extends RigidBody3D
## Surcharge du mod « Grip Menu » (2026-12-28) : les reglages de glisse (STAND_*, FIRM_*, LOOSE_*,
## TAIL_*, BURNOUT_K) passent de const a static var pour etre modifies a chaud depuis le menu pause.
const _Glide: = preload("res://addons/alapok_vehicle/vehicle_glide.gd")


























signal seats_changed
signal entered(character: Node3D, seat: int)
signal exited(character: Node3D, seat: int)


@export var build_default_car: = true

@export var chase_slack: = 0.45

@export var wheel_lock: = 0.0
@export var color: = Color(0.75, 0.12, 0.1)
@export var base_mass: = 900.0
@export var center_of_mass_offset: = Vector3(0, 0.4, 0.05)

@export_group("Suspension")
@export var suspension_length: = 0.35
@export var suspension_rest: = 0.22
@export var spring: = 26000.0
@export var damping: = 2400.0


@export var min_wheel_up: = -1.0

@export_group("Tyres")
@export var grip: = 1.15
@export var handbrake_grip: = 0.5



static var STAND_GAIN: = 0.3


var dig_in_sand: = true




var remote_firm: = false
const REMOTE_SNAP: = 3.0
const REMOTE_CORRECTION: = 6.0




static var weather_grip: = 1.0
static var puddle_grip: Callable


static var hit_character: Callable


static func wet_grip(at: Vector3) -> float:
	var k: = weather_grip
	if puddle_grip.is_valid():
		k *= float(puddle_grip.call(at))
	return k


static var STAND_GRIP: = 0.9





static var FIRM_GROUNDS: = ["sand"]
static var FIRM_FROM: = 35.0 / 3.6
static var FIRM_AT: = 100.0 / 3.6
static var FIRM_AGAIN: = 0.3
@export var side_grip: = 1.0





@export var power_oversteer: = false
static var LOOSE_TAIL: = 0.45
static var LOOSE_SPRAY: = 0.3
static var TAIL_STEER: = Vector2(0.5, 0.9)
static var TAIL_GAS: = Vector2(0.3, 0.8)


static var TAIL_BUILD: = 0.6
static var TAIL_GONE: = 0.25
var _tail: = 0.0
@export var min_ground_grip: = 0.0
@export var rolling_resistance: = 12.0
@export var rolling_coef: = 0.0

@export_group("Engine")
@export var engine_force: = 7500.0
@export var brake_force: = 9000.0
@export var top_speed: = 55.0



@export var engine_power: = 0.0
@export var max_speed: = 0.0
@export var air_drag: = 0.0
@export var reverse_power: = 0.6

@export_group("Steering")
@export var max_steer: = 0.6
@export var steer_speed: = 2.5
@export var steer_fade_speed: = 70.0


@export var can_be_picked_up: = true



@export var take_off_with_use: = true


@export var brakes_when_empty: = true
const EMPTY_HOLD: = 1.0
@export var carry_distance: = 5.0



@export var cargo_zones: Array[AABB] = []

@export_group("Camera")
@export var third_person_distance: = 6.0
@export var third_person_height: = 1.0

@export_group("Actions")
@export var action_horn: = &"vehicle_horn"
@export var action_lights: = &"vehicle_lights"
@export var action_throttle: = THROTTLE
@export var action_brake: = BRAKE
@export var action_exit: = &"interact"

@export_group("Saving")
@export var saveable: = true
@export var save_id: = ""

var seats: Array[VehicleSeat] = []
var wheels: Array[VehicleWheel] = []
var openings: Array[VehicleOpening] = []
var mirrors: Array[Node3D] = []

var mounts: Array[VehicleMount] = []

var occupants: Array = []
var steer: = 0.0
var throttle_input: = 0.0



var gas_input: = 0.0
var brake_input: = 0.0
var rev_input: = 0.0
var hold_brake: = 0.0



var pedals_apart: = false
var gas_pedal: = 0.0
var brake_pedal: = 0.0
var gear_drive: = 0.0
var steer_input: = 0.0

var steer_stays: = false
var handbrake_input: = false



var pusher: Node3D = null
var push_steer: = 0.0
var lights_on: = false
var horn_on: = false
var horn_button: = false

var ghost: AnimatableBody3D

var _remote: = false
var _net_steer: = 0.0
const REMOTE_REACH: = 0.35
var _net_wheels: = PackedFloat32Array()
var _net_burnout: = false
var _seat_version: = 0



var accept_held_key: bool:
	get:
		return _last_aim.get("kind", "") in ["opening", "mirror"]\
		and bool(ProjectSettings.get_setting("alapok/character/doors_take_held_key", true))
var _steering_wheel: Node3D
var _spots: Array[SpotLight3D] = []
var _lamps: Array[MeshInstance3D] = []
var _lamps_shown: = -1
var _horn: AudioStreamPlayer3D
var _horn_playback: AudioStreamGeneratorPlayback
var _horn_phase: = Vector2.ZERO
var _ray_exclude: Array[RID] = []
var _wheel_q: PhysicsRayQueryParameters3D
var _wheel_hit: PhysicsIntersectRayResult3D


var burnout: = false


static var worn_loss: = 0.3

static var bare_loss: = 0.6
static var BURNOUT_K: = 0.55
const RAY_LIFT: = 0.4
var _ghost_src: Array[CollisionShape3D] = []
var _rest_t: = 0.0
var _ghost_parked: = false
var _brake_share: = 1.0
var _riders: = 0
var _terrain: Node = null
var _terrain_wait: = false
const GROUND_EVERY: = 0.1
var _ground_t: = 0.0
var _sunk_t: = 0.0
var _under_t: = 0.0
var _under_hold: = false
var _load_hold: = 0.0
var _load_min: = 0.0
var _load_vel: = [Vector3.ZERO, Vector3.ZERO]
var _load_asleep: = false
var _busy_free: = 0.0
var _load_frozen: = false
const UNDER_WAIT: = 4.0
var _body_box: = AABB()
var _aims: = {}
var _last_aim: = {}
var _using: = {}
var _held_until: = {}
var _send_t: = 0.0
var _mount_version: = 0
var _acc: = Vector3.ZERO
var _acc_v: = Vector3.ZERO
var _acc_at: = 0
var _acc_init: = true
const PART_SCENE: = "res://addons/alapok_vehicle/vehicle_part.tscn"


const TAKE_OFF_TIME: = 0.6
const TAKE_OFF_MOVE: = 0.03


func _ready() -> void :
	_born_ms = Time.get_ticks_msec()
	if build_default_car and NodeUtil.find_child_of(self, VehicleWheel, false) == null:
		VehicleBuild.build_car(self, color)
	mass = base_mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = center_of_mass_offset
	continuous_cd = true
	can_sleep = true
	collision_layer = Layers.VEHICLES
	collision_mask = Layers.WORLD | Layers.PROPS | Layers.VEHICLES


	process_physics_priority = -10
	_ray_exclude = [get_rid()]
	for c in get_children():
		if c is VehicleSeat:
			seats.append(c)
			(c as VehicleSeat).vehicle = self
		elif c is VehicleWheel:
			wheels.append(c)
		elif c is VehicleOpening:
			openings.append(c)
		if c is VehicleMount:
			mounts.append(c)
		elif c.is_in_group(&"alapok_mirror"):
			mirrors.append(c)
			if c.has_signal("turned"):
				c.connect("turned", _send_mirror.bind(mirrors.size() - 1))
		elif c is SpotLight3D:
			_spots.append(c)
	seats.sort_custom( func(a: VehicleSeat, b: VehicleSeat) -> bool: return a.index < b.index)
	occupants.resize(seats.size())
	for w in wheels:
		w.distance = suspension_rest
	for n in NodeUtil.find_all(self, MeshInstance3D):
		if str(n.name).begins_with("Lamp") and not n.has_meta(&"own_glow"):
			_lamps.append(n)
	_steering_wheel = find_child("SteeringWheel", true, false) as Node3D
	for o in openings:
		o.pose()
	_measure_body()
	var cargo: = VehicleCargo.new()
	cargo.name = "Cargo"
	add_child(cargo)
	_build_horn()
	add_to_group(&"vehicle")
	add_to_group(FloatingOrigin.SHIFT_GROUP)
	if saveable:
		add_to_group(&"saveable")
	InputSetup.add_action(action_horn, [InputSetup.key(KEY_H), InputSetup.key(KEY_KP_8), InputSetup.joy(JOY_BUTTON_LEFT_STICK)])
	InputSetup.add_action(action_lights, [InputSetup.key(KEY_L), InputSetup.key(KEY_KP_7), InputSetup.joy(JOY_BUTTON_DPAD_UP)])
	define_drive()
	InputSetup.set_label(action_horn, "Horn")
	InputSetup.set_label(action_lights, "Lights")


func speed_kmh() -> float:
	return linear_velocity.length() * 3.6



func forward_speed() -> float:
	return linear_velocity.dot( - global_basis.z)



func wheel_spin() -> float:
	var m: = 0.0
	for w in wheels:
		if w.driven and w.contact:
			m = maxf(m, w.wheelspin)
	return m


func driver() -> Node3D:
	return occupants[0] if not occupants.is_empty() and is_instance_valid(occupants[0]) else null



func seat_of(character: Node) -> int:
	for i in occupants.size():
		if occupants[i] == character:
			return i
	return -1


func is_free(seat: int) -> bool:
	return seat >= 0 and seat < occupants.size() and not is_instance_valid(occupants[seat])



func is_simulated_here() -> bool:
	return not _remote


func third_person_pivot() -> Vector3:
	return get_global_transform_interpolated() * Vector3(0, third_person_height, 0.3)



func point_velocity(p: Vector3) -> Vector3:
	return linear_velocity + angular_velocity.cross(p - global_transform * center_of_mass)



func predicted_xf(dt: float) -> Transform3D:
	var t: = global_transform
	if freeze:
		return t
	var o: = t.origin
	var b: = t.basis
	if angular_velocity.length_squared() > 1e-08:
		var r: = Basis(angular_velocity.normalized(), angular_velocity.length() * dt)
		var com: = t * center_of_mass
		b = r * b
		o = com + r * (o - com)
	return Transform3D(b, o + linear_velocity * dt)




func keeps_rider(_at: Vector3) -> bool:
	return false




func exit_position(seat: int) -> Vector3:
	var space: = get_world_3d().direct_space_state
	var shape: = CylinderShape3D.new()
	shape.radius = 0.4
	shape.height = 1.7
	var tries: PackedVector3Array = seats[seat].exits if seat >= 0 and seat < seats.size() else PackedVector3Array()
	for c: Vector3 in tries:
		var p: = global_transform * c
		var down: = PhysicsUtil.raycast(self, p + Vector3.UP * 1.5, p + Vector3.DOWN * 2.0, 
			Layers.WORLD | Layers.PROPS | Layers.VEHICLES, _ray_exclude)
		if not down.is_empty():
			p = down.position + Vector3.UP * 0.05
		var q: = PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.transform = Transform3D(Basis(), p + Vector3.UP * 0.95)
		q.collision_mask = Layers.WORLD | Layers.PROPS | Layers.VEHICLES
		if space.intersect_shape(q, 1).is_empty():
			return p
	return global_transform * Vector3(0, _body_box.end.y + 0.1, 0)






func request_seat(character: Node3D, seat: int) -> void :
	var net: = _net()
	if net and net.is_online() and not net.is_server():
		_req_seat.rpc_id(1, seat)
		return
	server_set_seat(character, seat)



func server_set_seat(character: Node3D, seat: int) -> void :
	if character == null:
		return
	if seat >= 0 and (seat >= occupants.size() or (is_instance_valid(occupants[seat]) and occupants[seat] != character)):
		return

	var cur: Variant = character.get("seat")
	if seat >= 0 and is_instance_valid(cur) and cur is VehicleSeat and (cur as VehicleSeat).vehicle != self:
		((cur as VehicleSeat).vehicle as Vehicle).server_set_seat(character, -1)
	var now: = occupants.duplicate()
	var was: = now.find(character)
	if was >= 0:
		now[was] = null
	if seat >= 0:
		now[seat] = character
	if now == occupants:
		if seat < 0:
			_let_out(character)
		return
	_seat_version += 1
	var net: = _net()
	if net and net.is_online():
		_set_seats.rpc(_ids_of(now), _seat_version)
		var d: Node = now[0] if is_instance_valid(now[0]) else null
		var ent: = _entity()
		if d and ent:
			var de: Node = net.entity_of(d)
			var peer: int = de.player_peer if de and de.player_peer != 0 else 1
			if peer != ent.owner_peer:
				net.set_entity_owner(ent.net_id, peer)
	_apply_seats(now)


@rpc("any_peer", "call_remote", "reliable")
func _req_seat(seat: int) -> void :
	var net: = _net()
	if net == null or not net.is_server():
		return
	var from: = multiplayer.get_remote_sender_id()
	var who: = net.player_node(from) as Node3D
	var was: = _seat_version
	server_set_seat(who, seat)
	if _seat_version == was:


		_set_seats.rpc_id(from, _ids_of(occupants), _seat_version)


@rpc("authority", "call_remote", "reliable")
func _set_seats(ids: Array, version: int) -> void :


	_seat_version = version
	_apply_seats(_nodes_of(ids))



func _apply_seats(now: Array) -> void :
	var before: = occupants.duplicate()
	for i in before.size():
		var ch: Node = before[i]
		if is_instance_valid(ch) and now.find(ch) < 0:
			occupants[i] = null
			if ch.has_method("exit_seat"):
				ch.exit_seat(exit_position(i))
			exited.emit(ch, i)
	for i in now.size():
		var ch: Node = now[i]
		occupants[i] = ch if is_instance_valid(ch) else null
		if is_instance_valid(ch) and before[i] != ch:
			if ch.has_method("enter_seat"):
				ch.enter_seat(seats[i])
			_sit_sound(seats[i])
			entered.emit(ch, i)
	var left: = _stranded()
	if left and now.find(left) < 0:
		_let_out(left)
	_rest_t = 0.0
	sleeping = false
	seats_changed.emit()




func _stranded() -> Node3D:
	if not is_inside_tree():
		return null
	for ch in get_tree().get_nodes_in_group(&"player"):
		if not ch.get("remote") and _sits_here(ch) and seat_of(ch) < 0:
			return ch as Node3D
	return null


func _sits_here(ch: Node) -> bool:
	var s: Variant = ch.get("seat")
	return is_instance_valid(s) and s is VehicleSeat and seats.has(s)


func _let_out(ch: Node3D) -> void :
	if _sits_here(ch) and ch.has_method("exit_seat"):
		var i: = seats.find(ch.get("seat"))
		ch.call("exit_seat", exit_position(i))
		exited.emit(ch, i)


func _ids_of(list: Array) -> Array:
	var net: = _net()
	var ids: = []
	for ch in list:
		var ent: Node = net.entity_of(ch) if net and is_instance_valid(ch) else null
		ids.append(ent.net_id if ent else 0)
	return ids


func _nodes_of(ids: Array) -> Array:
	var net: = _net()
	var out: = []
	out.resize(seats.size())
	for i in mini(ids.size(), seats.size()):
		var ent: Node = net.entities.get(int(ids[i])) if net and int(ids[i]) != 0 else null
		out[i] = ent.body if ent and is_instance_valid(ent.body) else null
	return out






func aim_of(by: Node3D) -> Dictionary:
	if not by.has_method("eye_position_physics"):
		return {}
	var eye: Vector3 = by.eye_position_physics()
	var look: Basis = by.look_basis_physics() if by.has_method("look_basis_physics") else by.look_basis()
	var dir: = - look.z.normalized()
	if by.has_method("aim_ray"):
		var ray: Array = by.aim_ray()
		eye = ray[0]
		dir = (ray[1] as Vector3).normalized()
	var reach: = 2.5
	var mine: = seat_of(by)
	if mine >= 0:
		reach = 2.0
	for i in mirrors.size():
		if mirrors[i].ray_hit(eye, dir, reach) < INF:
			return {kind = "mirror", index = i}
	var inv: = global_transform.affine_inverse()
	var lfrom: = inv * eye
	var ldir: = inv.basis * dir
	var best: = {}
	var bt: = reach
	for i in openings.size():
		if openings[i].only_from_inside and (mine < 0 or not openings[i].use_from_inside):
			continue
		var t: = openings[i].ray_hit(lfrom, ldir)

		if t < bt and mine >= 0 and not openings[i].use_from_inside and in_the_way(eye, eye + dir * t, openings[i]):
			continue
		if t < bt:
			bt = t
			best = {kind = "opening", index = i}


	var leaned: bool = mine >= 0 and by.has_method("head_out") and bool(by.call("head_out")) and linear_velocity.length() < 1.5
	if true:
		for i in mounts.size():
			if mounts[i] is VehicleOpening or not mounts[i].removable or (mine >= 0 and not leaned and not mounts[i].has_meta(&"from_inside")):
				continue
			var t: = mounts[i].ray_hit(lfrom, ldir)
			if t == INF and mounts[i] is VehicleWheel and mounts[i].look_src != "":


				var tw: = mounts[i].ray_mesh(lfrom, ldir.normalized())
				if tw >= 0.0:
					t = tw
			if t < bt:
				var tm: = mounts[i].ray_mesh(lfrom, ldir.normalized())
				if tm == INF:
					continue
				if tm >= 0.0:
					t = maxf(t, tm)
			if t < bt and not _part_hidden(mounts[i], eye, dir, t, by):
				bt = t
				best = {kind = "part", index = i}
	for i in seats.size():
		if i == mine:
			continue
		var t: = seat_surface_t(i, lfrom, ldir)
		if t < reach and mine < 0 and not through_doorway(lfrom, ldir, t):
			continue


		var over_part: bool = best.get("kind", "") == "part" and t < reach and t - bt < 0.35
		if t < bt and not over_part and t > 0.1 and is_inside_tree():

			var q: = PhysicsRayQueryParameters3D.create(eye, eye + dir * (t - 0.08), Layers.VEHICLES | Layers.VEHICLE_GHOST)
			if by is CollisionObject3D:
				q.exclude = [(by as CollisionObject3D).get_rid()]
			if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				continue
		if t < bt or over_part:
			bt = t
			best = {kind = "seat", index = i}
	return best






const SEAT_GROW: = Vector3(0.25, 0.35, 0.3)
const SEAT_UP: = 0.45
const SEAT_LOWER: = 0.3
var _seat_meshes: = {}

func seat_surface_t(i: int, lfrom: Vector3, ldir: Vector3) -> float:
	var s: = seats[i]
	var cc: = cushion_center(s)
	var box_xf: = Transform3D(Basis(), cc)
	var region: = AABB(cc - (s.cushion_size + SEAT_GROW) * 0.5, s.cushion_size + SEAT_GROW)
	region.position.y -= SEAT_LOWER
	region.size.y += SEAT_LOWER
	var back: = _backrest_box(s)
	var back_xf: Transform3D = back[0]
	var back_size: Vector3 = back[1]
	if not _seat_meshes.has(i):
		_seat_meshes[i] = _meshes_round(region.merge(back_xf * AABB( - back_size * 0.5, back_size)) if s.has_backrest else region)



	if lfrom.y < s.position.y + s.cushion_offset.y + s.cushion_size.y * 0.5 - 0.05:
		var tb: = VehicleMount.ray_box(lfrom, ldir, box_xf, s.cushion_size + Vector3(0.06, 0.06, 0.06))
		if tb < INF:
			return tb
	var list: Array = _seat_meshes[i]
	if list.is_empty() or not is_inside_tree():
		var tc: = VehicleMount.ray_box(lfrom, ldir, box_xf, s.cushion_size)
		return minf(tc, VehicleMount.ray_box(lfrom, ldir, back_xf, back_size)) if s.has_backrest else tc
	if VehicleMount.ray_box(lfrom, ldir, Transform3D(Basis(), region.get_center()), region.size) == INF\
	and ( not s.has_backrest or VehicleMount.ray_box(lfrom, ldir, back_xf, back_size) == INF):
		return INF
	var dn: = ldir.normalized()
	var inv: = global_transform.affine_inverse()
	var best: = INF
	var best_n: = Vector3.ZERO
	var best_p: = Vector3.ZERO
	for m: Variant in list:
		if not is_instance_valid(m):
			continue
		var mi: = m as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var mesh: Mesh = _baked_seats.get(mi, mi.mesh)



		var xf: = inv * mi.global_transform
		var sc: = xf.basis.get_scale()
		if absf(sc.x) < 1e-06 or absf(sc.y) < 1e-06 or absf(sc.z) < 1e-06:
			continue
		var tm: = VehicleMount._tri_mesh(mesh, sc)
		if tm == null:
			continue
		var xm: = Transform3D(xf.basis * Basis.from_scale(Vector3.ONE / sc), xf.origin)
		var xi: = xm.affine_inverse()
		var hit: Dictionary = tm.intersect_ray(xi * lfrom, (xi.basis * dn).normalized())
		if hit.is_empty():
			continue
		hit.position = xm * (hit.position as Vector3)
		hit.normal = xm.basis * (hit.normal as Vector3)
		var p: = hit.position as Vector3
		var d: = lfrom.distance_to(p)
		if d < best:
			best = d
			best_p = p
			best_n = (hit.normal as Vector3).normalized()
	if best == INF:
		return INF


	var on_back: = s.has_backrest and _in_box(back_xf, back_size, best_p)
	if not on_back and not region.has_point(best_p):
		return INF
	if best_n.dot(dn) > 0.0:
		best_n = - best_n
	if on_back and best_n.y < -0.5:
		on_back = false
		if not region.has_point(best_p):
			return INF
	if on_back and (best_n.y < SEAT_UP or best_p.y > s.position.y + s.cushion_offset.y + s.cushion_size.y * 0.5 + 0.12):


		var mine_faces: = best_n.dot( - s.basis.z) > 0.3
		var mine_d: = Vector2(back_xf.origin.x, back_xf.origin.z).distance_to(Vector2(best_p.x, best_p.z))
		for k in seats.size():
			var o: = seats[k]
			if k == i or not o.has_backrest:
				continue
			var ob: = _backrest_box(o)
			if not _in_box(ob[0], ob[1], best_p):
				continue
			var faces: = best_n.dot( - o.basis.z) > 0.3
			if faces and not mine_faces:
				return INF
			if faces == mine_faces and Vector2((ob[0] as Transform3D).origin.x, (ob[0] as Transform3D).origin.z).distance_to(Vector2(best_p.x, best_p.z)) < mine_d - 0.001:
				return INF
		return best

	var mine: = Vector2(cc.x, cc.z)
	var at: = Vector2(best_p.x, best_p.z)
	for k in seats.size():
		if k != i:
			var o: = seats[k]
			var oc: = cushion_center(o)
			if Vector2(oc.x, oc.z).distance_to(at) < mine.distance_to(at) - 0.001:
				return INF
	return best if best_n.y >= SEAT_UP else INF





static func cushion_center(s: VehicleSeat) -> Vector3:
	return s.position + s.basis.orthonormalized() * s.cushion_offset




const BACK_HIGH: = 0.75
const BACK_DEEP: = Vector2(0.2, 0.35)

func _backrest_box(s: VehicleSeat) -> Array:
	var b: = s.basis.orthonormalized()
	var c: = s.position + b * s.cushion_offset
	var top: = c.y + s.cushion_size.y * 0.5
	var edge: = s.cushion_size.z * 0.5
	var mid_z: = edge + (BACK_DEEP.y - BACK_DEEP.x) * 0.5
	var o: = Vector3(c.x, top - 0.05 + (BACK_HIGH + 0.05) * 0.5, c.z) + b.z * mid_z
	var flat: = Basis(b.x.slide(Vector3.UP).normalized(), Vector3.UP, b.z.slide(Vector3.UP).normalized())
	return [Transform3D(flat, o), Vector3(s.cushion_size.x + 0.1, BACK_HIGH + 0.05, BACK_DEEP.x + BACK_DEEP.y)]


static func _in_box(xf: Transform3D, size: Vector3, p: Vector3) -> bool:
	var l: = xf.affine_inverse() * p
	return absf(l.x) <= size.x * 0.5 and absf(l.y) <= size.y * 0.5 and absf(l.z) <= size.z * 0.5




var _baked_seats: = {}



static func _posed_mesh(mi: MeshInstance3D) -> ArrayMesh:
	var sk: = mi.get_node_or_null(mi.skeleton) as Skeleton3D
	if sk == null or mi.skin == null:
		return null
	var binds: Array[Transform3D] = []
	for b in mi.skin.get_bind_count():
		var bone: = mi.skin.get_bind_bone(b)
		if bone < 0:
			bone = sk.find_bone(mi.skin.get_bind_name(b))
		binds.append(sk.get_bone_global_pose(bone) * mi.skin.get_bind_pose(b) if bone >= 0 else Transform3D())
	var to_mi: = mi.global_transform.affine_inverse() * sk.global_transform
	var out: = ArrayMesh.new()
	for si in mi.mesh.get_surface_count():
		var a: = mi.mesh.surface_get_arrays(si)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bo: PackedInt32Array = a[Mesh.ARRAY_BONES] if a[Mesh.ARRAY_BONES] != null else PackedInt32Array()
		var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS] if a[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
		if v.is_empty() or bo.size() != w.size() or bo.size() < v.size():
			continue
		var per: = bo.size() / v.size()
		var posed: = PackedVector3Array()
		posed.resize(v.size())
		for i in v.size():
			var p: = Vector3.ZERO
			var sum: = 0.0
			for j in per:
				var ww: = w[i * per + j]
				var bi: = bo[i * per + j]
				if ww > 0.0 and bi < binds.size():
					p += ww * (binds[bi] * v[i])
					sum += ww
			posed[i] = to_mi * (p / sum if sum > 0.0 else v[i])
		var arr: = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = posed
		arr[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out if out.get_surface_count() > 0 else null



func _meshes_round(region: AABB) -> Array:
	var out: = []
	var inv: = global_transform.affine_inverse()
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi: = n as MeshInstance3D
		if mi.mesh != null and not mi is SoftBody3D and (mi.skin != null or mi.get_parent() is Skeleton3D)\
		and str(mi.name).to_lower().contains("seat"):
			if not _baked_seats.has(mi):
				_baked_seats[mi] = _posed_mesh(mi)
			var baked: Mesh = _baked_seats[mi]
			if baked and (inv * mi.global_transform * baked.get_aabb()).intersects(region):
				out.append(mi)
			continue
		if mi.mesh == null or mi is SoftBody3D or mi.skin != null or mi.get_parent() is Skeleton3D:
			continue
		var owner_char: = mi.get_parent()
		var skip: = false
		while owner_char and owner_char != self:
			if owner_char is CharacterBody3D or owner_char is VehicleSeat:
				skip = true
				break
			owner_char = owner_char.get_parent()
		if skip:
			continue
		var b: AABB = inv * mi.global_transform * mi.get_aabb()
		if b.intersects(region):
			out.append(mi)
	return out







func through_doorway(lfrom: Vector3, ldir: Vector3, t: float) -> bool:
	var doors: = 0
	for o in openings:
		if not o.blocks_when_closed:
			continue
		doors += 1
		if o.mounted and o.amount < 0.3:
			continue
		for b: Array in o._boxes:
			var xf: = o.base * (b[1] as Transform3D)
			var hit: = VehicleMount.ray_box(lfrom, ldir, xf, b[0])
			if hit < t + 0.05:
				return true
			var inside: = xf.affine_inverse() * lfrom
			if absf(inside.x) <= b[0].x * 0.5 and absf(inside.y) <= b[0].y * 0.5 and absf(inside.z) <= b[0].z * 0.5:
				return true
	return doors == 0





func _part_hidden(m: VehicleMount, eye: Vector3, dir: Vector3, t: float, by: Node3D) -> bool:
	if not is_inside_tree() or t < 0.12:
		return false



	var inv0: = global_transform.affine_inverse()
	for p in mounts:
		if p != m and p.mounted and p.has_meta(&"lid") and not p is VehicleOpening:
			if p.ray_hit(inv0 * eye, inv0.basis * dir) < t - 0.005:
				return true
	var space: = get_world_3d().direct_space_state
	var own: Array = []
	for s: Array in m._shapes:
		own.append(s[0])
	var excl: Array[RID] = []
	if by is CollisionObject3D:
		excl.append((by as CollisionObject3D).get_rid())


	var q: = PhysicsRayQueryParameters3D.create(eye, eye + dir * (t - 0.005), Layers.VEHICLES, excl)
	q.collide_with_areas = false
	for k in 6:
		var hit: = space.intersect_ray(q)
		if hit.is_empty() or hit.collider != self:
			return false
		var owner_id: = shape_find_owner(int(hit.shape))
		var node: = shape_owner_get_owner(owner_id) if owner_id >= 0 else null
		if node == null:
			return true
		var close: = eye.distance_to(hit.position as Vector3) > t - 0.06
		if close and not own.has(node):
			var lid: = _mount_of_shape(node)
			if not (lid is VehicleOpening and (lid as VehicleOpening).amount <= 0.5):
				q.from = (hit.position as Vector3) + dir * 0.01
				continue
		if not own.has(node) and not node.has_meta(&"see_through"):



			var other: = _mount_of_shape(node)
			if not (other is VehicleOpening and (other as VehicleOpening).amount > 0.5):
				return true
			var inv: = global_transform.affine_inverse()
			var tm: = other.ray_mesh(inv * eye, (inv.basis * dir).normalized())
			if tm < 0.0 or tm < t - 0.06:
				return true

		q.from = (hit.position as Vector3) + dir * 0.01
	return false






const BAY_NEAR: = 1.0

func engine_in_bay(from: Vector3, dir: Vector3, reach: float) -> RigidBody3D:
	if not is_inside_tree():
		return null
	var d: = dir.normalized()
	for m in mounts:
		if not is_instance_valid(m) or m.mounted or not m.has_meta(&"engine"):
			continue
		var place: = global_transform * m.base.origin
		var near: = false
		for p in get_tree().get_nodes_in_group(&"vehicle_part"):
			if p is VehiclePart and bool((p as VehiclePart).data.get("engine", false))\
			and (p as VehiclePart).global_position.distance_to(place) < BAY_NEAR:
				near = true
				break
		if not near:
			continue
		var space: = get_world_3d().direct_space_state
		var hit: = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + d * reach, Layers.WORLD | Layers.PROPS))
		var e: = hit.get("collider") as VehiclePart
		if e == null or not bool(e.data.get("engine", false)) or e.global_position.distance_to(place) >= BAY_NEAR:
			return null
		var t: = from.distance_to(hit.position as Vector3)
		return null if in_the_way(from, from + d * t, m) else e
	return null




func in_the_way(from: Vector3, to: Vector3, skip: VehicleMount = null) -> bool:
	var t: = from.distance_to(to)
	if t < 0.02:
		return false
	var d: = (to - from) / t
	var lfrom: = global_transform.affine_inverse() * from
	var ldir: = (global_transform.basis.inverse() * d).normalized()
	for o in mounts:
		if o == skip or not is_instance_valid(o) or not o.mounted:
			continue
		var tb: = o.ray_hit(lfrom, ldir)
		if tb >= t:
			continue
		if o.has_meta(&"lid") or o is VehicleOpening:
			if tb < t - 0.01:
				return true
			continue
		var tm: = o.ray_mesh(lfrom, ldir)
		if tm >= 0.0 and tm < t - 0.01:
			return true
	var q: = PhysicsRayQueryParameters3D.create(from, from + d * maxf(t - 0.02, 0.01), Layers.VEHICLE_CARGO)
	q.hit_back_faces = true
	for k in 8:
		var wall: = get_world_3d().direct_space_state.intersect_ray(q)
		if wall.is_empty():
			return false


		if _cargo_opening(int(wall.shape)):
			if from.distance_to(wall.position as Vector3) + 0.02 >= t - 0.02:
				return false
			q.from = (wall.position as Vector3) + d * 0.02
			continue

		var at: = global_transform.affine_inverse() * (wall.position as Vector3)
		var lid: = false
		for o in openings:
			if not o.mounted or o.amount < 0.3:
				continue
			for b: Array in o.boxes():
				for xf: Transform3D in [o.transform, o.base]:
					var l: = (xf * (b[1] as Transform3D)).affine_inverse() * at
					if AABB( - (b[0] as Vector3) * 0.5, b[0]).grow(0.1).has_point(l):
						lid = true
		if not lid:
			return true
		if from.distance_to(wall.position as Vector3) + 0.02 >= t - 0.02:
			return false
		q.from = (wall.position as Vector3) + d * 0.02
	return true



func _cargo_opening(i: int) -> bool:
	var o: = cargo.shape_find_owner(i) if is_instance_valid(cargo) else -1
	var copy: = cargo.shape_owner_get_owner(o) if o >= 0 else null
	for pair: Array in _cargo_pairs:
		if pair[1] == copy:
			return copy != null and _mount_of_shape(pair[0]) is VehicleOpening
	return false



func side_out(s: VehicleSeat) -> float:
	var i: = own_door(s.index)
	if i < 0 or not openings[i].mounted:
		return INF
	var out: = 0.0
	for b: Array in openings[i].boxes():
		var box: AABB = (openings[i].base * (b[1] as Transform3D)) * AABB( - (b[0] as Vector3) * 0.5, b[0])
		out = maxf(out, maxf(absf(box.position.x), absf(box.end.x)))
	return out if out > 0.0 else INF



func _mount_of_shape(node: Node) -> VehicleMount:
	for m in mounts:
		for s: Array in m._shapes:
			if s[0] == node:
				return m
	return null




var use_picks_up: = true

func can_interact(by: Node) -> bool:
	var a: = aim_of(by as Node3D) if by is Node3D else {}
	if a.is_empty() and can_be_picked_up and seat_of(by) < 0 and _interactor_of(by) != null:
		a = {kind = "body"}
	_aims[by.get_instance_id()] = a
	_last_aim = a
	return not a.is_empty()


func get_interact_text() -> String:
	match _last_aim.get("kind", ""):
		"seat":
			var s: = seats[_last_aim.index]
			return "%s seat (taken)" % s.title if not is_free(s.index) else "Sit: %s seat" % s.title.to_lower()
		"opening":
			var o: = openings[_last_aim.index]
			return ("Close the " if o.is_open() else "Open the ") + o.title.to_lower() + "  (hold and move to pull"\
			+ ("; hold still: take it off)" if o.removable and take_off_with_use else ")")
		"part":
			return "Take off the " + mounts[_last_aim.index].title.to_lower() if take_off_with_use else ""
		"mirror":
			return "Turn the mirror (hold and move)"
		"body":
			return "Pick up the car" if use_picks_up else ""
	return ""



func get_take_off_text(by: Node = null) -> String:
	if _bare_rim(by) >= 0:
		return "Put the tyre on the rim"
	var fz: = _fez_text(by)
	if fz != "":
		return fz
	if take_off_with_use:
		return ""
	var a: Dictionary = _aims.get(by.get_instance_id(), {}) if by else _last_aim
	match a.get("kind", ""):
		"part":
			return "Take off the " + mounts[a.index].title.to_lower()
		"opening":
			if openings[a.index].removable:
				return "Take off the " + openings[a.index].title.to_lower()
	return ""



func take_off_press(by: Node) -> void :
	if _fez_press(by):
		return
	if take_off_with_use:
		return
	var a: Dictionary = _aims.get(by.get_instance_id(), {})
	match a.get("kind", ""):
		"part":
			request_take_off(a.index, by as Node3D)
		"opening":
			if openings[a.index].removable:
				request_take_off(mounts.find(openings[a.index]), by as Node3D)




func held_press(by: Node) -> bool:
	var bare: = _bare_rim(by)
	if bare >= 0:
		var t: = VehiclePart.held_tyre_of(by)
		request_tyre(bare, t)
		return true
	return VehiclePart.held_fez_of(by) != null and _fez_press(by)



func _bare_rim(by: Node) -> int:
	if by == null or VehiclePart.held_tyre_of(by) == null:
		return -1
	var i: = _fez_wheel(by)
	return i if i >= 0 and mounts[i].has_meta(&"no_tyre") else -1



func request_tyre(i: int, t: Node3D) -> void :
	for p in get_tree().get_nodes_in_group(&"player"):
		for c in p.get_children():
			if "held" in c and c.get("held") == t and c.has_method("drop"):
				c.drop()
	var net: = _net()
	if net and net.is_online() and not net.is_server():
		var ent: Node = net.entity_of(t)
		if ent:
			_req_tyre_on.rpc_id(1, i, int(ent.net_id))
		return
	server_tyre(i, t)


@rpc("any_peer", "call_remote", "reliable")
func _req_tyre_on(i: int, tyre_id: int) -> void :
	var net: = _net()
	if net and net.is_server():
		var ent: Node = net.entities.get(tyre_id)
		if ent and is_instance_valid(ent.body) and VehiclePart.is_tyre_part(ent.body):
			server_tyre(i, ent.body as Node3D)


func server_tyre(i: int, t: Node3D) -> bool:
	if i < 0 or i >= mounts.size() or not mounts[i] is VehicleWheel or not mounts[i].mounted\
	or not mounts[i].has_meta(&"no_tyre") or not is_instance_valid(t):
		return false
	var w: = mounts[i]
	var worn: = wheel_wear_of(_part_extra(w))
	if t is VehiclePart and (t as VehiclePart).data.has("tyre_level"):
		worn["tyre_level"] = (t as VehiclePart).data.tyre_level
		worn["tyre_rubs"] = (t as VehiclePart).data.get("tyre_rubs", {})
	_change_mount(i, true, w.part_color, w.look_src, str(w.get_meta(&"engine_kind", "")), true, int(w.get_meta(&"fez_state", -1)), worn)
	_mount_sound(w)
	var net: = _net()
	var ent: Node = net.entity_of(t) if net else null
	if ent and net.is_online():
		net.despawn(ent.net_id)
	else:
		t.queue_free()
	return true


func use_press(by: Node) -> void :
	if VehiclePart.held_fez_of(by) and _fez_press(by):
		return
	var a: Dictionary = _aims.get(by.get_instance_id(), {})
	_using = a.duplicate()
	_using["by"] = by
	_using["at"] = Time.get_ticks_msec()
	_using["moved"] = 0.0


	_using["fresh"] = Input.is_action_just_pressed(action_exit) or not Input.is_action_pressed(action_exit)
	match a.get("kind", ""):
		"part":
			_using = {}
			if take_off_with_use:
				request_take_off(a.index, by as Node3D)
		"seat":
			if is_free(a.index):
				request_seat(by as Node3D, a.index)
		"opening":
			var o: = openings[a.index]
			_using["grab"] = o.handle if o.handle != Vector3.ZERO else _opening_point(a.index, by as Node3D)
		"mirror":
			mirrors[a.index].use_press(by)
		"body":
			var it: = _interactor_of(by)
			if use_picks_up and it and it.has_method("pick_up"):
				_using = {}
				it.pick_up(self)


func wants_drag() -> bool:
	return _using.get("kind", "") in ["opening", "mirror"]


func use_drag(delta: Vector2, by: Node) -> void :
	if _using.has("moved"):
		_using.moved += delta.length()
	match _using.get("kind", ""):
		"opening":
			_pull_opening(_using.index, delta, by as Node3D)
		"mirror":
			mirrors[_using.index].use_drag(delta, by)


func use_release(_by: Node, tap: bool) -> void :
	match _using.get("kind", ""):
		"opening":
			var o: = openings[_using.index]
			if tap:
				set_opening(_using.index, 0.0 if o.amount > 0.5 else 1.0, false)
			else:
				set_opening(_using.index, o.amount, true, true)
		"mirror":
			_send_t = 0.0
			mirrors[_using.index].use_release(_by, tap)
	_using = {}



func _opening_point(i: int, by: Node3D) -> Vector3:
	var o: = openings[i]
	if by == null or not by.has_method("aim_ray"):
		return o.handle
	var ray: Array = by.aim_ray()
	var inv: = global_transform.affine_inverse()
	var lfrom: Vector3 = inv * (ray[0] as Vector3)
	var ldir: Vector3 = (inv.basis * (ray[1] as Vector3)).normalized()
	var t: = o.ray_hit(lfrom, ldir)
	if t == INF or t > 4.0:
		return o.handle
	return o.xform_at(o.amount).affine_inverse() * (lfrom + ldir * t)










const PULL_RATE: = 1.8

func _pull_opening(i: int, delta: Vector2, by: Node3D) -> void :
	var o: = openings[i]
	var t0: = o.amount
	if o.has_method("pull_step"):


		var ts: = clampf(t0 + float(o.call("pull_step", delta, get_viewport().get_camera_3d(), get_global_transform_interpolated())), 0.0, 1.0)
		o.amount = ts
		o.target = ts
		o.follow = true
		o.pose()
		set_opening(i, ts, true)
		return
	var t1: = t0 + 0.05
	if t1 > 1.0:
		t1 = t0 - 0.05
	var vx: = get_global_transform_interpolated()
	var grab: Vector3 = _using.get("grab", o.handle)
	var way: = (vx * o.handle_at(t1, grab) - vx * o.handle_at(t0, grab)) * signf(t1 - t0)
	if way.length_squared() < 1e-10:
		return
	if not _using.has("lid"):

		var lift: = (vx.basis.inverse() * (vx * o.handle_at(minf(t0 + 0.3, 1.0), o.handle) - vx * o.handle_at(t0, o.handle))).normalized()
		_using["lid"] = absf(lift.y) > 0.5
	var step: = 0.0




	var cam: = get_viewport().get_camera_3d()
	if cam:
		var h0: = vx * o.handle_at(t0, grab)
		var h1: = vx * o.handle_at(t1, grab)
		if not cam.is_position_behind(h0) and not cam.is_position_behind(h1):
			var sd: = (cam.unproject_position(h1) - cam.unproject_position(h0)) * signf(t1 - t0)
			var dist: = maxf(cam.global_position.distance_to(h0), 0.2)
			var px_per_m: = get_viewport().get_visible_rect().size.y / (2.0 * tan(deg_to_rad(cam.fov) * 0.5) * dist)
			var full: = (h1 - h0).length() * px_per_m
			if full > 0.0 and sd.length() > full * 0.35:
				step = delta.dot(sd.normalized()) * PULL_RATE
				var t2: = clampf(t0 + step, 0.0, 1.0)
				o.amount = t2
				o.target = t2
				o.follow = true
				o.pose()
				set_opening(i, t2, true)
				return
	if bool(_using.lid):
		step = - delta.y * PULL_RATE
	else:
		var look: Basis = by.look_basis()
		var hand: = - look.z * - delta.y + look.x * delta.x
		var side: = way - vx.basis.y * way.dot(vx.basis.y)
		if side.length_squared() > 1e-10:
			step = hand.dot(side.normalized()) * PULL_RATE
	var t: = clampf(t0 + step, 0.0, 1.0)
	o.amount = t
	o.target = t
	o.follow = true
	o.pose()
	set_opening(i, t, true)



static func _view_angles(look: Basis, eye: Vector3, p: Vector3) -> Vector2:
	var l: = look.inverse() * (p - eye)
	return Vector2(atan2(l.x, - l.z), atan2( - l.y, - l.z))




func set_opening(i: int, amount: float, follow: = false, final: = false) -> void :
	var o: = openings[i]
	o.target = clampf(amount, 0.0, 1.0)
	o.follow = follow
	if not _remote:
		return
	_held_until["o%d" % i] = Time.get_ticks_msec() + 800
	final = final or not follow
	if final or _send_t <= 0.0:
		_send_t = 0.05
		var ent: = _entity()
		if ent and _net().is_online():
			if final:
				_req_opening_final.rpc_id(ent.owner_peer, i, o.target, follow)
			else:
				_req_opening.rpc_id(ent.owner_peer, i, o.target, follow)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _req_opening(i: int, amount: float, follow: bool) -> void :

	if i >= 0 and i < openings.size() and Time.get_ticks_msec() - int(_opening_said.get(i, -1000)) > 250:
		openings[i].target = clampf(amount, 0.0, 1.0)
		openings[i].follow = follow


var _opening_said: = {}



@rpc("any_peer", "call_remote", "reliable")
func _req_opening_final(i: int, amount: float, follow: bool) -> void :
	if i >= 0 and i < openings.size():
		_opening_said[i] = Time.get_ticks_msec()
		openings[i].target = clampf(amount, 0.0, 1.0)
		openings[i].follow = follow



func _send_mirror(i: int) -> void :
	if not _remote or _send_t > 0.0:
		return
	_send_t = 0.05
	var ent: = _entity()
	if ent and _net().is_online():
		_req_mirror.rpc_id(ent.owner_peer, i, mirrors[i].get_net_state())


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _req_mirror(i: int, state: Array) -> void :
	if i >= 0 and i < mirrors.size():
		mirrors[i].apply_net_state(state)


@rpc("any_peer", "call_remote", "reliable")
func _req_lights(on: bool) -> void :
	lights_on = on


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _req_horn(on: bool) -> void :
	horn_on = on



func cycle_lights() -> void :
	set_lights( not lights_on)




func has_power() -> bool:
	return true


var net_lights: Variant = null

func set_lights(on: bool) -> void :
	lights_on = on
	var ent: = _entity()
	if _remote and ent and _net().is_online():
		_req_lights.rpc_id(ent.owner_peer, on)



func flip_upright() -> void :
	if _remote or freeze:
		return
	var f: = - global_basis.z
	f.y = 0.0
	if f.length() < 0.1:
		f = Vector3.FORWARD
	global_transform = Transform3D(Basis(Vector3.UP, atan2( - f.x, - f.z)), global_position + Vector3(0, 1.5, 0))
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reset_physics_interpolation()





func _input(event: InputEvent) -> void :
	var ch: = _local_occupant()
	if ch == null and event.is_action_pressed(action_exit, false):
		ch = _stranded()
	if ch == null or not Core.mouse_should_be_captured():
		return
	if event.is_action_pressed(action_exit, false):

		var it: = _interactor_of(ch)
		var aimed: Variant = it.get("target") if it else null
		if (aimed == null or aimed == it.get("held") or (it.has_method("exit_first") and it.call("exit_first"))) and exit_looking(ch):
			request_seat(ch, -1)

			get_viewport().set_input_as_handled()
	elif seat_of(ch) == 0:
		if event.is_action_pressed(action_lights, false):
			cycle_lights()
			light_switch_sound(self, ch)






@export var exit_needs_look: = true

func exit_looking(ch: Node3D) -> bool:
	if not exit_needs_look or not ch.has_method("look_basis"):
		return true
	var s: = seat_of(ch)
	if s < 0 or s >= seats.size():
		return true
	var side: = signf(seats[s].home_x)
	if side == 0.0:
		return true
	var d: = global_basis.inverse() * ( - (ch.call("look_basis") as Basis).z)
	var flat: = Vector2(d.x, d.z)
	if flat.length() < 0.2:
		return false
	return flat.normalized().x * side > 0.55



func own_door_open(seat: int) -> bool:
	var i: = own_door(seat)
	if i < 0:
		return true
	var o: = openings[i]
	return o.is_open() or not o.mounted




func own_door(seat: int) -> int:
	if seat < 0 or seat >= seats.size():
		return -1
	var sp: = seats[seat].position
	var best: = -1
	var bd: = INF
	for i in openings.size():
		var o: = openings[i]
		if not (o.part_type.begins_with("door") or o.title.to_lower().contains("door")):
			continue
		var c: = o.position
		if not o.boxes().is_empty():
			var sum: = Vector3.ZERO
			for b: Array in o.boxes():
				sum += o.transform * (b[1] as Transform3D).origin
			c = sum / float(o.boxes().size())
		if signf(c.x) != signf(seats[seat].home_x):
			continue
		var d: = absf(c.z - sp.z)
		if d < bd:
			bd = d
			best = i
	return best



func _local_occupant() -> Node3D:
	for ch in occupants:
		if is_instance_valid(ch) and ch.is_in_group(&"player") and not ch.get("remote"):
			return ch
	return null


static func _interactor_of(ch: Node) -> Node:
	for c in ch.get_children():
		if c.has_signal("target_changed") and "target" in c:
			return c
	return null


const THROTTLE: = &"vehicle_throttle"
const BRAKE: = &"vehicle_brake"
const STEER_LEFT: = &"vehicle_steer_left"
const STEER_RIGHT: = &"vehicle_steer_right"
const HANDBRAKE: = &"vehicle_handbrake"



static func define_drive() -> void :
	InputSetup.add_action(THROTTLE, [InputSetup.key(KEY_W), InputSetup.axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	InputSetup.add_action(BRAKE, [InputSetup.key(KEY_S), InputSetup.axis(JOY_AXIS_TRIGGER_LEFT, 1.0)])
	InputSetup.add_action(STEER_LEFT, [InputSetup.key(KEY_A), InputSetup.key(KEY_LEFT), InputSetup.axis(JOY_AXIS_LEFT_X, -1.0)])
	InputSetup.add_action(STEER_RIGHT, [InputSetup.key(KEY_D), InputSetup.key(KEY_RIGHT), InputSetup.axis(JOY_AXIS_LEFT_X, 1.0)])
	InputSetup.add_action(HANDBRAKE, [InputSetup.key(KEY_SPACE), InputSetup.joy(JOY_BUTTON_A)])
	InputSetup.set_label(THROTTLE, "Accelerate")
	InputSetup.set_label(BRAKE, "Brake / Reverse")
	InputSetup.set_label(STEER_LEFT, "Steer left")
	InputSetup.set_label(STEER_RIGHT, "Steer right")
	InputSetup.set_label(HANDBRAKE, "Handbrake")




func drive_move() -> Vector2:
	return Vector2(Input.get_axis(STEER_LEFT, STEER_RIGHT), Input.get_axis(action_brake, action_throttle))



func drive_handbrake() -> bool:
	return Input.is_action_pressed(HANDBRAKE)




static var driver_extra: Callable

static var key_steer: = 1.0
const DIRECT_STEER: = 12.0
var _steer_direct: = false

func _read_driver() -> void :
	_steer_direct = false
	var d: = driver()
	throttle_input = 0.0
	steer_input = 0.0
	handbrake_input = false
	gas_input = 0.0
	brake_input = 0.0
	rev_input = 0.0
	hold_brake = 0.0
	if _remote:
		return
	if d == null or d.get("remote") == true:
		if d == null and is_pushed():
			steer_input = push_steer
		_set_horn(horn_button)
		return
	var intent: Variant = d.get("intent")
	if intent != null:
		gas_input = maxf(intent.move.y, 0.0)
		brake_input = maxf( - intent.move.y, 0.0)
		steer_input = - intent.move.x
		handbrake_input = intent.jump
	if d.is_in_group(&"player") and Core.mouse_should_be_captured():
		if not Core.is_moving_blocked():
			gas_input = maxf(gas_input, Input.get_action_strength(action_throttle))
			brake_input = maxf(brake_input, Input.get_action_strength(action_brake))
		var extra: Array = driver_extra.call(self, steer_input, gas_input, brake_input) if driver_extra.is_valid() else []
		if not extra.is_empty():
			steer_input = extra[0]
			gas_input = extra[1]
			brake_input = extra[2]
			_steer_direct = true
		_set_horn(horn_button or Input.is_action_pressed(action_horn))
	else:
		_set_horn(horn_button)
	throttle_input = clampf(gas_input - brake_input, -1.0, 1.0)
	if gas_input > 0.05 and brake_input > 0.05:
		rev_input = gas_input
		var v: = forward_speed()
		throttle_input = - signf(v) * brake_input if absf(v) > 1.0 else 0.0
		hold_brake = brake_input if absf(v) <= 1.0 else 0.0


func is_pushed() -> bool:
	return is_instance_valid(pusher)


func _set_horn(on: bool) -> void :
	if on == horn_on:
		return
	horn_on = on









const NAP_EVERY: = 0.1
var napping: = false
var step_dt: = 0.0
var _nap_t: = randf() * NAP_EVERY
var _nap_dt: = 0.0
var _near_it: = false


func _nap(dt: float) -> bool:
	step_dt = dt
	if not sleeping or _remote or freeze or not _ghost_parked or _near_it or horn_button or _load_hold > 0.0\
	or driver() != null or is_pushed() or has_meta(&"carried_by") or has_meta(&"on_deck")\
	or has_meta(&"on_pallet") or has_meta(&"parked_in") or not _may_nap():
		_nap_dt = 0.0
		return false
	_nap_dt += dt
	_nap_t -= dt
	if _nap_t > 0.0:
		return true
	_nap_t = maxf(_nap_t + NAP_EVERY, 0.0)
	step_dt = _nap_dt
	_nap_dt = 0.0
	return false



func _may_nap() -> bool:
	return true


func _physics_process(dt: float) -> void :
	_send_t -= dt
	napping = _nap(dt)
	if napping:
		return
	dt = step_dt
	_track_acceleration(dt)
	_read_driver()
	if not _remote and not has_meta(&"on_deck"):
		_wait_for_ground()
	elif _remote and freeze and (_terrain_wait or _under_hold or _load_frozen):


		_terrain_wait = false
		_under_hold = false
		_load_frozen = false
		freeze = false
	if _carried(dt):
		return
	if _on_deck(dt):
		return
	if _is_load():
		_characters(dt)
		_sync_ghost(dt)
		return
	if _park(dt):
		return
	_wheels(dt)
	_characters(dt)
	_sync_ghost(dt)





var tips_easily: = false



func _is_load() -> bool:
	if not (has_meta(&"on_pallet") or has_meta(&"parked_in")) or not freeze or driver() != null:
		return false
	for w in wheels:
		w.speed = 0.0
		w.slip = 0.0
		w.wheelspin = 0.0
	return true








func _on_deck(dt: float) -> bool:
	if not has_meta(&"on_deck"):
		return false
	var d = get_meta(&"on_deck")
	if _remote or freeze or has_meta(&"carried_by") or absf(throttle_input) > 0.05\
	or not is_instance_valid(d) or not (d as Node).is_inside_tree():
		leave_deck()
		return false
	var to: = (d as Vehicle).predicted_xf(dt) * (get_meta(&"deck_rel") as Transform3D)
	var cur: = global_transform
	linear_velocity = (to * center_of_mass - cur * center_of_mass) / dt
	var q: = (to.basis.get_rotation_quaternion() * cur.basis.get_rotation_quaternion().inverse()).normalized()
	if q.w < 0.0:
		q = - q
	angular_velocity = q.get_axis() * (q.get_angle() / dt) if q.get_angle() > 1e-06 else Vector3.ZERO
	sleeping = false
	_rest_t = 0.0
	if ghost:
		ghost.global_transform = to
	if cargo:
		cargo.global_transform = to
	_characters(dt)
	return true



func enter_deck(deck: Vehicle) -> void :
	if has_meta(&"on_deck") or deck == null or deck == self:
		return
	set_meta(&"deck_rel", deck.global_transform.affine_inverse() * global_transform)
	set_meta(&"deck_gravity", gravity_scale)
	set_meta(&"on_deck", deck)
	gravity_scale = 0.0
	add_collision_exception_with(deck)



func leave_deck() -> void :
	if not has_meta(&"on_deck"):
		return
	var d = get_meta(&"on_deck")
	gravity_scale = float(get_meta(&"deck_gravity", 1.0))
	remove_meta(&"on_deck")
	remove_meta(&"deck_rel")
	remove_meta(&"deck_gravity")
	if is_instance_valid(d):
		remove_collision_exception_with(d as PhysicsBody3D)
	sleeping = false




func _carried(dt: float) -> bool:
	var carried: = has_meta(&"carried_by")
	if ghost:
		ghost.collision_layer = 0 if carried or _held_by_other() else Layers.VEHICLE_GHOST
	if not carried:
		return false
	_rest_t = 0.0
	sleeping = false
	for w in wheels:
		w.contact = false
		w.compression = 0.0
		w.distance = move_toward(w.distance, suspension_length, dt * 3.0)
	if ghost:
		ghost.global_transform = predicted_xf(dt)
	if cargo:
		cargo.global_transform = predicted_xf(dt)
	return true





func _held_by_other() -> bool:
	return has_meta(&"held_by_other") and is_instance_valid(get_meta(&"held_by_other"))




func _set_off_together() -> void :
	var v: Vector3 = _load_vel[0]
	var spin: Vector3 = _load_vel[1]
	if v.length() < 0.2:
		return
	var inv: = global_transform.affine_inverse()
	var mid: = to_global(center_of_mass)
	for n in get_tree().get_nodes_in_group(&"saveable"):
		var b: RigidBody3D = n as RigidBody3D if n is RigidBody3D else n.get_parent() as RigidBody3D
		if b == null or b == self or b is Vehicle or b.freeze or b.has_meta(&"carried_by")\
		or not _body_box.grow(0.1).has_point(inv * b.global_position):
			continue
		b.sleeping = false
		b.linear_velocity = v + spin.cross(b.global_position - mid)
		b.angular_velocity = spin




func _wait_for_ground() -> void :
	if _terrain == null or not is_instance_valid(_terrain):
		_terrain = get_tree().get_first_node_in_group(&"alapok_terrain")
		if _terrain == null:
			return



	if _load_hold > 0.0:
		var dt: = get_physics_process_delta_time()
		var there: = SaveTransform.place_ready(self, global_position, 6.0)
		_load_min -= dt
		_busy_free = _busy_free + dt if there else 0.0
		if there:
			_load_hold -= dt


		var inside_ready: = cargo != null and _cargo_thread == null and cargo.get_child_count() > 0

		var ok: = _load_min <= 0.0 and inside_ready and there\
		and _busy_free >= 0.5
		if not ok and _load_hold > 0.0:
			if not freeze:
				_load_frozen = true
				freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
				freeze = true
			return
		_load_hold = 0.0
		if _load_frozen:
			_find_cargo()
			_load_frozen = false
			freeze = false
			linear_velocity = _load_vel[0]
			angular_velocity = _load_vel[1]
			_set_off_together()


			if _load_asleep and driver() == null and wheels.any( func(w: VehicleWheel) -> bool: return w.contact):
				linear_velocity = Vector3.ZERO
				angular_velocity = Vector3.ZERO
				sleeping = true
			_load_asleep = false
	var has: bool = _terrain.has_collision_at(global_position, 3.5)
	if not has and not _terrain_wait:
		_terrain_wait = true
		freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		freeze = true
	elif has and _terrain_wait:
		_terrain_wait = false
		freeze = false



	_ground_t -= step_dt
	if not _terrain_wait and (_ground_t <= 0.0 or _under_hold or _under_t > 0.0 or _sunk_t > 0.0):
		_ground_t = maxf(_ground_t + GROUND_EVERY, 0.0)
		var h: float = _terrain.height_at(global_position)
		if not is_nan(h) and global_position.y < h - 1.5 and not _terrain.is_hole_at(global_position)\
		and not _on_something_under_ground():



			if _under_t < UNDER_WAIT and (_under_hold or linear_velocity.y > -3.0):
				_under_t += get_physics_process_delta_time()
				if not _under_hold and not freeze:
					_under_hold = true
					freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
					freeze = true
				return
			_under_t = 0.0
			if _under_hold:
				_under_hold = false
				freeze = false
			global_position.y = h + 1.0
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
			reset_physics_interpolation()
		else:
			_under_t = 0.0
			if _under_hold:
				_under_hold = false
				freeze = false
			_unsink(h)






func _unsink(_h: float) -> void :
	if freeze or has_meta(&"no_unsink") or linear_velocity.length() > 3.0 or _terrain.is_hole_at(global_position):
		_sunk_t = 0.0
		return
	var gt: = global_transform
	var deepest: = 0.0
	for w in wheels:
		if not w.mounted:
			continue
		var m: Vector3 = gt * w.mount
		var hm: float = _terrain.height_at(m)
		if is_nan(hm):
			continue
		deepest = maxf(deepest, hm - m.y)
	if deepest < 0.25:
		_sunk_t = 0.0
		return
	_sunk_t += get_physics_process_delta_time()
	if _sunk_t < 0.25 or _on_something_under_ground():
		return
	_sunk_t = 0.0
	global_position.y += deepest + 0.3
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	sleeping = false
	reset_physics_interpolation()





func _on_something_under_ground() -> bool:
	var from: = global_position + global_basis.y * 0.5
	var q: = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0, Layers.WORLD, [get_rid()])
	var hit: = get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	var c: = hit.collider as Node
	while c != null:
		if c == _terrain:
			return false
		c = c.get_parent()
	return true




func _park(dt: float) -> bool:
	if _remote or freeze:
		_rest_t = 0.0
		return false
	if driver() != null or _riders > 0 or is_pushed():
		_rest_t = 0.0
		if sleeping:
			sleeping = false
		return false
	if sleeping:
		if not _ghost_parked:
			_sync_ghost(0.0)
			_ghost_parked = true
		_rest_t = 0.0
		_characters(dt)
		if _riders > 0:
			sleeping = false
		return true
	_ghost_parked = false
	if linear_velocity.length() < 0.08 and angular_velocity.length() < 0.06 and _may_sleep():
		_rest_t += dt
		if _rest_t > 0.5:
			sleeping = true
			_sync_ghost(0.0)
			_ghost_parked = true
			return true
	else:
		_rest_t = 0.0
	return false



func _may_sleep() -> bool:
	return brakes_when_empty or handbrake_input or global_basis.y.y > 0.999


func _wheels(dt: float) -> void :
	var sim: = not _remote and not freeze
	var has_driver: = driver() != null
	var gt: = global_transform
	var forward: = - gt.basis.z
	var speed: = linear_velocity.dot(forward)
	var steered: = has_driver or is_pushed()
	if sim and (steered or not steer_stays):
		var limit: = max_steer * clampf(1.0 - absf(speed) / steer_fade_speed, 0.35, 1.0)
		steer = move_toward(steer, steer_input * limit, dt * (maxf(steer_speed, DIRECT_STEER) if _steer_direct
			else steer_speed * (key_steer if steered else 1.0)))
	var drive: = 0.0
	var brake: = 0.0
	if throttle_input > 0.05:
		if speed < -1.0:
			brake = throttle_input
		else:
			drive = throttle_input
	elif throttle_input < -0.05:
		if speed > 1.0:
			brake = - throttle_input
		else:
			drive = throttle_input * reverse_power
	if pedals_apart and not _remote:
		drive = gas_pedal * gear_drive
		brake = brake_pedal
	elif hold_brake > 0.0 and not _remote:
		drive = 0.0
		brake = hold_brake
	var load_all: = 0.0
	var load_braked: = 0.0
	var driven: = 0
	var on: = 0
	for w in wheels:
		if w.mounted:
			on += 1
			if w.driven:
				driven += 1
	var wheel_mass: = mass / maxf(1.0, float(on))
	if power_oversteer and sim:
		var want: = clampf((absf(steer) / maxf(max_steer, 0.01) - TAIL_STEER.x) / (TAIL_STEER.y - TAIL_STEER.x), 0.0, 1.0)\
		* clampf((drive - TAIL_GAS.x) / (TAIL_GAS.y - TAIL_GAS.x), 0.0, 1.0)
		_tail = move_toward(_tail, want, dt / (TAIL_BUILD if want > _tail else TAIL_GONE))



	burnout = _net_burnout if _remote else false
	if sim and handbrake_input and drive > 0.3 and driven > 0 and on > 0:
		var per: = engine_force * drive / float(driven)
		burnout = per > grip * mass * 9.81 / float(maxi(wheels.size(), 1)) * BURNOUT_K
	var space: = get_world_3d().direct_space_state
	var com: = gt * center_of_mass
	var up: = gt.basis.y


	if _wheel_q == null:
		_wheel_q = PhysicsRayQueryParameters3D.new()
		_wheel_q.collision_mask = Layers.WORLD | Layers.PROPS | Layers.VEHICLES
		_wheel_hit = PhysicsIntersectRayResult3D.new()
	_wheel_q.exclude = _ray_exclude
	for w in wheels:
		if not w.mounted:
			w.contact = false
			w.speed = 0.0
			continue
		var origin: = gt * w.mount



		_wheel_q.from = origin + up * RAY_LIFT
		_wheel_q.to = origin - up * (suspension_length + w.radius)
		var got: = space.intersect_ray_into(_wheel_q, _wheel_hit)
		if got and up.y < min_wheel_up:
			got = false
		if not got:
			w.contact = false
			w.compression = 0.0
			w.ground_body = null
			w.distance = move_toward(w.distance, suspension_length, dt * 3.0)
			if sim and drive != 0.0 and w.driven:
				w.speed = drive * 25.0
			elif not sim:



				var q2: = PhysicsRayQueryParameters3D.create(origin, origin - up * (suspension_length + w.radius + REMOTE_REACH), 
					Layers.WORLD | Layers.PROPS | Layers.VEHICLES, _ray_exclude)
				if not space.intersect_ray(q2).is_empty():
					var k: = wheels.find(w)
					var ws: = _net_wheels[k * 2 + 1] if k * 2 + 1 < _net_wheels.size() else 0.0
					var fw: = - (gt.basis * Basis(Vector3.UP, steer if w.steers else 0.0)).z
					w.speed = _remote_velocity(dt).dot(fw.normalized()) + ws * 7.0
			continue
		var hpos: Vector3 = _wheel_hit.position
		var n: Vector3 = _wheel_hit.normal
		var hit_body: Object = _wheel_hit.collider
		var dist: = clampf((origin - hpos).dot(up) - w.radius, 0.0, suspension_length)
		var comp: = suspension_length - dist
		var prev: = w.compression
		var fresh: = not w.contact
		w.compression = comp
		w.distance = dist
		w.contact = true
		w.ground_normal = n
		w.ground_body = hit_body

		w._surface_t -= dt
		if w._surface_t <= 0.0 or w._surface_body != hit_body:
			w._surface_t = 0.15
			w._surface_body = hit_body
			w.surface = VehicleSurfaces.at(hit_body, hpos, get_tree())
		var sf: = VehicleSurfaces.info(w.surface)


		var wb: = gt.basis * Basis(Vector3.UP, (steer if w.steers else 0.0) + w.yaw)
		var wf: = - wb.z
		wf = (wf - n * wf.dot(n)).normalized()
		var wr: = wf.cross(n).normalized()
		if not sim:


			var k: = wheels.find(w)
			w.spray = float(sf.get("spray", 0.0))
			w.slip = _net_wheels[k * 2] if k * 2 + 1 < _net_wheels.size() else 0.0
			var ws: = _net_wheels[k * 2 + 1] if k * 2 + 1 < _net_wheels.size() else 0.0
			w.wheelspin = absf(ws)
			w.speed = _remote_velocity(dt).dot(wf) + ws * 7.0
			continue
		var cvel: = linear_velocity + angular_velocity.cross(hpos - com)
		var closing: = (comp - prev) / dt
		if fresh:



			closing = minf(closing, maxf( - cvel.dot(n), 0.0))
		var fs: = maxf(spring * comp + damping * closing, 0.0)



		apply_force(n * fs, hpos - gt.origin)
		var vlat: = cvel.dot(wr)
		var vlong: = cvel.dot(wf)
		var ground: = maxf(float(sf.grip), min_ground_grip)
		var tyre_k: = tyre_grip(w)
		var firm: = 0.0
		if FIRM_GROUNDS.has(str(w.surface)) and float(w.get_meta(&"loose_t", 0.0)) <= 0.0:
			firm = clampf((absf(speed) - FIRM_FROM) / (FIRM_AT - FIRM_FROM), 0.0, 1.0)
		var tail: = 0.0
		if power_oversteer and w.driven and not w.steers and float(sf.get("spray", 0.0)) >= LOOSE_SPRAY:
			tail = _tail
			firm *= 1.0 - tail
		var sand_g: = grip * fs * ground * tyre_k * wet_grip(hpos)
		ground = lerpf(ground, maxf(ground, 1.0), firm)
		var g: = grip * fs * ground * tyre_k
		g *= wet_grip(hpos)
		var burn: = burnout and w.driven
		var locked: = handbrake_input and w.handbrake and not burn
		var lat_k: = (handbrake_grip if locked else side_grip) * lerpf(float(sf.side), 1.0, firm)
		lat_k *= lerpf(1.0, LOOSE_TAIL, tail)
		lat_k *= float(w.get_meta(&"side_k", 1.0))
		var f_lat: = - clampf(vlat / 0.5, -1.0, 1.0) * g * lat_k






		var standing: = drive == 0.0 and absf(speed) < 1.0 and absf(vlat) < 1.0 and not burn
		var gd: = get_gravity().normalized() if get_gravity().length() > 0.01 else Vector3.DOWN
		var tilt: = fs / maxf( - gd.dot(n), 0.3)


		var g_hold: = grip * fs * maxf(float(sf.grip), STAND_GRIP) * tyre_k
		if standing:
			f_lat = - clampf(vlat * wheel_mass * STAND_GAIN / dt + tilt * gd.dot(wr), - g_hold, g_hold)
		elif tips_easily:

			var arm: = absf((hpos - com).dot(n))
			var most: = absf(vlat) * wheel_mass / (1.0 + mass * arm * arm / maxf(inertia.z, 0.1)) / dt
			f_lat = clampf(f_lat, - most, most)
		var f_long: = 0.0
		if drive != 0.0 and w.driven:
			var gov: = clampf((max_speed + 0.5 - absf(speed)) / 0.5, 0.0, 1.0) if max_speed > 0.0 else 1.0
			var pull: = engine_force
			if engine_power > 0.0:
				pull = minf(pull, engine_power / maxf(absf(speed), 1.0))
			f_long += drive * pull / float(maxi(driven, 1)) * clampf(1.0 - absf(speed) / top_speed, 0.0, 1.0) * gov
		var b: = brake


		if ( not has_driver and brakes_when_empty and absf(speed) < EMPTY_HOLD) or locked or (burnout and not w.driven):
			b = 1.0
		load_all += fs
		if b > 0.0:
			load_braked += fs
			var bmax: = brake_force * b / float(maxi(on, 1))
			if standing:




				f_long -= clampf(vlong * wheel_mass * STAND_GAIN / dt + tilt * _brake_share * gd.dot(wf), - bmax, bmax)
			else:
				var bf: = minf(bmax, absf(vlong) * wheel_mass / dt)
				f_long -= signf(vlong) * bf
		f_long -= vlong * rolling_resistance
		if rolling_coef > 0.0:
			f_long -= clampf(vlong / 0.3, -1.0, 1.0) * fs * rolling_coef
		if float(sf.roll) > 0.0:
			f_long -= clampf(vlong / 0.5, -1.0, 1.0) * fs * float(sf.roll)
		var fv: = Vector2(f_lat, f_long)


		var ask: = fv.length()
		w.slip = clampf((ask - g) / maxf(g, 1.0), 0.0, 3.0) if w.driven and drive != 0.0 else 0.0
		w.wheelspin = w.slip
		w.spray = float(sf.get("spray", 0.0))
		if w.slip > 0.0:




			var gk: = g * lerpf(1.0, float(sf.get("spin", 0.85)), clampf(w.slip * 4.0, 0.0, 1.0))
			fv.x = clampf(fv.x, - gk, gk)
			var long_left: = sqrt(maxf(gk * gk - fv.x * fv.x, 0.0)) + gk * 0.15
			fv.y = clampf(fv.y, - long_left, long_left)
		elif fv.length() > (g_hold if standing else g):
			fv = fv.normalized() * (g_hold if standing else g)
		if burn:

			w.slip = clampf(ask / maxf(g, 1.0) - 1.0 + 0.6, 0.6, 3.0)
			w.wheelspin = w.slip
			fv.y = clampf(fv.y, - g, g) * 0.25



			fv.x *= 0.25
		if locked and Vector2(vlat, vlong).length() > 0.4:



			var slip: = Vector2(vlat, vlong)
			fv = - slip.normalized() * g * handbrake_grip * clampf(slip.length() / 0.6, 0.0, 1.0)
		var force: = wr * fv.x + wf * fv.y
		apply_force(force, hpos - gt.origin)
		w.tyre_force = force
		w.tyre_at = hpos



		if dig_in_sand and w.driven and absf(drive) > 0.5 and float(sf.get("spray", 0.0)) > 0.3 and absf(vlong) < 6.0:
			var dig: = absf(drive) * float(sf.spray) * (1.0 - absf(vlong) / 6.0) * 0.9
			w.wheelspin = maxf(w.wheelspin, dig)
		w.speed = vlong + signf(drive) * maxf(w.slip, w.wheelspin) * 7.0
		if locked and absf(vlong) > 0.4:
			w.slip = maxf(w.slip, clampf(Vector2(vlat, vlong).length() / 6.0, 0.0, 1.5))
		w.slip = maxf(w.slip, clampf((absf(vlat) - 1.0) / 4.0, 0.0, 1.5))


		if FIRM_GROUNDS.has(str(w.surface)):
			var hard_brake: = b > 0.0 and absf(vlong) > 1.0 and brake_force * b / float(maxi(on, 1)) > sand_g
			if w.slip > 0.2 or hard_brake or (locked and absf(vlong) > 0.4) or absf(vlat) > 1.5:
				w.set_meta(&"loose_t", FIRM_AGAIN)
			elif w.has_meta(&"loose_t"):
				w.set_meta(&"loose_t", float(w.get_meta(&"loose_t")) - dt)
	_brake_share = clampf(load_all / load_braked, 1.0, 4.0) if load_braked > 1.0 else 1.0
	if air_drag > 0.0 and on > 0:
		apply_central_force( - linear_velocity * linear_velocity.length() * air_drag)
	for w in wheels:
		w.spin = fmod(w.spin + w.speed / w.radius * dt, TAU)




func _characters(_dt: float) -> void :
	_riders = 0
	_near_it = false
	if _held_by_other():
		return
	var space: = get_world_3d().direct_space_state
	var q: = PhysicsShapeQueryParameters3D.new()
	var box: = BoxShape3D.new()
	box.size = _body_box.size + Vector3(1.2, 2.5, 1.2)
	q.shape = box
	q.transform = global_transform * Transform3D(Basis(), _body_box.get_center() + Vector3(0, 0.9, 0))
	q.collision_mask = Layers.CHARACTERS
	for r in space.intersect_shape(q, 16):
		var ch: = r.collider as CharacterBody3D
		_near_it = _near_it or ch != null
		if ch == null or ch == pusher or ch.get("seat") != null:
			continue
		var on: bool = ch.has_method("standing_on") and ch.standing_on() == self
		for k in ch.get_slide_collision_count() if not on else 0:
			var col: = ch.get_slide_collision(k)
			if col.get_collider() == ghost and col.get_normal().y > 0.6:
				on = true
				break
		var ch_mass: float = ch.get("body_mass") if ch.get("body_mass") != null else 80.0
		if on:
			_riders += 1
			if not _remote and not freeze:
				apply_force(Vector3.DOWN * ch_mass * 9.8, ch.global_position - global_position)
			continue
		if freeze:
			continue
		_shove(ch, ch_mass, ch.get("remote") == true)




func take_push(impulse: Vector3, at: Vector3) -> void :
	if driver() == null or handbrake_input or freeze:
		return
	if _remote and has_meta(&"net_push"):
		(get_meta(&"net_push") as Callable).call(impulse, at)
	apply_impulse(impulse, at)


func _shove(ch: CharacterBody3D, ch_mass: float, feel_only: = false) -> void :
	var lp: = global_transform.affine_inverse() * ch.global_position
	var grow: = 0.45
	var b: = _body_box.grow(grow)
	if lp.y + 1.7 < b.position.y or lp.y > b.end.y:
		return
	if lp.x < b.position.x or lp.x > b.end.x or lp.z < b.position.z or lp.z > b.end.z:
		return
	if lp.y > _body_box.end.y - 0.25:
		return

	var dists: = [lp.x - b.position.x, b.end.x - lp.x, lp.z - b.position.z, b.end.z - lp.z]
	var sides: = [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]
	var k: = 0
	for i in 4:
		if dists[i] < dists[k]:
			k = i
	var n: Vector3 = global_basis * (sides[k] as Vector3)
	n.y = 0.0
	if n.length_squared() < 0.01:
		return
	n = n.normalized()
	var pv: = point_velocity(ch.global_position)
	if pv.dot(n) <= 0.2:
		return
	var closing: = pv.dot(n) - maxf(ch.velocity.dot(n), 0.0)
	if closing <= 0.0:
		return
	if hit_character.is_valid():
		hit_character.call(self, ch, pv)
	if feel_only:
		return


	if ch.has_method("run_over_by") and bool(ch.call("run_over_by", self, pv)):
		if not _remote:
			apply_impulse( - n * ch_mass * closing * mass / (mass + ch_mass) * 0.5, ch.global_position - global_position)
		return
	ch.velocity += n * closing
	var impulse: = - n * ch_mass * closing * mass / (mass + ch_mass)
	var at: = ch.global_position - global_position
	if _remote:
		if has_meta(&"net_push"):
			(get_meta(&"net_push") as Callable).call(impulse, at)
	apply_impulse(impulse, at)




var _shapes: Array[CollisionShape3D] = []
var _shapes_known: = false
var _ghost_shapes: Array[CollisionShape3D] = []

func _sync_ghost(dt: float) -> void :
	if ghost == null:
		ghost = AnimatableBody3D.new()
		ghost.name = "Ghost"
		ghost.top_level = true
		ghost.sync_to_physics = false
		ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		ghost.collision_layer = Layers.VEHICLE_GHOST
		ghost.collision_mask = 0
		ghost.set_meta(&"push_body", self)
		ghost.set_meta(&"vehicle", self)
		add_child(ghost)
		ghost.global_transform = global_transform
		child_order_changed.connect( func() -> void : _shapes_known = false)

	if not _shapes_known:
		_shapes_known = true
		_shapes = []
		for c in get_children():
			if c is CollisionShape3D:
				_shapes.append(c)
	var src: = _shapes
	if src != _ghost_src:
		for c in ghost.get_children():
			c.queue_free()
		_ghost_shapes = []
		for c in src:
			var g: = CollisionShape3D.new()
			g.shape = c.shape
			ghost.add_child(g)
			_ghost_shapes.append(g)
		_ghost_src = src
	for i in src.size():
		var g: = _ghost_shapes[i]
		if g.transform != src[i].transform:
			g.transform = src[i].transform
		if g.disabled != src[i].disabled:
			g.disabled = src[i].disabled
		if g.has_meta(&"step") != src[i].has_meta(&"step"):
			g.set_meta(&"step", src[i].get_meta(&"step")) if src[i].has_meta(&"step") else g.remove_meta(&"step")
		if g.shape != src[i].shape:
			g.shape = src[i].shape
	ghost.global_transform = predicted_xf(dt)
	_sync_cargo(src, dt)









var cargo: AnimatableBody3D = null
var _cargo_src: Array[CollisionShape3D] = []
var _cargo_t: = 0.0
var _in_cargo: = {}



const CARGO_KEEP: = 0.15

func _sync_cargo(src: Array[CollisionShape3D], dt: float) -> void :
	if cargo == null:
		cargo = AnimatableBody3D.new()
		cargo.name = "Cargo"
		cargo.top_level = true
		cargo.sync_to_physics = true
		cargo.collision_layer = Layers.VEHICLE_CARGO
		cargo.collision_mask = 0
		cargo.set_meta(&"vehicle", self)
		add_child(cargo)
		cargo.global_transform = global_transform
	if src != _cargo_src:
		_build_cargo_shapes(src)
		_cargo_src = src
	for pair: Array in _cargo_pairs:
		var c: = pair[0] as CollisionShape3D
		var g: = pair[1] as CollisionShape3D
		if not is_instance_valid(c) or not is_instance_valid(g):
			continue
		var off: Vector3 = pair[2]
		var want: = c.transform if off == Vector3.ZERO else c.transform * Transform3D(Basis(), off)
		if g.transform != want:
			g.transform = want
		if g.disabled != c.disabled:
			g.disabled = c.disabled
		if off == Vector3.ZERO and g.shape != c.shape:
			g.shape = c.shape
	var xf: = predicted_xf(dt)
	var was: = cargo.global_transform


	if not (xf.origin.is_equal_approx(was.origin) and xf.basis.is_equal_approx(was.basis)):
		cargo.global_transform = xf
	if _cargo_thread:
		if _cargo_thread.is_alive():
			return
		_cargo_done(_cargo_thread.wait_to_finish())
		_cargo_thread = null
	_cargo_t -= dt
	if _cargo_t <= 0.0:
		_cargo_t = 0.2
		_find_cargo()






var _cargo_pairs: Array = []




var cargo_split: Node3D = null
var cargo_split_shape: CollisionShape3D = null
const CARGO_LID: = 0.03

func _build_cargo_shapes(src: Array[CollisionShape3D]) -> void :
	if _cargo_thread:
		_cargo_thread.wait_to_finish()
		_cargo_thread = null
	for c in cargo.get_children():
		c.queue_free()
	_cargo_pairs.clear()
	var owned: = {}
	for m in mounts:
		for sh: Array in m._shapes:
			owned[sh[0]] = m
	var meshes: = _cargo_meshes()
	for c in src:
		if not meshes.is_empty() and not owned.has(c) and not c.has_meta(&"cargo_keep"):
			continue
		var g: = CollisionShape3D.new()
		g.shape = c.shape
		g.transform = c.transform
		var off: = Vector3.ZERO
		if owned.get(c) is VehicleOpening and c.shape is BoxShape3D and not meshes.is_empty():


			var sz: = (c.shape as BoxShape3D).size
			var ax: = sz.min_axis_index()
			var thin: = sz
			thin[ax] = minf(sz[ax], CARGO_LID)
			var box: = BoxShape3D.new()
			box.size = thin
			g.shape = box
			var shut: = c.transform
			for sh: Array in owned[c]._shapes:
				if sh[0] == c:
					shut = owned[c].base * (sh[1] as Transform3D)
			var out: = shut.basis[ax].normalized()


			var k: = out.abs().max_axis_index()
			var side: = 1.0
			var best: = INF
			for sg in [1.0, -1.0]:
				var face: Vector3 = shut.origin + out * sg * sz[ax] * 0.5
				var gap: float = _body_box.end[k] - face[k] if out[k] * sg > 0.0 else face[k] - _body_box.position[k]
				if gap < best:
					best = gap
					side = sg
			off[ax] = side * (sz[ax] - thin[ax]) * 0.5
			g.transform = c.transform * Transform3D(Basis(), off)
		cargo.add_child(g)
		_cargo_pairs.append([c, g, off, null])
	var inv: = global_transform.affine_inverse()




	var parts: = []
	var split_parts: = []
	var split: = cargo_split if is_instance_valid(cargo_split) else null
	var split_inv: = split.global_transform.affine_inverse() if split else Transform3D()
	for mi: MeshInstance3D in meshes:
		var faces: = _posed_faces(mi) if mi.skin != null else mi.mesh.get_faces()
		if faces.size() < 3:
			continue
		var in_split: = split != null and split.is_ancestor_of(mi)
		var xf: = (split_inv if in_split else inv) * mi.global_transform
		if absf(xf.basis.determinant()) < 1e-09:
			continue
		(split_parts if in_split else parts).append([faces, xf])
	cargo_split_shape = null
	if not parts.is_empty() or not split_parts.is_empty():
		_cargo_thread = Thread.new()
		_cargo_thread.start( func() -> Array: return [_cargo_faces(parts), _cargo_faces(split_parts)])


var _cargo_thread: Thread = null





static func _posed_faces(mi: MeshInstance3D) -> PackedVector3Array:
	var out: = PackedVector3Array()
	var sk: = mi.get_node_or_null(mi.skeleton) as Skeleton3D
	if sk == null:
		return out
	var bm: Array[Transform3D] = []
	for i in mi.skin.get_bind_count():
		var b: = mi.skin.get_bind_bone(i)
		if b < 0:
			b = sk.find_bone(mi.skin.get_bind_name(i))
		bm.append((sk.get_bone_global_pose(b) if b >= 0 else Transform3D()) * mi.skin.get_bind_pose(i))
	for s in mi.mesh.get_surface_count():
		var arr: = mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if v.is_empty() or arr[Mesh.ARRAY_BONES] == null or arr[Mesh.ARRAY_WEIGHTS] == null:
			continue
		var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var nb: = bo.size() / v.size()
		var p: = PackedVector3Array()
		p.resize(v.size())
		for k in v.size():
			var q: = Vector3.ZERO
			var ws: = 0.0
			for j in nb:
				var w: = we[k * nb + j]
				var bi: = bo[k * nb + j]
				if w > 0.0 and bi < bm.size():
					q += bm[bi] * v[k] * w
					ws += w
			p[k] = q / ws if ws > 0.0 else v[k]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			out.append_array(p)
		else:
			for i in idx:
				out.append(p[i])
	return out



static func _cargo_faces(parts: Array) -> PackedVector3Array:
	var all: = PackedVector3Array()
	for part: Array in parts:
		var faces: PackedVector3Array = (part[1] as Transform3D) * (part[0] as PackedVector3Array)
		for f in range(0, faces.size() - 2, 3):
			var a: = faces[f]
			var b: = faces[f + 1]
			var c: = faces[f + 2]
			if (b - a).cross(c - a).length_squared() > 1e-10:
				all.append(a)
				all.append(b)
				all.append(c)
	return all


func _cargo_done(both: Array) -> void :
	if cargo == null or not is_instance_valid(cargo):
		return
	for k in 2:
		var all: PackedVector3Array = both[k]
		if all.size() < 3:
			continue
		var sh: = ConcavePolygonShape3D.new()
		sh.set_faces(all)
		sh.backface_collision = true
		var g: = CollisionShape3D.new()
		g.shape = sh
		cargo.add_child(g)
		if k == 1 and is_instance_valid(cargo_split):
			g.name = "CargoSplit"
			g.transform = global_transform.affine_inverse() * cargo_split.global_transform
			cargo_split_shape = g


func _notification(what: int) -> void :
	if what == NOTIFICATION_PREDELETE and _cargo_thread:
		_cargo_thread.wait_to_finish()
		_cargo_thread = null



func _cargo_meshes() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi: = n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.mesh.get_surface_count() == 0:
			continue
		if mi.has_meta(&"no_cargo"):
			continue
		var ok: = true
		var a: Node = mi.get_parent()
		while a != null and a != self:
			if a is VehicleMount or a is VehicleWheel or a is PhysicsBody3D or a is VehicleSeat\
			or a.is_in_group(&"player") or a == cargo:
				ok = false
				break
			a = a.get_parent()
		if ok and a == self:
			out.append(mi)
	return out


func _find_cargo() -> void :
	if not is_inside_tree() or _body_box.size == Vector3.ZERO:
		return
	var inside: = {}
	var q: = PhysicsShapeQueryParameters3D.new()
	var box: = BoxShape3D.new()
	box.size = _body_box.size
	q.shape = box
	q.transform = global_transform * Transform3D(Basis(), _body_box.get_center())
	q.collision_mask = Layers.PROPS
	var inv: = global_transform.affine_inverse()
	var inner: = _body_box.grow(-0.05)
	for r in get_world_3d().direct_space_state.intersect_shape(q, 32):
		var b: = r.collider as RigidBody3D


		if b == null or b == self or b is Vehicle or b.has_meta(&"no_cargo"):
			continue
		if Time.get_ticks_msec() < int(b.get_meta(&"through_until", 0)):
			continue
		if b.freeze and ( not b.has_meta(&"parked_in") or b.get_meta(&"parked_in") != self):
			continue
		if not inner.has_point(inv * b.global_position) and not (_in_cargo.has(b.get_instance_id())\
		and _body_box.grow(CARGO_KEEP).has_point(inv * b.global_position)):
			continue
		inside[b.get_instance_id()] = b
	for id in _in_cargo.keys():
		if not inside.has(id):
			var bv: Variant = _in_cargo[id]
			if is_instance_valid(bv):
				var b: = bv as RigidBody3D



				if not b.has_meta(&"cargo_had_exc"):
					b.remove_collision_exception_with(self)
				b.remove_meta(&"cargo_had_exc")
				if b.has_meta(&"cargo_mask") and b.collision_mask != 0:
					b.collision_mask = int(b.get_meta(&"cargo_mask"))
					b.remove_meta(&"cargo_mask")
				if b.has_meta(&"cargo_ccd"):
					b.continuous_cd = bool(b.get_meta(&"cargo_ccd"))
					b.remove_meta(&"cargo_ccd")
			_in_cargo.erase(id)
	for id in inside:
		if _in_cargo.has(id):



			var c: RigidBody3D = inside[id]
			if c.collision_mask != 0 and c.collision_mask & Layers.VEHICLE_CARGO == 0:
				c.set_meta(&"cargo_mask", c.collision_mask)
				c.collision_mask = (c.collision_mask & ~ Layers.VEHICLES) | Layers.VEHICLE_CARGO
			continue
		if not _in_cargo.has(id):
			var b: RigidBody3D = inside[id]
			if not b.has_meta(&"cargo_mask"):
				b.set_meta(&"cargo_mask", b.collision_mask)
			b.collision_mask = (b.collision_mask & ~ Layers.VEHICLES) | Layers.VEHICLE_CARGO
			if self in b.get_collision_exceptions():
				b.set_meta(&"cargo_had_exc", true)
			b.add_collision_exception_with(self)


			if not b.has_meta(&"cargo_ccd"):
				b.set_meta(&"cargo_ccd", b.continuous_cd)
			b.continuous_cd = true
			_in_cargo[id] = b




func _exit_tree() -> void :
	if not is_queued_for_deletion():
		return
	var scene: = get_tree().current_scene if get_tree() else null
	if scene == null or not scene.is_inside_tree() or scene.is_queued_for_deletion():
		return
	for i in occupants.size():
		var ch: Variant = occupants[i]
		if is_instance_valid(ch) and ch.has_method("exit_seat"):
			occupants[i] = null
			ch.exit_seat(exit_position(i))



func on_origin_shift(offset: Vector3) -> void :
	if not is_inside_tree():
		return
	if ghost:
		ghost.global_position -= offset
	if cargo:
		cargo.global_position -= offset


func _measure_body() -> void :
	var box: = AABB()
	var first: = true
	for c in get_children():
		var cs: = c as CollisionShape3D
		if cs == null or cs.shape == null:
			continue
		var owned: = false
		for m in mounts:
			for s: Array in m._shapes:
				if s[0] == cs:
					owned = true
		if owned:
			continue
		var b: = cs.transform * PhysicsUtil.shape_aabb(cs.shape)
		box = b if first else box.merge(b)
		first = false
	_body_box = box




func _process(dt: float) -> void :
	if take_off_with_use and _using.get("kind", "") == "opening" and openings[_using.index].removable and _using.get("fresh", true)\
	and Time.get_ticks_msec() - int(_using.at) > TAKE_OFF_TIME * 1000.0 and float(_using.moved) < TAKE_OFF_MOVE:
		var by: Node3D = _using.by
		var i: = mounts.find(openings[_using.index])
		_using = {}
		request_take_off(i, by)
	if _remote:
		steer = lerpf(steer, _net_steer, 1.0 - exp( - dt * 14.0))
	for w in wheels:
		var b: = Basis(Vector3.UP, (steer if w.steers else 0.0) + w.yaw) * Basis(Vector3.RIGHT, - w.spin)
		w.transform = Transform3D(b, w.mount - Vector3(0, w.distance, 0))
		if w.hub:
			w.hub.transform = w.transform
	for o in openings:
		o.tick(dt)
	if _steering_wheel:


		var turn: = steer / max_steer * wheel_lock if wheel_lock > 0.0 and max_steer > 0.0 else steer * 2.5
		_steering_wheel.rotation = Vector3(0, turn, 0)
	_update_horn()
	var lit: = 1 if lights_on and has_power() else 0
	if lit != _lamps_shown:
		_lamps_shown = lit
		for s in _spots:
			s.visible = lit == 1
		var lit_mat: = VehicleBuild.mat(Color(1.0, 0.97, 0.85), 0.2, 0.0, 3.0)
		for l in _lamps:
			if not l.has_meta(&"unlit"):
				l.set_meta(&"unlit", l.material_override)
			l.material_override = lit_mat if lit == 1 else l.get_meta(&"unlit")


func _build_horn() -> void :
	var gen: = AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.15
	_horn = AudioStreamPlayer3D.new()
	_horn.name = "Horn"
	_horn.stream = gen
	_horn.position = Vector3(0, 0.6, -1.9)
	_horn.unit_size = 12.0
	_horn.max_db = 6.0
	_horn.bus = &"Effects" if AudioServer.get_bus_index(&"Effects") >= 0 else &"Master"
	add_child(_horn)



func _update_horn() -> void :
	if not horn_on:
		if _horn.playing:
			_horn.stop()
			_horn_playback = null
		return
	if not _horn.playing:
		_horn.play()
		_horn_playback = _horn.get_stream_playback() as AudioStreamGeneratorPlayback
	if _horn_playback == null:
		return
	var rate: = 22050.0
	for i in _horn_playback.get_frames_available():
		_horn_phase.x = fmod(_horn_phase.x + 415.0 / rate, 1.0)
		_horn_phase.y = fmod(_horn_phase.y + 522.0 / rate, 1.0)
		var s: = sin(_horn_phase.x * TAU) + sin(_horn_phase.y * TAU) + 0.35 * sin(_horn_phase.x * TAU * 3.0)
		s = clampf(s * 0.9, -1.0, 1.0) * 0.45
		_horn_playback.push_frame(Vector2(s, s))








func motion_acceleration() -> Vector3:
	return _acc


func _track_acceleration(dt: float) -> void :
	var ent: = _entity()
	var v: Vector3 = ent.owner_velocity() if _remote and ent and ent.has_method("owner_velocity") else linear_velocity
	var now: = Time.get_ticks_msec()
	if _acc_init:
		_acc_init = false
		_acc_v = v
		_acc_at = now
		return
	if _remote:
		if v != _acc_v:
			var span: = clampf((now - _acc_at) / 1000.0, 0.02, 0.5)
			_acc = _acc.lerp((v - _acc_v) / span, 0.5)
			_acc_v = v
			_acc_at = now
		elif now - _acc_at > 300:
			_acc = _acc.lerp(Vector3.ZERO, 0.1)
	else:
		_acc = _acc.lerp((v - _acc_v) / maxf(dt, 0.001), 0.25)
		_acc_v = v
		_acc_at = now






func hand_targets(character: Node) -> Array:
	if seat_of(character) != 0 or _steering_wheel == null:
		return [null, null]
	return [[_steering_wheel, Vector3(-0.165, 0, 0)], [_steering_wheel, Vector3(0.165, 0, 0)]]





func hand_target(by: Node) -> Array:
	if _using.get("by") != by:
		return []
	match _using.get("kind", ""):
		"opening":
			var o: = openings[_using.index]
			return [o, _using.get("grab", o.handle)]
		"mirror":
			return [mirrors[_using.index], Vector3.ZERO]
	return []





func mount_states() -> Array:
	var out: = []
	for m in mounts:
		out.append([m.mounted, m.part_color, m.look_src, m.get_meta(&"engine_kind", ""), not m.has_meta(&"no_tyre"), 
			int(m.get_meta(&"fez_state", -1)), 
			m.get_meta(&"part_load", {})])
	return out




func request_take_off(i: int, by: Node3D) -> void :
	var net: = _net()
	if net and net.is_online() and not net.is_server():
		_req_take_off.rpc_id(1, i)
		return
	server_take_off(i, net.my_id() if net else 0, by)


@rpc("any_peer", "call_remote", "reliable")
func _req_take_off(i: int) -> void :
	var net: = _net()
	if net and net.is_server():
		var peer: = multiplayer.get_remote_sender_id()
		server_take_off(i, peer, net.player_node(peer) as Node3D)




func server_take_off(i: int, peer: int, by: Node3D) -> Node:
	if i < 0 or i >= mounts.size():
		return null
	var m: = mounts[i]
	if not m.mounted or not m.removable:
		return null
	_Glide.finish(m)
	var xf: = global_transform * m.transform
	var out: = xf.origin - global_transform * _body_box.get_center()
	out.y = 0.0



	var stays: = m.has_meta(&"engine")
	if stays:
		xf.origin += global_basis.y * 0.04 + (out.normalized() * 0.03 if out.length() > 0.01 else Vector3.ZERO)
	elif out.length() > 0.01:
		xf.origin += out.normalized() * 0.6




		var inv: = global_transform.affine_inverse()
		if not m.has_meta(&"engine") and by and not _body_box.has_point(inv * by.global_position):
			var step: = 0
			while step < 40 and _body_box.grow(0.1).has_point(inv * xf.origin):
				xf.origin += out.normalized() * 0.05
				step += 1
	var scene: = get_tree().current_scene

	var src: = m.look_src if m.look_src != "" else (str(scene.get_path_to(m)) if scene else "")

	var worn: = m.worn_type()
	var wsrc: = get_tree().current_scene.get_node_or_null(NodePath(m.look_src)) as VehicleMount\
	if worn != m.part_type and get_tree().current_scene else null
	var data: = {type = worn, title = wsrc.title if wsrc else m.title, mass = wsrc.part_mass if wsrc else m.part_mass, color = m.part_color, 
		built = m.built, boxes = wsrc.boxes() if wsrc else _part_boxes(m), source = src, picker = peer, 
		engine = m.has_meta(&"engine"), engine_kind = str(m.get_meta(&"engine_kind", "")), 
		tyre = not m.has_meta(&"no_tyre"), fez = int(m.get_meta(&"fez_state", -1)), 
		glide_vehicle = str(scene.get_path_to(self)) if scene else "", glide_from = m.transform}
	if stays:
		data.erase("glide_from")
		data.erase("glide_vehicle")
		data["off_of"] = str(scene.get_path_to(self)) if scene else ""
	if int(m.get_meta(&"fez_state", -1)) == 1:
		data["fez_out"] = m.global_basis.inverse() * (m.global_position - global_transform * _body_box.get_center())
	data.merge(_part_extra(m), true)
	if m._look and is_instance_valid(m._look) and m.look_src != "":
		xf = xf * m._look.transform
	_change_mount(i, false, m.part_color)
	var net: = _net()
	if net:
		return net.spawn(PART_SCENE, xf, peer if peer != 0 else 1, data)
	var part: = (load(PART_SCENE) as PackedScene).instantiate()
	part.name = "Part_%s_%d" % [name, Time.get_ticks_usec()]
	part.setup(data)
	(scene if scene else get_parent()).add_child(part)
	part.global_transform = xf
	part.reset_physics_interpolation()
	var it: = _interactor_of(by) if by else null
	if it:
		if stays:
			part.set_meta(&"held_in_place", true)
		it.pick_up(part)
		if stays:
			part.remove_meta(&"held_in_place")
	return part









func _fez_wheel(by: Node) -> int:
	if by == null:
		return -1
	var a: Dictionary = _aims.get(by.get_instance_id(), {})
	if str(a.get("kind", "")) != "part":
		return -1
	var i: = int(a.index)
	if i < 0 or i >= mounts.size() or not mounts[i] is VehicleWheel or not mounts[i].mounted:
		return -1
	return i



static func _fez_shown(w: Node3D) -> bool:
	for g in VehiclePart.fez_meshes(w):
		if g.is_visible_in_tree():
			return true
	return false



func _fez_text(by: Node) -> String:
	var i: = _fez_wheel(by)
	if i < 0:
		return ""
	var on: = _fez_shown(mounts[i])
	var f: = VehiclePart.held_fez_of(by)
	if not on and f:
		return "Put the fez on"
	if on and f == null:
		var it: = _interactor_of(by)
		if (it == null or it.get("held") == null) and _hub_aimed(by, mounts[i]):
			return "Take the fez off"
	return ""



func _hub_aimed(by: Node, w: VehicleMount) -> bool:
	if not by.has_method("eye_position_physics") or not is_inside_tree():
		return false
	var eye: Vector3 = by.eye_position_physics()
	var look: Basis = by.look_basis_physics() if by.has_method("look_basis_physics") else by.look_basis()
	var dir: = - look.z.normalized()
	if by.has_method("aim_ray"):
		var ray: Array = by.aim_ray()
		eye = ray[0]
		dir = (ray[1] as Vector3).normalized()
	var inv: = global_transform.affine_inverse()
	var lfrom: = inv * eye
	var ldir: = (inv.basis * dir).normalized()
	var t: = w.ray_mesh(lfrom, ldir)
	if t < 0.0:
		t = w.ray_hit(lfrom, ldir)
	if t == INF:
		return false
	var winv: = w.global_transform.affine_inverse()
	var local: = winv * (global_transform * (lfrom + ldir * t))
	var all: = AABB()
	var got: = false
	for g in VehicleMount.shown_geometry(w):
		var b: AABB = winv * g.global_transform * g.get_aabb()
		all = b if not got else all.merge(b)
		got = true
	if not got:
		return false
	var ax: = all.size.min_axis_index()
	var d: = local - all.get_center()
	d[ax] = 0.0
	var outer: = 0.5 * maxf(all.size[(ax + 1) % 3], all.size[(ax + 2) % 3])
	return d.length() < maxf(outer * 0.3, 0.07)



func _fez_press(by: Node) -> bool:
	var t: = _fez_text(by)
	if t == "":
		return false
	request_fez(_fez_wheel(by), t == "Put the fez on", VehiclePart.held_fez_of(by), by as Node3D)
	return true




func request_fez(i: int, on: bool, f: Node3D, by: Node3D) -> void :
	if on and is_instance_valid(f):
		for p in get_tree().get_nodes_in_group(&"player"):
			for c in p.get_children():
				if "held" in c and c.get("held") == f and c.has_method("drop"):
					c.drop()
	var net: = _net()
	if net and net.is_online() and not net.is_server():
		var ent: Node = net.entity_of(f) if on and is_instance_valid(f) else null
		if on and ent == null:
			return
		_req_fez.rpc_id(1, i, on, int(ent.net_id) if ent else 0)
		return
	server_fez(i, on, f, net.my_id() if net else 0, by)


@rpc("any_peer", "call_remote", "reliable")
func _req_fez(i: int, on: bool, fez_id: int) -> void :
	var net: = _net()
	if net == null or not net.is_server():
		return
	var peer: = multiplayer.get_remote_sender_id()
	var f: Node3D = null
	if on:
		var ent: Node = net.entities.get(fez_id)
		if ent == null or not is_instance_valid(ent.body):
			return
		f = ent.body as Node3D
	server_fez(i, on, f, peer, net.player_node(peer) as Node3D)




func server_fez(i: int, on: bool, f: Node3D, peer: int, by: Node3D) -> bool:
	if i < 0 or i >= mounts.size() or not mounts[i] is VehicleWheel or not mounts[i].mounted:
		return false
	var w: = mounts[i]
	if _fez_shown(w) == on or (on and not is_instance_valid(f)):
		return false
	var at: = Transform3D()
	if not on:
		for g in VehiclePart.fez_meshes(w):
			if g.is_visible_in_tree():
				at = g.global_transform
				break
	_change_mount(i, true, w.part_color, w.look_src, str(w.get_meta(&"engine_kind", "")), 
		not w.has_meta(&"no_tyre"), 1 if on else 0)
	var net: = _net()
	if on:
		var ent: Node = net.entity_of(f) if net else null
		if ent and net.is_online():
			net.despawn(ent.net_id)
		else:
			f.queue_free()
		return true
	var fd: = VehiclePart.fez_part_data()
	fd["picker"] = peer

	var xf: = Transform3D(at.basis.orthonormalized() * VehiclePart.FEZ_FLIP.inverse(), at.origin)
	if net:
		net.spawn(PART_SCENE, xf, peer if peer != 0 else 1, fd)
		return true
	var part: = (load(PART_SCENE) as PackedScene).instantiate()
	part.name = "Part_fez_%d" % Time.get_ticks_usec()
	part.setup(fd)
	var scene: = get_tree().current_scene
	(scene if scene else get_parent()).add_child(part)
	part.global_transform = xf
	part.reset_physics_interpolation()
	var it: = _interactor_of(by) if by else null
	if it:
		it.pick_up(part)
	return true




func _part_boxes(m: VehicleMount) -> Array:
	var sc: = get_tree().current_scene if is_inside_tree() else null
	if m is VehicleWheel and m.look_src != "" and sc:
		var src: = sc.get_node_or_null(NodePath(m.look_src)) as VehicleMount
		if src and not src.boxes().is_empty():
			return src.boxes()
	return m.boxes()



func request_mount(i: int, part: Node) -> void :
	_glide_from(i, part)
	var net: = _net()
	if net and net.is_online() and not net.is_server():
		var ent: Node = net.entity_of(part)
		if ent:
			_req_mount.rpc_id(1, i, ent.net_id)
		return
	server_mount(i, part)


@rpc("any_peer", "call_remote", "reliable")
func _req_mount(i: int, part_id: int) -> void :
	var net: = _net()
	if net and net.is_server():
		var ent: Node = net.entities.get(part_id)
		if ent and is_instance_valid(ent.body):
			server_mount(i, ent.body)




static func wheel_wear_of(d: Dictionary) -> Dictionary:
	var out: = {}
	for k: String in ["tyre_level", "rim_level", "tyre_rubs", "rim_rubs"]:
		if d.has(k):
			out[k] = d[k]
	return out



func server_mount(i: int, part: Node) -> bool:
	if i < 0 or i >= mounts.size() or not is_instance_valid(part):
		return false
	var m: = mounts[i]
	var pd: Dictionary = part.get("data") if part.get("data") is Dictionary else {}
	var worn: = wheel_wear_of(pd)
	var found: Dictionary = (pd.get("found", {}) as Dictionary).duplicate(true)
	if not found.is_empty():
		var how: Script = load(str(found.maker))
		if m.mounted or not bool(how.call("fits", m, found)):
			return false
		for k: String in ["tyre", "fez", "engine_load"]:
			if pd.has(k):
				found[k] = pd[k]
		pd = how.call("place_for", m, found)
	elif m.mounted or not m.fits(str(part.get("part_type")), bool(pd.get("engine", false))):
		return false
	pd = _part_coming(part, pd)

	var scene: = get_tree().current_scene
	var own: = str(scene.get_path_to(m)) if scene else ""
	var src: = str(pd.get("source", ""))
	if m.has_meta(&"visor"):
		src = ""
	if src.contains("|make_wheel:"):
		src = src.replace(":R~", ":L~") if m.position.x <= 0.0 else src.replace(":L~", ":R~")
	_glide_from(i, part)
	_change_mount(i, true, part.get("part_color") if part is VehiclePart and found.is_empty() else m.part_color, "" if src == own else src, str(pd.get("engine_kind", "")), 
		bool(pd.get("tyre", true)), int(pd.get("fez", -1)), worn if m is VehicleWheel else pd.get("engine_load", {}))
	var net: = _net()
	var ent: Node = net.entity_of(part) if net else null
	if ent and net.is_online():
		net.despawn(ent.net_id)
	else:
		for c in get_tree().get_nodes_in_group(&"player"):
			for h in c.get_children():
				if "held" in h and h.held == part and h.has_method("drop"):
					h.drop()
		part.queue_free()
	return true



func _glide_from(i: int, part: Node) -> void :
	if part is Node3D and is_instance_valid(part) and i >= 0 and i < mounts.size():
		mounts[i].set_meta(&"glide_from", global_transform.affine_inverse() * (part as Node3D).global_transform)


func _change_mount(i: int, on: bool, part_color: Color, look: = "", engine_kind: = "", tyre: = true, fez: = -1, load_: = {}) -> void :
	var states: = mount_states()
	var keep: Array = states[i]
	if on and bool(keep[0]) and load_.is_empty() and mounts[i] is VehicleWheel:
		load_ = keep[6]
	states[i] = [on, part_color, look if on else str(keep[2]), engine_kind if on else str(keep[3]), tyre if on else true, 
		fez if on else -1, load_ if on else {}]
	_mount_version += 1
	var net: = _net()
	if net and net.is_online():
		_set_mounts.rpc(states, _mount_version)
	_apply_mounts(states, true)


@rpc("authority", "call_remote", "reliable")
func _set_mounts(states: Array, version: int) -> void :
	if version < _mount_version:
		return
	_mount_version = version
	_apply_mounts(states, true)




const MOUNT_SOUNDS: = ["res://Audio/mountdismount.ogg", "res://Audio/mountdismount.wav", 
	"res://assets/shared/sounds/mountdismount.ogg"]
static var _mount_stream: AudioStream = null

func _mount_sound(at: Node3D) -> void :
	mount_sound_at(self, at.global_position)



static func mount_sound_at(from: Node, pos: Vector3) -> AudioStreamPlayer3D:
	if _mount_stream == null:
		for p: String in MOUNT_SOUNDS:
			if ResourceLoader.exists(p):
				_mount_stream = load(p)
				break
	if _mount_stream == null or not from.is_inside_tree() or from.get_tree().current_scene == null:
		return null
	var a: = AudioStreamPlayer3D.new()
	a.stream = _mount_stream
	a.volume_db = linear_to_db(1.45 * 1.5 * 1.5)


	a.max_db = 3.0 + linear_to_db(1.5)
	a.unit_size = 3.0
	a.max_distance = 30.0
	a.finished.connect(a.queue_free)
	from.get_tree().current_scene.add_child(a)
	a.global_position = pos
	a.play()
	return a



static func _middle_of(m: Node3D) -> Vector3:
	var box: = AABB()
	var any: = false
	for g in VehicleMount.shown_geometry(m):
		var b: = g.global_transform * g.get_aabb()
		box = b if not any else box.merge(b)
		any = true
	return box.get_center() if any else m.global_position




static var _spark_mat: StandardMaterial3D = null
static var _spark_mesh: QuadMesh = null



static func sparks_for(m: VehicleMount) -> bool:
	return m.has_meta(&"engine") or m.has_meta(&"sparks") or m.part_type in ["car01_engine", "car01_battery", "car01_coolant"]


static func mount_sparks(from: Node, at: Vector3) -> void :
	if not from.is_inside_tree() or not at.is_finite() or DisplayServer.get_name() == "headless":
		return
	if _spark_mat == null:
		_spark_mat = StandardMaterial3D.new()
		_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_spark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_spark_mat.vertex_color_use_as_albedo = true
		_spark_mat.no_depth_test = false
		var dot: = GradientTexture2D.new()
		dot.width = 32
		dot.height = 32
		dot.fill = GradientTexture2D.FILL_RADIAL
		dot.fill_from = Vector2(0.5, 0.5)
		dot.fill_to = Vector2(1.0, 0.5)
		var g: = Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.9))
		dot.gradient = g
		_spark_mat.albedo_texture = dot
		_spark_mesh = QuadMesh.new()
		_spark_mesh.size = Vector2(0.018, 0.018)
		_spark_mesh.material = _spark_mat
	var p: = CPUParticles3D.new()
	p.mesh = _spark_mesh
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 26
	p.lifetime = 0.35
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.04
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0, -6.0, 0)
	p.damping_min = 1.0
	p.damping_max = 3.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var ramp: = Gradient.new()
	ramp.set_color(0, Color(0.75, 0.85, 1.0, 1.0))
	ramp.set_color(1, Color(1.0, 0.25, 0.1, 0.0))
	ramp.add_point(0.35, Color(0.55, 0.6, 1.0, 1.0))
	ramp.add_point(0.7, Color(1.0, 0.45, 0.25, 0.8))
	p.color_ramp = ramp
	var scene: = from.get_tree().current_scene
	scene.add_child(p)
	p.global_position = at
	p.emitting = true

	var l: = OmniLight3D.new()
	l.light_color = Color(0.6, 0.7, 1.0)
	l.light_energy = 1.6
	l.omni_range = 1.6
	l.shadow_enabled = false
	p.add_child(l)
	var tw: = l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.12)
	p.get_tree().create_timer(0.8).timeout.connect(p.queue_free)





const SIT_SOUND: = "res://Audio/LEULES1.ogg"
var _born_ms: = -1

func _sit_sound(at: Node3D) -> void :
	if get("vclass") == "bike" or Time.get_ticks_msec() - _born_ms < 1500 or not is_instance_valid(at):
		return
	sit_sound_at(self, at.global_position)





const LIGHT_SWITCH: = "res://Audio/lightswitch1.ogg"

static func light_switch_sound(from: Node, by: Node3D) -> void :
	if not ResourceLoader.exists(LIGHT_SWITCH) or not from.is_inside_tree() or by == null:
		return
	var a: = AudioStreamPlayer3D.new()
	a.stream = load(LIGHT_SWITCH)
	a.unit_size = 2.0
	a.max_distance = 15.0
	a.bus = &"Effects" if AudioServer.get_bus_index(&"Effects") >= 0 else &"Master"
	a.finished.connect(a.queue_free)
	from.get_tree().current_scene.add_child(a)
	a.global_position = by.global_position + Vector3.UP * 0.6
	a.play()


static func sit_sound_at(from: Node, pos: Vector3) -> void :
	if not ResourceLoader.exists(SIT_SOUND) or not from.is_inside_tree():
		return
	var a: = AudioStreamPlayer3D.new()
	a.stream = load(SIT_SOUND)
	a.unit_size = 3.0
	a.max_distance = 30.0
	a.bus = &"Effects" if AudioServer.get_bus_index(&"Effects") >= 0 else &"Master"
	a.finished.connect(a.queue_free)
	from.get_tree().current_scene.add_child(a)
	a.global_position = pos
	a.play()


func _apply_mounts(states: Array, sound: = false) -> void :
	var gone: = 0.0
	var fitted: Array[VehicleMount] = []
	var was: = mounts.map( func(m: VehicleMount) -> bool: return m.mounted)
	for i in mini(states.size(), mounts.size()):
		var m: = mounts[i]
		var on: = bool(states[i][0])
		var c: Color = states[i][1]
		if on and m.built and c != m.part_color:
			VehicleBuild.dress(m, m.part_type, c)
		m.part_color = c
		if on != m.mounted:
			if not on:
				_Glide.finish(m)
			var mid: = _middle_of(m) if sound and not on else Vector3.INF
			m.set_mounted(on)
			if sound:
				_mount_sound(m)
				if sparks_for(m):
					mount_sparks(m, _middle_of(m) if on else mid)
				if on:
					fitted.append(m)
		if (states[i] as Array).size() > 2:
			var was_look: Node3D = m._look if m.look_src != "" else null
			var ek: = _engine_kind_for(m, str(states[i][2]), str(states[i][3]) if (states[i] as Array).size() > 3 else "")
			if (states[i] as Array).size() > 6 and states[i][6] is Dictionary and (states[i][6] as Dictionary).has("kind"):
				m.set_meta(&"part_kind", str(states[i][6].kind))
			elif on:
				m.remove_meta(&"part_kind")
			var want: = _look_for(m, str(states[i][2]), ek)
			m.set_look(want)
			if on and want != "" and m.look_src != want:
				_looks_wait[i] = [want, 60]
				_wait_looks()
			else:
				_looks_wait.erase(i)
			_look_done(m)
			if ek != str(m.get_meta(&"engine_kind", "")) or (m.has_meta(&"engine") and was_look != (m._look if m.look_src != "" else null)):
				if ek == "":
					m.remove_meta(&"engine_kind")
				else:
					m.set_meta(&"engine_kind", ek)
				_engine_changed(m)
		if (states[i] as Array).size() > 6 and states[i][6] is Dictionary:
			var had: = bool(was[i])
			if on and not (states[i][6] as Dictionary).is_empty():
				m.set_meta(&"part_load", states[i][6])
				if not had:
					_part_loaded(m, states[i][6])
			else:
				m.remove_meta(&"part_load")
		var fresh: = on and not bool(was[i])
		if m is VehicleWheel and (states[i] as Array).size() > 4:
			var tyre: = bool(states[i][4]) or not on
			if tyre == m.has_meta(&"no_tyre"):
				_set_tyre(m as VehicleWheel, tyre)
				fresh = tyre
		if m is VehicleWheel and (states[i] as Array).size() > 5:
			_set_fez(m, int(states[i][5]) if on else -1)
		if m is VehicleWheel and on:
			_wheel_changed(m as VehicleWheel, fresh)
		if not on:
			gone += m.part_mass

	for m in fitted:
		var from: Transform3D = m.get_meta(&"glide_from", Transform3D())
		if not m.has_meta(&"glide_from"):
			from = m.transform
			var out: = from.origin - _body_box.get_center()
			out.y = 0.0
			if out.length() > 0.01:
				from.origin += out.normalized() * 0.6
		m.remove_meta(&"glide_from")
		_Glide.fly(m, VehicleMount.shown_geometry(m), global_transform * from)
	mass = maxf(base_mass - gone, base_mass * 0.3)
	sleeping = false
	_rest_t = 0.0



static func tyre_grip(w: VehicleWheel) -> float:
	if w.has_meta(&"no_tyre"):
		return 1.0 - bare_loss
	return 1.0 - worn_loss * clampf(w.tyre_wear, 0.0, 1.0)



func _look_done(_m: VehicleMount) -> void :
	pass



var _looks_wait: = {}
var _looks_waiting: = false

func _wait_looks() -> void :
	if _looks_waiting or not is_inside_tree():
		return
	_looks_waiting = true
	while not _looks_wait.is_empty():
		await get_tree().create_timer(0.5).timeout
		if not is_inside_tree():
			break
		for i: int in _looks_wait.keys():
			var m: = mounts[i]
			_looks_wait[i][1] -= 1
			m.set_look(_looks_wait[i][0])
			if m.look_src == str(_looks_wait[i][0]):
				if m.has_meta(&"engine"):
					_engine_changed(m)
				if m is VehicleWheel:
					if m.has_meta(&"no_tyre"):
						_set_tyre(m as VehicleWheel, false)
					_wheel_changed(m as VehicleWheel, false)
			elif int(_looks_wait[i][1]) > 0:
				continue
			_looks_wait.erase(i)
	_looks_waiting = false




func _set_tyre(w: VehicleWheel, on: bool) -> void :
	if on:
		w.remove_meta(&"no_tyre")
	else:
		w.set_meta(&"no_tyre", true)
	for g in w.find_children("*", "GeometryInstance3D", true, false):
		if VehiclePart.is_tyre(g):
			(g as Node3D).visible = on
	if not on:
		w.tyre_wear = 1.0
	else:
		w.tyre_wear = 0.0




func _wheel_changed(_w: VehicleWheel, _fresh: bool) -> void :
	pass




func _set_fez(w: Node3D, state: int) -> void :
	if state == int(w.get_meta(&"fez_state", -1)):
		return
	if state == -1:
		w.remove_meta(&"fez_state")
	else:
		w.set_meta(&"fez_state", state)
	var own: = false
	for g in VehiclePart.fez_meshes(w):
		if g.has_meta(&"fez_made"):
			if state != 1:
				g.get_parent().remove_child(g)
				g.queue_free()
			else:
				own = true
			continue
		g.visible = state != 0
		own = own or state != 0
	if state == 1 and not own:
		var out: = w.global_position - global_transform * _body_box.get_center()
		VehiclePart.add_fez(w, w.global_basis.inverse() * out)



func _engine_changed(_m: VehicleMount) -> void :
	pass



func _part_extra(_m: VehicleMount) -> Dictionary:
	return {}



func _part_coming(_part: Node, d: Dictionary) -> Dictionary:
	return d



func _part_loaded(_m: VehicleMount, _load: Dictionary) -> void :
	pass



func _look_for(_m: VehicleMount, src: String, _engine_kind: String) -> String:
	return src


func _engine_kind_for(_m: VehicleMount, _src: String, engine_kind: String) -> String:
	return engine_kind




func _net() -> Node:
	return get_node_or_null(^"/root/Net")



func _entity() -> Node:
	for c in get_children():
		if c.has_method("take_control") and "net_id" in c:
			return c
	return null




var _rv_at: = Vector3.INF
var _rv_frame: = -1
var _rv: = Vector3.ZERO

func _remote_velocity(dt: float) -> Vector3:
	var f: = Engine.get_physics_frames()
	if f != _rv_frame:
		var p: = global_position
		if _rv_at != Vector3.INF and dt > 0.0 and p.distance_to(_rv_at) < 5.0:
			_rv = _rv.lerp((p - _rv_at) / dt, 0.5)
		_rv_at = p
		_rv_frame = f
	return _rv



func set_remote(remote: bool) -> void :
	_remote = remote

	var net: = _net()
	if remote and net and net.is_online() and not net.is_server() and net.get("_welcomed") == false:
		_seat_version = -1



	var ent: = get_node_or_null(^"NetEntity")
	if ent and "max_correction" in ent:
		ent.set("snap_distance", REMOTE_SNAP)
		ent.set("max_correction", REMOTE_CORRECTION)
		if remote_firm and "soft_pull" in ent:
			ent.set("soft_pull", ent.get("pull"))
	if remote and _terrain_wait:
		_terrain_wait = false
		freeze = false
	if remote:
		_net_steer = steer



func get_net_extra() -> Array:
	var open: = PackedFloat32Array()
	var follow: = 0
	for i in openings.size():
		open.append(openings[i].target)
		if openings[i].follow:
			follow |= 1 << i
	var mir: = []
	for m in mirrors:
		mir.append(m.get_net_state())
	var wl: = PackedFloat32Array()
	for w in wheels:
		var sg: = -1.0 if throttle_input < -0.05 else 1.0
		wl.append(snappedf(w.slip, 0.05))
		wl.append(snappedf(maxf(w.slip, w.wheelspin) * sg, 0.05))
	return [snappedf(steer, 0.001), lights_on, horn_on, open, follow, mir, _seat_version, _ids_of(occupants), 
		_mount_version, mount_states(), [wl, burnout, handbrake_input]]



func net_extra_mark() -> Variant:
	return [_mount_version, _seat_version]




func trim_net_extra(x: Array) -> Array:
	var out: = x.duplicate()
	if out.size() >= 10:
		out[8] = -1
		out[9] = []
	return out


func apply_net_extra(x: Array) -> void :
	if x.size() < 8:
		return
	_net_steer = x[0]
	lights_on = x[1]
	net_lights = x[1]
	horn_on = x[2]
	var now: = Time.get_ticks_msec()
	var open: PackedFloat32Array = x[3]
	for i in mini(open.size(), openings.size()):
		if now > int(_held_until.get("o%d" % i, 0)):
			openings[i].target = open[i]
			openings[i].follow = int(x[4]) & (1 << i) != 0
	var mir: Array = x[5]
	for i in mini(mir.size(), mirrors.size()):
		mirrors[i].apply_net_state(mir[i])
	if x.size() >= 11 and x[10] is Array and (x[10] as Array).size() >= 3:
		_net_wheels = x[10][0]
		_net_burnout = bool(x[10][1])
		if _remote:
			burnout = _net_burnout
	if x.size() >= 10 and int(x[8]) > _mount_version:
		_mount_version = x[8]
		_apply_mounts(x[9])
	var net: = _net()
	if net and net.is_server():
		return
	if int(x[6]) > _seat_version:
		var nodes: = _nodes_of(x[7])
		for i in nodes.size():
			if nodes[i] == null and i < x[7].size() and int(x[7][i]) != 0:
				return
		_seat_version = x[6]
		_apply_seats(nodes)




func save_data() -> Dictionary:
	var open: = []
	for o in openings:
		open.append(o.target)
	var who: = []
	var scene: = get_tree().current_scene
	for ch in occupants:



		var mine: = is_instance_valid(ch) and scene and not bool(ch.get("remote"))
		var sid: = str(ch.get("save_id")) if mine and "save_id" in ch else ""
		who.append((sid if sid != "" else str(scene.get_path_to(ch))) if mine else "")
	return {steer = steer if steer_stays else 0.0, position = FloatingOrigin.to_world_of(self, global_position), 
		rotation = global_basis.get_rotation_quaternion(), velocity = Vector3.ZERO if sleeping else linear_velocity, 
		spin = Vector3.ZERO if sleeping else angular_velocity, asleep = sleeping, lights = lights_on, openings = open, seats = who, parts = mount_states(), 
		part_names = mounts.map( func(m: VehicleMount) -> String: return str(m.name))}


func load_data(data: Dictionary) -> void :
	var pos: Vector3 = data.get("position", FloatingOrigin.to_world_of(self, global_position))
	global_transform = Transform3D(Basis(data.get("rotation", global_basis.get_rotation_quaternion())), 
		FloatingOrigin.to_local_of(self, pos))
	set_meta(&"save_placed", true)
	linear_velocity = data.get("velocity", Vector3.ZERO)
	angular_velocity = data.get("spin", Vector3.ZERO)
	_load_vel = [linear_velocity, angular_velocity]
	_load_asleep = bool(data.get("asleep", false))
	reset_physics_interpolation()
	_load_hold = 15.0
	_load_min = 1.0
	lights_on = data.get("lights", false)
	if steer_stays:
		steer = clampf(float(data.get("steer", 0.0)), - max_steer, max_steer)
		_net_steer = steer
	var open: Array = data.get("openings", [])
	for i in mini(open.size(), openings.size()):
		openings[i].target = open[i]
		openings[i].amount = open[i]
		openings[i].follow = false
		openings[i].pose()
	if data.has("parts"):
		data["parts"] = _by_name(data.parts, data.get("part_names", []))
		data.erase("part_names")
		_apply_mounts(data.parts)
		_mount_version += 1
	_reseat.call_deferred(data.get("seats", []))





func _by_name(states: Array, names: Array) -> Array:
	if names.size() != states.size():
		return states
	var at: = {}
	for i in names.size():
		at[str(names[i])] = i
	var out: = mount_states()
	for i in mounts.size():
		var nm: = str(mounts[i].name)
		if at.has(nm):
			out[i] = states[at[nm]]
		elif nm.begins_with("@") and i < states.size():
			out[i] = states[i]
	return out



func _reseat(paths: Array) -> void :
	var scene: = get_tree().current_scene
	if scene == null:
		return
	var now: = []
	now.resize(seats.size())
	for i in mini(paths.size(), seats.size()):
		now[i] = scene.get_node_or_null(NodePath(paths[i])) if str(paths[i]) != "" else null
	for i in occupants.size():
		if is_instance_valid(occupants[i]) and now.find(occupants[i]) < 0:
			server_set_seat(occupants[i], -1)
	for i in now.size():
		if is_instance_valid(now[i]):
			server_set_seat(now[i], i)
