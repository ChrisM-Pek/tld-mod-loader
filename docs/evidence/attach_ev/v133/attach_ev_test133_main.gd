extends Node
# attach_ev_test133 - temporary functional test mod for Attach Everything v1.3.1 + v1.3.2 + v1.3.3
# Checks: _snap/_reset_snap (v1.3.1), attach on opening + metas (v1.3.3), _keep_off_tick robustness (v1.3.3),
# smooth rendering of opening-attached object while vehicle moves (v1.3.2), detach cleanup (v1.3.3).
# Writes every result line to user://logs/attach_ev_test133.txt (flushed) and prints it too.

const OUT_PATH := "user://logs/attach_ev_test133.txt"
const ATTACH_SRC := "addons/tld_items/tld_attach.gd"
const SNAP_FLAT := 0
const SNAP_CLOSEST := 1
const SNAP_ORIGIN := 2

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

# --- smoothness measurement state (v1.3.2), sampled in _process at priority 1000 (after Attachable priority 50) ---
var sm_active: bool = false
var sm_done: bool = false
var sm_frames: int = 0
var sm_want: int = 45
var sm_A: RigidBody3D = null
var sm_att: Node = null
var sm_veh: RigidBody3D = null
var sm_op: Node3D = null
var sm_prev_act: Vector3
var sm_prev_old: Vector3
var sm_prev_veh: Vector3
var sm_has_prev: bool = false
var sm_max_err_new: float = 0.0
var sm_max_err_old: float = 0.0
var sm_sum_err_new: float = 0.0
var sm_stutter_act: int = 0
var sm_stutter_old: int = 0
var sm_n_veh_moves: int = 0
var sm_frac_min: float = 2.0
var sm_frac_max: float = -1.0
var sm_dt_sum: float = 0.0
var sm_d_act_min: float = INF
var sm_d_act_max: float = 0.0
var sm_d_old_min: float = INF
var sm_d_old_max: float = 0.0
var sm_d_veh_max: float = 0.0
var sm_err_act_vs_old_max: float = 0.0
var sm_abort: String = ""


func _ready() -> void:
	process_priority = 1000
	out = FileAccess.open(OUT_PATH, FileAccess.WRITE)
	t0 = Time.get_ticks_msec()
	_watchdog()
	_run()


func _watchdog() -> void:
	await get_tree().create_timer(140.0, true, false, true).timeout
	if not finished:
		say("RESULT: FAIL (watchdog: script interrompu avant la fin, %d/%d checks)" % [passed, checks])
		say("DONE")
		if out != null:
			out.close()


func say(s: String) -> void:
	if out != null:
		out.store_line(s)
		out.flush()
	print("[attach_ev_test133] " + s)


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


func basis_angle(a: Basis, b: Basis) -> float:
	var qa: Quaternion = a.orthonormalized().get_rotation_quaternion()
	var qb: Quaternion = b.orthonormalized().get_rotation_quaternion()
	var d: float = clampf(absf(qa.dot(qb)), 0.0, 1.0)
	return rad_to_deg(2.0 * acos(d))


func fmt_v(v: Vector3) -> String:
	return "(%.4f,%.4f,%.4f)" % [v.x, v.y, v.z]


func fmt_t(t: Transform3D) -> String:
	return "origin=%s basis_x=%s basis_y=%s basis_z=%s" % [fmt_v(t.origin), fmt_v(t.basis.x), fmt_v(t.basis.y), fmt_v(t.basis.z)]


func script_path_of(n: Node) -> String:
	var s: Variant = n.get_script()
	if s != null and s is Script:
		return str((s as Script).resource_path)
	return ""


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


func snap_str(d: Variant) -> String:
	if d is Dictionary:
		var dd: Dictionary = d as Dictionary
		return "{%s}" % ", ".join(PackedStringArray(["true: %s" % str(dd.get(true)), "false: %s" % str(dd.get(false))]))
	return str(d)


func ray_exc_summary(veh_n: Node, a_rid: RID) -> String:
	var ex: Variant = veh_n.get(&"_ray_exclude")
	if ex is Array:
		var arr: Array = ex as Array
		return "is_Array=true taille=%d contient_A.rid=%s elements=%s" % [arr.size(), str(arr.has(a_rid)), str(arr)]
	return "is_Array=false valeur=" + str(ex)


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


func _cmp_cand(x: Dictionary, y: Dictionary) -> bool:
	var mx: float = float((x["body"] as RigidBody3D).mass)
	var my: float = float((y["body"] as RigidBody3D).mass)
	if absf(mx - my) > 1e-9:
		return mx < my
	return str((x["body"] as Node).name) < str((y["body"] as Node).name)


# --- smoothness sampling (called by Godot each idle frame, after Attachable._process thanks to process_priority 1000) ---
func _process(dt: float) -> void:
	if not sm_active or sm_done:
		return
	sm_frames += 1
	if sm_A == null or not is_instance_valid(sm_A) or sm_att == null or not is_instance_valid(sm_att) or sm_veh == null or not is_instance_valid(sm_veh) or sm_op == null or not is_instance_valid(sm_op):
		sm_abort = "objet/vehicule/ouvrant invalide pendant la mesure"
		sm_done = true
		sm_active = false
		return
	var pnt: Vector3 = sm_att.get("point")
	var lb: Basis = sm_att.get("_local_basis")
	var hg: Vector3 = sm_att.get("hang_at")
	var op_loc: Transform3D = sm_veh.global_transform.affine_inverse() * sm_op.global_transform
	var vt: Transform3D = sm_veh.get_global_transform_interpolated()
	var on_new: Transform3D = vt * op_loc
	var bnew: Basis = on_new.basis.orthonormalized() * lb
	var pos_new: Vector3 = (on_new * pnt) - bnew * hg
	var on_old: Transform3D = sm_op.global_transform
	var bold: Basis = on_old.basis.orthonormalized() * lb
	var pos_old: Vector3 = (on_old * pnt) - bold * hg
	var apos: Vector3 = sm_A.global_position
	var err_new: float = apos.distance_to(pos_new)
	var err_old: float = apos.distance_to(pos_old)
	sm_max_err_new = maxf(sm_max_err_new, err_new)
	sm_max_err_old = maxf(sm_max_err_old, err_old)
	sm_sum_err_new += err_new
	sm_err_act_vs_old_max = maxf(sm_err_act_vs_old_max, apos.distance_to(pos_old))
	var vi: Vector3 = vt.origin
	var fr: float = Engine.get_physics_interpolation_fraction()
	sm_frac_min = minf(sm_frac_min, fr)
	sm_frac_max = maxf(sm_frac_max, fr)
	sm_dt_sum += dt
	if sm_has_prev:
		var d_act: float = apos.distance_to(sm_prev_act)
		var d_old: float = pos_old.distance_to(sm_prev_old)
		var d_veh: float = vi.distance_to(sm_prev_veh)
		sm_d_act_min = minf(sm_d_act_min, d_act)
		sm_d_act_max = maxf(sm_d_act_max, d_act)
		sm_d_old_min = minf(sm_d_old_min, d_old)
		sm_d_old_max = maxf(sm_d_old_max, d_old)
		sm_d_veh_max = maxf(sm_d_veh_max, d_veh)
		if d_veh > 0.003:
			sm_n_veh_moves += 1
			if d_act < 0.0005:
				sm_stutter_act += 1
			if d_old < 0.0005:
				sm_stutter_old += 1
	sm_prev_act = apos
	sm_prev_old = pos_old
	sm_prev_veh = vi
	sm_has_prev = true
	if sm_frames >= sm_want:
		sm_active = false
		sm_done = true


func _sm_reset(A: RigidBody3D, att: Node, veh: RigidBody3D, op: Node3D, n: int) -> void:
	sm_A = A
	sm_att = att
	sm_veh = veh
	sm_op = op
	sm_want = n
	sm_frames = 0
	sm_has_prev = false
	sm_max_err_new = 0.0
	sm_max_err_old = 0.0
	sm_sum_err_new = 0.0
	sm_stutter_act = 0
	sm_stutter_old = 0
	sm_n_veh_moves = 0
	sm_frac_min = 2.0
	sm_frac_max = -1.0
	sm_dt_sum = 0.0
	sm_d_act_min = INF
	sm_d_act_max = 0.0
	sm_d_old_min = INF
	sm_d_old_max = 0.0
	sm_d_veh_max = 0.0
	sm_err_act_vs_old_max = 0.0
	sm_abort = ""
	sm_done = false
	sm_active = true


func _push_vehicle(veh: RigidBody3D, dir: Vector3, seconds: float) -> float:
	var p0: Vector3 = veh.global_position
	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	var frames: int = int(round(seconds / dt))
	if veh.freeze:
		veh.freeze = false
	veh.sleeping = false
	for i in frames:
		veh.sleeping = false
		veh.linear_velocity += dir * 4.0 * dt
		await get_tree().physics_frame
	return p0.distance_to(veh.global_position)


func _run() -> void:
	var vi: Dictionary = Engine.get_version_info()
	say("BOOT t=%.1fs engine=%s display=%s headless=%s pid=%d test=attach_ev_test133" % [elapsed(), str(vi.get("string", "?")), DisplayServer.get_name(), str(DisplayServer.get_name() == "headless"), OS.get_process_id()])

	# ---- 1. wait for world ----
	var waited: float = 0.0
	while waited < 110.0:
		if get_tree().get_first_node_in_group(&"tld_things") != null and thing_bodies().size() >= 20:
			break
		await get_tree().create_timer(0.5).timeout
		waited += 0.5
	var things_node: Node = get_tree().get_first_node_in_group(&"tld_things")
	var nb_wait: int = thing_bodies().size()
	scene = get_tree().current_scene
	say("INFO 1.0 monde pret apres %.1fs t=%.1fs tld_things=%s bodies_thing=%d scene=%s" % [waited, elapsed(), (str(things_node.get_path()) if things_node != null else "null"), nb_wait, (str(scene.name) if scene != null else "null")])
	if things_node == null or nb_wait < 20 or scene == null:
		check("1.0", false, "monde non pret apres 110s (tld_things=%s bodies=%d scene=%s)" % [str(things_node != null), nb_wait, str(scene != null)])
		_finish()
		return
	await get_tree().create_timer(5.0).timeout
	scene = get_tree().current_scene
	if scene == null:
		check("1.0", false, "current_scene null apres stabilisation")
		_finish()
		return
	check("1.0", true, "monde pret: tld_things=%s bodies_thing=%d scene=%s stabilisation 5s OK (t=%.1fs)" % [str(things_node.get_path()), thing_bodies().size(), str(scene.name), elapsed()])

	# ---- 2. attach controller ----
	find_attach()
	if attach_node != null:
		attach_script = attach_node.get_script() as Script
	else:
		attach_script = null
	if attach_node == null:
		check("2.a", false, "controleur Attach introuvable (aucun noeud avec script '*%s')" % ATTACH_SRC)
		_finish()
		return
	var snap0: Variant = attach_node.get(&"_snap")
	say("INFO 2.0 controleur Attach: path=%s class=%s script='%s' | _snap=%s" % [str(attach_node.get_path()), attach_node.get_class(), script_path_of(attach_node), snap_str(snap0)])
	var snap_dict: Dictionary = snap0 as Dictionary if snap0 is Dictionary else {}
	var e2a: bool = snap0 is Dictionary and int(snap_dict.get(false, -1)) == SNAP_CLOSEST and int(snap_dict.get(true, -1)) == SNAP_FLAT
	check("2.a", e2a, "_snap initial: %s | attendu {true: 0, false: 1} (SNAP_FLAT / SNAP_CLOSEST)" % [snap_str(snap0)])
	var has_reset: bool = attach_node.has_method("_reset_snap") or (attach_script != null and attach_script.has_method("_reset_snap"))
	check("2.b", has_reset, "methode _reset_snap: attach_node.has_method('_reset_snap')=%s script.has_method=%s" % [str(attach_node.has_method("_reset_snap")), str(attach_script != null and attach_script.has_method("_reset_snap"))])
	if snap0 is not Dictionary or not has_reset:
		_finish()
		return

	# ---- 3. _reset_snap (v1.3.1) ----
	var gen_body: RigidBody3D = null
	var gen_att: Node = null
	for b in thing_bodies():
		var att: Node = (b as Node).get_node_or_null(^"Attachable")
		if att == null or not is_instance_valid(att):
			continue
		if att.get("flat") == false:
			gen_body = b as RigidBody3D
			gen_att = att
			break
	if gen_att == null:
		check("3.a", false, "aucun objet du groupe thing avec enfant Attachable flat=false")
		_finish()
		return
	say("INFO 3.0 objet generique Ag: name=%s class=%s path='%s' Attachable=%s(script='%s') sits=%s rigid=%s flat=%s attached=%s" % [str(gen_body.name), gen_body.get_class(), thing_path(gen_body), str(gen_att.name), script_path_of(gen_att), str(gen_att.get("sits")), str(gen_att.get("rigid")), str(gen_att.get("flat")), str(gen_att.get("attached"))])
	snap_dict[false] = SNAP_FLAT
	var s3a: int = int((attach_node.get(&"_snap") as Dictionary).get(false, -99))
	attach_node.call("_reset_snap", gen_att)
	var s3b_false: int = int((attach_node.get(&"_snap") as Dictionary).get(false, -99))
	var s3b_true: int = int((attach_node.get(&"_snap") as Dictionary).get(true, -99))
	var ok3a: bool = s3a == SNAP_FLAT and s3b_false == SNAP_CLOSEST and s3b_true == SNAP_FLAT
	check("3.a", ok3a, "_reset_snap(Ag flat=false de '%s'): _snap[false] avant=%d (0=FLAT) -> apres=%d (attendu 1=CLOSEST), _snap[true]=%d (inchange, attendu 0) | _snap apres=%s" % [str(gen_body.name), s3a, s3b_false, s3b_true, snap_str(attach_node.get(&"_snap"))])

	var rak_body: RigidBody3D = null
	var rak_att: Node = null
	for b2 in thing_bodies():
		var att2: Node = (b2 as Node).get_node_or_null(^"Attachable")
		if att2 == null or not is_instance_valid(att2):
			continue
		if att2.get("flat") == true and att2.get("sits") == true:
			rak_body = b2 as RigidBody3D
			rak_att = att2
			break
	if rak_att == null:
		check("3.b", false, "aucun objet du groupe thing avec Attachable flat=true et sits=true (raklap)")
	else:
		say("INFO 3.0 raklap Ak: name=%s class=%s path='%s' Attachable=%s sits=%s rigid=%s flat=%s attached=%s" % [str(rak_body.name), rak_body.get_class(), thing_path(rak_body), str(rak_att.name), str(rak_att.get("sits")), str(rak_att.get("rigid")), str(rak_att.get("flat")), str(rak_att.get("attached"))])
		snap_dict[true] = SNAP_CLOSEST
		attach_node.call("_reset_snap", rak_att)
		var s4_true: int = int((attach_node.get(&"_snap") as Dictionary).get(true, -99))
		var s4_false: int = int((attach_node.get(&"_snap") as Dictionary).get(false, -99))
		var ok3b: bool = s4_true == SNAP_CLOSEST and s4_false == SNAP_CLOSEST
		snap_dict[true] = SNAP_FLAT
		var s4_restored: int = int((attach_node.get(&"_snap") as Dictionary).get(true, -99))
		check("3.b", ok3b, "_reset_snap(Ak flat=true de '%s'): _snap[true] avant=1 (CLOSEST) -> apres=%d (inchange, attendu 1), _snap[false]=%d | restaure _snap[true]=%d -> _snap=%s" % [str(rak_body.name), s4_true, s4_false, s4_restored, snap_str(attach_node.get(&"_snap"))])

	# ---- 4. vehicle / opening / attach ----
	var vehicles: Array = []
	for vv in get_tree().get_nodes_in_group(&"vehicle"):
		if vv is Node3D and is_instance_valid(vv) and not vv.is_queued_for_deletion() and vv.is_inside_tree():
			vehicles.append(vv)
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
		check("4.a", false, "aucun vehicule du groupe vehicle avec un ouvrant monte ayant des boxes (vehicules=%d)" % vehicles.size())
		_finish()
		return
	var ops: Array = veh.get(&"openings") as Array
	say("INFO 4.0 vehicule=%s(%s) path='%s' pos=%s sleeping=%s freeze=%s openings=%d | vehicles dans le groupe=%d" % [str(veh.name), veh.get_class(), str(scene.get_path_to(veh)), fmt_v(veh.global_position), str(veh.get("sleeping")), str(veh.freeze), ops.size(), vehicles.size()])
	# log des ouvrants
	for i in ops.size():
		var on3: Variant = ops[i]
		if on3 != null and is_instance_valid(on3) and on3 is Node3D:
			var bxv3: Variant = on3.call("boxes")
			var nbx: int = (bxv3 as Array).size() if bxv3 is Array else -1
			say("INFO 4.0 ouvrant[%d] title='%s' name='%s' mounted=%s open_angle=%.4f amount=%.3f target=%.3f boxes=%d" % [i, str(on3.get("title")), str((on3 as Node).name), str(on3.get("mounted")), float(on3.get("open_angle")), float(on3.get("amount")), float(on3.get("target")), nbx])
	var op: Node3D = null
	for o2 in ops:
		if o2 != null and is_instance_valid(o2) and o2 is Node3D and o2.get("mounted") == true:
			var bxv2: Variant = o2.call("boxes")
			if bxv2 is Array and not (bxv2 as Array).is_empty() and absf(float(o2.get("open_angle"))) > 0.0001:
				op = o2 as Node3D
				break
	if op == null:
		check("4.a", false, "aucun ouvrant monte avec boxes et open_angle != 0 sur %s" % str(veh.name))
		_finish()
		return
	var op_path: String = str(scene.get_path_to(op))
	var boxes_op: Array = op.call("boxes") as Array
	var op_center: Vector3 = op.global_transform * (((boxes_op[0] as Array)[1]) as Transform3D).origin
	var veh_rid: RID = veh.get_rid()
	say("INFO 4.0 ouvrant retenu: name='%s' path='%s' title='%s' mounted=%s open_angle=%.4f center=%s boxes=%d" % [str(op.name), op_path, str(op.get("title")), str(op.get("mounted")), float(op.get("open_angle")), fmt_v(op_center), boxes_op.size()])

	var cands: Array = []
	for b3 in thing_bodies():
		var bb: RigidBody3D = b3 as RigidBody3D
		if bb == veh or bb.is_in_group(&"vehicle"):
			continue
		var att3: Node = bb.get_node_or_null(^"Attachable")
		if att3 == null or not is_instance_valid(att3):
			continue
		if att3.get("sits") != true or att3.get("flat") != false:
			continue
		if att3.get("attached") == true:
			continue
		if bb.freeze:
			continue
		if thing_path(bb).contains("/parts/"):
			continue
		if float(bb.mass) > 5.0:
			continue
		cands.append({"body": bb, "att": att3})
	say("INFO 4.0 candidats A (groupe thing, Attachable sits=true flat=false, non gele, non attache, hors /parts/, masse<=5kg): %d" % cands.size())
	if cands.is_empty():
		check("4.a", false, "aucun candidat objet A")
		_finish()
		return
	cands.sort_custom(_cmp_cand)
	var A: RigidBody3D = cands[0]["body"] as RigidBody3D
	var A_att: Node = cands[0]["att"] as Node
	if A_att == null or not is_instance_valid(A_att) or not A_att.has_method("attach_to") or not A_att.has_method("detach"):
		check("4.a", false, "A=%s sans composant Attachable utilisable: %s" % [str(A.name), obj_desc(A_att)])
		_finish()
		return
	var A_rid: RID = A.get_rid()
	var pre_no_cargo: bool = A.has_meta(&"no_cargo")
	var pre_never_parked: bool = A.has_meta(&"never_parked")
	say("INFO 4.0 A=%s mass=%.3f path='%s' pos=%s freeze=%s rid=%s att={sits=%s rigid=%s flat=%s attached=%s} | metas AVANT attache (non modifiees par le test): no_cargo=%s never_parked=%s" % [str(A.name), A.mass, thing_path(A), fmt_v(A.global_position), str(A.freeze), str(A_rid), str(A_att.get("sits")), str(A_att.get("rigid")), str(A_att.get("flat")), str(A_att.get("attached")), str(pre_no_cargo), str(pre_never_parked)])

	var b_pre: Basis = A.global_basis.orthonormalized()
	say("INFO 4.0 attach_to(op, center=%s, UP) sans arg snap (defaut CLOSEST pour flat=false) t=%.1fs | _snap=%s | b_pre=%s" % [fmt_v(op_center), elapsed(), snap_str(attach_node.get(&"_snap")), fmt_t(A.global_transform)])
	A_att.call("attach_to", op, op_center, Vector3.UP)
	await get_tree().create_timer(0.7).timeout
	await get_tree().physics_frame

	var e4_att: bool = A_att.get("attached") == true
	var e4_tgt: bool = str(A_att.get("target_path")) == op_path
	var e4_frz: bool = A.freeze == true
	var ang4: float = basis_angle(b_pre, A.global_basis)
	var ok4a: bool = e4_att and e4_tgt and e4_frz and ang4 < 0.5
	check("4.a", ok4a, "attache sur l'ouvrant: attached=%s target_path='%s' (attendu='%s': %s) freeze=%s | angle(b_pre, A.global_basis)=%.4f deg (<0.5: %s) | A.pos=%s b_post=%s" % [str(A_att.get("attached")), str(A_att.get("target_path")), op_path, str(e4_tgt), str(A.freeze), ang4, str(ang4 < 0.5), fmt_v(A.global_position), fmt_t(A.global_transform)])

	var exc4: Array = A.get_collision_exceptions()
	var e4_exc: bool = exc_has_rid(exc4, veh_rid) or exc_has_body(exc4, veh)
	var ex4: Variant = veh.get(&"_ray_exclude")
	var e4_ray: bool = ex4 is Array and (ex4 as Array).has(A_rid)
	var e4_nc: bool = A.has_meta(&"no_cargo")
	var e4_np: bool = A.has_meta(&"never_parked")
	var ok4b: bool = e4_exc and e4_ray and e4_nc and e4_np
	check("4.b", ok4b, "exceptions de collision de A: n=%d contient_veh=%s liste=%s | veh._ray_exclude: %s | metas A: no_cargo=%s never_parked=%s (true attendu)" % [exc4.size(), str(e4_exc), str(exc_desc(exc4)), ray_exc_summary(veh, A_rid), str(e4_nc), str(e4_np)])

	# ---- 5. robustesse _keep_off_tick (v1.3.3) : simulation d'un systeme hostile ----
	var exc_pre5: Array = A.get_collision_exceptions()
	var ray_pre5: Variant = veh.get(&"_ray_exclude")
	say("INFO 5.0 AVANT hostile: A.freeze=%s A.linear_velocity=%s | exceptions A n=%d contient_veh=%s | _ray_exclude: %s" % [str(A.freeze), fmt_v(A.linear_velocity), exc_pre5.size(), str(exc_has_rid(exc_pre5, veh_rid) or exc_has_body(exc_pre5, veh)), ray_exc_summary(veh, A_rid)])
	veh.remove_collision_exception_with(A)
	var rex5: Variant = veh.get(&"_ray_exclude")
	if rex5 is Array:
		(rex5 as Array).erase(A_rid)
	A.freeze = false
	A.linear_velocity = Vector3(1.0, 1.0, 1.0)
	var exc_h: Array = A.get_collision_exceptions()
	var ray_h: Variant = veh.get(&"_ray_exclude")
	say("INFO 5.0 HOSTILE applique: veh.remove_collision_exception_with(A); _ray_exclude.erase(A.rid); A.freeze=false; A.linear_velocity=(1,1,1) -> immediat: A.freeze=%s | exceptions A contient_veh=%s | _ray_exclude contient_A.rid=%s" % [str(A.freeze), str(exc_has_rid(exc_h, veh_rid) or exc_has_body(exc_h, veh)), str(ray_h is Array and (ray_h as Array).has(A_rid))])
	var vp5: Vector3 = veh.global_position
	var vb5: Basis = veh.global_basis.orthonormalized()
	for i in 6:
		await get_tree().physics_frame
	var exc_a: Array = A.get_collision_exceptions()
	var e5_exc: bool = exc_has_rid(exc_a, veh_rid) or exc_has_body(exc_a, veh)
	var ex_a: Variant = veh.get(&"_ray_exclude")
	var e5_ray: bool = ex_a is Array and (ex_a as Array).has(A_rid)
	var e5_frz: bool = A.freeze == true
	var e5_att: bool = A_att.get("attached") == true
	var ok5: bool = e5_exc and e5_ray and e5_frz and e5_att
	check("5.a", ok5, "apres 6 frames physiques: exceptions A contient_veh=%s (n=%d liste=%s) | _ray_exclude: %s | A.freeze=%s (true attendu) A.linear_velocity=%s A.angular_velocity=%s | attached=%s | veh deplacement=%.4f m rotation=%.4f deg" % [str(e5_exc), exc_a.size(), str(exc_desc(exc_a)), ray_exc_summary(veh, A_rid), str(A.freeze), fmt_v(A.linear_velocity), fmt_v(A.angular_velocity), str(e5_att), vp5.distance_to(veh.global_position), basis_angle(vb5, veh.global_basis)])

	# _wheel_q (raycasts de roues) : non nul apres quelques frames eveillees, exclude contient le rid de A
	if bool(veh.get("sleeping")):
		say("INFO 5.0 veh.sleeping=true -> veh.sleeping=false")
		veh.sleeping = false
	for i in 4:
		veh.sleeping = false
		await get_tree().physics_frame
	var wq: Variant = veh.get("_wheel_q")
	var wq_ok: bool = wq != null and wq is PhysicsRayQueryParameters3D
	var wq_has: bool = false
	var wq_exc_s: String = "null"
	if wq_ok:
		var wqe: Array = (wq as PhysicsRayQueryParameters3D).exclude
		wq_has = wqe.has(A_rid)
		wq_exc_s = "taille=%d contient_A.rid=%s elements=%s" % [wqe.size(), str(wq_has), str(wqe)]
	check("5.b", wq_ok and wq_has, "veh._wheel_q=%s exclude: %s | same_array_as_ray_exclude=%s | A.rid=%s | veh.sleeping=%s" % [("non null" if wq_ok else "null"), wq_exc_s, str(wq_ok and (wq as PhysicsRayQueryParameters3D).exclude == (veh.get(&"_ray_exclude") as Array)), str(A_rid), str(veh.get("sleeping"))])

	# ---- 6. fluidite (v1.3.2) : la voiture roule, on echantillonne ~45 frames d'affichage ----
	var dt_phys: float = 1.0 / float(Engine.physics_ticks_per_second)
	var veh_forward: Vector3 = -veh.global_basis.z
	var disp_fwd: float = await _push_vehicle(veh, veh_forward, 1.5)
	var pushed_dir: String = "avant (-basis.z)"
	if disp_fwd < 0.05:
		var disp_back: float = await _push_vehicle(veh, -veh_forward, 1.5)
		say("INFO 6.0 poussee avant: deplacement=%.4f m (<0.05 m) -> poussee arriere: deplacement=%.4f m" % [disp_fwd, disp_back])
		if disp_back > disp_fwd:
			disp_fwd = disp_back
			pushed_dir = "arriere (+basis.z)"
	var vspd: float = veh.linear_velocity.length()
	say("INFO 6.0 poussee voiture pendant 1.5s (veh.linear_velocity += dir_%s * 4.0 * dt, dt=%.5f): deplacement=%.4f m, vitesse=%.3f m/s, sleeping=%s freeze=%s, A toujours attache=%s | echantillonnage dans _process (process_priority=1000, apres Attachable=50)" % [pushed_dir, dt_phys, disp_fwd, vspd, str(veh.get("sleeping")), str(veh.freeze), str(A_att.get("attached"))])
	var pts: int = 45
	_sm_reset(A, A_att, veh, op, pts)
	var sm_waited: float = 0.0
	while not sm_done and sm_waited < 15.0:
		await get_tree().process_frame
		sm_waited += 0.5
	var fps_mean: float = (float(sm_frames) / sm_dt_sum) if sm_dt_sum > 0.0 else 0.0
	var mean_err_new: float = (sm_sum_err_new / float(sm_frames)) if sm_frames > 0 else -1.0
	say("INFO 6.0 mesure: frames=%d/%d abort='%s' fps_idle_moyen=%.2f dt_sum=%.4fs frac min=%.4f max=%.4f (amplitude=%.4f) | frames ou la voiture bouge (d_veh>0.003): %d/%d | d_veh_max=%.5f" % [sm_frames, pts, sm_abort, fps_mean, sm_dt_sum, (sm_frac_min if sm_frac_max >= 0.0 else -1.0), maxf(sm_frac_max, 0.0), (maxf(sm_frac_max, 0.0) - sm_frac_min if sm_frac_max >= 0.0 else -1.0), sm_n_veh_moves, sm_frames, sm_d_veh_max])
	say("INFO 6.0 erreurs: max_err_new=%.6f m (moyenne=%.6f) | max_err_old=%.6f m | max|A.pos - pos_old|=%.6f m | d_act min=%.6f max=%.6f | d_old min=%.6f max=%.6f" % [sm_max_err_new, mean_err_new, sm_max_err_old, sm_err_act_vs_old_max, (sm_d_act_min if sm_d_act_min < INF else -1.0), sm_d_act_max, (sm_d_old_min if sm_d_old_min < INF else -1.0), sm_d_old_max])
	check("6.a", sm_abort == "" and sm_max_err_new < 0.01, "suivi fluide (v1.3.2): max_err_new=%.6f m (<0.01 attendu: %s) sur %d frames | abort='%s'" % [sm_max_err_new, str(sm_max_err_new < 0.01), sm_frames, sm_abort])
	check("6.b", sm_abort == "" and sm_stutter_act == 0, "saccades (objet actuel): stutter_act=%d (0 attendu) sur %d frames ou la voiture bouge (d_veh>0.003) | seuils: d_veh>0.003, d_act<0.0005" % [sm_stutter_act, sm_n_veh_moves])
	say("INFO 6.0 ancien comportement (reference, non bloquant): stutter_old=%d sur %d frames ou la voiture bouge | d_old min=%.6f max=%.6f | d_veh_max=%.5f | frac [%.4f, %.4f] | fps_idle_moyen=%.2f" % [sm_stutter_old, sm_n_veh_moves, (sm_d_old_min if sm_d_old_min < INF else -1.0), sm_d_old_max, sm_d_veh_max, (sm_frac_min if sm_frac_max >= 0.0 else -1.0), maxf(sm_frac_max, 0.0), fps_mean])

	# ---- 6.d detachement ----
	say("INFO 6.d detach: A_att.detach() t=%.1fs (avant: attached=%s freeze=%s)" % [elapsed(), str(A_att.get("attached")), str(A.freeze)])
	A_att.call("detach")
	await get_tree().create_timer(0.7).timeout
	await get_tree().physics_frame
	var exc6: Array = A.get_collision_exceptions()
	var e6_att: bool = A_att.get("attached") == false
	var e6_frz: bool = A.freeze == false
	var e6_exc: bool = not (exc_has_rid(exc6, veh_rid) or exc_has_body(exc6, veh))
	var ex6: Variant = veh.get(&"_ray_exclude")
	var e6_ray: bool = ex6 is Array and not (ex6 as Array).has(A_rid)
	var e6_nc: bool = A.has_meta(&"no_cargo")
	var e6_np: bool = A.has_meta(&"never_parked")
	var e6_nc_ok: bool = e6_nc == pre_no_cargo
	var e6_np_ok: bool = e6_np == pre_never_parked
	var ok6: bool = e6_att and e6_frz and e6_exc and e6_ray and e6_nc_ok and e6_np_ok
	check("6.c", ok6, "apres detach + 0.7s: attached=%s freeze=%s target='%s' | exceptions n=%d sans_veh=%s liste=%s | _ray_exclude: %s | metas: no_cargo=%s (avant attache=%s -> attendu %s), never_parked=%s (avant=%s -> attendu %s)" % [str(A_att.get("attached")), str(A.freeze), str(A_att.get("target_path")), exc6.size(), str(e6_exc), str(exc_desc(exc6)), ray_exc_summary(veh, A_rid), str(e6_nc), str(pre_no_cargo), str(pre_no_cargo), str(e6_np), str(pre_never_parked), str(pre_never_parked)])

	# restore snap defaults
	snap_dict[false] = SNAP_CLOSEST
	snap_dict[true] = SNAP_FLAT
	say("INFO 7.0 _snap final restaure: %s" % snap_str(attach_node.get(&"_snap")))
	_finish()


func _finish() -> void:
	if finished:
		return
	finished = true
	sm_active = false
	if fails.is_empty():
		say("RESULT: PASS (%d/%d checks, %d skipped)" % [passed, checks, skipped])
	else:
		say("RESULT: FAIL (%d/%d checks, %d skipped)" % [passed, checks, skipped])
		for f in fails:
			say("FAILED: " + str(f))
	say("DONE")
	if out != null:
		out.flush()
		out.close()
