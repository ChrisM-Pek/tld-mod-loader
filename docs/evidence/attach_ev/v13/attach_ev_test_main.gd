extends Node
# attach_ev_test - temporary functional test mod for Attach Everything v1.3.0
# (attache aux ouvrants de vehicule : porte, coffre, capot...)
# Writes every result line to user://logs/attach_ev_test.txt (flushed) and prints it too.

const OUT_PATH := "user://logs/attach_ev_test.txt"
const ATTACH_SRC := "addons/tld_items/tld_attach.gd"
const ATTACHABLE_SUFFIX := "addons/tld_items/tld_attachable.gd"

var out: FileAccess
var t0: int = 0
var checks: int = 0
var passed: int = 0
var skipped: int = 0
var fails: Array = []
var scene: Node = null
var finished: bool = false
var attach_node: Node = null
var attach_script: Script = null
var oo_method: String = "instance"


func _ready() -> void:
	out = FileAccess.open(OUT_PATH, FileAccess.WRITE)
	t0 = Time.get_ticks_msec()
	_watchdog()
	_run()


func _watchdog() -> void:
	await get_tree().create_timer(172.0, true, false, true).timeout
	if not finished:
		say("RESULT: FAIL (watchdog: script interrompu avant la fin, %d/%d checks)" % [passed, checks])
		say("DONE")
		if out != null:
			out.close()


func say(s: String) -> void:
	if out != null:
		out.store_line(s)
		out.flush()
	print("[attach_ev_test] " + s)


func elapsed() -> float:
	return float(Time.get_ticks_msec() - t0) / 1000.0


func check(id: String, ok: bool, msg: String) -> bool:
	checks += 1
	if ok:
		passed += 1
		say("PASS " + id + " " + msg)
	else:
		fails.append(id + " :: " + msg)
		say("FAIL " + id + " " + msg)
	return ok


func skip(id: String, msg: String) -> void:
	skipped += 1
	say("SKIP " + id + " " + msg)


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


func fmt_t(t: Transform3D) -> String:
	return "origin=%s basis_x=%s basis_y=%s basis_z=%s" % [fmt_v(t.origin), fmt_v(t.basis.x), fmt_v(t.basis.y), fmt_v(t.basis.z)]


func script_path_of(n: Node) -> String:
	var s: Variant = n.get_script()
	if s != null and s is Script:
		return str((s as Script).resource_path)
	return ""


func script_has_func(scr: Variant, fname: String) -> bool:
	if scr == null or not (scr is Script):
		return false
	for m in (scr as Script).get_script_method_list():
		if m is Dictionary and str((m as Dictionary).get("name", "")) == fname:
			return true
	return false


func thing_path(b: Node) -> String:
	if b.has_meta(&"thing"):
		var m: Variant = b.get_meta(&"thing")
		if m is Array and (m as Array).size() >= 1:
			return str((m as Array)[0])
	return str(b.get("scene_file_path"))


func flags(a: Node) -> String:
	return "name=%s sits=%s rigid=%s flat=%s attached=%s target='%s'" % [str(a.name), str(a.get("sits")), str(a.get("rigid")), str(a.get("flat")), str(a.get("attached")), str(a.get("target_path"))]


func thing_bodies() -> Array:
	var list: Array = []
	for n in get_tree().get_nodes_in_group(&"thing"):
		if n is RigidBody3D and is_instance_valid(n) and not n.is_queued_for_deletion() and n.is_inside_tree():
			list.append(n)
	return list


func obj_desc(v: Variant) -> String:
	if v == null:
		return "null"
	if not is_instance_valid(v):
		return "<freed>"
	if v is Node:
		var n: Node = v as Node
		var p: String = ""
		if n.is_inside_tree():
			if scene != null and scene.is_ancestor_of(n):
				p = " path='" + str(scene.get_path_to(n)) + "'"
			else:
				p = " path='" + str(n.get_path()) + "'"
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


func exc_has_rid(list: Array, rid: RID) -> bool:
	for e in list:
		if e != null and is_instance_valid(e) and e is CollisionObject3D:
			if (e as CollisionObject3D).get_rid() == rid:
				return true
	return false


func exc_has_body(list: Array, body: Node) -> bool:
	for e in list:
		if e == body:
			return true
	return false


func _cmp_cand(x: Dictionary, y: Dictionary) -> bool:
	var mx: float = float((x["body"] as RigidBody3D).mass)
	var my: float = float((y["body"] as RigidBody3D).mass)
	if absf(mx - my) > 1e-9:
		return mx < my
	return str((x["body"] as Node).name) < str((y["body"] as Node).name)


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


func call_oo(collider: Object, hit_pos: Vector3, from: Vector3, dir: Vector3) -> Variant:
	var hit: Dictionary = {"position": hit_pos}
	if oo_method == "script":
		return attach_script.call("_opening_of", collider, hit, from, dir)
	return attach_node.call("_opening_of", collider, hit, from, dir)


func oo_diag(veh_n: Node3D, op_n: Node3D, hit_pos: Vector3, from: Vector3, dir: Vector3) -> String:
	var inv: Transform3D = veh_n.global_transform.affine_inverse()
	var lfrom: Vector3 = inv * from
	var ldir: Vector3 = inv.basis * dir
	var lhit: Vector3 = inv * hit_pos
	var hit_t: float = (lhit - lfrom).dot(ldir) / maxf(ldir.length_squared(), 1e-06)
	var rt: Variant = op_n.call("ray_hit", lfrom, ldir)
	var rtf: float = float(rt) if (rt is float or rt is int) else INF
	var diff: float = absf(rtf - hit_t) if is_finite(rtf) else INF
	return "diag op.ray_hit=%.4f hit_t=%.4f |diff|=%.4f (tolerance 0.5)" % [rtf, hit_t, diff]


func ray_exc_summary(veh_n: Node, a_rid: RID) -> String:
	var ex: Variant = veh_n.get(&"_ray_exclude")
	if ex is Array:
		var arr: Array = ex as Array
		return "is_Array=true taille=%d contient_A.rid=%s elements=%s" % [arr.size(), str(arr.has(a_rid)), str(arr)]
	return "is_Array=false valeur=" + str(ex)


func _run() -> void:
	var vi: Dictionary = Engine.get_version_info()
	say("BOOT t=%.1fs engine=%s display=%s headless=%s pid=%d" % [elapsed(), str(vi.get("string", "?")), DisplayServer.get_name(), str(DisplayServer.get_name() == "headless"), OS.get_process_id()])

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
	var scene_name0: String = str(scene.name) if scene != null else "null"
	say("INFO 1.0 monde pret apres %.1fs t=%.1fs tld_things=%s bodies_thing=%d scene=%s" % [waited, elapsed(), (str(things_node.get_path()) if things_node != null else "null"), nb_wait, scene_name0])
	if things_node == null or nb_wait < 20 or scene == null:
		check("0", false, "monde non pret apres 150s (tld_things=%s bodies=%d scene=%s)" % [str(things_node != null), nb_wait, scene_name0])
		_finish()
		return
	await get_tree().create_timer(5.0).timeout
	scene = get_tree().current_scene
	if scene == null:
		check("0", false, "current_scene null apres stabilisation")
		_finish()
		return
	say("INFO 1.0 stabilisation 5.0s terminee t=%.1fs scene=%s path=%s" % [elapsed(), str(scene.name), str(scene.get_path())])

	# ---- 2. Attach controller ----
	find_attach()
	var oo_in_script: bool = false
	if attach_node != null:
		attach_script = attach_node.get_script() as Script
		oo_in_script = script_has_func(attach_script, "_opening_of")
		say("INFO 2.0 controleur Attach: path=%s class=%s script='%s' | _opening_of_declare_dans_script=%s | methodes_script=%d" % [str(attach_node.get_path()), attach_node.get_class(), script_path_of(attach_node), str(oo_in_script), attach_script.get_script_method_list().size() if attach_script != null else -1])
	else:
		say("INFO 2.0 controleur Attach introuvable (aucun noeud avec script '*%s')" % ATTACH_SRC)
	if attach_node == null or attach_script == null or not oo_in_script:
		check("0", false, "controleur Attach ou fonction _opening_of introuvable (attach_node=%s script=%s _opening_of=%s)" % [obj_desc(attach_node), str(attach_script), str(oo_in_script)])
		_finish()
		return
	check("2.0", true, "controleur Attach='%s' script='%s' declare _opening_of=true" % [str(attach_node.get_path()), script_path_of(attach_node)])

	# ---- 3. vehicle & opening ----
	var vehicles: Array = []
	for vv in get_tree().get_nodes_in_group(&"vehicle"):
		if vv is Node3D and is_instance_valid(vv) and not vv.is_queued_for_deletion() and vv.is_inside_tree():
			vehicles.append(vv)
	var vlist: Array = []
	for vv2 in vehicles:
		var opsv: Variant = vv2.get(&"openings")
		var nops: int = (opsv as Array).size() if opsv is Array else -1
		var nm: int = 0
		if opsv is Array:
			for o in (opsv as Array):
				if o != null and is_instance_valid(o) and o.get("mounted") == true:
					nm += 1
		vlist.append("%s(%s, openings=%d, montees=%d, sleeping=%s)" % [str(vv2.name), vv2.get_class(), nops, nm, str(vv2.get("sleeping"))])
	say("INFO 3.0 vehicules du groupe vehicle: n=%d %s" % [vehicles.size(), str(vlist)])

	var veh: RigidBody3D = null
	for vv3 in vehicles:
		if not (vv3 is RigidBody3D):
			continue
		var ops3: Variant = vv3.get(&"openings")
		if not (ops3 is Array):
			continue
		var n_ok: int = 0
		for o in (ops3 as Array):
			if o != null and is_instance_valid(o) and o is Node3D and o.get("mounted") == true:
				var bxv: Variant = o.call("boxes")
				if bxv is Array and not (bxv as Array).is_empty():
					n_ok += 1
		if n_ok >= 1:
			veh = vv3 as RigidBody3D
			break
	if veh == null:
		check("3.0", false, "aucun vehicule du groupe vehicle avec un ouvrant monte ayant des boxes (vehicules=%d %s)" % [vehicles.size(), str(vlist)])
		_finish()
		return

	var ops: Array = veh.get(&"openings") as Array
	var mlist: Array = []
	for i in ops.size():
		var ov: Variant = ops[i]
		if ov == null or not is_instance_valid(ov) or not (ov is Node3D):
			say("INFO 3.0 ouvrant[%d] invalide: %s" % [i, str(ov)])
			continue
		var on3: Node3D = ov as Node3D
		var bxv2: Variant = on3.call("boxes")
		var bx_n: int = (bxv2 as Array).size() if bxv2 is Array else -1
		var bx_desc: Array = []
		if bxv2 is Array:
			for e in (bxv2 as Array):
				if e is Array and (e as Array).size() >= 2:
					bx_desc.append("size=%s pos=%s" % [fmt_v((e as Array)[0] as Vector3), fmt_v(((e as Array)[1] as Transform3D).origin)])
		say("INFO 3.0 ouvrant[%d] title='%s' name='%s' class=%s mounted=%s open_angle=%.3f axis=%s amount=%.3f target=%.3f path='%s' boxes=%d %s" % [i, str(on3.get("title")), str(on3.name), on3.get_class(), str(on3.get("mounted")), float(on3.get("open_angle")), str(on3.get("axis")), float(on3.get("amount")), float(on3.get("target")), str(scene.get_path_to(on3)), bx_n, str(bx_desc)])
		if on3.get("mounted") == true and bxv2 is Array and not (bxv2 as Array).is_empty():
			mlist.append(i)
	if mlist.is_empty():
		check("3.0", false, "aucun ouvrant monte avec boxes sur %s (openings=%d)" % [str(veh.name), ops.size()])
		_finish()
		return
	var idx: int = int(mlist[0])
	var op: Node3D = ops[idx] as Node3D
	var op_path: String = str(scene.get_path_to(op))
	var boxes_op: Array = op.call("boxes") as Array
	var center: Vector3 = op.global_transform * (((boxes_op[0] as Array)[1]) as Transform3D).origin
	var idx2: int = -1
	for mi in mlist:
		if int(mi) != idx:
			idx2 = int(mi)
			break
	var op2: Node3D = null
	var center2: Vector3 = Vector3.ZERO
	if idx2 >= 0:
		op2 = ops[idx2] as Node3D
		var boxes_op2: Array = op2.call("boxes") as Array
		center2 = op2.global_transform * (((boxes_op2[0] as Array)[1]) as Transform3D).origin
	var veh_rid: RID = veh.get_rid()
	var ghost_v: Variant = veh.get(&"ghost")
	var ghost_ok: bool = ghost_v != null and is_instance_valid(ghost_v) and ghost_v is Node3D
	say("INFO 3.0 retenu: veh=%s(%s) pos=%s sleeping=%s openings=%d montees_avec_boxes=%s | idx=%d op='%s' path='%s' title='%s' | boxes_op[0]=size=%s pos_loc=%s center=%s | idx2=%d | ghost=%s" % [str(veh.name), veh.get_class(), fmt_v(veh.global_position), str(veh.get("sleeping")), ops.size(), str(mlist), idx, str(op.name), op_path, str(op.get("title")), fmt_v((boxes_op[0] as Array)[0] as Vector3), fmt_v(((boxes_op[0] as Array)[1] as Transform3D).origin), fmt_v(center), idx2, (obj_desc(ghost_v) if ghost_ok else "absent/invalide: " + str(ghost_v))])

	# ================= TEST 1 : resolution _opening_of (fonction statique) =================
	var from1a: Vector3 = center + Vector3(0.0, 1.5, 0.0)
	var dir1a: Vector3 = (center - from1a).normalized()
	var hit1a: Dictionary = {"position": center}
	say("INFO TEST 1 _opening_of: essai 1.a via attach_node.call('_opening_of', veh=%s, {position: %s}, from=%s, dir=%s) t=%.1fs" % [str(veh.name), fmt_v(center), fmt_v(from1a), fmt_v(dir1a), elapsed()])
	oo_method = "instance"
	var r1a: Variant = attach_node.call("_opening_of", veh, hit1a, from1a, dir1a)
	if r1a == null:
		say("INFO 1.a attach_node.call('_opening_of', ...) -> null ; nouvel essai via attach_script.call('_opening_of', ...)")
		oo_method = "script"
		r1a = attach_script.call("_opening_of", veh, hit1a, from1a, dir1a)
		if r1a != null:
			say("INFO 1.a _opening_of fonctionne via attach_script.call (GDScript) (voie 'script' retenue pour la suite)")
		else:
			say("INFO 1.a _opening_of: les deux voies (attach_node.call et attach_script.call) renvoient null")
	else:
		say("INFO 1.a _opening_of fonctionne via attach_node.call (instance) (voie 'instance' retenue pour la suite)")
	var ok1a: bool = r1a != null and r1a is Node and (r1a as Node).get_instance_id() == op.get_instance_id()
	check("1.a", ok1a, "collider=veh %s hit.pos=center=%s from=%s dir=%s -> %s | attendu op idx=%d '%s' path='%s' | id_match=%s | %s" % [str(veh.name), fmt_v(center), fmt_v(from1a), fmt_v(dir1a), obj_desc(r1a), idx, str(op.name), op_path, str(ok1a), oo_diag(veh, op, center, from1a, dir1a)])

	if ghost_ok:
		var r1b: Variant = call_oo(ghost_v as Object, center, from1a, dir1a)
		var ok1b: bool = r1b != null and r1b is Node and (r1b as Node).get_instance_id() == op.get_instance_id()
		check("1.b", ok1b, "collider=veh.ghost %s hit.pos=center=%s from=%s -> %s | attendu op idx=%d path='%s' | id_match=%s | %s" % [obj_desc(ghost_v), fmt_v(center), fmt_v(from1a), obj_desc(r1b), idx, op_path, str(ok1b), oo_diag(veh, op, center, from1a, dir1a)])
	else:
		skip("1.b", "veh.ghost absent ou invalide: " + str(ghost_v))

	var far: Vector3 = veh.global_position + Vector3(50.0, 50.0, 50.0)
	var from2: Vector3 = far + Vector3(0.0, 2.0, 0.0)
	var dir2: Vector3 = (far - from2).normalized()
	var r1c: Variant = call_oo(veh, far, from2, dir2)
	check("1.c", r1c == null, "negatif: collider=veh %s hit.pos=far=%s from=%s dir=%s -> %s (attendu null)" % [str(veh.name), fmt_v(far), fmt_v(from2), fmt_v(dir2), obj_desc(r1c)])

	var other: RigidBody3D = null
	for b in thing_bodies():
		if b == veh or b.is_in_group(&"vehicle"):
			continue
		if b.get_node_or_null(^"Attachable") != null:
			other = b as RigidBody3D
			break
	if other != null:
		var r1d: Variant = call_oo(other, center, from1a, dir1a)
		check("1.d", r1d == null, "negatif: collider=autre objet '%s' (%s) hit.pos=center=%s from=%s -> %s (attendu null)" % [str(other.name), other.get_class(), fmt_v(center), fmt_v(from1a), obj_desc(r1d)])
	else:
		skip("1.d", "aucun autre objet du groupe thing avec Attachable")

	if op2 != null:
		var from1e: Vector3 = center2 + Vector3(0.0, 1.5, 0.0)
		var dir1e: Vector3 = (center2 - from1e).normalized()
		var r1e: Variant = call_oo(veh, center2, from1e, dir1e)
		var ok1e: bool = r1e != null and r1e is Node and (r1e as Node).get_instance_id() == op2.get_instance_id()
		check("1.e", ok1e, "2e ouvrant monte idx2=%d path='%s' title='%s' centre2=%s from=%s -> %s | id_match=%s | %s" % [idx2, str(scene.get_path_to(op2)), str(op2.get("title")), fmt_v(center2), fmt_v(from1e), obj_desc(r1e), str(ok1e), oo_diag(veh, op2, center2, from1e, dir1e)])
	else:
		skip("1.e", "pas de 2e ouvrant monte avec boxes (idx=%d, mlist=%s)" % [idx, str(mlist)])

	# ================= TEST 2 : attache reelle a l'ouvrant =================
	var cands: Array = []
	for b2 in thing_bodies():
		var bb: RigidBody3D = b2 as RigidBody3D
		if bb == veh or bb.is_in_group(&"vehicle"):
			continue
		var att: Node = bb.get_node_or_null(^"Attachable")
		if att == null or not is_instance_valid(att):
			continue
		if att.get("sits") != true:
			continue
		if att.get("attached") == true:
			continue
		if bb.freeze:
			continue
		if thing_path(bb).contains("/parts/"):
			continue
		if float(bb.mass) > 5.0:
			continue
		cands.append({"body": bb, "att": att})
	say("INFO 3.0 candidats objets A (groupe thing, Attachable sits=true, non gele, non attache, hors /parts/, masse<=5kg, hors vehicule): %d" % cands.size())
	if cands.is_empty():
		check("3.0", false, "aucun candidat objet A")
		_finish()
		return
	cands.sort_custom(_cmp_cand)
	var A: RigidBody3D = cands[0]["body"] as RigidBody3D
	var A_att: Node = cands[0]["att"] as Node
	if A_att == null or not is_instance_valid(A_att) or not A_att.has_method("attach_to") or not A_att.has_method("detach"):
		check("3.0", false, "A=%s sans composant Attachable utilisable: %s" % [str(A.name), obj_desc(A_att)])
		_finish()
		return
	var A_rid: RID = A.get_rid()
	# Metas de test (drapeaux lus par les systemes cargo du jeu, cf. vehicle.gd _find_cargo et vehicle_cargo.gd _scan) :
	# sans eux, un objet lache a l'interieur de la voiture est gere par le cargo du vehicule (exception + freeze + parked_in)
	# dans les ~0.45 s qui suivent le detachement (observe au run headless n1, cf. incident).
	A.set_meta(&"no_cargo", true)
	A.set_meta(&"never_parked", true)
	check("3.0", true, "A=%s mass=%.3f path='%s' pos=%s freeze=%s rid=%s att={%s} methodes_attach_to_detach=%s metas_test=[no_cargo=true, never_parked=true]" % [str(A.name), A.mass, thing_path(A), fmt_v(A.global_position), str(A.freeze), str(A_rid), flags(A_att), str(A_att.has_method("attach_to") and A_att.has_method("detach"))])

	var op_basis0: Basis = op.global_transform.basis.orthonormalized()
	var op_pos0: Vector3 = op.global_position
	say("INFO TEST 2 attache de A=%s sur l'ouvrant op='%s' (idx=%d, path='%s'): A_att.attach_to(op, center=%s, UP) sans arg snap (defaut CLOSEST) t=%.1fs" % [str(A.name), str(op.name), idx, op_path, fmt_v(center), elapsed()])
	A_att.call("attach_to", op, center, Vector3.UP)
	await get_tree().create_timer(0.7).timeout
	await get_tree().physics_frame

	# 2.a
	var e2a_att: bool = A_att.get("attached") == true
	var e2a_tgt: bool = str(A_att.get("target_path")) == op_path
	var e2a_frz: bool = A.freeze == true
	var e2a_tgt_node: bool = is_instance_valid(A_att.get("_target")) and (A_att.get("_target") as Node).get_instance_id() == op.get_instance_id()
	check("2.a", e2a_att and e2a_tgt and e2a_frz, "attache a l'ouvrant: attached=%s target_path='%s' attendu='%s' freeze=%s (freeze_mode=%d) | _target=%s (_target==op: %s) | A.pos=%s op.pos=%s ecart=%.4f m | hang_at=%s point(op local)=%s" % [str(A_att.get("attached")), str(A_att.get("target_path")), op_path, str(A.freeze), A.freeze_mode, obj_desc(A_att.get("_target")), str(e2a_tgt_node), fmt_v(A.global_position), fmt_v(op.global_position), A.global_position.distance_to(op.global_position), str(A_att.get("hang_at")), str(A_att.get("point"))])

	# 2.b
	var exc2: Array = A.get_collision_exceptions()
	var e2b_exc: bool = exc_has_rid(exc2, veh_rid) or exc_has_body(exc2, veh)
	var ex2: Variant = veh.get(&"_ray_exclude")
	var e2b_ray: bool = ex2 is Array and (ex2 as Array).has(A_rid)
	check("2.b", e2b_exc and e2b_ray, "exceptions de collision de A: n=%d contient_veh(rid)=%s veh=%s(%s) liste=%s | veh._ray_exclude: %s" % [exc2.size(), str(e2b_exc), str(veh.name), veh.get_class(), str(exc_desc(exc2)), ray_exc_summary(veh, A_rid)])

	# 2.c
	var rel0: Transform3D = op.global_transform.affine_inverse() * A.global_transform
	var Apos_attached: Vector3 = A.global_position
	say("INFO 2.c pose relative a l'ouvrant rel0 = inv(op.global_transform) * A.global_transform: %s | A.pos_attache=%s | op_pos0=%s op_basis0 x=%s y=%s z=%s" % [fmt_t(rel0), fmt_v(Apos_attached), fmt_v(op_pos0), fmt_v(op_basis0.x), fmt_v(op_basis0.y), fmt_v(op_basis0.z)])

	# ================= TEST 3 : ouverture de l'ouvrant =================
	var vp_ov0: Vector3 = veh.global_position
	var vb_ov0: Basis = veh.global_basis.orthonormalized()
	say("INFO TEST 3 ouverture: veh.set_opening(%d, 1.0, false, true) t=%.1fs (veh.sleeping=%s op.amount=%.3f op.target=%.3f)" % [idx, elapsed(), str(veh.get("sleeping")), float(op.get("amount")), float(op.get("target"))])
	veh.call("set_opening", idx, 1.0, false, true)
	await get_tree().create_timer(1.6).timeout
	await get_tree().physics_frame

	# 3.a
	var amt3: float = float(op.get("amount"))
	var ang_op3: float = basis_angle(op_basis0, op.global_transform.basis)
	var exp_ang3: float = rad_to_deg(float(op.get("open_angle")) * amt3)
	check("3.a", amt3 > 0.8 and ang_op3 > 10.0, "ouverture: op.amount=%.4f (>0.8: %s) op.target=%.2f | angle_ouvrant=%.4f deg (>10: %s) attendu open_angle*amount=%.4f deg | op.pos=%s op_axis=%s" % [amt3, str(amt3 > 0.8), float(op.get("target")), ang_op3, str(ang_op3 > 10.0), exp_ang3, fmt_v(op.global_position), str(op.get("axis"))])

	# 3.b
	var rel1: Transform3D = op.global_transform.affine_inverse() * A.global_transform
	var ang3b: float = basis_angle(rel0.basis, rel1.basis)
	var pos3b: float = rel0.origin.distance_to(rel1.origin)
	check("3.b", ang3b < 0.5 and pos3b < 0.03, "A suit l'ouvrant: rel1 vs rel0 -> angle(rel0.basis, rel1.basis)=%.5f deg (<0.5: %s) distance(rel0.origin, rel1.origin)=%.5f m (<0.03: %s) | rel1: %s | rel0.origin=%s rel1.origin=%s" % [ang3b, str(ang3b < 0.5), pos3b, str(pos3b < 0.03), fmt_t(rel1), fmt_v(rel0.origin), fmt_v(rel1.origin)])

	# 3.c
	var moved3: float = Apos_attached.distance_to(A.global_position)
	var exc3: Array = A.get_collision_exceptions()
	var e3c_exc: bool = exc_has_rid(exc3, veh_rid) or exc_has_body(exc3, veh)
	var ex3: Variant = veh.get(&"_ray_exclude")
	var e3c_ray: bool = ex3 is Array and (ex3 as Array).has(A_rid)
	var e3c_att: bool = A_att.get("attached") == true
	var e3c_tgt: bool = str(A_att.get("target_path")) == op_path
	check("3.c", moved3 > 0.03 and e3c_att and e3c_tgt and e3c_exc and e3c_ray, "A a suivi le mouvement: A.pos_attache=%s A.pos_ouvert=%s deplacement=%.4f m (>0.03: %s) | attached=%s target='%s' | exceptions n=%d contient_veh=%s liste=%s | _ray_exclude: %s" % [fmt_v(Apos_attached), fmt_v(A.global_position), moved3, str(moved3 > 0.03), str(A_att.get("attached")), str(A_att.get("target_path")), exc3.size(), str(e3c_exc), str(exc_desc(exc3)), ray_exc_summary(veh, A_rid)])

	# 3.d
	var vmove3: float = vp_ov0.distance_to(veh.global_position)
	var vrot3: float = basis_angle(vb_ov0, veh.global_basis)
	check("3.d", vmove3 < 0.25 and vrot3 < 3.0, "stabilite vehicule pendant l'ouverture (1.6s): deplacement=%.4f m (<0.25: %s) rotation=%.4f deg (<3.0: %s) | veh.pos avant=%s apres=%s | vvel=%.4f m/s omega=%.4f rad/s sleeping=%s" % [vmove3, str(vmove3 < 0.25), vrot3, str(vrot3 < 3.0), fmt_v(vp_ov0), fmt_v(veh.global_position), veh.linear_velocity.length(), veh.angular_velocity.length(), str(veh.get("sleeping"))])

	# ================= TEST 4 : fermeture de l'ouvrant =================
	say("INFO TEST 4 fermeture: veh.set_opening(%d, 0.0, false, true) t=%.1fs (op.amount=%.3f op.target=%.3f)" % [idx, elapsed(), float(op.get("amount")), float(op.get("target"))])
	veh.call("set_opening", idx, 0.0, false, true)
	await get_tree().create_timer(1.6).timeout
	await get_tree().physics_frame

	var amt4: float = float(op.get("amount"))
	var ang_op4: float = basis_angle(op_basis0, op.global_transform.basis)
	check("4.a", amt4 < 0.2, "fermeture: op.amount=%.4f (<0.2: %s) op.target=%.2f | angle_ouvrant_restant=%.4f deg" % [amt4, str(amt4 < 0.2), float(op.get("target")), ang_op4])

	var rel2: Transform3D = op.global_transform.affine_inverse() * A.global_transform
	var ang4b: float = basis_angle(rel0.basis, rel2.basis)
	var pos4b: float = rel0.origin.distance_to(rel2.origin)
	check("4.b", ang4b < 0.5 and pos4b < 0.03, "A suit la fermeture: rel2 vs rel0 -> angle=%.5f deg (<0.5: %s) distance=%.5f m (<0.03: %s) | rel2: %s" % [ang4b, str(ang4b < 0.5), pos4b, str(pos4b < 0.03), fmt_t(rel2)])

	var e4c_att: bool = A_att.get("attached") == true
	var e4c_tgt: bool = str(A_att.get("target_path")) == op_path
	check("4.c", e4c_att and e4c_tgt, "apres fermeture: attached=%s target_path='%s' attendu='%s' | A.pos=%s op.pos=%s" % [str(A_att.get("attached")), str(A_att.get("target_path")), op_path, fmt_v(A.global_position), fmt_v(op.global_position)])

	# ================= TEST 5 : persistance (save_data / detach / load_data / detach) =================
	var d: Variant = A_att.call("save_data")
	var d_is_dict: bool = d is Dictionary
	var d_dict: Dictionary = d as Dictionary if d_is_dict else {}
	var d_ok: bool = d_is_dict and str(d_dict.get("target", "")) == op_path and d_dict.has("point") and d_dict.has("basis") and d_dict.has("local_basis")
	var d_desc: String = "type=%s" % typeof(d)
	if d_is_dict:
		d_desc = "target='%s' point=%s basis={%s} local_basis={%s} hash=%d" % [str(d_dict.get("target", "")), str(d_dict.get("point", null)), (fmt_t(Transform3D(d_dict.get("basis", Basis()) as Basis, Vector3.ZERO)) if d_dict.has("basis") else "absent"), (fmt_t(Transform3D(d_dict.get("local_basis", Basis()) as Basis, Vector3.ZERO)) if d_dict.has("local_basis") else "absent"), d_dict.hash()]
	check("5.save", d_ok, "save_data: Dictionary=%s target==op_path (%s) point=%s basis=%s local_basis=%s | %s" % [str(d_is_dict), str(str(d_dict.get("target", "")) == op_path), str(d_dict.has("point")), str(d_dict.has("basis")), str(d_dict.has("local_basis")), d_desc])

	if A_att.get("attached") == true:
		A_att.call("detach")
		var exc_imm: Array = A.get_collision_exceptions()
		say("INFO 5 etat immediat apres A_att.detach() (synchrone, sans attente): attached=%s freeze=%s target='%s' | exceptions n=%d contient_veh=%s liste=%s | _ray_exclude: %s" % [str(A_att.get("attached")), str(A.freeze), str(A_att.get("target_path")), exc_imm.size(), str(exc_has_rid(exc_imm, veh_rid) or exc_has_body(exc_imm, veh)), str(exc_desc(exc_imm)), ray_exc_summary(veh, A_rid)])
	else:
		say("INFO 5 detach non appele (attached deja false)")
	await get_tree().create_timer(0.6).timeout
	await get_tree().physics_frame
	await get_tree().physics_frame
	var exc5d: Array = A.get_collision_exceptions()
	var e5d_exc: bool = not exc_has_rid(exc5d, veh_rid) and not exc_has_body(exc5d, veh)
	var ex5d: Variant = veh.get(&"_ray_exclude")
	var e5d_ray: bool = ex5d is Array and not (ex5d as Array).has(A_rid)
	var e5d_att: bool = A_att.get("attached") == false
	var e5d_frz: bool = A.freeze == false
	check("5.detach", e5d_att and e5d_frz and e5d_exc and e5d_ray, "0.6s apres detach: attached=%s freeze=%s target='%s' (attendu: attached=false freeze=false target='') | exceptions n=%d sans_veh=%s liste=%s | _ray_exclude: %s | A.pos=%s | metas A: parked_in=%s carry_frozen=%s riding_on=%s sleeping=%s" % [str(A_att.get("attached")), str(A.freeze), str(A_att.get("target_path")), exc5d.size(), str(e5d_exc), str(exc_desc(exc5d)), ray_exc_summary(veh, A_rid), fmt_v(A.global_position), str(A.has_meta(&"parked_in")), str(A.has_meta(&"carry_frozen")), str(A.has_meta(&"riding_on")), str(A.sleeping)])

	if d_is_dict:
		say("INFO 5 chargement: A_att.load_data(d) t=%.1fs (A.pos avant=%s freeze=%s)" % [elapsed(), fmt_v(A.global_position), str(A.freeze)])
		A_att.call("load_data", d_dict)
	else:
		say("INFO 5 load_data non appele: save_data n'a pas renvoye de Dictionary (%s)" % d_desc)
	await get_tree().create_timer(2.2).timeout
	await get_tree().physics_frame
	var e5l_att: bool = A_att.get("attached") == true
	var e5l_tgt: bool = str(A_att.get("target_path")) == str(d_dict.get("target", "")) and e5l_att
	var rel3: Transform3D = op.global_transform.affine_inverse() * A.global_transform
	var ang5l: float = basis_angle(rel0.basis, rel3.basis)
	var pos5l: float = rel0.origin.distance_to(rel3.origin)
	var e5l_pose: bool = ang5l < 0.5 and pos5l < 0.05
	var exc5l: Array = A.get_collision_exceptions()
	var e5l_exc: bool = exc_has_rid(exc5l, veh_rid) or exc_has_body(exc5l, veh)
	var ex5l: Variant = veh.get(&"_ray_exclude")
	var e5l_ray: bool = ex5l is Array and (ex5l as Array).has(A_rid)
	check("5.load", e5l_att and e5l_tgt and e5l_pose and e5l_exc and e5l_ray and A.freeze == true, "apres load_data: attached=%s target_path='%s' attendu='%s' freeze=%s | rel3 vs rel0: angle=%.5f deg (<0.5: %s) distance=%.5f m (<0.05: %s) | exceptions n=%d contient_veh=%s liste=%s | _ray_exclude: %s | rel3: %s" % [str(A_att.get("attached")), str(A_att.get("target_path")), str(d_dict.get("target", "")), str(A.freeze), ang5l, str(ang5l < 0.5), pos5l, str(pos5l < 0.05), exc5l.size(), str(e5l_exc), str(exc_desc(exc5l)), ray_exc_summary(veh, A_rid), fmt_t(rel3)])

	if A_att.get("attached") == true:
		A_att.call("detach")
	else:
		say("INFO 5 cleanup: detach non appele (attached deja false)")
	await get_tree().create_timer(0.6).timeout
	await get_tree().physics_frame
	await get_tree().physics_frame
	var exc5c: Array = A.get_collision_exceptions()
	var e5c_exc: bool = not exc_has_rid(exc5c, veh_rid) and not exc_has_body(exc5c, veh)
	var ex5c: Variant = veh.get(&"_ray_exclude")
	var e5c_ray: bool = ex5c is Array and not (ex5c as Array).has(A_rid)
	var e5c_att: bool = A_att.get("attached") == false
	var e5c_frz: bool = A.freeze == false
	check("5.cleanup", e5c_att and e5c_frz and e5c_exc and e5c_ray, "apres detach final: attached=%s freeze=%s target='%s' | exceptions n=%d sans_veh=%s liste=%s | _ray_exclude: %s | A.pos=%s" % [str(A_att.get("attached")), str(A.freeze), str(A_att.get("target_path")), exc5c.size(), str(e5c_exc), str(exc_desc(exc5c)), ray_exc_summary(veh, A_rid), fmt_v(A.global_position)])

	# ================= TEST 6 : regression attache caisse (vehicule) =================
	var at6: Vector3 = veh.global_position + Vector3(0.0, 1.9, 0.0)
	var vp6: Vector3 = veh.global_position
	var vb6: Basis = veh.global_basis.orthonormalized()
	var exp_veh_path: String = str(scene.get_path_to(veh))
	say("INFO TEST 6 attache caisse (regression): A_att.attach_to(veh=%s, %s, UP) sans arg snap t=%.1fs" % [str(veh.name), fmt_v(at6), elapsed()])
	A_att.call("attach_to", veh, at6, Vector3.UP)
	await get_tree().create_timer(0.8).timeout
	await get_tree().physics_frame
	var exc6: Array = A.get_collision_exceptions()
	var e6a_exc: bool = exc_has_rid(exc6, veh_rid) or exc_has_body(exc6, veh)
	var ex6: Variant = veh.get(&"_ray_exclude")
	var e6a_ray: bool = ex6 is Array and (ex6 as Array).has(A_rid)
	var e6a_att: bool = A_att.get("attached") == true
	var e6a_tgt: bool = str(A_att.get("target_path")) == exp_veh_path
	var e6a_frz: bool = A.freeze == true
	check("6.attach", e6a_att and e6a_tgt and e6a_frz and e6a_exc and e6a_ray, "attache caisse: attached=%s target_path='%s' attendu='%s' freeze=%s | exceptions n=%d contient_veh=%s liste=%s | _ray_exclude: %s | A.pos=%s rel_veh=%s" % [str(A_att.get("attached")), str(A_att.get("target_path")), exp_veh_path, str(A.freeze), exc6.size(), str(e6a_exc), str(exc_desc(exc6)), ray_exc_summary(veh, A_rid), fmt_v(A.global_position), fmt_v(veh.to_local(A.global_position))])
	var vmove6: float = vp6.distance_to(veh.global_position)
	var vrot6: float = basis_angle(vb6, veh.global_basis)
	check("6.stab", vmove6 < 0.25 and vrot6 < 3.0, "stabilite vehicule pendant l'attache caisse (0.8s): deplacement=%.4f m (<0.25: %s) rotation=%.4f deg (<3.0: %s) | veh.pos avant=%s apres=%s | vvel=%.4f m/s omega=%.4f rad/s sleeping=%s" % [vmove6, str(vmove6 < 0.25), vrot6, str(vrot6 < 3.0), fmt_v(vp6), fmt_v(veh.global_position), veh.linear_velocity.length(), veh.angular_velocity.length(), str(veh.get("sleeping"))])
	if A_att.get("attached") == true:
		A_att.call("detach")
	else:
		say("INFO TEST 6 detach non appele (attached deja false)")
	await get_tree().create_timer(0.6).timeout
	await get_tree().physics_frame
	await get_tree().physics_frame
	var exc6d: Array = A.get_collision_exceptions()
	var e6d_exc: bool = not exc_has_rid(exc6d, veh_rid) and not exc_has_body(exc6d, veh)
	var ex6d: Variant = veh.get(&"_ray_exclude")
	var e6d_ray: bool = ex6d is Array and not (ex6d as Array).has(A_rid)
	var e6d_att: bool = A_att.get("attached") == false
	var e6d_frz: bool = A.freeze == false
	var e6d_tgt: bool = str(A_att.get("target_path")) == ""
	check("6.detach", e6d_att and e6d_frz and e6d_ray and e6d_exc and e6d_tgt, "detach apres attache caisse: attached=%s freeze=%s target='%s' | _ray_exclude: %s | exceptions n=%d sans_veh=%s liste=%s | etat final A: %s" % [str(A_att.get("attached")), str(A.freeze), str(A_att.get("target_path")), ray_exc_summary(veh, A_rid), exc6d.size(), str(e6d_exc), str(exc_desc(exc6d)), flags(A_att)])

	_finish()


func _finish() -> void:
	if finished:
		return
	finished = true
	if fails.is_empty():
		say("RESULT: PASS (%d/%d checks, %d skipped)" % [passed, checks, skipped])
	else:
		say("RESULT: FAIL (%d/%d checks, %d skipped)" % [passed, checks, skipped])
		for x in fails:
			say("ECHEC " + str(x))
	say("DONE")
	if out != null:
		out.close()
