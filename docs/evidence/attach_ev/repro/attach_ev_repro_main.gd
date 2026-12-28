extends Node
# attach_ev_repro - temporary reproduction test mod for Attach Everything v1.3.0
# Reproduces attaching a generic item to a vehicle OPENING with a realistic raycast hit,
# an awake vehicle, and selectable snap mode. Writes to user://logs/attach_ev_repro.txt.

const OUT_PATH := "user://logs/attach_ev_repro.txt"
const SCEN_PATH := "user://attach_ev_repro_scenario.txt"
const ATTACH_SRC := "addons/tld_items/tld_attach.gd"
const ATTACHABLE_SUFFIX := "addons/tld_items/tld_attachable.gd"

var out: FileAccess
var t0: int = 0
var finished: bool = false
var scene: Node = null
var attach_node: Node = null
var veh: RigidBody3D = null
var op: Node3D = null
var op_idx: int = -1
var A: RigidBody3D = null
var A_att: Node = null
var snap_mode: int = 1
var awake: bool = true
var pick_mode: String = "light"
var near_mode: bool = false
var max_mass: float = 5.0
var open_mode: bool = false
var opening_kind: String = "door"
var detach_early: bool = false
var hit: Dictionary = {}
var anchor: Node3D = null
var ray_from: Vector3 = Vector3.ZERO
var ray_dir: Vector3 = Vector3.RIGHT


func _ready() -> void:
	out = FileAccess.open(OUT_PATH, FileAccess.WRITE)
	t0 = Time.get_ticks_msec()
	_watchdog()
	_run()


func _watchdog() -> void:
	await get_tree().create_timer(182.0, true, false, true).timeout
	if not finished:
		say("RESULT: FAIL (watchdog: script interrompu avant la fin)")
		say("DONE")
		if out != null:
			out.close()


func say(s: String) -> void:
	if out != null:
		out.store_line(s)
		out.flush()
	print("[attach_ev_repro] " + s)


func elapsed() -> float:
	return float(Time.get_ticks_msec() - t0) / 1000.0


func join_s(a: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for x in a:
		parts.append(str(x))
	return " ; ".join(parts)


func basis_angle(a: Basis, b: Basis) -> float:
	var qa: Quaternion = a.orthonormalized().get_rotation_quaternion()
	var qb: Quaternion = b.orthonormalized().get_rotation_quaternion()
	var d: float = clampf(absf(qa.dot(qb)), 0.0, 1.0)
	return rad_to_deg(2.0 * acos(d))


func fmt_v(v: Vector3) -> String:
	return "(%.3f,%.3f,%.3f)" % [v.x, v.y, v.z]


func fmt_b(b: Basis) -> String:
	return "x=%s y=%s z=%s" % [fmt_v(b.x), fmt_v(b.y), fmt_v(b.z)]


func fmt_t(t: Transform3D) -> String:
	return "origin=%s basis[%s]" % [fmt_v(t.origin), fmt_b(t.basis)]


func script_path_of(n: Node) -> String:
	var s: Variant = n.get_script()
	if s != null and s is Script:
		return str((s as Script).resource_path)
	return ""


func obj_desc(v: Variant) -> String:
	if v == null:
		return "null"
	if not is_instance_valid(v):
		return "<freed>"
	if v is Node:
		var n: Node = v as Node
		var p: String = ""
		if n.is_inside_tree() and scene != null and scene.is_ancestor_of(n):
			p = " path='" + str(scene.get_path_to(n)) + "'"
		return "%s(%s)%s" % [str(n.name), n.get_class(), p]
	return str(v)


func exc_desc(list: Array) -> Array:
	var res: Array = []
	for e in list:
		if e == null:
			res.append("<null>")
		elif not is_instance_valid(e):
			res.append("<freed>")
		elif e is Node:
			res.append("%s(%s)" % [str((e as Node).name), (e as Node).get_class()])
		else:
			res.append(str(e))
	return res


func exc_has_body(list: Array, body: Node) -> bool:
	for e in list:
		if e == body:
			return true
	return false


func thing_path(b: Node) -> String:
	if b.has_meta(&"thing"):
		var m: Variant = b.get_meta(&"thing")
		if m is Array and (m as Array).size() >= 1:
			return str((m as Array)[0])
	return str(b.get("scene_file_path"))


func thing_bodies() -> Array:
	var list: Array = []
	for n in get_tree().get_nodes_in_group(&"thing"):
		if n is RigidBody3D and is_instance_valid(n) and not n.is_queued_for_deletion() and n.is_inside_tree():
			list.append(n)
	return list


func load_scenario() -> void:
	snap_mode = 1
	awake = true
	pick_mode = "light"
	near_mode = false
	max_mass = 5.0
	open_mode = false
	opening_kind = "door"
	detach_early = false
	if not FileAccess.file_exists(SCEN_PATH):
		say("INFO scenario fichier absent (%s) -> defauts snap=1 awake=1 pick=light" % SCEN_PATH)
		return
	var f: FileAccess = FileAccess.open(SCEN_PATH, FileAccess.READ)
	if f == null:
		return
	var raw: String = f.get_as_text()
	f.close()
	for line in raw.split("\n"):
		var l: String = line.strip_edges()
		if l == "" or l.begins_with("#"):
			continue
		var k: String = l.get_slice("=", 0).strip_edges()
		var v: String = l.get_slice("=", 1).strip_edges() if l.contains("=") else ""
		match k:
			"snap":
				snap_mode = int(v)
			"awake":
				awake = int(v) != 0
			"pick":
				pick_mode = v
			"near":
				near_mode = int(v) != 0
			"maxmass":
				max_mass = float(v)
			"open":
				open_mode = int(v) != 0
			"opening":
				opening_kind = v
			"detach_early":
				detach_early = int(v) != 0
	say("INFO scenario: snap=%d awake=%s pick=%s near=%s maxmass=%.2f" % [snap_mode, str(awake), pick_mode, str(near_mode), max_mass])


func find_attach() -> void:
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var n: Variant = stack.pop_back()
		if not (n is Node):
			continue
		var nn: Node = n as Node
		if script_path_of(nn).ends_with(ATTACH_SRC):
			attach_node = nn
			return
		for c in nn.get_children():
			stack.append(c)


func a_rid() -> RID:
	if A != null and is_instance_valid(A):
		return A.get_rid()
	return RID()


func ray_exc_summary() -> String:
	var ex: Variant = veh.get(&"_ray_exclude")
	if ex is Array:
		var arr: Array = ex as Array
		return "ray_exclude taille=%d contient_A=%s %s" % [arr.size(), str(arr.has(a_rid())), str(arr)]
	return "ray_exclude non-array: " + str(ex)


func wheel_q_summary() -> String:
	var q: Variant = veh.get(&"_wheel_q")
	if q == null:
		return "_wheel_q=null"
	var pq: PhysicsRayQueryParameters3D = q as PhysicsRayQueryParameters3D
	var ex: Variant = veh.get(&"_ray_exclude")
	var same: bool = false
	if ex is Array:
		same = is_same(pq.exclude, ex)
	return "_wheel_q.exclude taille=%d contient_A=%s meme_instance_que__ray_exclude=%s" % [pq.exclude.size(), str(pq.exclude.has(a_rid())), str(same)]


func wheels_summary() -> String:
	var ws: Array = veh.get("wheels")
	var parts: Array = []
	var n_contact: int = 0
	var n_A: int = 0
	if ws != null:
		for i in (ws as Array).size():
			var w: Variant = (ws as Array)[i]
			if w == null or not is_instance_valid(w):
				continue
			if not bool(w.get("mounted")):
				continue
			var gb: Variant = w.get("ground_body")
			var gbs: String = "null"
			if gb != null and is_instance_valid(gb) and gb is Node:
				gbs = "%s(%s)" % [str((gb as Node).name), (gb as Node).get_class()]
			elif gb != null:
				gbs = str(gb)
			var c: bool = bool(w.get("contact"))
			if c:
				n_contact += 1
			if gb == A:
				n_A += 1
			parts.append("[%d]%s contact=%s gb=%s comp=%.4f" % [i, str((w as Node).name), str(c), gbs, float(w.get("compression"))])
	return "roues_en_contact=%d roues_gb_A=%d %s" % [n_contact, n_A, " | ".join(parts)]


func count_wheels_A() -> int:
	if A == null or not is_instance_valid(A):
		return 0
	var n: int = 0
	var ws: Array = veh.get("wheels")
	if ws != null:
		for w in (ws as Array):
			if w != null and is_instance_valid(w) and bool(w.get("mounted")) and w.get("ground_body") == A:
				n += 1
	return n


func body_aabb_size(b: Node) -> Vector3:
	var box: AABB = AABB()
	var first: bool = true
	for c in b.get_children():
		var cs: CollisionShape3D = c as CollisionShape3D
		if cs == null or cs.shape == null:
			continue
		var bb: AABB = cs.transform * cs.shape.get_debug_mesh().get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	return box.size


func a_aabb_size() -> Vector3:
	return body_aabb_size(A)


func pick_item() -> bool:
	var cands: Array = []
	for n in thing_bodies():
		var b: RigidBody3D = n as RigidBody3D
		if b == null or b is Vehicle:
			continue
		var att: Node = b.get_node_or_null(^"Attachable")
		if att == null:
			continue
		if not script_path_of(att).ends_with(ATTACHABLE_SUFFIX):
			continue
		if att.get("sits") != true or att.get("flat") != false:
			continue
		if bool(att.get("attached")):
			continue
		if b.freeze:
			continue
		if float(b.mass) > max_mass or float(b.mass) <= 0.0:
			continue
		if thing_path(b).contains("/parts/"):
			continue
		var sz: Vector3 = body_aabb_size(b)
		cands.append({"body": b, "att": att, "mass": float(b.mass), "name": str(b.name), "path": thing_path(b), "vol": sz.x * sz.y * sz.z, "maxdim": maxf(sz.x, maxf(sz.y, sz.z)), "size": sz})
	say("INFO 4.0 candidats A (generic sits=true flat=false non gele non attache hors /parts/ masse<=%.2f): n=%d pick=%s near=%s" % [max_mass, cands.size(), pick_mode, str(near_mode)])
	if cands.is_empty():
		return false
	if pick_mode == "heavy" or pick_mode == "big":
		cands.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
			if pick_mode == "big":
				if absf(float(x["vol"]) - float(y["vol"])) > 1e-09:
					return float(x["vol"]) > float(y["vol"])
			if absf(float(x["mass"]) - float(y["mass"])) > 1e-09:
				return float(x["mass"]) > float(y["mass"])
			return str(x["name"]) < str(y["name"]))
	else:
		cands.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
			if absf(float(x["mass"]) - float(y["mass"])) > 1e-09:
				return float(x["mass"]) < float(y["mass"])
			return str(x["name"]) < str(y["name"]))
	var top: int = mini(cands.size(), 6)
	for i in top:
		var c: Dictionary = cands[i]
		say("INFO 4.0 cand[%d]=%s mass=%.3f size=%s vol=%.4f path='%s'" % [i, str(c["name"]), float(c["mass"]), str(c["size"]), float(c["vol"]), str(c["path"])])
	var ch: Dictionary = cands[0]
	A = ch["body"] as RigidBody3D
	A_att = ch["att"] as Node
	return true



func _run() -> void:
	var vi: Dictionary = Engine.get_version_info()
	say("BOOT t=%.1fs engine=%s display=%s headless=%s pid=%d physics_tps=%d" % [elapsed(), str(vi.get("string", "?")), DisplayServer.get_name(), str(DisplayServer.get_name() == "headless"), OS.get_process_id(), Engine.physics_ticks_per_second])
	load_scenario()

	# ---- 1. wait for world ----
	var waited: float = 0.0
	while waited < 150.0:
		if get_tree().get_first_node_in_group(&"tld_things") != null and thing_bodies().size() >= 20:
			break
		await get_tree().create_timer(0.5).timeout
		waited += 0.5
	var things_node: Node = get_tree().get_first_node_in_group(&"tld_things")
	var nb_wait: int = thing_bodies().size()
	scene = get_tree().current_scene
	if things_node == null or nb_wait < 20 or scene == null:
		say("RESULT: FAIL (monde non pret apres 150s tld_things=%s bodies=%d scene=%s)" % [str(things_node != null), nb_wait, str(scene != null)])
		_finish()
		return
	say("INFO 1.0 monde pret apres %.1fs t=%.1fs scene=%s path=%s things=%s bodies_thing=%d" % [waited, elapsed(), str(scene.name), str(scene.get_path()), str(things_node.get_path()), nb_wait])
	await get_tree().create_timer(5.0).timeout
	scene = get_tree().current_scene
	say("INFO 1.0 stabilisation 5.0s terminee t=%.1fs" % elapsed())

	# ---- 2. attach controller + vehicle + opening ----
	find_attach()
	if attach_node == null:
		say("RESULT: FAIL (controleur Attach introuvable)")
		_finish()
		return
	say("INFO 2.0 Attach node path=%s class=%s script='%s' _snap=%s" % [str(attach_node.get_path()), attach_node.get_class(), script_path_of(attach_node), str(attach_node.get("_snap"))])

	var veh_list: Array = []
	for n in get_tree().get_nodes_in_group(&"vehicle"):
		if n is RigidBody3D and is_instance_valid(n) and n.is_inside_tree():
			var ops: Variant = n.get("openings")
			var no_mounted_boxes: int = 0
			if ops is Array:
				for o in (ops as Array):
					if o != null and is_instance_valid(o) and o is Node3D and bool(o.get("mounted")):
						var bx: Variant = o.call("boxes")
						if bx is Array and (bx as Array).size() > 0:
							no_mounted_boxes += 1
			veh_list.append("%s(openings=%d, montees_avec_boxes=%d, sleeping=%s)" % [str(n.name), ((n.get("openings") as Array).size() if n.get("openings") is Array else -1), no_mounted_boxes, str(n.get("sleeping"))])
			if veh == null and no_mounted_boxes > 0:
				veh = n as RigidBody3D
	say("INFO 2.0 vehicules du groupe vehicle: %s" % join_s(veh_list))
	if veh == null:
		say("RESULT: FAIL (aucun vehicule avec ouvrant monte ayant des boxes)")
		_finish()
		return

	# pick opening: prefer title == "Door", else first mounted with boxes and open_angle != 0
	var ops_arr: Array = veh.get("openings")
	var first_any: int = -1
	for i in ops_arr.size():
		var o: Node3D = ops_arr[i] as Node3D
		if o == null:
			continue
		var bx: Variant = o.call("boxes")
		if not bool(o.get("mounted")) or not (bx is Array) or (bx as Array).is_empty():
			continue
		if first_any < 0:
			first_any = i
		var ttl: String = str(o.get("title")).to_lower()
		var nme: String = str(o.name).to_lower()
		var want: bool = false
		if opening_kind == "door":
			want = str(o.get("title")) == "Door"
		elif opening_kind == "hood":
			want = ttl.contains("hood")
		elif opening_kind == "trunk":
			want = ttl.contains("trunk") or ttl.contains("engine lid") or nme.contains("trunk")
		elif opening_kind == "any":
			want = true
		if want:
			op_idx = i
			op = o
			break
	if op == null and first_any >= 0:
		op_idx = first_any
		op = ops_arr[first_any] as Node3D
	if op == null:
		say("RESULT: FAIL (aucun ouvrant monte avec boxes)")
		_finish()
		return
	for i in ops_arr.size():
		var o: Node3D = ops_arr[i] as Node3D
		if o == null:
			continue
		var bx: Variant = o.call("boxes")
		if bx is Array and (bx as Array).size() > 0 and bool(o.get("mounted")):
			var b0: Array = (bx as Array)[0]
			say("INFO 2.1 ouvrant[%d] title='%s' name='%s' class=%s mounted=%s open_angle=%.4f axis=%s amount=%.3f path='%s' boxes=%d box0_size=%s box0_pos=%s" % [i, str(o.get("title")), str(o.name), o.get_class(), str(o.get("mounted")), float(o.get("open_angle")), str(o.get("axis")), float(o.get("amount")), str(scene.get_path_to(o)), (bx as Array).size(), str((b0[0] as Vector3)), str(((b0[1] as Transform3D).origin))])
	var veh_b0: Basis = veh.global_basis.orthonormalized()
	var op_b0: Basis = op.global_basis.orthonormalized()
	var veh_p0: Vector3 = veh.global_position
	say("INFO 2.2 retenu: veh=%s(%s) pos=%s basis[%s] mass=%.1f sleep_initial=%s freeze=%s | idx=%d op='%s' title='%s' path='%s' | %s" % [str(veh.name), veh.get_class(), fmt_v(veh.global_position), fmt_b(veh.global_basis), float(veh.mass), str(veh.sleeping), str(veh.freeze), op_idx, str(op.name), str(op.get("title")), str(scene.get_path_to(op)), ray_exc_summary()])
	say("INFO 2.2 _wheel_q au depart: %s" % wheel_q_summary())
	say("INFO 2.2 wheels: %s" % wheels_summary())

	# ---- 4 (prepared before ray, for exclusion): pick A ----
	if not pick_item():
		say("RESULT: FAIL (aucun item A candidat)")
		_finish()
		return
	A.set_meta(&"no_cargo", true)
	A.set_meta(&"never_parked", true)
	say("INFO 4.1 A=%s(%s) mass=%.3f path='%s' pos=%s basis[%s] layer=%d mask=%d freeze=%s rid=%s aabb=%s att={name=%s sits=%s rigid=%s flat=%s attached=%s target='%s'} metas_test=[no_cargo,never_parked]" % [str(A.name), A.get_class(), float(A.mass), thing_path(A), fmt_v(A.global_position), fmt_b(A.global_basis), A.collision_layer, A.collision_mask, str(A.freeze), str(A.get_rid()), str(a_aabb_size()), str(A_att.name), str(A_att.get("sits")), str(A_att.get("rigid")), str(A_att.get("flat")), str(A_att.get("attached")), str(A_att.get("target_path"))])

	if open_mode:
		say("INFO 2.3 open=1: ouverture de l'ouvrant avant le rayon: set_opening(%d, 1.0, false, true)" % op_idx)
		veh.call("set_opening", op_idx, 1.0, false, true)
		var t_op0: int = Time.get_ticks_msec()
		while float(Time.get_ticks_msec() - t_op0) < 1200.0:
			await get_tree().physics_frame
			if awake:
				veh.sleeping = false
		say("INFO 2.3 open=1: op.amount=%.4f op.target=%.4f angle_ouvrant=%.4f deg" % [float(op.get("amount")), float(op.get("target")), basis_angle(op_b0, op.global_basis)])
	# ---- 3. realistic ray hitting the opening ----
	var box0: Array = (op.call("boxes") as Array)[0]
	var center: Vector3 = op.global_transform * ((box0[1] as Transform3D).origin)
	var outward: Vector3 = center - (veh.global_position + Vector3(0, 0.6, 0))
	outward.y = 0.0
	outward = outward.normalized()
	say("INFO 3.0 door_center=%s (op local %s) outward=%s" % [fmt_v(center), fmt_v(op.to_local(center)), fmt_v(outward)])
	var ss: PhysicsDirectSpaceState3D = veh.get_world_3d().direct_space_state
	var ex: Array[RID] = [A.get_rid()]
	var mask: int = Layers.WORLD | Layers.VEHICLES | Layers.PROPS | Layers.VEHICLE_CARGO
	var found: bool = false
	for d in [1.2, 1.6, 2.0, 2.5]:
		var from: Vector3 = center + outward * float(d)
		var dir: Vector3 = (center - from).normalized()
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, center + dir * 0.4, mask)
		q.exclude = ex
		var h: Dictionary = ss.intersect_ray(q)
		if h.is_empty():
			say("INFO 3.0 d=%.1f from=%s dir=%s -> HIT VIDE (aucun corps)" % [float(d), fmt_v(from), fmt_v(dir)])
			continue
		var col: Variant = h.get("collider")
		var col_desc: String = obj_desc(col)
		var shape_idx: int = int(h.get("shape", -1))
		var shape_desc: String = "?"
		if col is CollisionObject3D and shape_idx >= 0:
			var co3: CollisionObject3D = col as CollisionObject3D
			var oid: int = co3.shape_find_owner(shape_idx)
			var owner_obj: Variant = co3.shape_owner_get_owner(oid)
			if owner_obj is CollisionShape3D:
				var cs: CollisionShape3D = owner_obj as CollisionShape3D
				var sdesc: String = "null"
				if cs.shape != null:
					sdesc = cs.shape.get_class()
					if cs.shape is BoxShape3D:
						sdesc += " size=%s" % str((cs.shape as BoxShape3D).size)
					elif cs.shape is SphereShape3D:
						sdesc += " r=%.3f" % (cs.shape as SphereShape3D).radius
					elif cs.shape is ConvexPolygonShape3D:
						sdesc += " pts=%d" % (cs.shape as ConvexPolygonShape3D).points.size()
				shape_desc = "shape_owner=%s(%s) parent=%s local_shape=%s cs_global_origin=%s cs_global_basis[%s]" % [str(cs.name), cs.get_class(), str(cs.get_parent().name) if cs.get_parent() != null else "?", sdesc, fmt_v(cs.global_position), fmt_b(cs.global_basis)]
			else:
				shape_desc = "owner_obj=%s" % obj_desc(owner_obj)
		var cargo_v: Variant = veh.get("cargo")
		var ghost_v: Variant = veh.get("ghost")
		var try_anchor: Node3D = attach_node.call("_opening_of", col, h, from, dir) as Node3D
		var layer_s: String = "?"
		var mask_s: String = "?"
		if col is CollisionObject3D:
			layer_s = str((col as CollisionObject3D).collision_layer)
			mask_s = str((col as CollisionObject3D).collision_mask)
		say("INFO 3.0 d=%.1f from=%s dir=%s -> hit collider=%s layer=%s mask=%s est_veh=%s est_cargo=%s est_ghost=%s shape_idx=%d pos=%s normal=%s | %s" % [float(d), fmt_v(from), fmt_v(dir), col_desc, layer_s, mask_s, str(col == veh), str(col == cargo_v), str(col == ghost_v), shape_idx, fmt_v(h.get("position", Vector3.ZERO) as Vector3), fmt_v(h.get("normal", Vector3.ZERO) as Vector3), shape_desc])
		say("INFO 3.0   _opening_of(hit.collider) = %s (== op: %s)" % [obj_desc(try_anchor), str(try_anchor == op)])
		if try_anchor == op or col == veh:
			hit = h
			ray_from = from
			ray_dir = dir
			found = true
			break
		else:
			say("INFO 3.0 ce hit ne resout pas vers l'ouvrant cible -> distance suivante")
	if not found:
		say("RESULT: FAIL (aucun rayon realiste n'a touche le vehicule pour l'ouvrant)")
		_finish()
		return

	anchor = attach_node.call("_opening_of", hit.collider, hit, ray_from, ray_dir) as Node3D
	if anchor == null:
		say("INFO 3.1 _opening_of -> null (hit collider=%s)" % obj_desc(hit.get("collider")))
		say("RESULT: FAIL (_opening_of n'a pas trouve d'ouvrant pour le hit realiste)")
		_finish()
		return
	var hit_t: float = 0.0
	var rh: Variant = op.call("ray_hit", veh.global_transform.affine_inverse() * ray_from, veh.global_transform.affine_inverse().basis * ray_dir)
	if rh is float or rh is int:
		var lf: Vector3 = veh.global_transform.affine_inverse() * ray_from
		var ld: Vector3 = veh.global_transform.affine_inverse().basis * ray_dir
		var lh: Vector3 = veh.global_transform.affine_inverse() * (hit.position as Vector3)
		hit_t = (lh - lf).dot(ld) / maxf(ld.length_squared(), 1e-06)
	say("INFO 3.1 anchor=%s is_op=%s path='%s' | diag op.ray_hit=%s hit_t=%.4f |diff|=%.4f | hit.position op_local=%s" % [obj_desc(anchor), str(anchor == op), str(scene.get_path_to(anchor)), str(rh), hit_t, (absf(float(rh) - hit_t) if (rh is float or rh is int) else -1.0), fmt_v(op.to_local(hit.position as Vector3))])

	# ---- 5. attach like the G-key flow ----
	var b_pre: Basis = A.global_basis.orthonormalized()
	var pos_pre: Vector3 = A.global_position
	var veh_pos_pre: Vector3 = veh.global_position
	var veh_b_pre: Basis = veh.global_basis.orthonormalized()
	var veh_sleep_pre: bool = veh.sleeping
	say("INFO 5.0 avant attache: t=%.1fs A.pos=%s A.basis[%s] | veh.pos=%s veh.sleep_avant=%s veh.vel=%s veh.omega=%s | snap_arg=%d _snap=%s" % [elapsed(), fmt_v(pos_pre), fmt_b(b_pre), fmt_v(veh_pos_pre), str(veh_sleep_pre), fmt_v(veh.linear_velocity), fmt_v(veh.angular_velocity), snap_mode, str(attach_node.get("_snap"))])
	if near_mode:
		var near_pos: Vector3 = (hit.position as Vector3) - ray_dir * 0.6
		A.global_transform = Transform3D(b_pre, near_pos)
		A.linear_velocity = Vector3.ZERO
		A.angular_velocity = Vector3.ZERO
		say("INFO 5.0 near=1: A deplace a 0.6 m devant la porte (simule tenu en main): A.pos=%s (hit.position=%s, dir=%s) ecart_au_hit=%.3f m basis inchangee" % [fmt_v(A.global_position), fmt_v(hit.position as Vector3), fmt_v(ray_dir), near_pos.distance_to(hit.position as Vector3)])
	if awake and veh.sleeping:
		veh.sleeping = false
	say("INFO 5.0 appel A_att.attach_to(anchor=%s, hit.position=%s, hit.normal=%s, snap=%d, hit=dict(%d cles: %s)) awake=%s veh.sleep_juste_avant=%s" % [str(anchor.name), fmt_v(hit.position as Vector3), fmt_v(hit.normal as Vector3), snap_mode, hit.size(), join_s(hit.keys()), str(awake), str(veh.sleeping)])
	A_att.call("attach_to", anchor, hit.position, hit.normal, snap_mode, hit)

	# immediate same-frame state
	var exc_imm: Array = A.get_collision_exceptions()
	var rel0: Transform3D = op.global_transform.affine_inverse() * A.global_transform
	say("IMM 5.1 attached=%s target_path='%s' (attendu '%s') A.freeze=%s freeze_mode=%d layer=%d mask=%d exceptions=%s contient_veh=%s" % [str(A_att.get("attached")), str(A_att.get("target_path")), str(scene.get_path_to(op)), str(A.freeze), A.freeze_mode, A.collision_layer, A.collision_mask, str(exc_desc(exc_imm)), str(exc_has_body(exc_imm, veh))])
	say("IMM 5.1 veh: %s | %s" % [ray_exc_summary(), wheel_q_summary()])
	var ang_imm: float = basis_angle(b_pre, A.global_basis)
	var jump_imm: float = pos_pre.distance_to(A.global_position)
	say("IMM 5.2 pose A: pos_avant=%s pos_apres=%s saut=%.4f m | angle(basis_avant,basis_apres)=%.4f deg" % [fmt_v(pos_pre), fmt_v(A.global_position), jump_imm, ang_imm])
	say("IMM 5.2 basis AVANT[%s] APRES[%s]" % [fmt_b(b_pre), fmt_b(A.global_basis)])
	say("IMM 5.2 attach_local: point(op local)=%s hang_at=%s _local_basis[%s] | rel0=%s | A.pos_rel_op=%s (op.to_local(A.pos)) | hit pos rel op=%s" % [str(A_att.get("point")), str(A_att.get("hang_at")), fmt_b(A_att.get("_local_basis") as Basis), fmt_t(rel0), fmt_v(op.to_local(A.global_position)), fmt_v(op.to_local(hit.position as Vector3))])
	say("IMM 5.3 veh juste apres attache (meme frame): pos=%s vel=%s omega=%s sleeping=%s" % [fmt_v(veh.global_position), fmt_v(veh.linear_velocity), fmt_v(veh.angular_velocity), str(veh.sleeping)])

	# ---- 6. measure 2.0 s = 120 physics frames ----
	var p_start: Vector3 = veh.global_position
	var b_start: Basis = veh.global_basis.orthonormalized()
	var max_v: float = 0.0
	var max_vy: float = 0.0
	var max_omega: float = 0.0
	var max_v_frame: int = -1
	var max_vy_frame: int = -1
	var max_omega_frame: int = -1
	var wheels_A_total: int = 0
	var wheels_A_samples: Array = []
	var awake_frames: int = 0
	var frames: int = 0
	var t_meas0: int = Time.get_ticks_msec()
	var last_dt: float = 0.0
	var prev_us: int = Time.get_ticks_usec()
	for i in 120:
		await get_tree().physics_frame
		var now_us: int = Time.get_ticks_usec()
		last_dt = float(now_us - prev_us) / 1000000.0
		prev_us = now_us
		if awake:
			if veh.sleeping:
				veh.sleeping = false
			else:
				awake_frames += 1
		# sample
		var lv: Vector3 = veh.linear_velocity
		var av: Vector3 = veh.angular_velocity
		var v: float = lv.length()
		var vy: float = absf(lv.y)
		var om: float = av.length()
		if v > max_v:
			max_v = v
			max_v_frame = i
		if vy > max_vy:
			max_vy = vy
			max_vy_frame = i
		if om > max_omega:
			max_omega = om
			max_omega_frame = i
		frames += 1
		var wa: int = count_wheels_A()
		if wa > 0:
			wheels_A_total += wa
			wheels_A_samples.append("f%d=%d" % [i, wa])
		if i % 30 == 0 or i == 119:
			say("SAMPLE f=%d t=%.2fs veh.pos=%s veh.sleeping=%s veh.vel=%s(|v|=%.3f vy=%.3f) veh.omega=%s(|w|=%.3f) | %s | %s | A.pos=%s attached=%s gb_A=%d" % [i, float(Time.get_ticks_msec() - t_meas0) / 1000.0, fmt_v(veh.global_position), str(veh.sleeping), fmt_v(lv), v, vy, fmt_v(av), om, ray_exc_summary(), wheel_q_summary(), fmt_v(A.global_position), str(A_att.get("attached")), wa])
			say("SAMPLE f=%d   %s" % [i, wheels_summary()])
	var meas_dur: float = float(Time.get_ticks_msec() - t_meas0) / 1000.0
	var disp: float = p_start.distance_to(veh.global_position)
	var rot: float = basis_angle(b_start, veh.global_basis)
	var flying: bool = disp > 0.5 or max_v > 2.0 or max_omega > 3.0
	var rel_end: Transform3D = op.global_transform.affine_inverse() * A.global_transform
	var rel_ang: float = basis_angle(rel0.basis, rel_end.basis)
	var rel_dist: float = rel0.origin.distance_to(rel_end.origin)
	say("MEASURE 6.0 duree=%.3fs frames=%d frames_eveilles=%d dt_moyen=%.4f dt_dernier=%.4f | max_v=%.4f m/s (f%d) max_vy=%.4f m/s (f%d) max_omega=%.4f rad/s (f%d) | deplacement=%.4f m rotation=%.4f deg | veh.pos=%s veh.sleep_fin=%s | roues_gb_A_prelevements=%d %s" % [meas_dur, frames, awake_frames, meas_dur / maxf(float(frames), 1.0), last_dt, max_v, max_v_frame, max_vy, max_vy_frame, max_omega, max_omega_frame, disp, rot, fmt_v(veh.global_position), str(veh.sleeping), wheels_A_total, join_s(wheels_A_samples)])
	say("MEASURE 6.1 A colle a l'ouvrant: rel_fin vs rel0 -> angle=%.5f deg distance=%.5f m | A.pos=%s op.pos=%s attached=%s | %s" % [rel_ang, rel_dist, fmt_v(A.global_position), fmt_v(op.global_position), str(A_att.get("attached")), ray_exc_summary()])
	say("VERDICT FLYING=%s (deplacement=%.4f m >0.5: %s | max_v=%.4f m/s >2.0: %s | max_omega=%.4f rad/s >3.0: %s)" % [str(flying), disp, str(disp > 0.5), max_v, str(max_v > 2.0), max_omega, str(max_omega > 3.0)])
	say("MEASURE 6.2 etat final mesure: veh.pos=%s sleeping=%s _wheel_q: %s | %s" % [fmt_v(veh.global_position), str(veh.sleeping), wheel_q_summary(), wheels_summary()])

	if detach_early:
		var pos_ed: Vector3 = A.global_position
		A_att.call("detach")
		var t_ed0: int = Time.get_ticks_msec()
		var max_v_ed: float = 0.0
		while float(Time.get_ticks_msec() - t_ed0) < 600.0:
			await get_tree().physics_frame
			if awake:
				veh.sleeping = false
			max_v_ed = maxf(max_v_ed, veh.linear_velocity.length())
		say("EARLYDETACH: A detache avant ouverture/fermeture: attached=%s freeze=%s A.pos=%s | %s | %s | veh max_v=%.4f" % [str(A_att.get("attached")), str(A.freeze), fmt_v(A.global_position), ray_exc_summary(), wheel_q_summary(), max_v_ed])

	# ---- 7. open / close the door ----
	var op_b_closed: Basis = op.global_basis.orthonormalized()
	var op_t_closed: Transform3D = op.global_transform
	var rel_before_open: Transform3D = op.global_transform.affine_inverse() * A.global_transform
	var veh_p_open0: Vector3 = veh.global_position
	var veh_b_open0: Basis = veh.global_basis.orthonormalized()
	veh.call("set_opening", op_idx, 1.0, false, true)
	var max_v_open: float = 0.0
	var max_w_open: float = 0.0
	var max_v_open_vec: Vector3 = Vector3.ZERO
	var wA_open: int = 0
	var n_open: int = 0
	var t_open0: int = Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - t_open0) < 1500.0:
		await get_tree().physics_frame
		if awake:
			veh.sleeping = false
		var lvo: Vector3 = veh.linear_velocity
		if lvo.length() > max_v_open:
			max_v_open = lvo.length()
			max_v_open_vec = lvo
		max_w_open = maxf(max_w_open, veh.angular_velocity.length())
		wA_open += count_wheels_A()
		n_open += 1
	var op_ang_open: float = basis_angle(op_b_closed, op.global_basis)
	var rel_open: Transform3D = op.global_transform.affine_inverse() * A.global_transform
	say("OPEN 7.1 op.amount=%.4f op.target=%.4f angle_ouvrant=%.4f deg (vs ferme) | A suit: rel(ouvert) vs rel(avant ouverture) angle=%.5f deg dist=%.5f m | A.pos=%s op.pos=%s | veh: deplacement=%.4f m rotation=%.4f deg max_v=%.4f m/s max_omega=%.4f rad/s | roues_gb_A_prelevements=%d (frames=%d, max_v_vec=%s) | attached=%s exceptions_veh=%s %s" % [float(op.get("amount")), float(op.get("target")), op_ang_open, basis_angle(rel_before_open.basis, rel_open.basis), rel_before_open.origin.distance_to(rel_open.origin), fmt_v(A.global_position), fmt_v(op.global_position), veh_p_open0.distance_to(veh.global_position), basis_angle(veh_b_open0, veh.global_basis), max_v_open, max_w_open, wA_open, n_open, fmt_v(max_v_open_vec), str(A_att.get("attached")), str(exc_has_body(A.get_collision_exceptions(), veh)), ray_exc_summary()])

	var veh_p_close0: Vector3 = veh.global_position
	var veh_b_close0: Basis = veh.global_basis.orthonormalized()
	var rel_before_close: Transform3D = op.global_transform.affine_inverse() * A.global_transform
	veh.call("set_opening", op_idx, 0.0, false, true)
	var max_v_close: float = 0.0
	var max_w_close: float = 0.0
	var max_v_close_vec: Vector3 = Vector3.ZERO
	var max_v_close_frame: int = -1
	var wA_close: int = 0
	var n_close: int = 0
	var t_close0: int = Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - t_close0) < 1500.0:
		await get_tree().physics_frame
		if awake:
			veh.sleeping = false
		var lvc: Vector3 = veh.linear_velocity
		if lvc.length() > max_v_close:
			max_v_close = lvc.length()
			max_v_close_vec = lvc
			max_v_close_frame = n_close
		max_w_close = maxf(max_w_close, veh.angular_velocity.length())
		wA_close += count_wheels_A()
		n_close += 1
	var op_ang_close: float = basis_angle(op_b_closed, op.global_basis)
	var rel_close: Transform3D = op.global_transform.affine_inverse() * A.global_transform
	say("CLOSE 7.2 op.amount=%.4f op.target=%.4f angle_ouvrant_restant=%.4f deg (vs ferme) | A suit: rel(ferme) vs rel(avant fermeture) angle=%.5f deg dist=%.5f m | A.pos=%s op.pos=%s | veh: deplacement=%.4f m rotation=%.4f deg max_v=%.4f m/s max_omega=%.4f rad/s | roues_gb_A_prelevements=%d (frames=%d, max_v_frame=%d, max_v_vec=%s) | attached=%s exceptions_veh=%s %s" % [float(op.get("amount")), float(op.get("target")), op_ang_close, basis_angle(rel_before_close.basis, rel_close.basis), rel_before_close.origin.distance_to(rel_close.origin), fmt_v(A.global_position), fmt_v(op.global_position), veh_p_close0.distance_to(veh.global_position), basis_angle(veh_b_close0, veh.global_basis), max_v_close, max_w_close, wA_close, n_close, max_v_close_frame, fmt_v(max_v_close_vec), str(A_att.get("attached")), str(exc_has_body(A.get_collision_exceptions(), veh)), ray_exc_summary()])

	# ---- 8. detach ----
	var pos_before_det: Vector3 = A.global_position
	A_att.call("detach")
	var exc_det0: Array = A.get_collision_exceptions()
	say("DETACH 8.1 immediat (synchrone): attached=%s target='%s' freeze=%s exceptions=%s contient_veh=%s | %s | %s | A.pos=%s" % [str(A_att.get("attached")), str(A_att.get("target_path")), str(A.freeze), str(exc_desc(exc_det0)), str(exc_has_body(exc_det0, veh)), ray_exc_summary(), wheel_q_summary(), fmt_v(A.global_position)])
	var t_det0: int = Time.get_ticks_msec()
	var max_v_det: float = 0.0
	var max_w_det: float = 0.0
	var max_va_det: float = 0.0
	while float(Time.get_ticks_msec() - t_det0) < 600.0:
		await get_tree().physics_frame
		if awake:
			veh.sleeping = false
		max_v_det = maxf(max_v_det, veh.linear_velocity.length())
		max_w_det = maxf(max_w_det, veh.angular_velocity.length())
		max_va_det = maxf(max_va_det, A.linear_velocity.length() if not A.freeze else 0.0)
	var exc_det: Array = A.get_collision_exceptions()
	say("DETACH 8.2 apres 0.6s: attached=%s target='%s' freeze=%s exceptions n=%d contient_veh=%s %s | %s | %s | A.pos=%s (bouge=%.4f m) | veh pendant detache: max_v=%.4f m/s max_omega=%.4f rad/s | A max_v=%.4f m/s | metas A: parked_in=%s carry_frozen=%s" % [str(A_att.get("attached")), str(A_att.get("target_path")), str(A.freeze), exc_det.size(), str(exc_has_body(exc_det, veh)), str(exc_desc(exc_det)), ray_exc_summary(), wheel_q_summary(), fmt_v(A.global_position), pos_before_det.distance_to(A.global_position), max_v_det, max_w_det, max_va_det, str(A.has_meta(&"parked_in")), str(A.has_meta(&"carry_frozen"))])
	say("FINAL 8.3 veh: pos=%s (deplacement total depuis avant attache=%.3f m) rotation_totale=%.3f deg sleeping=%s vel=%s | op.amount=%.3f | %s" % [fmt_v(veh.global_position), veh_pos_pre.distance_to(veh.global_position), basis_angle(veh_b_pre, veh.global_basis), str(veh.sleeping), fmt_v(veh.linear_velocity), float(op.get("amount")), ray_exc_summary()])
	say("RESULT: %s | snap=%d awake=%s FLYING=%s max_v=%.4f max_vy=%.4f max_omega=%.4f deplacement=%.4f rotation=%.4f pose_angle=%.4f pose_saut=%.4f rel_angle=%.5f rel_dist=%.5f roues_A=%d" % ["FLYING" if flying else "STABLE", snap_mode, str(awake), str(flying), max_v, max_vy, max_omega, disp, rot, ang_imm, jump_imm, rel_ang, rel_dist, wheels_A_total])
	_finish()


func _finish() -> void:
	if finished:
		return
	finished = true
	say("DONE")
	if out != null:
		out.close()
