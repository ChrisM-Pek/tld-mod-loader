extends Node

















const OFFSET_BACK: = 0.005
const ANGULAR_DRAG: = 2.0
const GRAVITY: = 9.81
const REST_W: = 0.003

var body: RigidBody3D


var target_path: = ""
var point: = Vector3.ZERO
var attached: = false

var rigid: = false



var sits: = false


var flat: = true


var on_mirror: = true
const SNAP_FLAT: = 0
const SNAP_CLOSEST: = 1
const SNAP_ORIGIN: = 2


var hang_at: = Vector3.ZERO





var _far: PhysicsBody3D = null
var _copies: Array[CollisionShape3D] = []
var _stepped: = -1
var _drew: = -1
const GLIDE: = preload("res://addons/alapok_vehicle/vehicle_glide.gd")
const LIGHT: = 100.0

var _target: Node3D = null

var _back_was: Variant = null
var _copies_turn: = Transform3D.IDENTITY



var _part: VehicleMount = null


var _on_tap: Node3D = null
var _tap_at: = Vector3.ZERO
var _tap_was: = Transform3D.IDENTITY
var _tap_look: = 0.0
var _com: = Vector3(0, -0.1, 0)
var _w: = Vector3.ZERO
var _pivot_v: = Vector3.ZERO
var _pivot_was: = Vector3.INF
var _pivot_known: = false
var _layers: = 0
var _mask: = 0
var _local_basis: = Basis()
var _basis_was: = Basis()
var _basis: = Basis()
# Attach Everything (v1.3.2) : suivi lisse des cibles non interpolees (ouvrants / VehicleOpening).
var _anchor_loc_prev: = Transform3D()
var _anchor_loc_now: = Transform3D()
var _anchor_loc_ok: = false
# Attach Everything (v1.3.3) : l'etat avant l'attache (metas cargo/parking) pour les restaurer au detachement.
var _had_no_cargo: = false
var _had_never_parked: = false


func _init() -> void :
	name = &"Attachable"


func _ready() -> void :
	body = get_parent() as RigidBody3D
	add_to_group(&"saveable")
	add_to_group(&"tld_attachable")
	add_to_group(&"origin_shift")
	process_physics_priority = 100
	process_priority = 50
	set_process(attached and target_path != "")
	var net: = get_node_or_null(^"/root/Net")
	if net and net.has_signal(&"player_joined"):
		net.connect(&"player_joined", _on_joined)
	if body:
		var box: = AABB()
		var first: = true
		for m in body.find_children("*", "MeshInstance3D", true, false):
			var mi: = m as MeshInstance3D
			var b: = _rel(mi) * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
		if not first and box.get_center().length() > 0.01:
			_com = box.get_center()



func attach_to(on: Node3D, at: Vector3, normal: Vector3, snap: = -1, hit: = {}) -> void :
	var p: = at + normal.normalized() * OFFSET_BACK
	if snap < 0:
		snap = SNAP_FLAT if flat else SNAP_CLOSEST
	if sits and snap != SNAP_FLAT:
		hang_at = _underside()
		var o: = at if snap == SNAP_ORIGIN else body.global_position + _to_touch(at, hit)
		p = o + body.global_basis.orthonormalized() * hang_at
	elif rigid and not sits and normal.length() > 0.001:
		p = at - _foremost( - normal.normalized())
	var path: = ""
	var local: = FloatingOrigin.to_world_of(body, p)
	if (on is RigidBody3D or on is AnimatableBody3D or on is VehicleMount) and is_instance_valid(on):
		path = str(get_tree().current_scene.get_path_to(on))
		local = _frame_of(on).affine_inverse() * p
	var b: = body.global_basis.orthonormalized()
	if sits and snap == SNAP_FLAT and normal.length() > 0.001:

		var up: = normal.normalized()
		var fwd: = (b.z - up * b.z.dot(up))
		if fwd.length() < 0.1:
			fwd = (b.x - up * b.x.dot(up)).cross(up)
		fwd = fwd.normalized()
		b = Basis(up.cross(fwd).normalized(), up, fwd).orthonormalized()
		hang_at = _underside()
	_attach(path, local, b)
	_say_stuck()
	if _online():
		_attach_remote.rpc(path, local, b, _local_basis)




@rpc("any_peer", "call_remote", "reliable")
func _attach_remote(path: String, local: Vector3, b: Basis, turned: Basis) -> void :
	_attach(path, local, b)
	if attached and rigid:
		_local_basis = turned
		_link()



func _say_stuck() -> void :
	if sits:
		print("[stuck] %s on %s: %d shape(s) there" % [body.name, target_path if target_path != "" else "the world", _copies.size()])





func part_moved(from: Node3D, to: Node3D, shift: Transform3D) -> void :
	if not attached or not is_instance_valid(to) or (_part != from and _target != from):
		return
	var local: = shift.basis * _local_basis
	if local.determinant() < 0.0:
		local[_even_axis()] *= -1.0
	var b: = (_frame_of(to).basis * local).orthonormalized() if rigid else _basis
	var was: = body.global_transform
	_attach(str(get_tree().current_scene.get_path_to(to)), shift * point, b)
	GLIDE.fly(body, VehicleMount.shown_geometry(body), was)
	if _online():
		_attach_remote.rpc(target_path, point, b, _local_basis)



func _even_axis() -> int:
	var mid: = Vector3.ZERO
	for cs: CollisionShape3D in _own_shapes():
		mid += cs.position
	return mid.abs().min_axis_index()




static func _frame_of(on: Node3D) -> Transform3D:
	var m: = on as VehicleMount
	return on.global_transform if m == null or m.vehicle == null else m.vehicle.global_transform * _part_xf(m)


static func _part_xf(m: VehicleMount) -> Transform3D:
	return Transform3D(m.transform.basis.orthonormalized(), m.transform.origin)



func _in_frame(at: Transform3D, drawn: = false) -> Transform3D:
	return at * _part_xf(_part) if is_instance_valid(_part) else at * _swung(drawn)



func _swung(drawn: = false) -> Transform3D:
	var v: = _target as Vehicle if is_instance_valid(_target) else null
	if v == null or is_instance_valid(_part):
		return Transform3D.IDENTITY
	if _back_was == null:
		if v.part_of(point) != 1:
			return Transform3D.IDENTITY
		_back_was = v.part_xf(1)
	return v.part_xf(1, drawn) * (_back_was as Transform3D).affine_inverse()



func _swing_copies() -> void :
	if _copies.is_empty() or not _bottom() is Vehicle:
		return
	var a: Node = self
	for i in 200:
		var u: Node = a.call("_under")
		if u == null:
			break
		a = u
	var now: Transform3D = a.call("_swung")
	if now.basis.x.distance_to(_copies_turn.basis.x) < 0.017 and not (now == Transform3D.IDENTITY and now != _copies_turn):
		return
	var by: = now * _copies_turn.affine_inverse()
	_copies_turn = now
	for c in _copies:
		if is_instance_valid(c):
			c.transform = by * c.transform




func _find(path: String) -> Node3D:
	_part = null
	if path == "":
		return null
	var n: = get_tree().current_scene.get_node_or_null(path) as Node3D
	if not _on_part.is_empty() and ( not n is VehiclePart or str(n.get("part_type")) != str(_on_part[0])):
		n = null
		var near: = 0.5
		for o in get_tree().get_nodes_in_group(&"vehicle_part"):
			if o is VehiclePart and not o.is_queued_for_deletion() and str(o.get("part_type")) == str(_on_part[0]):
				var d: = FloatingOrigin.to_world_of(o, (o as Node3D).global_position).distance_to(_on_part[1])
				if d < near:
					near = d
					n = o
		if n:
			target_path = str(get_tree().current_scene.get_path_to(n))
	if n:
		_on_part = []
	if n is VehicleMount:
		_part = n
		return (n as VehicleMount).vehicle
	return n


func _attach(path: String, local: Vector3, b: Basis) -> void :
	if body == null:
		return
	if path.contains("SDAnchor_") and get_tree().current_scene.get_node_or_null(path) == null:


		if attached:
			_detach()
		return
	var was_on: = _target if attached and is_instance_valid(_target) else null
	target_path = path
	point = local
	_back_was = null
	_target = _find(path)
	if sits and was_on != _target and was_on is PhysicsBody3D:
		_touch_again(was_on as PhysicsBody3D)
	if _target and str(_target.name).begins_with("SDAnchor_"):
		if not has_meta(&"home"):
			set_meta(&"home", path)
		_target.set_meta(&"sd", body)

	var ent: = body.get_node_or_null(^"NetEntity")
	if ent and ent.has_method("end_shown"):
		ent.call("end_shown")
	if not attached:
		_layers = body.collision_layer
		_mask = body.collision_mask



		if body.has_meta(&"cargo_mask"):
			_mask = int(body.get_meta(&"cargo_mask"))
			body.remove_meta(&"cargo_mask")
	attached = true
	body.set_meta(&"stuck_here", true)
	_w = Vector3.ZERO
	_pivot_was = Vector3.INF
	_pivot_known = false
	body.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	body.freeze = true
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.set_meta(&"carry_frozen", true)
	body.set_meta(&"carry_layers", [_layers if _layers != 0 else Layers.PROPS | Layers.INTERACT, 
		_mask if _mask != 0 else Layers.WORLD | Layers.PROPS | Layers.CHARACTERS | Layers.VEHICLES])
	if _target:
		body.set_meta(&"attached_to", _target)
	if sits:
		body.collision_layer = _layers if _layers != 0 else Layers.PROPS | Layers.INTERACT
		hang_at = _underside()
		if _target is PhysicsBody3D:
			_keep_off(_target as PhysicsBody3D)
		elif _target != null:
			_keep_off_anchor(_target)
	else:
		body.collision_layer = Layers.INTERACT
	body.collision_mask = 0
	_basis = b
	_basis_was = b
	_find_tap()
	_anchor_loc_ok = false
	set_process(path != "")
	body.global_transform = _placed(b, _pivot())
	body.reset_physics_interpolation()
	if rigid:
		_local_basis = _in_frame(_target.global_transform).basis.orthonormalized().inverse() * b if _target and is_instance_valid(_target) else b
	if has_meta(&"home") and str(get_meta(&"home")) == path and not has_meta(&"home_point"):
		set_meta(&"home_point", local)
		set_meta(&"home_basis", _local_basis)
	_had_no_cargo = body.has_meta(&"no_cargo")
	_had_never_parked = body.has_meta(&"never_parked")
	body.set_meta(&"no_cargo", true)
	body.set_meta(&"never_parked", true)
	_link()
	if sits:
		_with_it()
	_tell_body()



func _find_tap() -> void :
	_on_tap = null
	_tap_look = 1.0
	if sits or (target_path != "" and not is_instance_valid(_target)):
		return
	var at: = _pivot()
	for t in get_tree().get_nodes_in_group(&"tld_tap"):
		var n: = t.call("mover_at", at) as Node3D
		if n:
			_on_tap = n
			_tap_at = n.global_transform.affine_inverse() * at
			_tap_was = n.transform
			return



func _go_with_tap(dt: float) -> void :
	if not is_instance_valid(_on_tap) or not _on_tap.is_inside_tree():
		_tap_look -= dt
		if _tap_look <= 0.0:
			_find_tap()
		return
	var now: = _on_tap.transform
	if now == _tap_was:
		return
	var up: = (_on_tap.get_parent() as Node3D).global_basis.orthonormalized()
	var by: = (up * (now.basis * _tap_was.basis.inverse()) * up.inverse()).orthonormalized()
	_tap_was = now
	var at: = _on_tap.global_transform * _tap_at
	if target_path != "" and is_instance_valid(_target):
		var fr: = _in_frame(_target.global_transform)
		point = fr.affine_inverse() * at
		var fb: = fr.basis.orthonormalized()
		by = fb.inverse() * by * fb if rigid else by
	else:
		point = FloatingOrigin.to_world_of(body, at)
	if rigid:
		_local_basis = (by * _local_basis).orthonormalized()
	elif _on_tap.name == &"Cso":
		_basis = (by * _basis).orthonormalized()


const SUNK: = 0.004



func _foremost(way: Vector3) -> Vector3:
	var out: = Vector3.ZERO
	var most: = - INF
	for g in VehicleMount.shown_geometry(body):
		var mi: = g as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for v in mi.mesh.get_faces():
			var p: = mi.global_transform * v - body.global_position
			if p.dot(way) > most:
				most = p.dot(way)
				out = p
	return out - way * SUNK if most > - INF else out




func _to_touch(at: Vector3, hit: Dictionary) -> Vector3:
	var near: = Vector3.INF
	for cs in _own_shapes():
		var c: = _closest(cs.shape, body.global_transform * cs.transform, at)
		if near == Vector3.INF or c.distance_to(at) < near.distance_to(at):
			near = c
	if near == Vector3.INF:
		return at - body.global_position
	var co: = hit.get("collider") as CollisionObject3D
	if co and hit.has("shape"):
		var cs: = co.shape_owner_get_owner(co.shape_find_owner(int(hit.shape))) as CollisionShape3D
		if cs and cs.shape is BoxShape3D:
			return _closest(cs.shape, cs.global_transform, near) - near
	return at - near



static func _closest(shape: Shape3D, xf: Transform3D, p: Vector3) -> Vector3:
	var l: = xf.affine_inverse() * p
	if shape is BoxShape3D:
		var h: = (shape as BoxShape3D).size * 0.5
		return xf * l.clamp( - h, h)
	var best: = Vector3.INF
	var f: = shape.get_debug_mesh().get_faces()
	for i in range(0, f.size() - 2, 3):
		var t: = [f[i], f[i + 1], f[i + 2]]
		var n: = (t[1] - t[0] as Vector3).cross(t[2] - t[0])
		var tries: Array[Vector3] = []
		if n.length_squared() > 1e-14:
			n = n.normalized()
			var on: Vector3 = l - n * (l - (t[0] as Vector3)).dot(n)
			if Geometry3D.ray_intersects_triangle(on + n, - n, t[0], t[1], t[2]) != null:
				tries.append(on)
		for k in 3:
			tries.append(Geometry3D.get_closest_point_to_segment(l, t[k], t[(k + 1) % 3]))
		for c in tries:
			if best == Vector3.INF or c.distance_squared_to(l) < best.distance_squared_to(l):
				best = c
	return xf * best if best != Vector3.INF else xf.origin


func _own_shapes() -> Array[CollisionShape3D]:
	var out: Array[CollisionShape3D] = []
	for c in body.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape != null and not c.has_meta(&"stuck_copy"):
			out.append(c)
	return out



func _under() -> Node:
	if not attached or target_path == "" or not is_instance_valid(_target):
		return null
	var a: = _target.get_node_or_null(^"Attachable")
	return a if a and a != self and a.get("sits") == true and bool(a.get("attached")) else null



func stuck_on_it(out: Array = []) -> Array:
	if not is_inside_tree():
		return out
	for a in get_tree().get_nodes_in_group(&"tld_attachable"):
		if a != self and not a in out and a.get("attached") == true and is_instance_valid(a.get("_target")) and a.get("_target") == body:
			out.append(a)
			a.call("stuck_on_it", out)
	return out



func _bottom() -> Node3D:
	var a: Node = self
	for i in 200:
		var u: Node = a.call("_under")
		if u == null:
			break
		a = u
	if str(a.get("target_path")) == "":
		return a.get("body") as Node3D
	return a.get("_target") as Node3D if is_instance_valid(a.get("_target")) else null



func _bottom_part() -> VehicleMount:
	var a: Node = self
	for i in 200:
		var u: Node = a.call("_under")
		if u == null:
			break
		a = u
	var m: Variant = a.get("_part")
	return m as VehicleMount if is_instance_valid(m) else null


func _to_bottom() -> Transform3D:
	var own: = Transform3D(_local_basis, point - _local_basis * hang_at)
	var u: = _under()
	return (u.call("_to_bottom") as Transform3D) * own if u and str(u.get("target_path")) != "" else own



func _link_as(turned: Basis) -> void :
	_local_basis = turned
	_link()



func _link(deep: = 0) -> void :
	if not sits or body == null or not is_inside_tree() or deep > 200:
		return
	_unlink()
	var b: = _bottom() if attached and target_path != "" else null
	if b and b != body:
		if b != _target and b is PhysicsBody3D:
			_far = b as PhysicsBody3D
			_keep_off(_far)
		var a: = b.get_node_or_null(^"Attachable")
		if b is RigidBody3D and (b is Vehicle or (b as RigidBody3D).mass < LIGHT) and not (a and bool(a.get("attached"))):
			var rel: = _to_bottom()
			var part: = _bottom_part()
			_copies_turn = Transform3D.IDENTITY
			b.set_meta(&"stuck_shapes", true)
			for cs in _own_shapes():
				var c: = CollisionShape3D.new()
				c.name = "Stuck_" + str(body.name) + "_" + str(cs.name)
				c.shape = cs.shape
				c.set_meta(&"stuck_copy", true)
				c.disabled = _own_off(b)

				c.transform = rel * cs.transform * Transform3D(Basis.from_scale(Vector3.ONE * 0.98), Vector3.ZERO) if not cs.shape is BoxShape3D else rel * cs.transform
				if cs.shape is BoxShape3D:
					var bs: = BoxShape3D.new()
					bs.size = ((cs.shape as BoxShape3D).size - Vector3.ONE * 0.004).max(Vector3.ONE * 0.004)
					c.shape = bs
				if part:
					part.stuck_shapes.append([c, c.transform])
					c.transform = _part_xf(part) * c.transform
					c.disabled = not part.mounted
				b.add_child(c)
				_copies.append(c)
	for n in get_tree().get_nodes_in_group(&"tld_attachable"):
		if n != self and n.get("attached") == true and n.get("sits") == true and is_instance_valid(n.get("_target")) and n.get("_target") == body:
			n.call("_link", deep + 1)




func _drop_copies() -> void :
	for c in _copies:
		if is_instance_valid(c):
			c.queue_free()
			c.disabled = true
	_copies.clear()


func _exit_tree() -> void :
	_drop_copies()


func _enter_tree() -> void :
	if attached:
		_link.call_deferred()


func _unlink() -> void :
	_drop_copies()
	if _far != null and is_instance_valid(_far):
		var was: = _far
		_far = null
		if _simulated_here():
			_touch_again(was)
		else:
			get_tree().create_timer(APART_TIME, true, true).timeout.connect(_touch_again_later.bind(weakref(was)))
	_far = null



static func _own_off(b: Node) -> bool:
	return b.has_meta(&"no_touch")



func _with_it() -> void :
	if target_path == "" or _target == null or _target is Vehicle:
		return
	var b: = _bottom()
	if b == null:
		return
	var in_hand: = b.has_meta(&"carried_by") or b.has_meta(&"held_by_other")
	var seen: = b.visible
	if body.visible != seen:
		body.visible = seen

	var want: = 0 if not seen else (Layers.INTERACT if in_hand or b is VehiclePart else (_layers if _layers != 0 else Layers.PROPS | Layers.INTERACT))
	if body.collision_layer != want:
		body.collision_layer = want



func detach() -> void :
	if not attached:
		return
	_detach()
	if _online():
		_detach_remote.rpc()


@rpc("any_peer", "call_remote", "reliable")
func _detach_remote() -> void :
	_detach()


func _detach() -> void :
	for m in [&"home", &"home_point", &"home_basis"]:
		if has_meta(m):
			remove_meta(m)
	if sits and body and not body.visible and is_instance_valid(_target) == false:
		body.visible = true
	attached = false
	_anchor_loc_ok = false
	target_path = ""
	set_process(false)
	_draw_by_hand(false)
	if sits and body and _target != null and is_instance_valid(_target):
		if _simulated_here():
			_touch_again(_target)
		else:


			get_tree().create_timer(APART_TIME, true, true).timeout.connect(_touch_again_later.bind(weakref(_target)))
	_target = null
	_on_tap = null
	_part = null
	_on_part = []
	if body:
		body.remove_meta(&"carry_frozen")
		body.remove_meta(&"attached_to")
		body.remove_meta(&"stuck_here")
		body.remove_meta(&"carry_layers")
		if not _had_no_cargo:
			body.remove_meta(&"no_cargo")
		if not _had_never_parked:
			body.remove_meta(&"never_parked")
		if body.has_meta(&"carried_by") and bool(body.get_meta(&"carried_fixed", false)):


			body.collision_layer = 0
			body.collision_mask = 0
		else:
			body.collision_layer = _layers if _layers != 0 else Layers.PROPS | Layers.INTERACT
			body.collision_mask = _mask if _mask != 0 else Layers.WORLD | Layers.PROPS | Layers.CHARACTERS | Layers.VEHICLES
		if not bool(body.get_meta(&"carried_fixed", false)):
			body.freeze = false
			body.sleeping = false
	_link()
	_tell_body()



func _tell_body() -> void :
	if body:
		for c in body.get_children():
			if c.has_method("hung_changed"):
				c.call("hung_changed")



func turn_over() -> void :
	if not attached or (target_path != "" and not _simulated_here()):
		return
	_basis = (_basis * Basis(Vector3.RIGHT, PI)).orthonormalized()
	_basis_was = _basis
	body.global_transform = _placed(_basis, _pivot())
	body.reset_physics_interpolation()


const APART_TIME: = 1.5

# Attach Everything (v1.2.0) : remonte la hiérarchie jusqu'au véhicule porteur (Vehicle)
# s'il existe, pour que ses raycasts de roues/pose et son corps ignorent l'objet attaché.
static func _carrier_vehicle(on: Node) -> Node:
	var n: Node = on
	while n != null:
		if n is Vehicle:
			return n
		n = n.get_parent()
	return null


func _keep_off(on: PhysicsBody3D) -> void :
	PhysicsUtil.let_past(body, on)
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


	var lying: Variant = on.get("_in_cargo")
	if lying is Dictionary and (lying as Dictionary).has(body.get_instance_id()):
		body.set_meta(&"cargo_had_exc", true)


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


# Attach Everything (v1.3.3) : ceinture et bretelles — tant qu'un objet est attache a un vehicule
# (directement ou via un ouvrant), on re-affirme l'exception de collision avec le vehicule et son
# exclusion des raycasts de roues/pose, au cas ou un autre systeme du jeu (cargo, parking, etc.)
# les aurait retires.
func _ignore_vehicle(veh: Node) -> void :
	if veh == null or not (veh is PhysicsBody3D):
		return
	var vb: PhysicsBody3D = veh as PhysicsBody3D
	if not body.get_collision_exceptions().has(vb):
		body.add_collision_exception_with(vb)
	var ex: Variant = veh.get(&"_ray_exclude")
	if ex is Array and not (ex as Array).has(body.get_rid()):
		(ex as Array).append(body.get_rid())


func _keep_off_tick() -> void :
	if _target != null and is_instance_valid(_target):
		var veh: Node = _carrier_vehicle(_target)
		if veh != null:
			_ignore_vehicle(veh)
	if _far != null and is_instance_valid(_far) and _far is PhysicsBody3D:
		if not body.get_collision_exceptions().has(_far):
			body.add_collision_exception_with(_far)
		var fv: Node = _carrier_vehicle(_far)
		if fv != null:
			_ignore_vehicle(fv)
	if not body.freeze:
		body.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		body.freeze = true
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO


func _touch_again(on: Node) -> void :
	# Attach Everything (v1.2.0) : retire l'exclusion des raycasts de roues et l'exception avec le véhicule porteur.
	var veh: Node = _carrier_vehicle(on)
	if veh != null:
		var ex: Variant = veh.get(&"_ray_exclude")
		if ex is Array:
			(ex as Array).erase(body.get_rid())
		if veh != on and veh is PhysicsBody3D:
			body.remove_collision_exception_with(veh as PhysicsBody3D)
	var lying: Variant = on.get("_in_cargo")
	if lying is Dictionary and (lying as Dictionary).has(body.get_instance_id()):
		body.remove_meta(&"cargo_had_exc")
		return
	if on is PhysicsBody3D:
		body.remove_collision_exception_with(on as PhysicsBody3D)


func _touch_again_later(ref: WeakRef) -> void :
	var on: = ref.get_ref() as Node
	if on == null or not is_instance_valid(body) or (attached and (_target == on or _far == on)):
		return
	_touch_again(on)


func _pivot() -> Vector3:
	if target_path == "":
		return FloatingOrigin.to_local_of(body, point)
	if _target and is_instance_valid(_target):
		return _in_frame(_target.global_transform) * point
	return body.global_position



func on_origin_shift(offset: Vector3) -> void :
	if _pivot_was != Vector3.INF:
		_pivot_was -= offset





func _process(_dt: float) -> void :
	if not attached or body == null or target_path == "" or body.has_meta(&"carried_by")\
	or _target == null or not is_instance_valid(_target) or not _target.is_inside_tree():
		return
	if _drew == Engine.get_process_frames():
		return
	_drew = Engine.get_process_frames()
	var under: = _under()
	if under:
		under.call("_process", _dt)
	_draw_by_hand(true)

	var on: Transform3D = _render_target_xf()
	on = _in_frame(on, true)
	var b: = on.basis.orthonormalized() * _local_basis if rigid\
	else _basis_was.slerp(_basis, Engine.get_physics_interpolation_fraction())
	body.global_transform = _placed(b, on * point)




func _draw_by_hand(on: bool) -> void :
	if body == null or on == body.has_meta(&"own_interp"):
		return
	if on:
		body.set_meta(&"own_interp", body.physics_interpolation_mode)
		body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		return
	var was: int = body.get_meta(&"own_interp")
	body.remove_meta(&"own_interp")
	body.remove_meta(&"attached_rel")
	if not (body.has_meta(&"carried_by") and bool(body.get_meta(&"carried_fixed", false))):
		FloatingOrigin.smooth_again(body, was)
		body.reset_physics_interpolation()


func _physics_process(dt: float) -> void :
	if not attached or body == null or _stepped == Engine.get_physics_frames():
		return
	_stepped = Engine.get_physics_frames()
	if _air_look > 0.0:
		_air_look -= dt
		if _down_in_car():
			return
	var under: = _under()
	if under:
		under.call("_physics_process", dt)
	if body.has_meta(&"carried_by"):
		detach()
		return
	if target_path != "" and (_target == null or not is_instance_valid(_target) or not _target.is_inside_tree()):
		_target = _find(target_path)
		if _target == null:


			if _target_away():
				return
			if _load_grace > 0.0:
				_load_grace -= dt
				return
		if _target:
			_load_grace = 0.0
			body.set_meta(&"attached_to", _target)
			if sits and _target is PhysicsBody3D:
				_keep_off(_target as PhysicsBody3D)
			elif sits:
				_keep_off_anchor(_target)
			_link.call_deferred()
		if _target == null:


			var home: = get_tree().current_scene.get_node_or_null(str(get_meta(&"home", ""))) as Node3D if has_meta(&"home") else null
			if home and home.is_visible_in_tree():
				_attach(str(get_meta(&"home")), get_meta(&"home_point", Vector3.ZERO) as Vector3, body.global_basis)
				_local_basis = get_meta(&"home_basis", _local_basis) as Basis
				return
			if _online() and not Net.is_hosting():
				return
			detach()
			return
	if _part != null and ( not is_instance_valid(_part) or not _part.mounted) and ( not _online() or Net.is_hosting()):
		if _load_grace > 0.0:
			_load_grace -= dt
		else:
			detach()
			return
	_go_with_tap(dt)


	var tx: Variant = (_target as Node).call("predicted_xf", dt) if target_path != "" and _target and is_instance_valid(_target) and _target.has_method("predicted_xf") else null
	if rigid:
		_keep_off_tick()
		var fr: = _in_frame(tx if tx is Transform3D else _target.global_transform) if _target and is_instance_valid(_target) else Transform3D()
		var at: = fr * point if _target and is_instance_valid(_target) else _pivot()
		var tb: = fr.basis.orthonormalized() * _local_basis
		body.global_transform = _placed(tb, at)
		if sits:
			_with_it()
			_swing_copies()
		_keep_rel(tx)
		_anchor_track()
		return
	var pivot: = _in_frame(tx) * point if tx is Transform3D else _pivot()

	var acc: = Vector3.ZERO
	var on_tap: = is_instance_valid(_on_tap)
	if (target_path != "" or on_tap) and _pivot_was != Vector3.INF and dt > 0.0:
		var v: = (pivot - _pivot_was) / dt
		if on_tap or _someone_elses(_target):
			v = _pivot_v.lerp(v, 1.0 - exp( - dt / COPY_SMOOTH)) if _pivot_known else v
		if not _pivot_known:
			_pivot_v = v
		_pivot_known = true
		acc = (v - _pivot_v) / dt
		_pivot_v = v
	_pivot_was = pivot
	acc = acc.limit_length(60.0)
	var b: = _basis
	var r: = b * (_com - hang_at)
	var r2: = r.length_squared()
	if r2 > 1e-06:
		var g: = Vector3(0, - GRAVITY, 0) - acc
		var alpha: = r.cross(g) / r2
		_w += alpha * dt
	_w *= 1.0 / (1.0 + ANGULAR_DRAG * dt)
	if _w.length() < REST_W and acc.length_squared() < 0.0001:
		_w = Vector3.ZERO
	if _w.length() > 0.0001:
		b = (Basis(_w.normalized(), _w.length() * dt) * b).orthonormalized()
	_basis_was = _basis
	_basis = b
	body.global_transform = _placed(b, pivot)
	_keep_rel(tx)



func _target_away() -> bool:
	var w: = get_tree().current_scene
	var top: = target_path.get_slice("/", 0)
	var reg: = w.get_node_or_null(NodePath("Items" if top == "Items" else "FarCars"))
	if reg == null:
		return false
	return bool(reg.call("waits", target_path.get_slice("/", 1))) if top == "Items" else bool(reg.call("has_away", top))




func _keep_rel(tx: Variant) -> void :
	if target_path == "" or _target == null or not is_instance_valid(_target):
		return
	var on: Transform3D = tx if tx is Transform3D else _target.global_transform
	body.set_meta(&"attached_rel", on.affine_inverse() * body.global_transform)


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



func _underside() -> Vector3:
	var box: = AABB()
	var first: = true
	for c in body.get_children():
		var cs: = c as CollisionShape3D
		if cs == null or cs.shape == null or (cs.disabled and not _own_off(body)) or cs.has_meta(&"stuck_copy"):
			continue
		var bb: = cs.transform * cs.shape.get_debug_mesh().get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	if first:
		return Vector3.ZERO
	return Vector3(box.get_center().x, box.position.y, box.get_center().z)



func _placed(b: Basis, pivot: Vector3) -> Transform3D:
	return Transform3D(b, pivot - b * hang_at)


const COPY_SMOOTH: = 0.12

static func _someone_elses(on: Node) -> bool:
	var ent: = on.get_node_or_null(^"NetEntity") if is_instance_valid(on) else null
	return ent != null and ent.has_method("is_local_owner") and not bool(ent.call("is_local_owner")) and bool(on.get_node(^"/root/Net").call("is_online"))


func _simulated_here() -> bool:
	var ent: = body.get_node_or_null(^"NetEntity")
	if ent == null or not _online():
		return true
	return bool(ent.call("is_local_owner")) if ent.has_method("is_local_owner") else true


func _rel(n: Node) -> Transform3D:
	var t: = Transform3D.IDENTITY
	var cur: = n
	while cur != null and cur != body:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t



func _on_joined(peer: int) -> void :
	var net: = get_node_or_null(^"/root/Net")
	if net == null or not bool(net.call("is_server")) or not attached:
		return
	for i in 600:
		await get_tree().create_timer(0.1).timeout
		if not is_inside_tree() or not attached:
			return
		var ready: Variant = net.get("_ready_peers")
		if ready is Dictionary and (ready as Dictionary).has(peer):
			break
	var by: = _swung()
	_attach_remote.rpc_id(peer, target_path, by * point, body.global_basis.orthonormalized(), by.basis * _local_basis)


func _online() -> bool:
	var n: = get_node_or_null(^"/root/Net")
	return n != null and bool(n.call("is_online"))




func save_data() -> Dictionary:
	if not attached:
		return {}
	var by: = _swung()
	var d: = {target = target_path, point = by * point, basis = _basis}
	if rigid:
		d["local_basis"] = by.basis * _local_basis
	if is_instance_valid(_target) and _target is VehiclePart:
		d["on_part"] = [str(_target.get("part_type")), FloatingOrigin.to_world_of(_target, _target.global_position)]
	return d


var _on_part: Array = []
var _load_grace: = 0.0

var _air_look: = 0.0




func _down_in_car() -> bool:
	if target_path != "" or sits or rigid or not _simulated_here():
		return false
	var v: = VehicleCargo.vehicle_at(get_tree(), body.global_position)
	if v == null or not v.holds(body.global_position, -0.05) or not v.inside_made():
		return false
	detach()
	body.global_position += Vector3.UP * maxf(0.0, -2.0 * (body.global_basis * _com).y)
	body.reset_physics_interpolation()
	v.call("_find_cargo")
	return true


func load_data(data: Dictionary) -> void :
	if not data.has("point"):
		if attached:
			_detach()
		return
	_load_grace = 15.0
	_air_look = 15.0 if str(data.get("target", "")) == "" else 0.0
	_on_part = data.get("on_part", [])
	_attach.call_deferred(str(data.get("target", "")), data.point as Vector3, 
		data.get("basis", Basis()) as Basis)
	if rigid and data.has("local_basis"):
		_link_as.call_deferred(data.local_basis as Basis)
