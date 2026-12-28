extends Node






const Controls: = preload("res://addons/tld_items/tld_controls.gd")
const REACH: = 2.2

var player: Node3D



const SNAPS: = ["Flat", "Closest point", "Origin"]
const ATTACHABLE: = preload("res://addons/tld_items/tld_attachable.gd")
var touching: = true
var _snap: = {true: ATTACHABLE.SNAP_FLAT, false: ATTACHABLE.SNAP_CLOSEST}
var _off: RigidBody3D = null


func _ready() -> void :
	Controls.define()



func _building() -> RigidBody3D:
	if not is_instance_valid(player):
		return null
	var h: = _held_attachable()
	return h if h and h.get_node(^"Attachable").get("sits") == true else null


func _on_physics(h: RigidBody3D) -> bool:
	return h != null and not bool(h.get_meta(&"carried_fixed", false))


func _process(_dt: float) -> void :
	var h: = _building()
	if not _on_physics(h):
		h = null
	if _off != null and ( not is_instance_valid(_off) or _off != h or touching):
		_solid(_off, true)
		_off = null
	if h and not touching and _off == null:
		_off = h
		_solid(h, false)


func _solid(b: Variant, on: bool) -> void :
	if not is_instance_valid(b):
		return
	if on:
		b.remove_meta(&"no_touch")
	else:
		b.set_meta(&"no_touch", true)
	for c in b.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).disabled = not on
	(b as RigidBody3D).sleeping = false



func tips() -> PackedStringArray:
	var h: = _building()
	if h == null:
		return []
	var out: PackedStringArray = [Controls.hint("{tld_grab}  Attach")]
	if _on_physics(h):
		out.append(Controls.hint("{tld_reload}  Collision: ") + ("On" if touching else "Off"))
	out.append(Controls.hint("{tld_snap_point}  Snap point: ") + SNAPS[_snap[bool(h.get_node(^"Attachable").get("flat"))]])
	return out


func _switch(event: InputEvent) -> bool:
	var snap: = event.is_action_pressed(Controls.SNAP, false, true)
	if not (snap or event.is_action_pressed(&"tld_reload", false)) or not Core.mouse_should_be_captured():
		return false
	var h: = _building()
	if h == null:
		return false
	if snap:
		var f: = bool(h.get_node(^"Attachable").get("flat"))
		var s: int = int(_snap[f]) + 1
		if s > ATTACHABLE.SNAP_ORIGIN:
			# Attach Everything : le cycle passe toujours par Flat (ex. flat=false : Closest -> Origin -> Flat -> Closest)
			s = ATTACHABLE.SNAP_FLAT
		_snap[f] = s
	elif _on_physics(h):
		touching = not touching
	else:
		return false
	return true


func _input(event: InputEvent) -> void :
	if _switch(event):
		get_viewport().set_input_as_handled()
		return


	if not event.is_action_pressed(&"pick_up", false) or not Core.mouse_should_be_captured():
		return
	if not is_instance_valid(player) or player.get("seat") == null:
		return
	var held: = _held_attachable()
	if held == null:
		return
	var v = player.get("seat").get("vehicle")
	if v == null or not (v is RigidBody3D):
		return
	var m: = _inner_mirror(v as RigidBody3D)
	if m.is_empty():
		return


	var eye: Vector3 = player.call("eye_position") if player.has_method("eye_position") else player.global_position
	var look: Vector3 = - (player.call("look_basis") as Basis).z if player.has_method("look_basis") else Vector3.FORWARD
	var to: Vector3 = (m[0] as Vector3) - eye
	if to.length() > 1.3 or rad_to_deg(look.angle_to(to)) > 14.0:
		return
	get_viewport().set_input_as_handled()
	var it: = player.get_node_or_null(^"Interactor")
	it.call("drop")
	held.global_basis = (v as Node3D).global_basis.orthonormalized()
	held.get_node(^"Attachable").call("attach_to", v, m[0], Vector3.ZERO)


func _held_attachable() -> RigidBody3D:
	var it: = player.get_node_or_null(^"Interactor")
	var h: Variant = it.get("held") if it else null
	var held: RigidBody3D = h if is_instance_valid(h) and h is RigidBody3D else null
	if held == null or held.get_node_or_null(^"Attachable") == null:
		return null
	return held




static func _inner_mirror(v: RigidBody3D) -> Array:
	var best: Node3D = null
	var bx: = INF
	for m in v.get("mirrors") if v.get("mirrors") != null else []:
		if not (m is Node3D) or not is_instance_valid(m):
			continue
		var lx: = absf((v.global_transform.affine_inverse() * (m as Node3D).global_position).x)
		if lx < bx:
			bx = lx
			best = m
	if best == null:


		for n in v.find_children("FrontMirrorRot", "Node3D", true, false):
			var lp: = v.global_transform.affine_inverse() * (n as Node3D).global_position
			if absf(lp.x) < bx and lp.y > 0.3:
				bx = absf(lp.x)
				best = n
	if best == null or bx > 0.35:
		return []


	var meshes: Array = []
	var box: = AABB()
	var first: = true
	for mi: MeshInstance3D in best.find_children("*", "MeshInstance3D", true, false) + ([best] if best is MeshInstance3D else []):
		if str(mi.name).to_lower().contains("holder"):
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		if b.get_center().distance_to(best.global_position) > 0.3:
			continue
		meshes.append(mi)
		box = b if first else box.merge(b)
		first = false
	if first:
		return [best.global_position - v.global_basis.y.normalized() * 0.08]
	var c: = box.get_center()
	var under: = _underside(meshes, Vector3(c.x, box.position.y - 0.5, c.z), box.end.y + 0.1)
	return [under if under != Vector3.INF else Vector3(c.x, box.position.y, c.z)]



static func _underside(meshes: Array, from: Vector3, top: float) -> Vector3:
	var best: = INF
	for mi: MeshInstance3D in meshes:
		if mi.mesh == null:
			continue
		var xf: = mi.global_transform
		var f: = mi.mesh.get_faces()
		for i in range(0, f.size() - 2, 3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(from, Vector3.UP, xf * f[i], xf * f[i + 1], xf * f[i + 2])
			if hit is Vector3 and (hit as Vector3).y < best and (hit as Vector3).y <= top:
				best = (hit as Vector3).y
	return Vector3(from.x, best, from.z) if best < INF else Vector3.INF


func _unhandled_input(event: InputEvent) -> void :
	if not event.is_action_pressed(&"tld_grab", false) or not Core.mouse_should_be_captured():
		return
	if not is_instance_valid(player):
		return
	var it: = player.get_node_or_null(^"Interactor")
	var held: = _held_attachable()
	if held == null:
		return
	var att: = held.get_node_or_null(^"Attachable")
	var cam: = get_viewport().get_camera_3d()
	if cam == null:
		return
	var from: = cam.global_position
	var q: = PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * REACH)
	q.collision_mask = Layers.WORLD | Layers.VEHICLES | Layers.PROPS | Layers.VEHICLE_CARGO
	var ex: Array[RID] = [held.get_rid()]
	if player is CollisionObject3D:
		ex.append((player as CollisionObject3D).get_rid())
	for a: Node in att.call("stuck_on_it"):
		ex.append((a.get("body") as RigidBody3D).get_rid())
	q.exclude = ex
	var hit: = player.get_world_3d().direct_space_state.intersect_ray(q)
	get_viewport().set_input_as_handled()
	if hit.is_empty():
		return
	if _off != null:
		_solid(_off, true)
		_off = null
	it.call("drop")
	if att.get("sits") == true:
		att.call("attach_to", _anchor_of(hit.collider), hit.position, hit.normal, int(_snap[bool(att.get("flat"))]), hit)
		return
	att.call("attach_to", _anchor_of(hit.collider), hit.position, hit.normal)





func _anchor_of(collider: Object) -> Node3D:
	for v in get_tree().get_nodes_in_group(&"vehicle"):
		if v is Vehicle and ((v as Vehicle).ghost == collider or (v as Vehicle).cargo == collider):
			return v as Node3D
	var n: = collider as Node
	while n != null:
		if n is RigidBody3D or n is AnimatableBody3D:
			return n as Node3D
		n = n.get_parent()
	return collider as Node3D
