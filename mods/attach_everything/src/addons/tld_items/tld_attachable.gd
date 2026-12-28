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
const SNAP_FLAT: = 0
const SNAP_CLOSEST: = 1
const SNAP_ORIGIN: = 2


var hang_at: = Vector3.ZERO




var _far: PhysicsBody3D = null
var _copies: Array[CollisionShape3D] = []
var _stepped: = -1
var _drew: = -1
const LIGHT: = 100.0

var _target: Node3D = null
var _com: = Vector3(0, -0.1, 0)
var _w: = Vector3.ZERO
var _pivot_v: = Vector3.ZERO
var _pivot_was: = Vector3.INF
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
	var path: = ""
	var local: = FloatingOrigin.to_world_of(body, p)
	if (on is RigidBody3D or on is AnimatableBody3D or on is VehicleOpening) and is_instance_valid(on):
		path = str(get_tree().current_scene.get_path_to(on))
		local = on.to_local(p)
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
	if _online():
		_attach_remote.rpc(path, local, b)


@rpc("any_peer", "call_remote", "reliable")
func _attach_remote(path: String, local: Vector3, b: Basis) -> void :
	_attach(path, local, b)


func _attach(path: String, local: Vector3, b: Basis) -> void :
	if body == null:
		return
	if path.contains("SDAnchor_") and get_tree().current_scene.get_node_or_null(path) == null:


		if attached:
			_detach()
		return
	target_path = path
	point = local
	_target = get_tree().current_scene.get_node_or_null(path) as Node3D if path != "" else null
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
	if rigid:
		body.set_meta(&"stuck_here", true)
	_w = Vector3.ZERO
	_pivot_was = Vector3.INF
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
	_anchor_loc_ok = false
	set_process(path != "")
	body.global_transform = _placed(b, _pivot())
	body.reset_physics_interpolation()
	if rigid:
		_local_basis = _target.global_basis.orthonormalized().inverse() * b if _target and is_instance_valid(_target) else b
	if has_meta(&"home") and str(get_meta(&"home")) == path and not has_meta(&"home_point"):
		set_meta(&"home_point", local)
		set_meta(&"home_basis", _local_basis)
	_had_no_cargo = body.has_meta(&"no_cargo")
	_had_never_parked = body.has_meta(&"never_parked")
	body.set_meta(&"no_cargo", true)
	body.set_meta(&"never_parked", true)
	_link()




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


func _to_bottom() -> Transform3D:
	var own: = Transform3D(_local_basis, point - _local_basis * hang_at)
	var u: = _under()
	return (u.call("_to_bottom") as Transform3D) * own if u and str(u.get("target_path")) != "" else own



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
		if b is RigidBody3D and not (b is Vehicle) and (b as RigidBody3D).mass < LIGHT and not (a and bool(a.get("attached"))):
			var rel: = _to_bottom()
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
				b.add_child(c)
				_copies.append(c)
	for n in get_tree().get_nodes_in_group(&"tld_attachable"):
		if n != self and n.get("attached") == true and n.get("sits") == true and is_instance_valid(n.get("_target")) and n.get("_target") == body:
			n.call("_link", deep + 1)


func _unlink() -> void :
	for c in _copies:
		if is_instance_valid(c):
			c.queue_free()
			c.disabled = true
	_copies.clear()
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
	var want: = 0 if not seen else (Layers.INTERACT if in_hand else (_layers if _layers != 0 else Layers.PROPS | Layers.INTERACT))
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
	body.add_collision_exception_with(on)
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
		return _target.to_global(point)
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
	if not rigid and not _simulated_here():
		return
	_draw_by_hand(true)

	var on: Transform3D = _render_target_xf()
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
	var under: = _under()
	if under:
		under.call("_physics_process", dt)
	if body.has_meta(&"carried_by"):
		detach()
		return
	if target_path != "" and (_target == null or not is_instance_valid(_target) or not _target.is_inside_tree()):
		_target = get_tree().current_scene.get_node_or_null(target_path) as Node3D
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


	var tx: Variant = (_target as Node).call("predicted_xf", dt) if target_path != "" and _target and is_instance_valid(_target) and _target.has_method("predicted_xf") else null
	if rigid:
		_keep_off_tick()
		var at: = (tx as Transform3D) * point if tx is Transform3D else _pivot()
		var tb: = ((tx as Transform3D).basis.orthonormalized() if tx is Transform3D else _target.global_basis.orthonormalized()) * _local_basis if _target and is_instance_valid(_target) else _local_basis
		body.global_transform = _placed(tb, at)
		if sits:
			_with_it()
		_keep_rel(tx)
		_anchor_track()
		return
	if not _simulated_here():
		return
	var pivot: = (tx as Transform3D) * point if tx is Transform3D else _pivot()

	var acc: = Vector3.ZERO
	if target_path != "" and _pivot_was != Vector3.INF and dt > 0.0:
		var v: = (pivot - _pivot_was) / dt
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
	_attach_remote.rpc_id(peer, target_path, point, body.global_basis.orthonormalized())


func _online() -> bool:
	var n: = get_node_or_null(^"/root/Net")
	return n != null and bool(n.call("is_online"))




func save_data() -> Dictionary:
	if not attached:
		return {}
	var d: = {target = target_path, point = point, basis = _basis}
	if rigid:
		d["local_basis"] = _local_basis
	return d


var _load_grace: = 0.0

func load_data(data: Dictionary) -> void :
	if not data.has("point"):
		if attached:
			_detach()
		return
	_load_grace = 15.0
	_attach.call_deferred(str(data.get("target", "")), data.point as Vector3, 
		data.get("basis", Basis()) as Basis)
	if rigid and data.has("local_basis"):
		( func() -> void :
			_local_basis = data.local_basis as Basis
			_link()).call_deferred()
