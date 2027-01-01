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
const DAMP_MOST: = 1.2
const SIDE_MOST: = 1.4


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


var bed: = AABB()

@export_group("Camera")
@export var third_person_distance: = 6.0


@export var third_person_round_sitter: = false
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



var gear_drag: = 0.0:
	set(n):
		if n <= 0.0 and gear_drag > 0.0 and sleeping:
			sleeping = false
		gear_drag = n
var _geared_off: = 0.0
const GEAR_GIVE: = 40.0


var gear_turn: = 0.0
var gear_push: = 0.0:
	set(n):
		if n > 0.0 and sleeping:
			sleeping = false
		gear_push = n




var driveline: Variant = null
const SLIDES_AT: = 3.0
var drive_grip: = 0.0
var steer_input: = 0.0

var steer_stays: = false


var handbrake_force: = 0.0

var handbrake_key: = 0.0

var handbrake_input: bool:
	get: return handbrake_force > HB_FELT
	set(on): handbrake_force = 1.0 if on else 0.0
const HB_PULL: = 0.08
const HB_LET: = 0.2
const HB_FELT: = 0.05
const HB_LOCK: = 0.75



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
var _load_waited: = 0.0
const LOAD_SOON: = 20.0
const LOAD_NEVER: = 120.0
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
	_note_straddled.call_deferred()
	if build_default_car and NodeUtil.find_child_of(self, VehicleWheel, false) == null:
		VehicleBuild.build_car(self, color)
	mass = base_mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = center_of_mass_offset
	continuous_cd = true
	can_sleep = true
	collision_layer = Layers.VEHICLES
	collision_mask = Layers.WORLD | Layers.PROPS | Layers.VEHICLES
	_unmoved_by_things()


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

			c.layers = Layers.R_NO_PROBE
	_built_without = _missing_kg()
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






var _steer_was: = 0.0
var _speed_was: = 0.0
var _speed_now: = 0.0
var _noted_at: = -10


func _note_before() -> void :
	_steer_was = steer
	_speed_was = _speed_now
	_speed_now = forward_speed()
	_noted_at = Engine.get_physics_frames()
	for w in wheels:
		w.distance_was = w.distance
		w.spin_step = 0.0




func between_steps() -> float:
	return clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0) if Engine.get_physics_frames() - _noted_at <= 1 else 1.0




func count_drawn(was: float, now: float) -> float:
	return lerpf(was, now, between_steps()) if now >= was and now - was < 0.1 else now




func _wheel_drawn(st: float, dt: float) -> float:
	_switched = maxf(_switched - dt, 0.0)
	if not wheel_wants.is_empty() or _steer_direct:
		_switched = 0.0
		_wheel_behind = 0.0
		_wheel_after = 0.0
	if _switched > 0.0:
		_wheel_behind -= (st - _wheel_was) * _switch_soft
	_wheel_was = st
	if _wheel_behind != 0.0:
		var k: = _wheel_after + WHEEL_AFTER * _wheel_behind
		var e: = exp( - WHEEL_AFTER * dt)
		_wheel_behind = (_wheel_behind + k * dt) * e
		_wheel_after = (_wheel_after - WHEEL_AFTER * k * dt) * e
		if absf(_wheel_behind) < 0.0001 and absf(_wheel_after) < 0.001:
			_wheel_behind = 0.0
			_wheel_after = 0.0
	return st + _wheel_behind


func steer_drawn() -> float:
	return steer if _remote else lerpf(_steer_was, steer, between_steps())


func speed_drawn() -> float:
	var f: = between_steps()
	return lerpf(_speed_was, _speed_now, f) if f < 1.0 else forward_speed()


func _show_between() -> void :
	var f: = between_steps()
	for w in wheels:
		w.distance_drawn = lerpf(w.distance_was, w.distance, f)
		w.spin_drawn = w.spin - w.spin_step * (1.0 - f)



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
	return seat >= 0 and seat < occupants.size() and not is_instance_valid(occupants[seat]) and seats[seat].there()



func is_simulated_here() -> bool:
	return not _remote




func third_person_pivot() -> Vector3:
	var xf: = get_global_transform_interpolated()
	var up: = xf.basis.y.normalized().y
	var at: = xf.origin + Vector3(xf.basis.z.x, 0.0, xf.basis.z.z) * 0.3 + Vector3.UP * third_person_height
	if up >= 0.7:
		return at
	var lying: = xf * Vector3(0, third_person_height * 0.5, 0.3) + Vector3.UP * third_person_height * 0.5
	return at.lerp(lying, 1.0 - smoothstep(0.0, 0.7, up))



func point_velocity(p: Vector3) -> Vector3:
	return linear_velocity + angular_velocity.cross(p - global_transform * center_of_mass)




func part_of(_l: Vector3) -> int:
	return 0



func part_xf(_part: int, _drawn: = false) -> Transform3D:
	return Transform3D.IDENTITY



func part_spin(_part: int) -> Vector3:
	return Vector3.ZERO



func ride_velocity(p: Vector3) -> Vector3:
	return point_velocity(p)



func body_boxes() -> Array:
	return [[_body_box, Transform3D.IDENTITY]]



func holds(p: Vector3, grow: = 0.0) -> bool:
	if _body_box.size == Vector3.ZERO:
		return false
	var l: = global_transform.affine_inverse() * p
	var part: = part_of(l)
	return _body_box.grow(grow).has_point(l if part == 0 else part_xf(part).affine_inverse() * l)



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




func _on_wheel(feet: Vector3, r: float) -> bool:
	for wh in wheels:
		if not is_instance_valid(wh) or not wh.is_visible_in_tree():
			continue
		var l: = global_transform.affine_inverse() * feet - wh.position
		if absf(l.x) < r + 0.05 and absf(l.z) < r + wh.radius and absf(l.y) < 2.0:
			return true
	return false


const ExitSpot: = preload("res://addons/alapok_core/exit_spot.gd")
var _leaving: = {}




func exit_position(seat: int) -> Vector3:
	var ch: Variant = _leaving.get(seat)
	if is_instance_valid(ch) and ch is Node3D:
		var ways: = _ways_up(ch)
		var at: = ExitSpot.of(self, ch, _ray_exclude, _on_wheel, global_transform * center_of_mass, 
			null if ways.is_empty() else self, _open_to.bind(ways))
		if at != Vector3.INF:
			return at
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
		if space.intersect_shape(q, 1).is_empty() and ExitSpot.clear_way(self, global_transform * center_of_mass, p, 1.7, _ray_exclude):
			return p
	return global_transform * Vector3(0, _body_box.end.y + 0.1, 0)


const OUT_ROOM: = 3.0
const OUT_WIDE: = 0.1
const OUT_UP: = 1.4
const OUT_LEAN: = 0.15



func _ways_up(ch: Node3D) -> PackedVector3Array:
	var out: = PackedVector3Array()
	if not ch.has_method("eye_position_physics"):
		return out
	var eyes: Vector3 = ch.call("eye_position_physics")
	for i in 9:
		var lean: = Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0)
		var far: = 0.0 if i == 0 else OUT_LEAN
		if i > 0 and room_over(eyes, lean, far) < far:
			continue
		var from: = eyes + lean * far
		var free: = true
		for o: Vector3 in [Vector3.ZERO, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			free = free and room_over(from + o * OUT_WIDE, Vector3.UP, OUT_UP) >= OUT_UP
		if free:
			out.append(from)
	return out



func _open_to(feet: Vector3, tall: float, ways: PackedVector3Array) -> bool:
	var middle: = feet + Vector3.UP * tall * 0.5
	for from in ways:
		var over: = Vector3(from.x, maxf(middle.y, from.y + 0.5), from.z)
		var across: = middle - over
		if across.length() < 0.05 or room_over(over, across.normalized(), across.length()) >= across.length() - 0.01:
			return true
	return false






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
	if seat >= 0 and not seats[seat].there():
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
				_leaving[i] = ch
				ch.exit_seat(exit_position(i))
				_leaving.erase(i)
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
		_leaving[i] = ch
		ch.call("exit_seat", exit_position(i))
		_leaving.erase(i)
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
		var tm: float = mirrors[i].ray_hit(eye, dir, reach)
		if tm < INF and mine >= 0 and _visor_seen(eye, dir, reach):
			continue
		if tm < INF and (mine >= 0 or tm < THROUGH + 0.05 or look_t(eye, dir, tm - THROUGH) == INF):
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
		if t == INF and openings[i].aim_where_shut:
			t = openings[i].ray_shut(lfrom, ldir)

		if t < bt and mine >= 0 and not openings[i].use_from_inside and in_the_way(eye, eye + dir * t, openings[i]):
			continue


		if t < bt and mine < 0 and seen_before(openings[i], eye, dir, t):
			continue
		if t < bt:
			bt = t
			best = {kind = "opening", index = i}

	if true:
		for i in mounts.size():
			if mounts[i] is VehicleOpening or not mounts[i].removable:
				continue
			var t: = mounts[i].ray_hit(lfrom, ldir)

			if t >= bt and not (t == INF and mounts[i] is VehicleWheel and mounts[i].look_src != ""):
				continue
			if sat_on(mounts[i]) or not _comes_off_from(mounts[i], by):
				continue
			if t == INF and mounts[i] is VehicleWheel and mounts[i].look_src != "":


				var tw: = mounts[i].ray_mesh(lfrom, ldir.normalized())
				if tw >= 0.0:
					t = tw
			if t < bt:
				var tm: = -1.0 if mounts[i].has_meta(&"aim_by_box") else mounts[i].ray_mesh(lfrom, ldir.normalized())
				if tm == INF and not _in_its_hole(mounts[i], by, lfrom + ldir * t):
					continue
				if tm >= 0.0 and tm < INF:
					t = maxf(t, tm)


			var capping: = mine < 0 and mounts[i] is VehicleWheel and VehiclePart.held_cap_of(by) != null
			if t < bt and (capping or not _part_hidden(mounts[i], eye, dir, t, by)) and (mine >= 0 or not seen_before(mounts[i], eye, dir, t)):
				bt = t
				best = {kind = "part", index = i}
	for i in seats.size():
		if i == mine or not seats[i].there():
			continue
		var t: = seat_seen_t(i, lfrom, ldir, reach, mine >= 0)
		if t >= reach:
			continue


		var over_part: bool = best.get("kind", "") == "part" and t < reach and t - bt < 0.35
		if t < bt and not over_part and t > 0.1 and is_inside_tree() and not _has_look(i):

			var q: = PhysicsRayQueryParameters3D.create(eye, eye + dir * (t - 0.08), Layers.VEHICLES | Layers.VEHICLE_GHOST)
			if by is CollisionObject3D:
				q.exclude = [(by as CollisionObject3D).get_rid()]
			if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				continue
		if t < bt or over_part:
			bt = t
			best = {kind = "seat", index = i}

			if mine < 0 and seats[i].mount and seats[i].mount.removable and not sat_on(seats[i].mount):
				best["part"] = mounts.find(seats[i].mount)

	if best.is_empty() and mine < 0 and is_straddled() and look_t(eye, dir, reach) < reach:
		var i: = _saddle_by(lfrom + ldir.normalized() * look_t(eye, dir, reach))
		if i >= 0:
			best = {kind = "seat", index = i}
	return best





func _in_its_hole(m: VehicleMount, by: Node, at: Vector3) -> bool:
	if not m is VehicleWheel or not (VehiclePart.held_cap_of(by) and cap_of(m) == null or VehiclePart.held_tyre_of(by) and m.has_meta(&"no_tyre")):
		return false
	var p: = m.transform.affine_inverse() * at
	return Vector2(p.y, p.z).length() < (m as VehicleWheel).radius




func _visor_seen(eye: Vector3, dir: Vector3, most: float) -> bool:
	var inv: = global_transform.affine_inverse()
	for o in openings:
		if o.has_meta(&"visor"):
			var t: = o.ray_hit(inv * eye, inv.basis * dir)
			if t < most and look_t(eye, dir, t - 0.005) == INF:
				return true
	return false



func _note_straddled() -> void :
	if is_straddled():
		add_to_group(&"straddled")



func is_straddled() -> bool:
	for s in seats:
		if s.has_backrest:
			return false
	return not seats.is_empty() and openings.is_empty()




func look_t(from: Vector3, dir: Vector3, most: float, half: = 3.0) -> float:
	if from.distance_to(global_position) > most + half:
		return INF
	_fresh_look()
	var inv: = global_transform.affine_inverse()
	var lfrom: = inv * from
	var ldir: = (inv.basis * dir).normalized()
	var best: = most
	for m: Variant in _look_meshes:
		if is_instance_valid(m) and (m as Node).is_inside_tree():
			best = minf(best, _mesh_t(m, lfrom, ldir))
	return best if best < most else INF



func look_hit(from: Vector3, dir: Vector3, most: float, half: = 3.0) -> Dictionary:
	if from.distance_to(global_position) > most + half:
		return {}
	_fresh_look()
	var inv: = global_transform.affine_inverse()
	var lfrom: = inv * from
	var ldir: = (inv.basis * dir).normalized()
	var best: = most
	var on: MeshInstance3D = null
	for m: Variant in _look_meshes:
		if is_instance_valid(m) and (m as Node).is_inside_tree():
			var t: = _mesh_t(m, lfrom, ldir)
			if t < best:
				best = t
				on = m
	if on == null:
		return {}
	var n: = VehicleMount.face_met(on, _baked_seats.get(on, on.mesh), from, dir)
	return {position = global_transform * (lfrom + ldir * best), normal = n if n != Vector3.ZERO else - dir.normalized()}



func room_over(from: Vector3, up: Vector3, most: float) -> float:
	return minf(look_t(from, up, most, 12.0), most)




func seen_before(m: VehicleMount, from: Vector3, dir: Vector3, t: float) -> bool:
	if t <= THROUGH or not is_inside_tree():
		return false
	_fresh_look()
	var inv: = global_transform.affine_inverse()
	var lfrom: = inv * from
	var ldir: = (inv.basis * dir).normalized()
	var hub: Variant = (m as VehicleWheel).hub if m is VehicleWheel else null
	for n: Variant in _look_meshes:
		if is_instance_valid(n) and (n as Node).is_inside_tree() and _mesh_t(n, lfrom, ldir) < t - THROUGH\
		and not m.is_ancestor_of(n) and not (is_instance_valid(hub) and (hub as Node).is_ancestor_of(n)) and not m.seen_past(n):
			return true
	return false


func _fresh_look() -> void :
	var now: = Time.get_ticks_msec()
	if _look_meshes.is_empty() or now > _look_until:
		_look_until = now + 2000
		_look_meshes = _meshes_round(AABB(Vector3.ONE * -50.0, Vector3.ONE * 100.0))


var _look_meshes: = []
var _look_until: = 0


func _saddle_by(at: Vector3) -> int:
	var out: = -1
	var least: = INF
	for s in seats:
		var d: = absf(s.position.z - at.z) + (0.0 if is_free(s.index) else 100.0)
		if d < least:
			least = d
			out = s.index
	return out




func seat_seen_t(i: int, lfrom: Vector3, ldir: Vector3, most: float, inside: bool) -> float:
	var t: = seat_surface_t(i, lfrom, ldir)
	if t >= most:
		return INF
	if not _has_look(i):
		return t if inside or through_doorway(lfrom, ldir, t) else INF
	if not inside and not through_doorway(lfrom, ldir, t):
		for o in openings:

			if not o.blocks_when_closed and not o.has_meta(&"way_in") and _through_place(o, lfrom, ldir, t):
				return INF
	var from: = global_transform * lfrom
	if in_the_way(from, from + (global_basis * ldir).normalized() * maxf(t - 0.03, 0.03)):
		return INF
	return t



static func _through_place(o: VehicleOpening, lfrom: Vector3, ldir: Vector3, t: float) -> bool:
	for b: Array in o.boxes():
		if VehicleMount.ray_box(lfrom, ldir, o.base * (b[1] as Transform3D), b[0]) < t:
			return true
	return false


func _has_look(i: int) -> bool:
	return is_inside_tree() and _seat_meshes.has(i) and _seat_look(i, _seat_meshes[i]) != null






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
	var list: Array = _seat_meshes[i]


	var own: = _seat_look(i, list)
	if own:
		return _own_look_t(i, own, list, lfrom, ldir)



	if lfrom.y < s.position.y + s.cushion_offset.y + s.cushion_size.y * 0.5 - 0.05:
		var tb: = VehicleMount.ray_box(lfrom, ldir, box_xf, s.cushion_size + Vector3(0.06, 0.06, 0.06))
		if tb < INF:
			return tb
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
		if VehicleMount.passes_by(mesh, xf, lfrom, dn):
			continue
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
			if k == i or not o.has_backrest or not o.there():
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
		if k != i and seats[k].there():
			var o: = seats[k]
			var oc: = cushion_center(o)
			if Vector2(oc.x, oc.z).distance_to(at) < mine.distance_to(at) - 0.001:
				return INF
	return best if best_n.y >= SEAT_UP else INF




func _seat_look(i: int, list: Array) -> MeshInstance3D:
	if _seat_looks.has(i):
		var had: Variant = _seat_looks[i]
		if had == null:
			return null
		if is_instance_valid(had) and (had as MeshInstance3D).is_inside_tree():
			return had if (had as MeshInstance3D).is_visible_in_tree() else null
	if not is_inside_tree():
		return null
	var out: MeshInstance3D = null
	var least: = INF
	for m: Variant in list:
		if is_instance_valid(m) and str((m as Node).name).to_lower().contains("seat"):
			var t: = _mesh_t(m, seats[i].position, Vector3.DOWN)
			if t < least:
				least = t
				out = m
	if out == null:
		least = SEAT_UNDER
		for m: Variant in list:
			if is_instance_valid(m):
				var t: = _mesh_t(m, seats[i].position, Vector3.DOWN)
				if t < least and t > 0.3:
					least = t
					out = m
		if out:
			_seat_unnamed[i] = true
	_seat_looks[i] = out
	return out



func forget_seat_look(i: int) -> void :
	_seat_meshes.erase(i)
	_seat_looks.erase(i)
	_seat_unnamed.erase(i)
	_look_until = 0



func sat_on(m: VehicleMount) -> bool:
	for s in seats:
		if s.mount == m and s.index < occupants.size() and is_instance_valid(occupants[s.index]):
			return true
	return false


var _seat_unnamed: = {}
var _seat_looks: = {}



func _own_look_t(i: int, own: MeshInstance3D, list: Array, lfrom: Vector3, ldir: Vector3) -> float:
	var dn: = ldir.normalized()
	var t: = _mesh_t(own, lfrom, dn)
	if t == INF:
		return INF
	var at: = lfrom + dn * t
	var mine: = _seat_off(seats[i], at, dn)
	if mine > (SEAT_NEAR if _seat_unnamed.has(i) else SEAT_FAR):
		return INF
	for k in seats.size():
		if k != i and seats[k].there() and _seat_off(seats[k], at, dn) < mine - 0.0001:
			return INF
	for m: Variant in list:
		if m != own and is_instance_valid(m) and (m as MeshInstance3D).is_visible_in_tree() and _mesh_t(m, lfrom, dn) < t - 0.01:
			return INF
	return t


const SEAT_UNDER: = 1.0
const SEAT_NEAR: = 0.12
const SEAT_FAR: = 0.35



func _seat_off(s: VehicleSeat, at: Vector3, dn: Vector3) -> float:
	var b: = s.basis.orthonormalized()
	var c: = cushion_center(s)
	var off: = _box_off(Transform3D(b, c), s.cushion_size, at)
	if s.has_backrest:
		var back: = _backrest_box(s)
		off = minf(off, _box_off(back[0], back[1], at) + (0.02 if dn.dot( - b.z) > 0.0 else 0.0))
	return off + Vector2(at.x - c.x, at.z - c.z).length() * 0.05


static func _box_off(xf: Transform3D, size: Vector3, at: Vector3) -> float:
	var l: = (xf.affine_inverse() * at).abs() - size * 0.5
	return l.max(Vector3.ZERO).length()



func _mesh_t(mi: MeshInstance3D, lfrom: Vector3, dn: Vector3) -> float:
	if mi.mesh == null or not mi.is_visible_in_tree():
		return INF
	var mesh: Mesh = _baked_seats.get(mi, mi.mesh)
	if mesh == null:
		return INF
	var xf: = global_transform.affine_inverse() * mi.global_transform
	if VehicleMount.passes_by(mesh, xf, lfrom, dn):
		return INF
	var sc: = xf.basis.get_scale()
	if absf(sc.x) < 1e-06 or absf(sc.y) < 1e-06 or absf(sc.z) < 1e-06:
		return INF
	var tm: = VehicleMount._tri_mesh(mesh, sc)
	if tm == null:
		return INF
	var xm: = Transform3D(xf.basis * Basis.from_scale(Vector3.ONE / sc), xf.origin)
	var xi: = xm.affine_inverse()
	var hit: Dictionary = tm.intersect_ray(xi * lfrom, (xi.basis * dn).normalized())
	return INF if hit.is_empty() else lfrom.distance_to(xm * (hit.position as Vector3))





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


	var outside: bool = m.has_meta(&"open_side") and (inv0.basis * dir).normalized().dot(m.transform.basis * (m.get_meta(&"open_side") as Vector3)) < -0.3


	if not outside:
		for lid in openings:
			if lid == m or not lid.mounted or lid.amount > 0.5:
				continue
			for s: Array in lid._shapes:
				var cs: = s[0] as CollisionShape3D
				var box: = cs.shape as BoxShape3D
				if box and not cs.disabled and not cs.has_meta(&"see_through")\
				and VehicleMount.ray_box(inv0 * eye, inv0.basis * dir, cs.transform, box.size) < t - 0.005:
					return true
	for k in (16 if outside else 6):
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
			if outside and (other == null or str(other.name) == str(m.get_meta(&"sits_on", ""))):
				q.from = (hit.position as Vector3) + dir * 0.01
				continue
			if not outside and not (other is VehicleOpening and (other as VehicleOpening).amount > 0.5):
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


	var there: = PhysicsServer3D.body_get_direct_state(cargo.get_rid()) if is_instance_valid(cargo) else null
	if there:
		var ahead: = there.transform * global_transform.affine_inverse()
		from = ahead * from
		d = (ahead.basis * d).normalized()
	var q: = PhysicsRayQueryParameters3D.create(from, from + d * maxf(t - 0.02, 0.01), Layers.VEHICLE_CARGO)
	q.hit_back_faces = true
	var others: Array[RID] = []
	var k: = 0
	while k < 8:
		var wall: = get_world_3d().direct_space_state.intersect_ray(q)
		if wall.is_empty():
			return false


		if wall.collider != cargo:
			others.append(wall.rid)
			q.exclude = others
			continue
		k += 1


		if _cargo_opening(int(wall.shape)):
			if from.distance_to(wall.position as Vector3) + 0.02 >= t - 0.02:
				return false
			q.from = (wall.position as Vector3) + d * 0.02
			continue

		var at: = (there.transform if there else global_transform).affine_inverse() * (wall.position as Vector3)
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


const THROUGH: = 0.15


func door_before(from: Vector3, dir: Vector3, t: float) -> bool:
	var inv: = global_transform.affine_inverse()
	for o in openings:
		if o.mounted:
			var tm: = o.ray_mesh(inv * from, (inv.basis * dir).normalized())
			if tm >= 0.0 and tm < t:
				return true
	return false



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
	if a.get("kind", "") == "seat" and not is_free(int(a.index)):
		a = {}
	_aims[by.get_instance_id()] = a
	_last_aim = a
	return not a.is_empty()



func aimed(by: Node) -> Dictionary:
	return _aims.get(by.get_instance_id(), {})


func get_interact_text() -> String:
	match _last_aim.get("kind", ""):
		"seat":
			var s: = seats[_last_aim.index]
			var name_: = s.title if s.title.to_lower().contains("seat") else s.title + " seat"
			return "Sit: " + name_.to_lower()
		"opening":
			var o: = openings[_last_aim.index]
			return ("Close the " if o.is_open() else "Open the ") + o.title.to_lower() + "  (hold and move to pull"\
			+ ("; hold still: take it off)" if o.removable and take_off_with_use else ")")
		"part":
			return "Take off the " + mounts[_last_aim.index].title_now().to_lower() if take_off_with_use else ""
		"mirror":
			return "Turn the mirror (hold and move)"
		"body":
			return "Pick up the car" if use_picks_up else ""
	return ""



func get_take_off_text(by: Node = null) -> String:
	if _bare_rim(by) >= 0:
		return "Put the tyre on the rim"
	var fz: = _cap_text(by)
	if fz != "":
		return fz
	if take_off_with_use:
		return ""
	var a: Dictionary = _aims.get(by.get_instance_id(), {}) if by else _last_aim
	if by and covered(_aimed_wheel(by)):
		return VehiclePart.CAP_FIRST
	match a.get("kind", ""):
		"part":
			return "Take off the " + mounts[a.index].title_now().to_lower()
		"seat":
			if a.has("part"):
				return "Take off the " + mounts[a.part].title_now().to_lower()
		"opening":
			if openings[a.index].removable:
				return "Take off the " + openings[a.index].title_now().to_lower()
	return ""





func part_with(n: Node, by: Node) -> int:
	var m: Node = n
	while m != null and m != self and not m is VehicleMount:
		var on: Variant = m.call("on_mount") if m.has_method("on_mount") else null
		m = on if is_instance_valid(on) and on is VehicleMount else m.get_parent()
	var i: = mounts.find(m) if m is VehicleMount else -1
	if i < 0 or m is VehicleOpening or not mounts[i].mounted or not mounts[i].removable or sat_on(mounts[i])\
	or not _comes_off_from(mounts[i], by as Node3D):
		return -1
	return i




func _comes_off_from(m: VehicleMount, by: Node3D) -> bool:
	return seat_of(by) < 0 or m.has_meta(&"from_inside")\
	or linear_velocity.length() < 1.5 and by.has_method("head_out") and bool(by.call("head_out"))




func take_off_text_on(n: Node, by: Node) -> String:
	var i: = part_with(n, by) if by is Node3D and not take_off_with_use else -1
	return "Take off the " + mounts[i].title_now().to_lower() if i >= 0 else ""


func take_off_on(n: Node, by: Node) -> void :
	var i: = part_with(n, by) if by is Node3D and not take_off_with_use else -1
	if i >= 0:
		request_take_off(i, by as Node3D)



func take_off_press(by: Node) -> void :
	if _cap_press(by):
		return
	if take_off_with_use:
		return
	var a: Dictionary = _aims.get(by.get_instance_id(), {})
	match a.get("kind", ""):
		"part":
			request_take_off(a.index, by as Node3D)
		"seat":
			if a.has("part"):
				request_take_off(a.part, by as Node3D)
		"opening":
			if openings[a.index].removable:
				request_take_off(mounts.find(openings[a.index]), by as Node3D)




func held_press(by: Node) -> bool:
	var bare: = _bare_rim(by)
	if bare >= 0:
		var t: = VehiclePart.held_tyre_of(by)
		request_tyre(bare, t)
		return true
	return VehiclePart.held_cap_of(by) != null and _cap_press(by)



func held_press_text(by: Node) -> String:
	if _bare_rim(by) >= 0:
		return "Put the tyre on the rim"
	return _cap_text(by) if VehiclePart.held_cap_of(by) != null else ""



func _bare_rim(by: Node) -> int:
	if by == null or VehiclePart.held_tyre_of(by) == null:
		return -1
	var i: = _aimed_wheel(by)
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
	var worn: Dictionary = (w.get_meta(&"part_load", {}) as Dictionary).duplicate()
	worn.merge(wheel_wear_of(_part_extra(w)), true)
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
	if VehiclePart.held_cap_of(by) and _cap_press(by):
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
			_using["hand"] = _opening_point(a.index, by as Node3D)
			_using["grab"] = o.handle if o.handle != Vector3.ZERO else _using.hand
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




func held_at() -> Vector3:
	if _using.get("kind", "") != "opening":
		return Vector3.INF
	var o: = openings[_using.index]
	if o.has_method("pull_step") or o.has_meta(&"visor"):
		return Vector3.INF
	return global_transform * o.handle_at(o.amount, _using.get("grab", o.handle))



func hand_take(at: Vector3) -> void :
	if held_at() != Vector3.INF:
		var o: = openings[_using.index]
		_using["grab"] = o.xform_at(o.amount).affine_inverse() * (global_transform.affine_inverse() * at)



func hand_move(at: Vector3) -> void :
	if held_at() == Vector3.INF:
		return
	var o: = openings[_using.index]
	var grab: Vector3 = _using.get("grab", o.handle)
	var p: = global_transform.affine_inverse() * at
	var t: = o.amount
	for k in 4:
		var way: = (o.handle_at(t + 0.02, grab) - o.handle_at(t - 0.02, grab)) / 0.04
		if way.length_squared() < 1e-06:
			return
		t = clampf(t + (p - o.handle_at(t, grab)).dot(way) / maxf(way.length_squared(), 0.02), 0.0, 1.0)
	o.swing_to(t)
	set_opening(_using.index, t, true)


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
	if t == INF:
		t = o.ray_shut(lfrom, ldir)
		if t < 4.0:
			return o.xform_at(0.0).affine_inverse() * (lfrom + ldir * t)
	if t == INF or t > 4.0:
		return o.handle
	return o.xform_at(o.amount).affine_inverse() * (lfrom + ldir * t)






const PULL_RATE: = 1.8

func _pull_opening(i: int, delta: Vector2, by: Node3D) -> void :
	var o: = openings[i]
	var t0: = o.amount
	if o.has_method("pull_step"):


		var ts: = clampf(t0 + float(o.call("pull_step", delta, get_viewport().get_camera_3d(), get_global_transform_interpolated())), 0.0, 1.0)
		o.swing_to(ts)
		set_opening(i, ts, true)
		return
	if not _using.has("way"):
		var grab: Vector3 = _using.get("grab", o.handle)
		var mid: = clampf(t0, 0.15, 0.85)
		var goes: = o.handle_at(mid + 0.15, grab) - o.handle_at(mid - 0.15, grab)
		_using["way"] = MathUtil.pull_way_for(by, get_global_transform_interpolated().basis * goes)
	var t: = clampf(t0 + delta.dot(_using.way) * PULL_RATE, 0.0, 1.0)
	o.swing_to(t)
	set_opening(i, t, true)



static func _view_angles(look: Basis, eye: Vector3, p: Vector3) -> Vector2:
	var l: = look.inverse() * (p - eye)
	return Vector2(atan2(l.x, - l.z), atan2( - l.y, - l.z))




func set_opening(i: int, amount: float, follow: = false, final: = false) -> void :
	var o: = openings[i]
	o.target = clampf(amount, 0.0, 1.0)
	o.follow = follow
	o.from_inside = is_instance_valid(_using.get("by")) and seat_of(_using.by) >= 0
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
		openings[i].from_inside = _asker_sits_in()


var _opening_said: = {}



@rpc("any_peer", "call_remote", "reliable")
func _req_opening_final(i: int, amount: float, follow: bool) -> void :
	if i >= 0 and i < openings.size():
		_opening_said[i] = Time.get_ticks_msec()
		openings[i].target = clampf(amount, 0.0, 1.0)
		openings[i].follow = follow
		openings[i].from_inside = _asker_sits_in()



func _asker_sits_in() -> bool:
	var net: = _net()
	var who: Node = net.player_node(multiplayer.get_remote_sender_id()) if net else null
	return who != null and seat_of(who) >= 0





@export var swing_push: = 4.0
const SWING_MOST: = 0.08

func _feel_openings(dt: float) -> void :
	for o in openings:
		if o.swept == 0.0 and o._swing == 0.0:
			continue
		var f: = o.feel(dt, minf(o.part_mass * swing_push, mass * SWING_MOST))
		if f.is_empty() or _remote or freeze or swing_push <= 0.0:
			continue
		sleeping = false
		apply_impulse(global_basis * (f[0] as Vector3), global_basis * (f[1] as Vector3))
		apply_torque_impulse(global_basis * (f[2] as Vector3))
		apply_impulse(global_basis * (f[3] as Vector3), global_basis * (f[4] as Vector3))



func _send_mirror(i: int) -> void :
	if not _remote or _send_t > 0.0:
		return
	_send_t = 0.05
	var ent: = _entity()
	if ent and _net().is_online():
		_req_mirror.rpc_id(ent.owner_peer, i, mirrors[i].get_net_state())




func worn_mirror(m: VehicleMount, mirror: Node3D) -> void :
	mirror.set_meta(&"worn", true)
	mirrors.append(mirror)
	if mirror.has_signal("turned") and not mirror.has_meta(&"told"):
		mirror.set_meta(&"told", true)
		mirror.connect("turned", _worn_turned.bind(m, mirror))


func forget_worn_mirrors(m: VehicleMount) -> void :
	mirrors = mirrors.filter( func(x: Variant) -> bool: return is_instance_valid(x) and not (x.has_meta(&"worn") and ( not x.is_inside_tree() or m.is_ancestor_of(x))))


func own_mirrors() -> Array[Node3D]:
	return mirrors.filter( func(x: Node3D) -> bool: return not x.has_meta(&"worn"))


func add_own_mirror(mirror: Node3D) -> void :
	var k: = own_mirrors().size()
	mirrors.insert(k, mirror)
	if mirror.has_signal("turned"):
		mirror.connect("turned", _send_mirror.bind(k))


func _worn_turned(m: VehicleMount, mirror: Node3D) -> void :
	var s: Array = mirror.get_net_state()
	if mirror.get_parent().has_meta(&"flipped"):
		s = [ - float(s[0]), s[1]]
	_keep_mirror(m, s)
	var ent: = _entity()
	if ent and _net().is_online():
		_worn_mirror_at.rpc(mounts.find(m), s)



func _keep_mirror(m: VehicleMount, state: Array) -> void :
	var l: Dictionary = (m.get_meta(&"part_load", {}) as Dictionary).duplicate()
	l["mirror"] = state
	m.set_meta(&"part_load", l)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _worn_mirror_at(i: int, state: Array) -> void :
	if i < 0 or i >= mounts.size():
		return
	_keep_mirror(mounts[i], state)
	for x in mirrors:
		if x.has_meta(&"worn") and mounts[i].is_ancestor_of(x):
			x.apply_net_state([ - float(state[0]), state[1]] if x.get_parent().has_meta(&"flipped") else state)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _req_mirror(i: int, state: Array) -> void :
	if i >= 0 and i < mirrors.size():
		mirrors[i].apply_net_state(state)


@rpc("any_peer", "call_remote", "reliable")
func _req_lights(on: bool) -> void :
	lights_on = on
	look_now()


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
	look_now()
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
		if it.call("use_key") == &"exit" if it and it.has_method("use_key") else exit_looking(ch):
			var s: = seat_of(ch)
			if it is Interactor and s >= 0 and s < seats.size() and signf(seats[s].home_x) == 0.0\
			and (it as Interactor).exit_waits.is_valid() and bool((it as Interactor).exit_waits.call()):
				(it as Interactor).exit_waiting = true
			else:
				request_seat(ch, -1)

			get_viewport().set_input_as_handled()
	elif event.is_action_released(action_exit) and _interactor_of(ch) is Interactor and (_interactor_of(ch) as Interactor).exit_waiting:
		(_interactor_of(ch) as Interactor).exit_waiting = false
		request_seat(ch, -1)
	elif at_controls(ch):
		if event.is_action_pressed(action_lights, false):
			cycle_lights()
			if not own_light_sound:
				light_switch_sound(self, ch)



func at_controls(ch: Node) -> bool:
	return seat_of(ch) == 0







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
	var d: = global_basis.inverse() * _exit_way(ch)
	var flat: = Vector2(d.x, d.z)
	if flat.length() >= 0.2 and flat.normalized().x * side > 0.55:
		return true
	if not ch.has_method("eye_position_physics"):
		return false
	if d.y < flat.length() and (flat.length() < 0.2 or (flat.y < 0.0 and absf(flat.normalized().x) <= 0.55)):
		return false
	return room_over(ch.call("eye_position_physics"), _exit_way(ch).normalized(), OUT_ROOM) >= OUT_ROOM


var _exit_dir: = Vector3.ZERO

func _exit_way(ch: Node3D) -> Vector3:
	return _exit_dir if _exit_dir != Vector3.ZERO else - (ch.call("look_basis") as Basis).z




func exit_pointed(ch: Node3D, from: Vector3, dir: Vector3) -> bool:
	var s: = seat_of(ch)
	if s < 0 or absf((global_basis.inverse() * dir).normalized().x) < 0.5:
		return false
	var i: = own_door(s)
	if i >= 0 and not own_door_open(s):
		return false
	_exit_dir = dir
	var out: = exit_looking(ch)
	_exit_dir = Vector3.ZERO
	if not out or i < 0 or openings[i].boxes().is_empty():
		return out
	var hole: = AABB()
	var first: = true
	for b: Array in openings[i].boxes():
		var box: AABB = openings[i].xform_at(0.0) * (b[1] as Transform3D) * AABB( - (b[0] as Vector3) * 0.5, b[0])
		hole = box if first else hole.merge(box)
		first = false
	var inv: = global_transform.affine_inverse()
	var d: = (inv.basis * dir).normalized()
	return hole.grow(0.1).intersects_ray(inv * from - d * 0.6, d) != null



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
				sum += o.xform_at(0.0) * (b[1] as Transform3D).origin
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



func drive_handbrake_strength() -> float:
	return Input.get_action_strength(HANDBRAKE) if drive_handbrake() else 0.0



func _handbrake_wanted() -> float:
	return handbrake_key


func _work_handbrake() -> void :
	var want: = clampf(_handbrake_wanted(), 0.0, 1.0)
	handbrake_force = move_toward(handbrake_force, want, step_dt / (HB_PULL if want > handbrake_force else HB_LET))



func _handbrake_locks(w: VehicleWheel) -> bool:
	return w.handbrake and handbrake_force >= HB_LOCK




static var driver_extra: Callable

static var key_steer: = 1.0




var switch_time: = 0.1

const KEY_SWITCH_MOST: = 8.0
static var key_switch: = KEY_SWITCH_MOST



const WHEEL_AFTER: = 10.0
const SOFT_FROM: = 2.0
const SOFT_ALL: = 4.0
const SWITCH_TOLD: = 0.3
var _switched: = 0.0
var _switch_told: = 0.0
var _switch_soft: = 0.0
var _wheel_behind: = 0.0
var _wheel_after: = 0.0
var _wheel_was: = 0.0
var _key_steers: = false
const DIRECT_STEER: = 12.0
var _steer_direct: = false




var hand_steering: = false
var wheel_wants: = {}
var hand_fades: = false
var _wheel_left: = false



func wheel_most() -> float:
	return wheel_lock if wheel_lock > 0.0 else max_steer * 2.5



func wheel_turn() -> float:
	return steer / max_steer * wheel_most() if max_steer > 0.0 else 0.0



func hand_share() -> float:
	return clampf(1.0 - absf(forward_speed()) / steer_fade_speed, 0.35, 1.0) if hand_fades else 1.0




func bar_grips() -> Array:
	return []



func wheel_held() -> float:
	var sum: = 0.0
	for k: Variant in wheel_wants:
		sum += float(wheel_wants[k])
	return clampf(sum / maxi(wheel_wants.size(), 1), - wheel_most(), wheel_most())



static func key_down(action: StringName) -> bool:
	for e in InputMap.action_get_events(action):
		var k: = e as InputEventKey
		if k and (Input.is_physical_key_pressed(k.physical_keycode) if k.physical_keycode != KEY_NONE else Input.is_key_pressed(k.keycode)):
			return true
	return false


func wheel_let(by: Variant) -> void :
	if wheel_wants.erase(by) and wheel_wants.is_empty():
		_wheel_left = true


func _read_driver() -> void :
	_steer_direct = false
	_key_steers = false
	var d: = driver()
	throttle_input = 0.0
	steer_input = 0.0
	handbrake_key = 0.0
	gas_input = 0.0
	brake_input = 0.0
	rev_input = 0.0
	hold_brake = 0.0
	if _remote:
		return
	if d == null or d.get("remote") == true:
		if d == null and is_pushed():
			steer_input = push_steer
		_work_handbrake()
		_set_horn(horn_button)
		return
	var intent: Variant = d.get("intent")
	if intent != null:
		gas_input = maxf(intent.move.y, 0.0)
		brake_input = maxf( - intent.move.y, 0.0)
		steer_input = - intent.move.x
		if intent.jump:
			var k: = drive_handbrake_strength() if d.is_in_group(&"player") else 0.0
			handbrake_key = k if k > 0.0 else 1.0
	_work_handbrake()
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
		if not wheel_wants.is_empty():
			steer_input = wheel_held() / wheel_most()
			_steer_direct = true
		_key_steers = not _steer_direct and steer_input != 0.0 and key_down(STEER_LEFT if steer_input > 0.0 else STEER_RIGHT)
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

var own_light_sound: = false
var step_dt: = 0.0
var _nap_t: = randf() * NAP_EVERY
var _nap_dt: = 0.0
var _near_it: = false



func look_now() -> void :
	_nap_t = 0.0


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




var sprung: = false
var halted: = false
var _met_anew: = false

func _physics_process(dt: float) -> void :
	_met_anew = halted or not sprung
	halted = false
	sprung = false
	_note_before()
	_send_t -= dt
	_unmoved_by_things()
	_feel_openings(dt)
	napping = _nap(dt)
	if napping:
		return
	dt = step_dt
	_keep_off_inside()
	_not_flung()
	_track_acceleration(dt)
	_read_driver()
	if not _remote and not has_meta(&"on_deck") and not has_meta(&"parked_in"):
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
	_unpin(dt)
	if _park(dt):
		return
	_wheels(dt)
	sprung = true
	_characters(dt)
	_sync_ghost(dt)





var tips_easily: = false

var stays_up: = false



func _is_load() -> bool:
	if not (has_meta(&"on_pallet") or has_meta(&"parked_in")) or not freeze or driver() != null:
		return false
	for w in wheels:
		w.speed = 0.0
		w.slip = 0.0
		w.wheelspin = 0.0
		w.spin_step = 0.0
		w.distance_was = w.distance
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
	PhysicsUtil.let_past(self, deck)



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


	var carried: = has_meta(&"carried_by") or (_held_by_other() and has_meta(&"carry_mass"))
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
	var mid: = to_global(center_of_mass)
	for n in get_tree().get_nodes_in_group(&"saveable"):
		var b: RigidBody3D = n as RigidBody3D if n is RigidBody3D else n.get_parent() as RigidBody3D
		if b == null or b == self or b is Vehicle or b.freeze or b.has_meta(&"carried_by")\
		or not holds(b.global_position, 0.1):
			continue
		b.sleeping = false
		b.linear_velocity = v + spin.cross(b.global_position - mid)
		b.angular_velocity = spin



func end_waits() -> void :
	_load_hold = 0.0
	_load_frozen = false
	_load_asleep = false
	_terrain_wait = false
	_under_hold = false
	_under_t = 0.0



func _ground_under_wheels() -> bool:
	if wheels.is_empty():
		return false
	var space: = get_world_3d().direct_space_state
	for w: VehicleWheel in wheels:
		var from: = w.global_position
		var q: = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (w.radius + 0.6), Layers.WORLD, [get_rid()])
		if space.intersect_ray(q).is_empty():
			return false
	return true




func _wait_for_ground() -> void :


	if has_meta(&"held_through"):
		if _under_hold:
			_under_hold = false
			freeze = false
		_under_t = 0.0
		_sunk_t = 0.0
		return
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


		var inside_ready: = inside_made()

		var ok: = _load_min <= 0.0 and inside_ready and there\
		and _busy_free >= 0.5

		_load_waited = 0.0 if there else _load_waited + dt
		if not ok and inside_ready and _load_waited > LOAD_SOON and _terrain.has_collision_at(global_position, 3.5)\
		and (_load_waited > LOAD_NEVER or _ground_under_wheels()):
			push_warning("The place %s was saved at isn't ready after %d s: let go" % [name, int(_load_waited)])
			ok = true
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
	_lifted_t = maxf(0.0, _lifted_t - step_dt)
	if not _terrain_wait and (_ground_t <= 0.0 or _under_hold or _under_t > 0.0 or _sunk_t > 0.0):
		_ground_t = maxf(_ground_t + GROUND_EVERY, 0.0)
		var h: float = _terrain.height_at(global_position)
		if not is_nan(h) and global_position.y < h - 1.5 and not _terrain.is_hole_at(global_position)\
		and not _on_something_under_ground():



			if _under_t < UNDER_WAIT and not (_under_t > UNDER_SETTLED and _ground_there()) and (_under_hold or linear_velocity.y > -3.0):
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

			var up: = _sunk_by(h + 1.0 - global_position.y)
			global_position.y += up if up > 0.0 and global_basis.y.y > 0.7 else h + 1.0 - global_position.y
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
			reset_physics_interpolation()
		else:
			_under_t = 0.0
			if _under_hold:
				_under_hold = false
				freeze = false
			_unsink(h)


const UNDER_SETTLED: = 1.0




func _ground_there() -> bool:
	return not _terrain.has_method("collision_settled_at") or bool(_terrain.call("collision_settled_at", global_position, 3.5))




func _sunk_by(least: = 0.0) -> float:
	var gt: = global_transform
	var most: = - INF
	var sunk: = false
	for w in wheels:
		if not w.mounted:
			continue
		var m: Vector3 = gt * w.mount
		var hm: float = _terrain.height_at(m)
		if is_nan(hm):
			continue
		var over: = m.y - hm
		sunk = sunk or over < (w.radius * SUNK_AT if gt.basis.y.y > 0.8 and _lifted_t <= 0.0 else -0.25)
		most = maxf(most, w.radius + suspension_length * 0.6 - over)
	return maxf(most, 0.0) if sunk or least > 0.0 else 0.0






const SUNK_AT: = 0.8



const LIFT_AGAIN: = 20.0
var _lifted_t: = 0.0
var _ground_new: = false

func _unsink(_h: float) -> void :
	var new: = _ground_new
	_ground_new = false
	if freeze or has_meta(&"no_unsink") or _terrain.is_hole_at(global_position):
		_sunk_t = 0.0
		return
	var up: = _sunk_by()
	if up <= 0.0:
		_sunk_t = 0.0
		return
	_sunk_t += get_physics_process_delta_time()
	if not new and (_sunk_t < 0.25 or not _ground_there()) or _on_something_under_ground():
		return
	_sunk_t = 0.0
	_lifted_t = LIFT_AGAIN
	global_position.y += up
	linear_velocity.y = maxf(linear_velocity.y, 0.0)
	angular_velocity = Vector3.ZERO
	sleeping = false
	reset_physics_interpolation()







const PIN_EVERY: = 0.15
const PIN_ASLEEP: = 2.0
const PIN_SLOW: = 1.0
const PIN_DEEP: = 0.06
const PIN_PRESSED: = 0.025
const PIN_TRIES: = 4
const PIN_UP: = 0.7
var _pin_t: = 0.0
var _pinned: = 0
var _pin_slept: = false
var _pin_at: = Vector3.INF
var _pin_times: = 0
var _low: = PackedVector3Array()
var _low_of: Array = []

func _unpin(dt: float) -> void :
	if _remote or freeze:
		_pinned = 0
		return
	if sleeping and not _pin_slept:
		_pin_t = 0.0
	_pin_slept = sleeping
	_pin_t -= dt
	if _pin_t > 0.0:
		return
	_pin_t = PIN_ASLEEP if sleeping else PIN_EVERY
	if sleeping:
		_pinned = 2
	if has_meta(&"stuck_shapes"):
		_unnail()
	if linear_velocity.length() > PIN_SLOW or has_meta(&"no_unsink"):
		_pinned = 0
		return
	var top: = - INF
	var pressed: = false
	for w in wheels:
		if w.contact:
			top = maxf(top, w.tyre_at.y)
			pressed = pressed or w.compression > suspension_length * 0.9
	if top == - INF:
		top = INF
	if _low_of != _hold_shapes:
		_find_low()
	var deep: = 0.0
	for l in _low:
		var at: = global_transform * l
		if at.y < top:
			deep = maxf(deep, _in_ground(at))
	_pinned = _pinned + 1 if deep > (PIN_DEEP if not pressed else PIN_PRESSED) else 0
	if _pinned < 3:
		return
	_pinned = 0

	if _pin_at.distance_to(FloatingOrigin.to_world_of(self, global_position)) > 1.0:
		_pin_times = 0
	_pin_at = FloatingOrigin.to_world_of(self, global_position)
	_pin_times += 1
	if _pin_times > PIN_TRIES:
		return
	sleeping = false
	print("Vehicle %s was %.2f m in the ground: lifted out" % [name, deep])
	global_position.y += deep + 0.05
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	for w in wheels:
		w.contact = false
	reset_physics_interpolation()



func _in_ground(at: Vector3) -> float:
	var q: = PhysicsRayQueryParameters3D.create(at + Vector3.UP * PIN_UP, at, Layers.WORLD, [get_rid()])
	var hit: = get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position as Vector3).y - at.y if not hit.is_empty() and (hit.normal as Vector3).y > 0.5 else 0.0


func _find_low() -> void :
	_low_of = _hold_shapes.duplicate()
	_low.clear()
	var all: = PackedVector3Array()
	var bottom: = INF
	for cs in _hold_shapes:
		if not is_instance_valid(cs) or not cs.shape is BoxShape3D or _mount_of_shape(cs) != null:
			continue
		for p in _corners(cs):
			all.append(p)
			bottom = minf(bottom, p.y)
	for p in all:
		if p.y < bottom + 0.35:
			_low.append(p)


static func _corners(cs: CollisionShape3D) -> PackedVector3Array:
	var h: = (cs.shape as BoxShape3D).size * 0.5
	var out: = PackedVector3Array()
	for i in 8:
		out.append(cs.transform * Vector3(h.x if i & 1 else - h.x, h.y if i & 2 else - h.y, h.z if i & 4 else - h.z))
	return out



func _unnail() -> void :
	for cs in get_children():
		if not cs is CollisionShape3D or not cs.has_meta(&"stuck_copy") or not cs.shape is BoxShape3D:
			continue
		var nailed: bool = cs.has_meta(&"nailed")
		if cs.disabled and not nailed:
			continue
		var deep: = 0.0
		for p in _corners(cs):
			deep = maxf(deep, _in_ground(global_transform * p))
		if nailed and deep <= 0.0:
			cs.remove_meta(&"nailed")
			cs.disabled = false
		elif not nailed and deep > PIN_DEEP:
			cs.set_meta(&"nailed", true)
			cs.disabled = true




func ground_changed() -> void :
	if _remote or freeze or _terrain == null or not is_instance_valid(_terrain):
		return
	if not sleeping:
		_ground_new = true
		_ground_t = 0.0
		return
	for w in wheels:
		var m: = global_transform * w.mount
		var gap: float = m.y - float(_terrain.height_at(m)) - w.radius - w.distance
		var on: Variant = w.ground_body
		if is_instance_valid(on) and on is Node and not _terrain.is_ancestor_of(on as Node):
			continue
		if w.mounted and w.contact and absf(gap) > 0.06:
			sleeping = false
			_ghost_parked = false
			_ground_t = 0.0
			return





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
		elif _under_way():
			sleeping = false
			return false
		return true
	_ghost_parked = false
	if linear_velocity.length() < 0.08 and angular_velocity.length() < 0.06 and _may_sleep():
		_rest_t += dt
		if _rest_t > 0.5:
			_rest_t = 0.0
			sleeping = true
			_sync_ghost(0.0)
			_ghost_parked = true
			return true
	else:
		_rest_t = 0.0
	return false




func _under_way() -> bool:
	for w in wheels:
		var on: Variant = w.ground_body if w.mounted and w.contact else null
		if is_instance_valid(on) and (on as Object).has_meta(&"attached_to"):
			on = (on as Object).get_meta(&"attached_to")
		if is_instance_valid(on) and on is Vehicle and on != self\
		and ((on as Vehicle).linear_velocity.length() > 0.1 or (on as Vehicle).angular_velocity.length() > 0.1):
			return true
	return false



func _may_sleep() -> bool:
	if gear_push > 0.0:
		return false
	return brakes_when_empty or handbrake_input or gear_drag > 0.0 or global_basis.y.y > 0.999


func _wheels(dt: float) -> void :
	var sim: = not _remote and not freeze
	var has_driver: = driver() != null
	var gt: = global_transform
	var forward: = - gt.basis.z
	var speed: = linear_velocity.dot(forward)
	var steered: = has_driver or is_pushed()
	if sim and (steered or not steer_stays):
		var limit: = max_steer * (clampf(1.0 - absf(speed) / steer_fade_speed, 0.35, 1.0) if wheel_wants.is_empty() or hand_fades else 1.0)
		var rate: = maxf(steer_speed, DIRECT_STEER) if _steer_direct else steer_speed * (key_steer if steered else 1.0)
		if absf(steer_input) > 0.05 or not has_driver:
			_wheel_left = false
		elif _wheel_left and wheel_wants.is_empty():
			rate *= clampf((absf(speed) - 0.3) / 3.0, 0.0, 1.0)
		_switch_told = maxf(_switch_told - dt, 0.0)
		if _key_steers and switch_time > 0.0 and key_switch > 1.0 and steer * steer_input < 0.0:
			steer = move_toward(steer, 0.0, dt * maxf(rate, limit / switch_time * key_switch / KEY_SWITCH_MOST))
			_switch_soft = clampf(inverse_lerp(SOFT_FROM, SOFT_ALL, key_switch), 0.0, 1.0)
			_switched = 0.05
			_switch_told = SWITCH_TOLD
		else:
			steer = move_toward(steer, steer_input * limit, dt * rate)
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
	_geared_off = clampf(_geared_off + speed * dt, - gear_drag / (mass * GEAR_GIVE), gear_drag / (mass * GEAR_GIVE))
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
	if sim and handbrake_force >= HB_LOCK and drive > 0.3 and driven > 0 and on > 0:
		var per: = engine_force * drive / float(driven)
		burnout = per > grip * mass * 9.81 / float(maxi(wheels.size(), 1)) * BURNOUT_K
	var push: = 0.0
	var taken: = 0.0
	var locks: = 0.0
	var grip_all: = 0.0
	var on_ground: = false
	if driveline and sim:
		push = driveline.push(self, dt, drive, speed, not burnout and driven > 0
			and wheels.all( func(w: VehicleWheel) -> bool: return not w.mounted or not w.driven or _handbrake_locks(w))) / float(maxi(driven, 1))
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
			w.locked = false
			w.speed = 0.0
			continue
		var origin: = gt * w.mount



		_wheel_q.from = origin + up * RAY_LIFT
		_wheel_q.to = origin - up * (suspension_length + w.radius)
		var got: = space.intersect_ray_into(_wheel_q, _wheel_hit)
		if got and _wheel_hit.collider is RigidBody3D:
			got = _ray_past_own(space)
		if got and up.y < min_wheel_up:
			got = false
		if not got:
			w.contact = false
			w.locked = _handbrake_locks(w)
			w.compression = 0.0
			w.ground_body = null
			w.distance = move_toward(w.distance, suspension_length, dt * 3.0)
			if sim and driveline and w.driven:
				w.speed = driveline.rim
			elif sim and drive != 0.0 and w.driven:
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


		var fresh: = not w.contact or (hit_body != w.ground_body and hit_body is RigidBody3D)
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
			w.locked = _handbrake_locks(w)
			w.slip = _net_wheels[k * 2] if k * 2 + 1 < _net_wheels.size() else 0.0
			var ws: = _net_wheels[k * 2 + 1] if k * 2 + 1 < _net_wheels.size() else 0.0
			w.wheelspin = absf(ws)
			w.speed = _remote_velocity(dt).dot(wf) + ws * 7.0
			continue
		var cvel: = linear_velocity + angular_velocity.cross(hpos - com)
		var closing: = (comp - prev) / dt
		if _met_anew:


			var real: = - cvel.dot(n)
			closing = clampf(closing, minf(real, 0.0), maxf(real, 0.0))
		elif fresh:



			closing = minf(closing, maxf( - cvel.dot(n), 0.0))



		var turn: = (hpos - com).cross(n)
		var gives: = maxf(1.0 / mass, turn.length_squared() / inertia.x) if inertia.x > 0.0 else 1.0 / mass
		var fs: = maxf(spring * comp + minf(damping, DAMP_MOST / (dt * gives * wheels.size())) * closing, 0.0)



		var push_at: = hpos - gt.origin
		if stays_up:




			var side_ax: = (gt.basis.x - n * gt.basis.x.dot(n)).normalized()
			push_at += side_ax * (com - hpos).dot(side_ax)
		apply_force(n * fs, push_at)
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
		var locked: = not burn and _handbrake_locks(w)
		w.locked = locked
		var lat_k: = (handbrake_grip if locked else side_grip) * lerpf(float(sf.side), 1.0, firm)
		lat_k *= lerpf(1.0, LOOSE_TAIL, tail)
		lat_k *= float(w.get_meta(&"side_k", 1.0))
		var f_lat: = - clampf(vlat / 0.5, -1.0, 1.0) * g * lat_k


		var hold: = absf(vlat) * wheel_mass * SIDE_MOST / dt
		f_lat = clampf(f_lat, - hold, hold)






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
		var hb: = handbrake_force / HB_LOCK * (g_hold if standing else g) if w.handbrake and handbrake_input and not locked and not burn else 0.0
		var f_long: = 0.0
		if driveline and w.driven:
			on_ground = true
			grip_all += g
			f_long += push
		elif drive != 0.0 and w.driven:
			var gov: = clampf((max_speed + 0.5 - absf(speed)) / 0.5, 0.0, 1.0) if max_speed > 0.0 else 1.0
			var pull: = engine_force
			if engine_power > 0.0:
				pull = minf(pull, engine_power / maxf(absf(speed), 1.0))
			f_long += drive * pull / float(maxi(driven, 1)) * clampf(1.0 - absf(speed) / top_speed, 0.0, 1.0) * gov
		var b: = brake


		if ( not has_driver and brakes_when_empty and absf(speed) < EMPTY_HOLD) or locked or (burnout and not w.driven):
			b = 1.0
		load_all += fs
		var geared: = gear_drag > 0.0 and w.driven and not burn
		if b > 0.0 or geared or hb > 0.0:
			load_braked += fs
			if w.driven and not locked:
				locks += maxf(brake_force * b / float(maxi(on, 1)) + hb - g, 0.0)
			var bmax: = brake_force * b / float(maxi(on, 1)) + hb + (gear_drag / float(maxi(driven, 1)) if geared else 0.0)
			if standing:





				var give: = _geared_off * GEAR_GIVE * mass / float(maxi(driven, 1)) if geared else 0.0

				var starts: = gear_push * signf(gear_turn) * fs / (mass * 9.81) * _brake_share if gear_push > 0.0 and (b > 0.0 or hb > 0.0) else 0.0
				f_long -= clampf(vlong * wheel_mass * STAND_GAIN / dt + tilt * _brake_share * gd.dot(wf) + give + starts, - bmax, bmax)
			else:
				var bf: = minf(bmax, absf(vlong) * wheel_mass / dt)
				f_long -= signf(vlong) * bf
		if gear_push > 0.0 and w.driven:
			var share: = gear_push / float(maxi(driven, 1))
			f_long += clampf((gear_turn - vlong) * mass / float(maxi(driven, 1)) / dt, - share, share)
		f_long -= vlong * rolling_resistance
		if rolling_coef > 0.0:
			f_long -= clampf(vlong / 0.3, -1.0, 1.0) * fs * rolling_coef
		if float(sf.roll) > 0.0:
			f_long -= clampf(vlong / 0.5, -1.0, 1.0) * fs * float(sf.roll)
		var fv: = Vector2(f_lat, f_long)
		var pushes: = drive != 0.0 or absf(push) > g


		var ask: = fv.length()
		w.slip = clampf((ask - g) / maxf(g, 1.0), 0.0, 3.0) if w.driven and pushes else 0.0
		w.wheelspin = w.slip
		w.spray = float(sf.get("spray", 0.0))
		if w.slip > 0.0:




			var gk: = g * lerpf(1.0, float(sf.get("spin", 0.85)), clampf(absf(driveline.over) / SLIDES_AT if driveline else w.slip * 4.0, 0.0, 1.0))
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
		if driveline and w.driven:


			taken += clampf(fv.y - (f_long - push), minf(push, 0.0), maxf(push, 0.0)) if not locked else 0.0
			var spins: = clampf((absf(driveline.over) - 0.3) / 7.0, 0.0, 3.0)
			w.slip = maxf(spins, w.slip) if burn else spins
			w.wheelspin = w.slip
		var force: = wr * fv.x + wf * fv.y
		if stays_up:


			var side_f: = wr * fv.x
			apply_force(force - side_f, hpos - gt.origin)
			apply_force(side_f, hpos + n * (com - hpos).dot(n) - gt.origin)
		else:
			apply_force(force, hpos - gt.origin)
		w.tyre_force = force
		w.tyre_at = hpos



		if dig_in_sand and w.driven and absf(drive) > 0.5 and float(sf.get("spray", 0.0)) > 0.3 and absf(vlong) < 6.0:
			var dig: = absf(drive) * float(sf.spray) * (1.0 - absf(vlong) / 6.0) * 0.9
			w.wheelspin = maxf(w.wheelspin, dig)
		w.speed = vlong + signf(drive) * maxf(w.slip, w.wheelspin) * 7.0
		if driveline and w.driven:
			w.speed = vlong + (driveline.over if absf(driveline.over) >= w.wheelspin * 7.0 else signf(drive) * w.wheelspin * 7.0)
		if locked and absf(vlong) > 0.4:
			w.slip = maxf(w.slip, clampf(Vector2(vlat, vlong).length() / 6.0, 0.0, 1.5))
		w.slip = maxf(w.slip, clampf((absf(vlat) - 1.0) / 4.0, 0.0, 1.5))


		if FIRM_GROUNDS.has(str(w.surface)):
			var hard_brake: = b > 0.0 and absf(vlong) > 1.0 and brake_force * b / float(maxi(on, 1)) > sand_g
			if w.slip > 0.2 or hard_brake or (locked and absf(vlong) > 0.4) or absf(vlat) > 1.5:
				w.set_meta(&"loose_t", FIRM_AGAIN)
			elif w.has_meta(&"loose_t"):
				w.set_meta(&"loose_t", float(w.get_meta(&"loose_t")) - dt)
	if driveline and sim:
		if on_ground:
			for w in wheels:
				if w.driven and w.mounted and not w.contact:
					taken += push
		drive_grip = grip_all
		driveline.felt(self, dt, taken, locks)
	_brake_share = clampf(load_all / load_braked, 1.0, 4.0) if load_braked > 1.0 else 1.0
	if air_drag > 0.0 and on > 0:
		apply_central_force( - linear_velocity * linear_velocity.length() * air_drag)
	for w in wheels:
		w.spin_step = w.speed / w.radius * dt
		w.spin = fmod(w.spin + w.spin_step, TAU)




func _ray_past_own(space: PhysicsDirectSpaceState3D) -> bool:
	var past: Array[RID] = _ray_exclude.duplicate()
	var got: = true
	var load_out: = false
	for k in 32:
		var b: = _wheel_hit.collider as RigidBody3D
		if b == null or _holds_up(b, _wheel_hit.position, space):
			break
		past.append(b.get_rid())


		if not load_out and (_in_cargo.has(b.get_instance_id()) or b.has_meta(&"parked_in")):
			load_out = true
			for o: Variant in _in_cargo.values():
				if is_instance_valid(o):
					past.append((o as RigidBody3D).get_rid())
		_wheel_q.exclude = past
		got = space.intersect_ray_into(_wheel_q, _wheel_hit)
		if not got:
			break
	_wheel_q.exclude = _ray_exclude
	return got





const HOLD_UNDER: = 1.0

func _holds_up(b: RigidBody3D, at: Vector3, space: PhysicsDirectSpaceState3D) -> bool:
	if b.has_meta(&"carried_by") or b.has_meta(&"held_by_other") or _in_cargo.has(b.get_instance_id()):
		return false
	if PhysicsUtil.no_stand.has(b.get_instance_id()):
		return false

	if not b is Vehicle and _body_box.size != Vector3.ZERO\
	and holds(b.global_position, -0.05):
		return false
	var on: Variant = b
	for k in 8:
		var next: Variant = null
		for m: StringName in [&"parked_in", &"attached_to", &"on_pallet"]:
			if (on as Object).has_meta(m):
				next = (on as Object).get_meta(m)
				break
		if not is_instance_valid(next) or not next is Node:
			break
		if next == self or is_ancestor_of(next as Node):
			return false
		on = next
	if passes(b).has(get_instance_id()):
		return false
	if b.freeze or b is Vehicle:
		return true
	var q: = PhysicsRayQueryParameters3D.create(at, at - global_basis.y * HOLD_UNDER, Layers.WORLD | Layers.PROPS | Layers.VEHICLES, [get_rid(), b.get_rid()])
	return not space.intersect_ray(q).is_empty()



static func passes(b: PhysicsBody3D) -> Dictionary:
	return PhysicsUtil.passes(b)






const MAX_GAIN: = 30.0
const HOP: = 7.0
const HOP_K: = 0.45
const MAX_SPIN: = 12.0
var _v_last: = Vector3.INF
var _flung_t: = 0
var _flung_s: = INF

func _not_flung() -> void :
	if _remote or freeze or has_meta(&"carried_by"):
		_v_last = Vector3.INF
		return
	var v: = linear_velocity
	var was: = v
	if _v_last != Vector3.INF and v.length() > _v_last.length() + MAX_GAIN:
		v = v.limit_length(_v_last.length() + MAX_GAIN)
	var most: = HOP + HOP_K * Vector2(v.x, v.z).length()
	_flung_s += step_dt
	if _flung_s > 0.8 and _flung_s < 3.0 and not wheels.any( func(w: VehicleWheel) -> bool: return w.contact):
		most = 0.0
	if v.y > most:
		v.y = most
	if v != was:
		linear_velocity = v
	var spun: = angular_velocity.length() > MAX_SPIN
	if v != was and (_flung_s > 3.0 or most == 0.0):
		_flung_s = 0.0 if most > 0.0 else 0.8
	if v != was or spun:
		_say_flung(was)
		if spun:
			angular_velocity = angular_velocity.limit_length(MAX_SPIN)
	_v_last = v


func _say_flung(was: Vector3) -> void :
	var now: = Time.get_ticks_msec()
	if now < _flung_t:
		return
	_flung_t = now + 5000
	var near: = []
	var q: = PhysicsShapeQueryParameters3D.new()
	var box: = BoxShape3D.new()
	box.size = _body_box.size + Vector3.ONE
	q.shape = box
	q.transform = global_transform * Transform3D(Basis(), _body_box.get_center())
	q.collision_mask = Layers.WORLD | Layers.PROPS | Layers.VEHICLES
	q.exclude = [get_rid()]
	for r in get_world_3d().direct_space_state.intersect_shape(q, 12):
		near.append(str((r.collider as Node).get_path()))
	print("Vehicle %s was being flung: %s m/s, turning %s rad/s; held back. By it: %s" % [name, was, angular_velocity, near])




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


				apply_force(Vector3.DOWN * minf(ch_mass, mass) * 9.8, ch.global_position - global_position)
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
var _hold_shapes: Array[CollisionShape3D] = []
var _ghost_shapes: Array[CollisionShape3D] = []

var _ghost_xf: Array[Transform3D] = []
var _ghost_off: Array[bool] = []
var _ghost_step: Array[bool] = []
var _ghost_shape: Array[Shape3D] = []

func _sync_ghost(dt: float) -> void :


	var fresh: = ghost == null
	if fresh:
		ghost = AnimatableBody3D.new()
		ghost.name = "Ghost"
		ghost.top_level = true
		ghost.sync_to_physics = false
		ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		ghost.collision_layer = Layers.VEHICLE_GHOST
		ghost.collision_mask = 0
		ghost.set_meta(&"push_body", self)
		ghost.set_meta(&"vehicle", self)

	if not _shapes_known:
		_shapes_known = true
		_shapes = []
		for c in get_children():
			if c is CollisionShape3D:
				_shapes.append(c)
		_hold_shapes = _shapes.filter( func(c: CollisionShape3D) -> bool: return not c.has_meta(&"stuck_copy"))
	var src: = _shapes
	if src != _ghost_src:


		var had: = {}
		for i in _ghost_src.size():
			had[_ghost_src[i]] = _ghost_shapes[i]
		_ghost_shapes = []
		for c: CollisionShape3D in src:
			var g: CollisionShape3D = had.get(c)
			if g:
				had.erase(c)
			else:
				g = CollisionShape3D.new()
				g.shape = c.shape
				g.transform = c.transform
				g.disabled = c.disabled
				ghost.add_child(g)
			_ghost_shapes.append(g)
		for g: Node in had.values():
			g.queue_free()
		_ghost_src = src
		_ghost_xf.clear()
		_ghost_off.clear()
		_ghost_step.clear()
		_ghost_shape.clear()
		for g in _ghost_shapes:
			_ghost_xf.append(g.transform)
			_ghost_off.append(g.disabled)
			_ghost_step.append(g.has_meta(&"step"))
			_ghost_shape.append(g.shape)
	if fresh:
		ghost.transform = global_transform
		add_child(ghost)
		child_order_changed.connect( func() -> void : _shapes_known = false)
	var i: = 0
	for s in src:
		var xf: = s.transform
		if xf != _ghost_xf[i]:
			_ghost_xf[i] = xf
			_ghost_shapes[i].transform = xf
		var off: = s.disabled
		if off != _ghost_off[i]:
			_ghost_off[i] = off
			_ghost_shapes[i].disabled = off
		var step: = s.has_meta(&"step")
		if step != _ghost_step[i]:
			_ghost_step[i] = step
			var g: = _ghost_shapes[i]
			g.set_meta(&"step", s.get_meta(&"step")) if step else g.remove_meta(&"step")
		var shape: = s.shape
		if shape != _ghost_shape[i]:
			_ghost_shape[i] = shape
			_ghost_shapes[i].shape = shape
		i += 1
	ghost.global_transform = predicted_xf(dt)
	_sync_cargo(_hold_shapes, dt)









var cargo: AnimatableBody3D = null
var _cargo_src: Array[CollisionShape3D] = []
var _cargo_t: = 0.0
var _in_cargo: = {}



const CARGO_KEEP: = 0.15

func _sync_cargo(src: Array[CollisionShape3D], dt: float) -> void :
	var fresh: = cargo == null
	if fresh:
		cargo = AnimatableBody3D.new()
		cargo.name = "Cargo"
		cargo.top_level = true
		cargo.sync_to_physics = true
		cargo.collision_layer = Layers.VEHICLE_CARGO
		cargo.collision_mask = 0
		cargo.set_meta(&"vehicle", self)
	if src != _cargo_src:
		_build_cargo_shapes(src)
		_cargo_src = src
	if fresh:
		cargo.transform = global_transform
		add_child(cargo)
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
		elif off != Vector3.ZERO and pair[3] != c.shape:
			if pair[3] == null:
				pair[4] = g.shape
			pair[3] = c.shape
			g.shape = _thin_like(c.shape as ConvexPolygonShape3D, pair[4], off) if c.shape is ConvexPolygonShape3D else pair[4]
	var xf: = predicted_xf(dt)
	var was: = cargo.global_transform


	if not (xf.origin.is_equal_approx(was.origin) and xf.basis.is_equal_approx(was.basis)):
		cargo.global_transform = xf
	if _cargo_thread:
		if _cargo_thread.is_alive():
			return
		_cargo_left = _cargo_thread.wait_to_finish()
		_cargo_thread = null
	if not _cargo_left.is_empty():
		_cargo_piece(_cargo_left.pop_front())
		if not _cargo_left.is_empty():
			return
	elif not _cargo_drops.is_empty():
		_drop_step()
	_cargo_t -= dt
	if _cargo_t <= 0.0:
		_cargo_t = 0.2
		_find_cargo()






var _cargo_pairs: Array = []




var cargo_split: Node3D = null
var cargo_split_shapes: Array[CollisionShape3D] = []

var cargo_extra: Array = []
const CARGO_LID: = 0.03


const CARGO_PIECE: = 2500
var _cargo_left: = []



func inside_made() -> bool:
	return cargo != null and _cargo_thread == null and _cargo_left.is_empty() and cargo.get_child_count() > 0


func _build_cargo_shapes(src: Array[CollisionShape3D]) -> void :
	if _cargo_thread:
		_cargo_thread.wait_to_finish()
		_cargo_thread = null
	_cargo_left.clear()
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
		g.disabled = c.disabled
		cargo.add_child(g)
		_cargo_pairs.append([c, g, off, null, null])
	for e: Array in cargo_extra:
		var eb: = BoxShape3D.new()
		eb.size = e[0]
		var ec: = CollisionShape3D.new()
		ec.shape = eb
		ec.transform = e[1]
		cargo.add_child(ec)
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
	cargo_split_shapes = []
	if not parts.is_empty() or not split_parts.is_empty():
		_cargo_thread = Thread.new()
		_cargo_thread.start( func() -> Array: return _cargo_pieces(0, _cargo_faces(parts)) + _cargo_pieces(1, _cargo_faces(split_parts)))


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



static func _cargo_pieces(part: int, all: PackedVector3Array) -> Array:
	var out: = []
	for from in range(0, all.size(), CARGO_PIECE * 3):
		out.append([part, all.slice(from, from + CARGO_PIECE * 3)])
	return out


func _cargo_piece(piece: Array) -> void :
	if cargo == null or not is_instance_valid(cargo):
		return
	var sh: = ConcavePolygonShape3D.new()
	sh.set_faces(piece[1])
	sh.backface_collision = true
	var g: = CollisionShape3D.new()
	g.shape = sh
	if int(piece[0]) == 1 and is_instance_valid(cargo_split):
		g.name = "CargoSplit%d" % cargo_split_shapes.size()
		g.transform = global_transform.affine_inverse() * cargo_split.global_transform
		cargo_split_shapes.append(g)
	cargo.add_child(g)




var _cargo_drops: Array = []

func cargo_drop(part: int, at: PackedVector3Array) -> void :
	var places: = {}
	for p in at:
		for k in 8:
			places[Vector3i((p * 100.0 + Vector3(0.25 if k & 1 else -0.25, 0.25 if k & 2 else -0.25, 0.25 if k & 4 else -0.25)).round())] = true
	_cargo_drops.append([part, places, null])



func cargo_whole() -> void :
	_cargo_drops.clear()
	if cargo == null or not is_instance_valid(cargo):
		return
	for g in cargo.get_children():
		if g.has_meta(&"all_faces"):
			((g as CollisionShape3D).shape as ConcavePolygonShape3D).set_faces(g.get_meta(&"all_faces"))
			g.remove_meta(&"all_faces")


func _drop_step() -> void :
	var d: Array = _cargo_drops[0]
	if d[2] == null:
		d[2] = cargo.get_children().filter( func(g: Node) -> bool:
			return g is CollisionShape3D and (g as CollisionShape3D).shape is ConcavePolygonShape3D and cargo_split_shapes.has(g) == (int(d[0]) == 1))
	if (d[2] as Array).is_empty():
		_cargo_drops.pop_front()
		return
	var cs: Variant = (d[2] as Array).pop_front()
	if not is_instance_valid(cs):
		return
	var sh: = (cs as CollisionShape3D).shape as ConcavePolygonShape3D
	var all: = sh.get_faces()
	var places: Dictionary = d[1]
	var kept: = PackedVector3Array()
	var from: = 0
	for i in range(0, all.size() - 2, 3):
		if places.has(Vector3i(((all[i] + all[i + 1] + all[i + 2]) * (100.0 / 3.0)).round())):
			kept.append_array(all.slice(from, i))
			from = i + 3
	if from == 0:
		return
	kept.append_array(all.slice(from))
	if not (cs as Node).has_meta(&"all_faces"):
		(cs as Node).set_meta(&"all_faces", all)
	if kept.is_empty():
		kept = PackedVector3Array([Vector3.ZERO, Vector3(0.001, 0, 0), Vector3(0, 0, 0.001)])
	sh.set_faces(kept)



static func _thin_like(piece: ConvexPolygonShape3D, thin: BoxShape3D, off: Vector3) -> ConvexPolygonShape3D:
	var pts: = PackedVector3Array()
	for p in piece.points:
		pts.append((p - off).clamp( - thin.size * 0.5, thin.size * 0.5))
	var s: = ConvexPolygonShape3D.new()
	s.points = pts
	return s


func _notification(what: int) -> void :
	if what == NOTIFICATION_PREDELETE and _cargo_thread:
		_cargo_thread.wait_to_finish()
		_cargo_thread = null



func _cargo_meshes() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi: = n as MeshInstance3D
		if mi.mesh == null or not mi.visible or mi.mesh.get_surface_count() == 0:
			continue
		if mi.has_meta(&"no_cargo"):
			continue


		var ok: = true
		var a: Node = mi.get_parent()
		while a != null and a != self:
			if a is Node3D and not (a as Node3D).visible:
				ok = false
				break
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
	var found: Array = []
	for e: Array in body_boxes():
		var q: = PhysicsShapeQueryParameters3D.new()
		var box: = BoxShape3D.new()
		box.size = (e[0] as AABB).size
		q.shape = box
		q.transform = global_transform * (e[1] as Transform3D) * Transform3D(Basis(), (e[0] as AABB).get_center())
		q.collision_mask = Layers.PROPS
		found.append_array(PhysicsUtil.bodies_in(get_world_3d().direct_space_state, q))
	for r in found:
		var b: = r as RigidBody3D


		if b == null or b == self or b is Vehicle or b.has_meta(&"no_cargo"):
			continue
		if Time.get_ticks_msec() < int(b.get_meta(&"through_until", 0)):
			continue
		if has_meta(&"held_through") and not _in_cargo.has(b.get_instance_id()):
			continue
		if b.freeze and ( not b.has_meta(&"parked_in") or b.get_meta(&"parked_in") != self):
			continue
		if not holds(b.global_position, -0.05) and not (_in_cargo.has(b.get_instance_id()) and holds(b.global_position, CARGO_KEEP)):
			continue
		inside[b.get_instance_id()] = b
	if not inside.is_empty() and not contact_monitor:
		contact_monitor = true
		max_contacts_reported = maxi(max_contacts_reported, 8)
	for id in _in_cargo.keys():
		if not inside.has(id):
			if _lagging(_in_cargo[id]):
				continue
			var bv: Variant = _in_cargo[id]
			if is_instance_valid(bv):
				var b: = bv as RigidBody3D




				if not b.has_meta(&"cargo_had_exc") and not (b.has_meta(&"parked_in") and b.get_meta(&"parked_in") == self):
					b.remove_collision_exception_with(self)
				b.remove_meta(&"cargo_had_exc")
				if b.has_meta(&"cargo_mask"):
					if b.collision_mask != 0:
						b.collision_mask = PhysicsUtil.own_mask(b)


					b.remove_meta(&"cargo_mask")
				if b.has_meta(&"cargo_ccd"):
					b.continuous_cd = bool(b.get_meta(&"cargo_ccd"))
					b.remove_meta(&"cargo_ccd")
			_in_cargo.erase(id)
	for id in inside:
		if _in_cargo.has(id):



			var c: RigidBody3D = inside[id]
			if c.collision_mask != 0 and c.collision_mask & Layers.VEHICLE_CARGO == 0:
				c.set_meta(&"cargo_mask", PhysicsUtil.free_mask(c.collision_mask))
				c.collision_mask = (c.collision_mask & ~ Layers.VEHICLES) | Layers.VEHICLE_CARGO
			continue
		if not _in_cargo.has(id):
			var b: RigidBody3D = inside[id]
			if not b.has_meta(&"cargo_mask"):
				b.set_meta(&"cargo_mask", PhysicsUtil.free_mask(b.collision_mask))
			b.collision_mask = (b.collision_mask & ~ Layers.VEHICLES) | Layers.VEHICLE_CARGO
			if PhysicsUtil.passes(b, true).has(get_instance_id()):
				b.set_meta(&"cargo_had_exc", true)
			PhysicsUtil.let_past(b, self)


			if not b.has_meta(&"cargo_ccd"):
				b.set_meta(&"cargo_ccd", b.continuous_cd)
			b.continuous_cd = true
			_in_cargo[id] = b





var _kept_off: = {}
const LAG_KEEP: = 1.5




func _lagging(bv: Variant) -> bool:
	if not is_instance_valid(bv) or linear_velocity.length() < 2.0:
		return false
	var b: = bv as RigidBody3D
	if b.has_meta(&"carried_by") or b.has_meta(&"held_by_other") or not b.is_inside_tree():
		return false
	var ent: = b.get_node_or_null(^"NetEntity")
	return ent != null and ent.has_method("is_local_owner") and not ent.call("is_local_owner")\
	and holds(b.global_position, LAG_KEEP)


func _keep_off_inside() -> void :
	if contact_monitor and _body_box.size != Vector3.ZERO:
		for o in get_colliding_bodies():
			var b: = o as RigidBody3D
			if b == null or b is Vehicle or _kept_off.has(b.get_instance_id()) or b.has_meta(&"carried_by") or b.has_meta(&"held_by_other")\
			or not holds(b.global_position, -0.05):
				continue
			PhysicsUtil.let_past(b, self)
			_kept_off[b.get_instance_id()] = b
			_cargo_t = 0.0
	if _kept_off.is_empty():
		return
	for id: int in _kept_off.keys():
		var bv: Variant = _kept_off[id]
		if not is_instance_valid(bv):
			_kept_off.erase(id)
			continue
		var b: = bv as RigidBody3D
		var parked: bool = b.has_meta(&"parked_in") and b.get_meta(&"parked_in") == self
		if _in_cargo.has(id) or parked:
			b.remove_meta(&"cargo_had_exc")
			_kept_off.erase(id)
		elif not b.is_inside_tree() or not _lagging(b) and not holds(b.global_position, CARGO_KEEP):
			b.remove_collision_exception_with(self)
			_kept_off.erase(id)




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



		var rid: = cargo.get_rid()
		var was: Transform3D = PhysicsServer3D.body_get_state(rid, PhysicsServer3D.BODY_STATE_TRANSFORM)
		was.origin -= offset
		PhysicsServer3D.body_set_mode(rid, PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_TRANSFORM, was)
		PhysicsServer3D.body_set_mode(rid, PhysicsServer3D.BODY_MODE_KINEMATIC)
		cargo.global_transform = predicted_xf(get_physics_process_delta_time())


func _measure_body() -> void :
	var box: = AABB()
	var first: = true
	for c in get_children():
		var cs: = c as CollisionShape3D
		if cs == null or cs.shape == null or cs.has_meta(&"stuck_copy"):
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
	_show_between()
	var st: = steer_drawn()
	for w in wheels:
		var b: = Basis(Vector3.UP, (st if w.steers else 0.0) + w.yaw) * Basis(Vector3.RIGHT, - w.spin_drawn)
		w.transform = Transform3D(b, w.mount - Vector3(0, w.distance_drawn, 0))
		if w.hub:
			w.hub.transform = w.transform
	for o in openings:
		o.tick(dt)
	if _steering_wheel:


		var sw: = _wheel_drawn(st, dt)
		var turn: = sw / max_steer * wheel_lock if wheel_lock > 0.0 and max_steer > 0.0 else sw * 2.5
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
			return [o, _using.get("hand", o.handle)]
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
	if covered(i):
		return
	var net: = _net()
	if net and net.is_online() and not net.is_server():
		_req_take_off.rpc_id(1, i)
		return
	server_take_off(i, net.my_id() if net else 0, by)


@rpc("any_peer", "call_remote", "reliable")
func _req_take_off(i: int) -> void :
	var net: = _net()
	if net and net.is_server() and not covered(i):
		var peer: = multiplayer.get_remote_sender_id()
		server_take_off(i, peer, net.player_node(peer) as Node3D)




const STUCK: = &"tld_attachable"


func _look_xf(m: VehicleMount) -> Transform3D:
	return m._look.transform if m.look_src != "" and is_instance_valid(m._look) else Transform3D()


const HAND_NEAR: = 0.35
const TOP_OVER: = 0.25
const TOP_UNDER: = 0.35
const SEAT_OFF_UP: = 0.1



func server_take_off(i: int, peer: int, by: Node3D) -> Node:
	if i < 0 or i >= mounts.size():
		return null
	var m: = mounts[i]
	if not m.mounted or not m.removable or sat_on(m):
		return null
	_Glide.finish(m)
	var xf: = global_transform * m.transform
	var out: = xf.origin - global_transform * _body_box.get_center()
	var most: = INF



	if by and m.has_meta(&"out_to_you") and (seat_of(by) < 0 or not m.has_meta(&"from_inside")):
		out = by.global_position - xf.origin
		most = maxf(Vector2(out.x, out.z).length() - HAND_NEAR, 0.0)
	out.y = 0.0



	var stays: = m.has_meta(&"engine")



	var seat: = seats.any( func(s: VehicleSeat) -> bool: return s.mount == m)
	if seat:
		xf.origin += global_basis.y * SEAT_OFF_UP
	elif stays:
		xf.origin += global_basis.y * 0.04 + (out.normalized() * 0.03 if out.length() > 0.01 else Vector3.ZERO)
	elif by and m.has_meta(&"on_top"):


		var stood: = global_transform.affine_inverse() * by.global_position
		var under: = seat_of(by) < 0 and _body_box.has_point(stood) and stood.y < m.position.y - 1.2
		xf.origin += global_basis.y * ( - TOP_UNDER if under else TOP_OVER)
	elif out.length() > 0.01:
		var gone: = minf(0.6, most)
		xf.origin += out.normalized() * gone




		var inv: = global_transform.affine_inverse()
		if not m.has_meta(&"engine") and by and not _body_box.has_point(inv * by.global_position):
			var step: = 0
			while step < 40 and gone < most and _body_box.grow(0.1).has_point(inv * xf.origin):
				xf.origin += out.normalized() * 0.05
				gone += 0.05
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
	if seat:
		data["eases_out"] = true
		if by or peer != 0:
			data["off_of"] = str(scene.get_path_to(self)) if scene else ""
	if m is VehicleWheel:
		var worn_w: Dictionary = m.get_meta(&"part_load", {})
		data["glide_from"] = m.transform * _look_xf(m)
		if int(data.fez) > 0:
			data["fez_out"] = _look_xf(m).basis.inverse() * Vector3(int(worn_w.get("cap_side", _cap_side(m, null))), 0, 0)
		if cap_of(m):
			data["cap_mat"] = VehiclePart.cap_mat_of(cap_of(m))
		if m.look_src != "":
			if worn_w.has("wheel_mass"):
				data["mass"] = maxf(float(worn_w.wheel_mass) - (0.0 if data.tyre else 7.0), 1.0)
			if worn_w.has("tyre_fixed"):
				data["tyre_fixed"] = true
				data["title"] = str(worn_w.get("wheel_title", data.title))
	data.merge(_part_extra(m), true)
	if m._look and is_instance_valid(m._look) and m.look_src != "":
		xf = xf * m._look.transform
		if xf.basis.determinant() < 0.0:
			xf.basis[int(m._look.get_meta(&"thin", 0))] *= -1.0
		xf.basis = xf.basis.orthonormalized()
	var stays_on: = _look_xf(m).affine_inverse()
	_change_mount(i, false, m.part_color)
	var net: = _net()
	if net:
		var made: Node = net.spawn(PART_SCENE, xf, peer if peer != 0 else 1, data)
		get_tree().call_group(STUCK, &"part_moved", m, made, stays_on)
		return made
	var part: = (load(PART_SCENE) as PackedScene).instantiate()
	part.name = "Part_%s_%d" % [name, Time.get_ticks_usec()]
	part.setup(data)
	(scene if scene else get_parent()).add_child(part)
	part.global_transform = xf
	part.reset_physics_interpolation()
	get_tree().call_group(STUCK, &"part_moved", m, part, stays_on)
	var it: = _interactor_of(by) if by else null
	if it:
		if stays or seat:
			part.set_meta(&"held_in_place", true)
		it.pick_up(part)
		if stays or seat:
			part.remove_meta(&"held_in_place")
	return part









func _aimed_wheel(by: Node) -> int:
	if by == null:
		return -1
	var a: Dictionary = _aims.get(by.get_instance_id(), {})
	var i: = int(a.index) if str(a.get("kind", "")) == "part" else int(a.get("part", -1))
	if i < 0 or i >= mounts.size() or not mounts[i] is VehicleWheel or not mounts[i].mounted:
		return -1
	return i



static func _wheel_root(w: VehicleMount) -> Node3D:
	return w._look if w.look_src != "" and is_instance_valid(w._look) else w



static func cap_of(w: VehicleMount) -> MeshInstance3D:
	return VehiclePart.cap_shown(_wheel_root(w))



func covered(i: int) -> bool:
	return i >= 0 and i < mounts.size() and mounts[i] is VehicleWheel and mounts[i].mounted and cap_of(mounts[i]) != null



func _cap_text(by: Node) -> String:
	var i: = _aimed_wheel(by)
	if i < 0:
		return ""
	var on: = cap_of(mounts[i]) != null
	var f: = VehiclePart.held_cap_of(by)
	if not on and f:
		return VehiclePart.CAP_ON
	if on and f == null:
		var it: = _interactor_of(by)
		if (it == null or it.get("held") == null) and _cap_aimed(by, mounts[i]):
			return VehiclePart.CAP_OFF
	return ""



func _cap_aimed(by: Node, w: VehicleMount) -> bool:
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
	var root: = _wheel_root(w)
	return VehiclePart.on_cap(root, root.global_transform.affine_inverse() * (global_transform * (lfrom + ldir * t)))



func _cap_press(by: Node) -> bool:
	var t: = _cap_text(by)
	if t == "":
		return false
	request_fez(_aimed_wheel(by), t == VehiclePart.CAP_ON, VehiclePart.held_cap_of(by), by as Node3D)
	return true



func _cap_side(w: VehicleMount, by: Node3D) -> int:
	var side: = w.wheel_side()
	if side == 0:
		side = 1 if by and is_instance_valid(by) and (global_transform.affine_inverse() * by.global_position).x > w.base.origin.x else -1
	return side




func request_fez(i: int, on: bool, f: Node3D, by: Node3D) -> void :
	var net: = _net()
	var asks: bool = net != null and net.is_online() and not net.is_server()
	var ent: Node = net.entity_of(f) if asks and on and is_instance_valid(f) else null
	if asks and on and ent == null:
		return
	if on and is_instance_valid(f):
		for p in get_tree().get_nodes_in_group(&"player"):
			for c in p.get_children():
				if "held" in c and c.get("held") == f and c.has_method("drop"):
					c.drop()
	if asks:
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
	_Glide.finish(w)
	var there: = cap_of(w)
	if (there != null) == on or (on and ( not is_instance_valid(f) or VehiclePart.loose_cap(f) == 0)):
		return false
	var made: = [] if on else VehiclePart.cap_part(there)
	var load_: Dictionary = (w.get_meta(&"part_load", {}) as Dictionary).duplicate()
	if on:
		load_["cap_mat"] = VehiclePart.cap_look(f)
		load_["cap_side"] = _cap_side(w, by)
	_change_mount(i, true, w.part_color, w.look_src, str(w.get_meta(&"engine_kind", "")), 
		not w.has_meta(&"no_tyre"), VehiclePart.loose_cap(f) if on else 0, load_)
	_mount_sound(w)
	var net: = _net()
	if on:
		var ent: Node = net.entity_of(f) if net else null
		if ent and net.is_online():
			net.despawn(ent.net_id)
		else:
			f.queue_free()
		return true
	var fd: Dictionary = made[0]
	var xf: = VehiclePart.cap_to_you(made[1], by, self, fd)
	fd["picker"] = peer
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
	for k: String in ["tyre_level", "rim_level", "tyre_rubs", "rim_rubs", "tyre_fixed", "wheel_title", "wheel_mass"]:
		if d.has(k):
			out[k] = d[k]
	return out



func server_mount(i: int, part: Node) -> bool:
	if i < 0 or i >= mounts.size() or not is_instance_valid(part) or part.has_meta(&"sat_on"):
		return false
	var m: = mounts[i]
	var pd: Dictionary = part.get("data") if part.get("data") is Dictionary else {}
	var worn: = wheel_wear_of(pd)
	if m is VehicleWheel:
		worn["wheel_mass"] = float(pd.get("mass", m.part_mass)) + (0.0 if bool(pd.get("tyre", true)) else 7.0)
		if bool(pd.get("tyre_fixed", false)):
			worn["wheel_title"] = str(pd.get("title", "Wheel"))
		if int(pd.get("fez", -1)) != 0 and str(pd.get("cap_mat", "")) != "":
			worn["cap_mat"] = str(pd.cap_mat)
		if int(pd.get("fez", -1)) > 0:
			worn["cap_side"] = _cap_side(m, null)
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
	get_tree().call_group(STUCK, &"part_moved", part, m, _look_xf(m))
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
	l.layers = Layers.R_NO_PROBE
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
				m.set_meta(&"part_vary", str(states[i][6].get("vary", "")))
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
			_set_cap(m, int(states[i][5]) if on else -1, sound)
		if m is VehicleWheel and on:
			_wheel_changed(m as VehicleWheel, fresh)

	for m in fitted:
		var from: Transform3D = m.get_meta(&"glide_from", Transform3D())
		if not m.has_meta(&"glide_from"):
			from = m.transform
			var out: = from.origin - _body_box.get_center()
			out.y = 0.0
			if out.length() > 0.01:
				from.origin += out.normalized() * 0.6
		elif m is VehicleWheel:
			from *= _look_xf(m).affine_inverse()
		m.remove_meta(&"glide_from")
		_Glide.fly(m, VehicleMount.shown_geometry(m), global_transform * from)
	weigh_parts()
	sleeping = false
	_rest_t = 0.0



static func tyre_grip(w: VehicleWheel) -> float:
	if w.has_meta(&"no_tyre"):
		return 1.0 - bare_loss
	return 1.0 - worn_loss * clampf(w.tyre_wear, 0.0, 1.0)



func _look_done(_m: VehicleMount) -> void :
	pass



func _worn_mass(m: VehicleMount) -> float:
	return m.part_mass



func _place_mass(m: VehicleMount) -> float:
	return m.part_mass





var _built_without: = 0.0

func _missing_kg() -> float:
	var kg: = 0.0
	for m in mounts:
		kg += _place_mass(m) - (_worn_mass(m) if m.mounted else 0.0)
	return kg



func weigh_parts() -> void :
	mass = maxf(base_mass + _built_without - _missing_kg(), base_mass * 0.3)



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
				_look_done(m)
				if m.has_meta(&"engine"):
					_engine_changed(m)
				if m is VehicleWheel:
					if m.has_meta(&"no_tyre"):
						_set_tyre(m as VehicleWheel, false)
					_set_cap(m, int(m.get_meta(&"fez_state", -1)), false)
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
		if VehiclePart.is_tyre(g) and not g.has_meta(&"look_hidden"):
			(g as Node3D).visible = on
	if not on:
		w.tyre_wear = 1.0
	else:
		w.tyre_wear = 0.0




func _wheel_changed(_w: VehicleWheel, _fresh: bool) -> void :
	pass




func _set_cap(w: VehicleMount, state: int, live: bool) -> void :
	var root: = _wheel_root(w)
	var load_: Dictionary = w.get_meta(&"part_load", {})
	var key: = [state, root.get_instance_id(), int(load_.get("cap_side", w.wheel_side())), str(load_.get("cap_mat", "")) if state > 0 else ""]
	if key == w.get_meta(&"cap_key", []) or (state == -1 and not w.has_meta(&"cap_key")):
		return
	w.set_meta(&"cap_key", key)
	w.set_meta(&"fez_state", state)
	_Glide.finish(w)
	var own: = false
	for g in VehiclePart.cap_meshes(w):
		if g.has_meta(&"fez_made"):
			g.get_parent().remove_child(g)
			g.queue_free()
			continue
		if root != w and not root.is_ancestor_of(g):
			continue
		if state == -1 or VehiclePart.cap_kind(g) == state:
			if g.has_meta(&"cap_off"):
				g.visible = true
				g.remove_meta(&"cap_off")
			own = true
			if live and state > 0 and ResourceLoader.exists(key[3]):
				VehiclePart.wear_cap(g as MeshInstance3D, key[3])
				_cap_worn(w, g as MeshInstance3D)
		elif g.visible:
			g.visible = false
			g.set_meta(&"cap_off", true)
	if state > 0 and not own:
		var out: = Vector3(key[2] if key[2] != 0 else -1, 0, 0)
		var hub: Node3D = (w as VehicleWheel).hub if w is VehicleWheel else null
		var hb: = VehicleMount._bounds_in(hub, hub, []) if hub and is_instance_valid(hub) else AABB()
		if root == w:
			VehiclePart.add_cap(w, out, state, key[3], hb)
		else:
			var inv: = root.transform.affine_inverse()
			VehiclePart.add_cap(root, inv.basis * out, state, key[3], inv * hb if hb.size != Vector3.ZERO else hb)



func _cap_worn(_w: VehicleMount, _g: MeshInstance3D) -> void :
	pass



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








const HANDS_NEAR: = 1.5


var _through: = {}
var _through_seq: = -1

func _through_breakables() -> void :
	if not _remote:
		for id: int in _through:
			var bv: Variant = _through[id]
			if is_instance_valid(bv):
				remove_collision_exception_with(bv as Node)
		_through.clear()
		_through_seq = -1
		return
	if _through_seq == PhysicsUtil.car_breaks_seq or not is_inside_tree():
		return
	_through_seq = PhysicsUtil.car_breaks_seq
	for id: int in _through.keys():
		if not is_instance_valid(_through[id]):
			_through.erase(id)
	for b in get_tree().get_nodes_in_group(PhysicsUtil.CAR_BREAKS):
		if b is StaticBody3D and not _through.has(b.get_instance_id()):
			PhysicsUtil.let_past(self, b)
			_through[b.get_instance_id()] = b


func _unmoved_by_things() -> void :
	if has_meta(&"held_through"):
		return
	if _remote or not _through.is_empty():
		_through_breakables()


	if continuous_cd == _remote:
		continuous_cd = not _remote
	if can_be_picked_up:
		return
	var want: = collision_mask | Layers.PROPS
	if _remote or _in_hands_near() or _no_stand_near():
		want &= ~ Layers.PROPS


	var ent: = get_node_or_null(^"NetEntity") if _remote else null
	if ent and ent.has_method("is_giving") and not ent.call("is_giving"):
		want &= ~ Layers.WORLD
	else:
		want |= Layers.WORLD
	if want != collision_mask:
		collision_mask = want


func _in_hands_near() -> bool:
	if PhysicsUtil.in_hands.is_empty() or not is_inside_tree():
		return false
	var near: = _body_box.grow(HANDS_NEAR)
	var inv: = global_transform.affine_inverse()
	for id: int in PhysicsUtil.in_hands.keys():
		var bv: Variant = PhysicsUtil.in_hands[id]
		if not is_instance_valid(bv):
			PhysicsUtil.in_hands.erase(id)
			continue
		var b: = bv as RigidBody3D
		if b == self or not b.is_inside_tree() or not near.has_point(inv * b.global_position):
			continue

		var who: Variant = b.get_meta(&"carried_by") if b.has_meta(&"carried_by") else (b.get_meta(&"held_by_other") if b.has_meta(&"held_by_other") else null)
		if is_instance_valid(who) and who is Node3D and seat_of(who as Node3D) >= 0:
			continue
		return true
	return false




func _no_stand_near() -> bool:
	if PhysicsUtil.no_stand.is_empty() or not is_inside_tree():
		return false
	var near: = _body_box.grow(1.0 + linear_velocity.length() * 0.05)
	var inv: = global_transform.affine_inverse()
	for id: int in PhysicsUtil.no_stand:
		if _in_cargo.has(id):
			continue
		var bv: Variant = PhysicsUtil.no_stand[id]
		if is_instance_valid(bv) and (bv as Node3D).is_inside_tree() and near.has_point(inv * (bv as Node3D).global_position):
			return true
	return false



func set_remote(remote: bool) -> void :
	_remote = remote
	_unmoved_by_things()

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
	for m in own_mirrors():
		mir.append(m.get_net_state())
	var wl: = PackedFloat32Array()
	for w in wheels:
		var sg: = -1.0 if throttle_input < -0.05 else 1.0
		wl.append(snappedf(w.slip, 0.05))
		wl.append(snappedf(maxf(w.slip, w.wheelspin) * sg, 0.05))
	return [snappedf(steer, 0.001), lights_on, horn_on, open, follow, mir, _seat_version, _ids_of(occupants), 
		_mount_version, mount_states(), [wl, burnout, snappedf(handbrake_force, 0.01), snappedf(_switch_soft, 0.01) if _switch_told > 0.0 else 0.0]]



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
	var own_m: = own_mirrors()
	for i in mini(mir.size(), own_m.size()):
		own_m[i].apply_net_state(mir[i])
	if x.size() >= 11 and x[10] is Array and (x[10] as Array).size() >= 3:
		_net_wheels = x[10][0]
		_net_burnout = bool(x[10][1])
		if _remote and (x[10] as Array).size() >= 4 and float(x[10][3]) > 0.0:
			_switch_soft = float(x[10][3])
			_switched = SWITCH_TOLD
		if _remote:
			burnout = _net_burnout
			if now > int(_held_until.get("handbrake", 0)):
				handbrake_force = float(x[10][2])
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
	var names: = []
	var scene: = get_tree().current_scene
	for ch in occupants:



		var mine: = is_instance_valid(ch) and scene and not bool(ch.get("remote"))
		var sid: = str(ch.get("save_id")) if mine and "save_id" in ch else ""
		who.append((sid if sid != "" else str(scene.get_path_to(ch))) if mine else "")
		names.append(_player_name(ch) if is_instance_valid(ch) and not mine else "")

	var still: = _load_asleep if _load_hold > 0.0 else sleeping
	var vel: Vector3 = _load_vel[0] if _load_hold > 0.0 else linear_velocity
	var turn: Vector3 = _load_vel[1] if _load_hold > 0.0 else angular_velocity
	return {steer = steer if steer_stays else 0.0, position = FloatingOrigin.to_world_of(self, global_position), 
		rotation = global_basis.get_rotation_quaternion(), velocity = Vector3.ZERO if still else vel, 
		spin = Vector3.ZERO if still else turn, asleep = still, lights = lights_on, openings = open, seats = who, seat_names = names, parts = mount_states(), 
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
	_load_waited = 0.0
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
	_keep_seats(data.get("seat_names", []))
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


func _player_name(ch: Node) -> String:
	var net: = _net()
	var ent: Node = net.entity_of(ch) if net and net.is_online() else null
	return str(net.player_name_of(ent.player_peer)) if ent and ent.player_peer != 0 else ""


var _seats_kept: = {}




func _keep_seats(names: Array) -> void :
	_seats_kept.clear()
	var net: = _net()
	if not names.is_empty() and str(names[0]) != "":
		_load_vel = [Vector3.ZERO, Vector3.ZERO]
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
	if net == null or not net.is_hosting():
		return
	for peer: int in net.players:
		var i: = names.find(net.player_name_of(peer))
		if peer != net.my_id() and i >= 0:
			_seats_kept[net.player_name_of(peer)] = i
	if not _seats_kept.is_empty() and not net.welcomed.is_connected(_seat_back):
		net.welcomed.connect(_seat_back)


func _seat_back(peer: int) -> void :
	var net: = _net()
	var who: String = net.player_name_of(peer)
	if not _seats_kept.has(who):
		return
	var i: int = _seats_kept[who]
	_seats_kept.erase(who)
	var ch: = net.player_node(peer) as Node3D
	if ch and i < seats.size() and not is_instance_valid(occupants[i]):
		server_set_seat(ch, i)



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
