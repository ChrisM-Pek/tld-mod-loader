extends Node
# attach_ev_test - temporary functional test mod for Attach Everything v1.1.0
# Writes every result line to user://logs/attach_ev_test.txt (flushed) and prints [attach_ev_test] ...

const OUT_PATH := "user://logs/attach_ev_test.txt"
const INV_PATH := "user://logs/attach_ev_inventory_v11.txt"
const ATT_SCRIPT_SUFFIX := "addons/tld_items/tld_attach.gd"
const ATTACHABLE_SUFFIX := "addons/tld_items/tld_attachable.gd"

var out: FileAccess
var inv_out: FileAccess
var t0: int = 0
var checks: int = 0
var passed: int = 0
var skipped: int = 0
var fails: Array = []
var scene: Node = null

func _ready() -> void:
	out = FileAccess.open(OUT_PATH, FileAccess.WRITE)
	inv_out = FileAccess.open(INV_PATH, FileAccess.WRITE)
	t0 = Time.get_ticks_msec()
	_run()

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

func basis_angle(a: Basis, b: Basis) -> float:
	var qa: Quaternion = a.orthonormalized().get_rotation_quaternion()
	var qb: Quaternion = b.orthonormalized().get_rotation_quaternion()
	var d: float = clampf(absf(qa.dot(qb)), 0.0, 1.0)
	return rad_to_deg(2.0 * acos(d))

func fmt_basis(b: Basis) -> String:
	return "x=(%.3f,%.3f,%.3f) y=(%.3f,%.3f,%.3f) z=(%.3f,%.3f,%.3f)" % [b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z]

func fmt_v(v: Vector3) -> String:
	return "(%.3f,%.3f,%.3f)" % [v.x, v.y, v.z]

func script_path_of(n: Node) -> String:
	var s: Variant = n.get_script()
	if s != null and s is Script:
		return str((s as Script).resource_path)
	return ""

func is_attachable_script(n: Node) -> bool:
	return script_path_of(n).ends_with(ATTACHABLE_SUFFIX)

func thing_path(b: Node) -> String:
	if b.has_meta(&"thing"):
		var m: Variant = b.get_meta(&"thing")
		if m is Array and (m as Array).size() >= 1:
			return str((m as Array)[0])
	return str(b.get("scene_file_path"))

func thing_kind(b: Node) -> String:
	if b.has_meta(&"thing"):
		var m: Variant = b.get_meta(&"thing")
		if m is Array and (m as Array).size() >= 2:
			return str((m as Array)[1])
	return ""

func att_nodes(b: Node) -> Array:
	var list: Array = []
	for c in b.get_children():
		if (c.name == &"Attachable" or c.name == &"Stuck") and c.get_script() != null and is_attachable_script(c):
			list.append(c)
	return list

func flags(a: Node) -> String:
	return "name=%s sits=%s rigid=%s flat=%s attached=%s target='%s'" % [str(a.name), str(a.get("sits")), str(a.get("rigid")), str(a.get("flat")), str(a.get("attached")), str(a.get("target_path"))]

func has_key(d: Dictionary, k: String) -> bool:
	return d.has(k) or d.has(StringName(k))

func get_key(d: Dictionary, k: String) -> Variant:
	if d.has(k):
		return d[k]
	if d.has(StringName(k)):
		return d[StringName(k)]
	return null

func thing_bodies() -> Array:
	var list: Array = []
	for n in get_tree().get_nodes_in_group(&"thing"):
		if n is RigidBody3D and is_instance_valid(n) and not n.is_queued_for_deletion() and n.is_inside_tree():
			list.append(n)
	return list

func _run() -> void:
	var vi: Dictionary = Engine.get_version_info()
	say("BOOT t=%.1fs engine=%s display=%s headless=%s pid=%d" % [elapsed(), str(vi.get("string", "?")), DisplayServer.get_name(), str(DisplayServer.get_name() == "headless"), OS.get_process_id()])

	# ---- wait for world ----
	var waited: float = 0.0
	while waited < 150.0:
		if get_tree().get_first_node_in_group(&"tld_things") != null and thing_bodies().size() >= 3:
			break
		await get_tree().create_timer(0.5).timeout
		waited += 0.5
	var things_node: Node = get_tree().get_first_node_in_group(&"tld_things")
	var nb_wait: int = thing_bodies().size()
	say("INFO monde pret apres %.1fs t=%.1fs tld_things=%s bodies_thing=%d" % [waited, elapsed(), (str(things_node.get_path()) if things_node != null else "null"), nb_wait])
	if things_node == null or nb_wait < 3:
		check("2.0", false, "monde non pret apres 150s (tld_things=%s bodies=%d)" % [str(things_node != null), nb_wait])
		_finish()
		return
	await get_tree().process_frame
	scene = get_tree().current_scene
	say("INFO current_scene=%s path=%s" % [(str(scene.name) if scene != null else "null"), (str(scene.get_path()) if scene != null else "-")])

	# ---- stabilize: poll until >= 20 bodies or 10 s max, then ensure >= 5 s total ----
	var st: float = 0.0
	while st < 10.0 and thing_bodies().size() < 20:
		await get_tree().create_timer(0.5).timeout
		st += 0.5
	var extra: float = maxf(5.0 - st, 0.5)
	await get_tree().create_timer(extra).timeout
	say("INFO stabilisation: attente_streaming=%.1fs attente_fixe=%.1fs total=%.1fs t=%.1fs" % [st, extra, st + extra, elapsed()])

	# ---- inventory ----
	var bodies: Array = thing_bodies()
	if inv_out != null:
		inv_out.store_line("=== inventaire attach_ev v11 %s scene=%s bodies=%d ===" % [Time.get_datetime_string_from_system(), (str(scene.name) if scene != null else "null"), bodies.size()])
	var total: int = bodies.size()
	var has_meta_n: int = 0
	var skeleton: int = 0
	var no_att: Array = []
	var generic: Array = []
	var gen_bad: Array = []
	var raklap: Array = []
	var raklap_bad: Array = []
	var raklap_bodies: Array = []
	var szelveny: Array = []
	var szel_bad: Array = []
	var orn: Array = []
	var orn_bad: Array = []
	var scr: Array = []
	var scr_bad: Array = []
	var named_att: int = 0
	var named_stuck: int = 0
	var with_att: int = 0
	var idx: int = 0
	for b in bodies:
		idx += 1
		var bb: RigidBody3D = b as RigidBody3D
		var bp: String = thing_path(bb)
		var bk: String = thing_kind(bb)
		if bb.has_meta(&"thing"):
			has_meta_n += 1
		var atts: Array = att_nodes(bb)
		var atts_desc: String = ""
		var has_named_att: bool = false
		var has_stuck: bool = false
		for a in atts:
			var an: Node = a as Node
			if an.name == &"Attachable":
				has_named_att = true
				named_att += 1
			elif an.name == &"Stuck":
				has_stuck = true
				named_stuck += 1
			atts_desc += " " + str(an.name) + "[" + flags(an) + "]"
		if inv_out != null:
			inv_out.store_line("#%d name=%s class=%s mass=%.3f frozen=%s meta=%s kind='%s' path='%s' pos=%s atts=%d%s" % [idx, str(bb.name), bb.get_class(), float(bb.mass), str(bb.freeze), str(bb.has_meta(&"thing")), bk, bp, fmt_v(bb.global_position), atts.size(), atts_desc])
		if bk == "skeleton":
			skeleton += 1
			continue
		if atts.is_empty():
			no_att.append(str(bb.name))
			continue
		with_att += 1
		var f: String = bp.get_file()
		if f == "raklap.tscn":
			raklap_bodies.append(bb)
			for a in atts:
				var an1: Node = a as Node
				raklap.append(an1)
				if not (an1.get("sits") == true and an1.get("rigid") == true and an1.get("flat") == true):
					raklap_bad.append(str(bb.name) + " " + flags(an1))
		elif f == "szelveny.tscn":
			for a in atts:
				var an2: Node = a as Node
				szelveny.append(an2)
				if not (an2.get("sits") == true and an2.get("rigid") == true and an2.get("flat") == false):
					szel_bad.append(str(bb.name) + " " + flags(an2))
		elif f.begins_with("attachable0"):
			for a in atts:
				var an3: Node = a as Node
				orn.append(an3)
				if an3.get("sits") != false:
					orn_bad.append(str(bb.name) + " " + flags(an3))
		elif f == "screwdriver.tscn":
			scr.append(bb)
			if not has_stuck or has_named_att:
				scr_bad.append(str(bb.name) + " " + atts_desc)
		else:
			for a in atts:
				var an4: Node = a as Node
				if an4.name == &"Attachable" and is_attachable_script(an4) and an4.get("sits") == true and an4.get("rigid") == true:
					generic.append({"body": bb, "att": an4})
					if an4.get("flat") != false:
						gen_bad.append(str(bb.name) + " " + flags(an4))
	if inv_out != null:
		inv_out.flush()

	say("INFO 2.0 inventaire: total=%d meta_thing=%d avec_attachable=%d nommes_Attachable=%d nommes_Stuck=%d skeleton=%d" % [total, has_meta_n, with_att, named_att, named_stuck, skeleton])
	check("2.1", total >= 3, "corps dans le groupe thing: total=%d" % total)
	check("2.2", no_att.is_empty(), "objets non-skeleton sans Attachable: count=%d %s" % [no_att.size(), str(no_att)])
	say("INFO 2.3 generiques: n=%d non_conformes=%d qq=%s" % [generic.size(), gen_bad.size(), str(gen_bad.slice(0, 5))])
	check("2.3", not generic.is_empty() and gen_bad.is_empty(), "Attachable generiques (sits=true rigid=true, hors raklap/szelveny) tous flat=false: n=%d non_conformes=%d %s" % [generic.size(), gen_bad.size(), str(gen_bad.slice(0, 5))])
	if raklap.is_empty():
		skip("2.4", "aucun raklap dans le monde de depart")
	else:
		check("2.4", raklap_bad.is_empty(), "raklap natifs (sits=true rigid=true flat=true): n=%d non_conformes=%d %s | ex: %s" % [raklap.size(), raklap_bad.size(), str(raklap_bad.slice(0, 3)), flags(raklap[0])])
	if szelveny.is_empty():
		skip("2.5", "aucun szelveny dans le monde de depart")
	else:
		check("2.5", szel_bad.is_empty(), "szelveny natifs (sits=true rigid=true flat=false): n=%d non_conformes=%d %s | ex: %s" % [szelveny.size(), szel_bad.size(), str(szel_bad.slice(0, 3)), flags(szelveny[0])])
	if orn.is_empty():
		skip("2.6", "aucun ornement attachable0x dans le monde de depart")
	else:
		check("2.6", orn_bad.is_empty(), "ornements attachable0x natifs (sits=false): n=%d non_conformes=%d %s | ex: %s" % [orn.size(), orn_bad.size(), str(orn_bad.slice(0, 3)), flags(orn[0])])
	if scr.is_empty():
		skip("2.7", "aucun tournevis dans le monde de depart")
	else:
		check("2.7", scr_bad.is_empty(), "tournevis: noeud Stuck present, aucun Attachable en plus: n=%d non_conformes=%d %s" % [scr.size(), scr_bad.size(), str(scr_bad.slice(0, 3))])

	# ---- vehicle ----
	var n_aim: Vector3 = Vector3(0.25, 0.92, 0.3).normalized()
	var vehicles: Array = []
	for vv in get_tree().get_nodes_in_group(&"vehicle"):
		if vv is RigidBody3D and vv is Node3D and is_instance_valid(vv) and not vv.is_queued_for_deletion():
			vehicles.append(vv)
	say("INFO 3.0 vehicules dans le groupe vehicle: %d %s" % [vehicles.size(), str(vehicles.map(func(x): return str(x.name)))])
	if vehicles.is_empty():
		check("3.0", false, "aucun vehicule dans le groupe vehicle")
		_finish()
		return
	var v: Node3D = null
	var v_rot_meas: float = 999.0
	var v_move_meas: float = 999.0
	var v_idx_used: int = -1
	for i in vehicles.size():
		var cand: Node3D = vehicles[i] as Node3D
		var vb0: Basis = cand.global_basis.orthonormalized()
		var vp0: Vector3 = cand.global_position
		await get_tree().create_timer(0.3).timeout
		if not is_instance_valid(cand):
			continue
		var rotm: float = basis_angle(vb0, cand.global_basis)
		var movm: float = vp0.distance_to(cand.global_position)
		say("INFO 3.0 stabilite vehicule[%d]=%s rot=%.4f deg deplacement=%.4f m en 0.3s" % [i, str(cand.name), rotm, movm])
		if rotm < v_rot_meas - 0.0005 or (absf(rotm - v_rot_meas) <= 0.0005 and movm < v_move_meas):
			v = cand
			v_rot_meas = rotm
			v_move_meas = movm
			v_idx_used = i
	say("INFO 3.0 vehicule retenu=%s (index %d) rot_mesuree=%.4f deg deplacement_mesure=%.4f m" % [str(v.name), v_idx_used, v_rot_meas, v_move_meas])

	# ---- select A and B ----
	var at: Vector3 = v.global_position + Vector3(0.4, 1.3, -0.2)
	var cands: Array = []
	for g in generic:
		var gb: RigidBody3D = g["body"] as RigidBody3D
		var ga: Node = g["att"] as Node
		if not is_instance_valid(gb) or not gb.is_inside_tree():
			continue
		if ga.get("attached") == true or gb.freeze:
			continue
		if gb.is_in_group(&"vehicle"):
			continue
		var gp: String = thing_path(gb)
		if gp.contains("/parts/"):
			continue
		if float(gb.mass) > 5.0:
			continue
		cands.append(g)
	say("INFO 3.0 candidats generiques libres (masse<=5kg, non geles, non attaches, hors /parts/): %d" % cands.size())
	if cands.size() < 2:
		check("3.0", false, "moins de 2 candidats generiques libres (n=%d)" % cands.size())
		_finish()
		return
	# A: candidate whose current up axis is the least aligned with the test normal (so CLOSEST vs FLAT clearly differ)
	var best_i: int = 0
	var best_score: float = 999.0
	for i in cands.size():
		var cb: RigidBody3D = cands[i]["body"] as RigidBody3D
		var sc: float = cb.global_basis.orthonormalized().y.normalized().dot(n_aim)
		if sc < best_score:
			best_score = sc
			best_i = i
	var A: RigidBody3D = cands[best_i]["body"] as RigidBody3D
	var A_att: Node = cands[best_i]["att"] as Node
	# B: another generic free body (prefer a different scene path than A)
	var B: RigidBody3D = null
	for i in cands.size():
		if i == best_i:
			continue
		var cb2: RigidBody3D = cands[i]["body"] as RigidBody3D
		if thing_path(cb2) != thing_path(A):
			B = cb2
			break
	if B == null:
		for i in cands.size():
			if i != best_i:
				B = cands[i]["body"] as RigidBody3D
				break
	say("INFO 3.0 selection A=%s mass=%.3f path='%s' pos=%s y.dot(n)=%.4f freeze=%s | B=%s mass=%.3f path='%s' pos=%s freeze=%s | attendu: A generique flat=%s sits=%s rigid=%s" % [str(A.name), float(A.mass), thing_path(A), fmt_v(A.global_position), best_score, str(A.freeze), str(B.name), float(B.mass), thing_path(B), fmt_v(B.global_position), str(B.freeze), str(A_att.get("flat")), str(A_att.get("sits")), str(A_att.get("rigid"))])

	# ================= 3.1 default attach: orientation preserved =================
	var v_basis_at: Basis = v.global_basis.orthonormalized()
	var v_pos_at: Vector3 = v.global_position
	var b0: Basis = A.global_basis.orthonormalized()
	var a_pos0: Vector3 = A.global_position
	A_att.call("attach_to", v, at, n_aim)
	await get_tree().create_timer(1.5).timeout
	var b1: Basis = A.global_basis.orthonormalized()
	var ang31: float = basis_angle(b0, b1)
	var v_rot31: float = basis_angle(v_basis_at, v.global_basis)
	var v_move31: float = v_pos_at.distance_to(v.global_position)
	var dist31_static: float = A.global_position.distance_to(at)
	var dist31_veh: float = A.global_position.distance_to(v.global_position + Vector3(0.4, 1.3, -0.2))
	var exp_path_v: String = str(scene.get_path_to(v))
	var c31_att: bool = A_att.get("attached") == true
	var c31_tgt: bool = str(A_att.get("target_path")) == exp_path_v
	var c31_frz: bool = A.freeze == true
	var c31_ang: bool = ang31 < 0.5
	var c31_dist: bool = dist31_static < 2.5 or (v_move31 > 0.05 and dist31_veh < 2.5)
	check("3.1", c31_att and c31_tgt and c31_frz and c31_ang and c31_dist, "pose conservee (defaut, sans arg snap): attached=%s target='%s' attendu='%s' freeze=%s | angle_b0_b1=%.4f deg (<0.5 attendu) | dist_au_point_vise=%.4f m (<2.5) dist_rel_vehicule=%.4f | b0={%s} | b0.pos=%s | b1={%s} | b1.pos=%s | v_rot=%.4f deg v_move=%.4f m | flat=%s" % [str(c31_att), str(A_att.get("target_path")), exp_path_v, str(c31_frz), ang31, dist31_static, dist31_veh, fmt_basis(b0), fmt_v(a_pos0), fmt_basis(b1), fmt_v(A.global_position), v_rot31, v_move31, str(A_att.get("flat"))])

	# ================= 3.2 save_data =================
	var d: Variant = A_att.call("save_data")
	var c32: bool = false
	var basis_saved: Basis = Basis()
	var c32_msg: String = ""
	if d is Dictionary and not (d as Dictionary).is_empty():
		var dd: Dictionary = d as Dictionary
		var ok_target: bool = has_key(dd, "target") and get_key(dd, "target") is String
		var ok_point: bool = has_key(dd, "point") and get_key(dd, "point") is Vector3
		var ok_basis: bool = has_key(dd, "basis") and get_key(dd, "basis") is Basis
		var ok_local: bool = has_key(dd, "local_basis") and get_key(dd, "local_basis") is Basis
		c32 = ok_target and ok_point and ok_basis and ok_local
		if has_key(dd, "basis") and get_key(dd, "basis") is Basis:
			basis_saved = get_key(dd, "basis") as Basis
		var ang32: float = basis_angle(basis_saved, b0)
		c32_msg = "keys=%s target='%s' point=%s point_type=%s basis_type=%s local_basis_type=%s ang(basis_saved,b0)=%.4f deg" % [str(dd.keys()), str(get_key(dd, "target")), str(get_key(dd, "point")), str(typeof(get_key(dd, "point")) == TYPE_VECTOR3), str(typeof(get_key(dd, "basis")) == TYPE_BASIS), str(typeof(get_key(dd, "local_basis")) == TYPE_BASIS), ang32]
		c32 = c32 and ang32 < 0.5
	else:
		c32_msg = "save_data vide ou non-dictionnaire: " + str(d)
	check("3.2", c32, "save_data: " + c32_msg)

	# ================= 3.3 detach =================
	A_att.call("detach")
	await get_tree().create_timer(0.5).timeout
	check("3.3", A_att.get("attached") == false and A.freeze == false, "detach: attached=%s freeze=%s target='%s'" % [str(A_att.get("attached")), str(A.freeze), str(A_att.get("target_path"))])

	# ================= 3.4 load_data restore =================
	var v_basis_34: Basis = v.global_basis.orthonormalized()
	A_att.call("load_data", d)
	await get_tree().create_timer(2.0).timeout
	var b34: Basis = A.global_basis.orthonormalized()
	var v_basis_34b: Basis = v.global_basis.orthonormalized()
	var v_rot34: float = basis_angle(v_basis_34, v_basis_34b)
	var ang34_dir: float = basis_angle(basis_saved, b34)
	var exp34_rel: Basis = v_basis_34b * v_basis_34.inverse() * basis_saved
	var ang34_rel: float = basis_angle(exp34_rel, b34)
	check("3.4", A_att.get("attached") == true and str(A_att.get("target_path")) == exp_path_v and A.freeze == true, "load_data (restauration): attached=%s target='%s' attendu='%s' freeze=%s" % [str(A_att.get("attached")), str(A_att.get("target_path")), exp_path_v, str(A.freeze)])
	check("3.4b", ang34_rel < 0.5 and ang34_dir < 0.5 + v_rot34 + 0.01, "orientation restauree = basis_saved: angle(basis_saved, A.basis)=%.4f deg | angle_relatif_vehicule=%.4f deg (<0.5 attendu) | v_rot=%.4f deg | basis_saved={%s} | A.basis={%s}" % [ang34_dir, ang34_rel, v_rot34, fmt_basis(basis_saved), fmt_basis(b34)])
	A_att.call("detach")
	await get_tree().create_timer(0.5).timeout
	check("3.4c", A_att.get("attached") == false and A.freeze == false, "detach apres load_data: attached=%s freeze=%s" % [str(A_att.get("attached")), str(A.freeze)])

	# ================= 3.5 explicit Flat (snap 0) =================
	var v_basis_35: Basis = v.global_basis.orthonormalized()
	A_att.call("attach_to", v, at, n_aim, 0, {})
	await get_tree().create_timer(1.5).timeout
	var b35: Basis = A.global_basis.orthonormalized()
	var y35: Vector3 = b35.y.normalized()
	var dot35: float = y35.dot(n_aim)
	var v_basis_35b: Basis = v.global_basis.orthonormalized()
	var v_rot35: float = basis_angle(v_basis_35, v_basis_35b)
	var exp_y35: Vector3 = (v_basis_35b * v_basis_35.inverse() * n_aim).normalized()
	var dot35_rel: float = y35.dot(exp_y35)
	var ang35_from_b0: float = basis_angle(b0, b35)
	var c35_dot: bool = dot35 > 0.98 or (v_rot35 > 0.5 and dot35_rel > 0.98)
	check("3.5", A_att.get("attached") == true and A.freeze == true and c35_dot, "Flat explicite (snap=0): attached=%s freeze=%s | y.dot(n)=%.5f (>0.98 attendu) angle_y_n=%.3f deg | dot_rel_vehicule=%.5f v_rot=%.4f deg | angle(b0, basis_flat)=%.3f deg (les modes different) | y=%s y_flat=%s" % [str(A_att.get("attached")), str(A.freeze), dot35, rad_to_deg(acos(clampf(dot35, -1.0, 1.0))), dot35_rel, v_rot35, ang35_from_b0, fmt_v(y35), fmt_v(exp_y35)])
	A_att.call("detach")
	await get_tree().create_timer(0.5).timeout
	check("3.5b", A_att.get("attached") == false and A.freeze == false, "detach apres Flat: attached=%s freeze=%s" % [str(A_att.get("attached")), str(A.freeze)])

	# ================= 3.6 object -> object (default) =================
	if not is_instance_valid(B) or not B.is_inside_tree() or B.is_queued_for_deletion():
		B = null
		for i in cands.size():
			var cb3: RigidBody3D = cands[i]["body"] as RigidBody3D
			if cb3 != A and is_instance_valid(cb3) and cb3.is_inside_tree() and not cb3.is_queued_for_deletion() and (cands[i]["att"] as Node).get("attached") != true and not cb3.freeze:
				B = cb3
				break
	if B == null:
		check("3.6", false, "aucun objet B valide disponible")
	else:
		var b36_pre: Basis = A.global_basis.orthonormalized()
		var bB_pre: Basis = B.global_basis.orthonormalized()
		var at36: Vector3 = B.global_position + Vector3(0, 0.3, 0)
		A_att.call("attach_to", B, at36, Vector3.UP)
		await get_tree().create_timer(1.5).timeout
		var exp_path_b: String = str(scene.get_path_to(B)) if is_instance_valid(B) else "<B invalide>"
		var b36: Basis = A.global_basis.orthonormalized()
		var exp36_rel: Basis = (B.global_basis.orthonormalized() * bB_pre.inverse() * b36_pre) if is_instance_valid(B) else b36_pre
		var ang36: float = basis_angle(exp36_rel, b36)
		var ang36_b0: float = basis_angle(b0, b36)
		check("3.6", A_att.get("attached") == true and str(A_att.get("target_path")) == exp_path_b and A.freeze == true and ang36 < 0.5, "objet -> objet (defaut): A=%s B=%s attached=%s target='%s' attendu='%s' freeze=%s | angle_rel_objet=%.4f deg (<0.5 attendu) angle_vs_b0=%.4f deg | B.freeze=%s" % [str(A.name), str(B.name), str(A_att.get("attached")), str(A_att.get("target_path")), exp_path_b, str(A.freeze), ang36, ang36_b0, str(B.freeze)])
		A_att.call("detach")
		await get_tree().create_timer(0.5).timeout
		check("3.6b", A_att.get("attached") == false and A.freeze == false, "detach apres objet -> objet: attached=%s freeze=%s" % [str(A_att.get("attached")), str(A.freeze)])

	# ================= 3.7 static world (default) =================
	await get_tree().create_timer(0.3).timeout
	var b37_pre: Basis = A.global_basis.orthonormalized()
	var at37: Vector3 = A.global_position + Vector3(0, 0.5, 0)
	A_att.call("attach_to", null, at37, Vector3.UP)
	await get_tree().create_timer(0.4).timeout
	var p37a: Vector3 = A.global_position
	var b37: Basis = A.global_basis.orthonormalized()
	var att37: bool = A_att.get("attached") == true
	var tgt37: String = str(A_att.get("target_path"))
	var frz37: bool = A.freeze == true
	await get_tree().create_timer(0.5).timeout
	var move37: float = p37a.distance_to(A.global_position)
	var ang37: float = basis_angle(b37_pre, b37)
	check("3.7", att37 and tgt37 == "" and frz37 and move37 < 0.05, "monde statique (defaut): attached=%s target='%s' freeze=%s | deplacement_sur_0.5s=%.5f m (<0.05 attendu) | pos=%s point_vise=%s" % [str(att37), tgt37, str(frz37), move37, fmt_v(A.global_position), fmt_v(at37)])
	check("3.7b", ang37 < 0.5, "monde statique: orientation conservee angle=%.4f deg (<0.5 attendu) | b_pre={%s} | b={%s}" % [ang37, fmt_basis(b37_pre), fmt_basis(b37)])
	A_att.call("detach")
	await get_tree().create_timer(0.5).timeout
	check("3.7c", A_att.get("attached") == false and A.freeze == false, "etat final de A apres detach: attached=%s freeze=%s target='%s'" % [str(A_att.get("attached")), str(A.freeze), str(A_att.get("target_path"))])

	# ================= 3.8 raklap regression =================
	var R: RigidBody3D = null
	var R_att: Node = null
	for rb in raklap_bodies:
		var rbb: RigidBody3D = rb as RigidBody3D
		if is_instance_valid(rbb) and rbb.is_inside_tree() and not rbb.is_queued_for_deletion():
			var rnode: Node = rbb.get_node_or_null(^"Attachable")
			if rnode != null and is_attachable_script(rnode) and rnode.get("attached") != true:
				R = rbb
				R_att = rnode
				break
	if R == null or R_att == null:
		skip("3.8", "aucun raklap libre trouve")
	else:
		var r_basis0: Basis = R.global_basis.orthonormalized()
		var r_att0: bool = R_att.get("attached") == true
		var r_frz0: bool = R.freeze
		var r_flat0: bool = R_att.get("flat") == true
		var r_pos0: Vector3 = R.global_position
		say("INFO 3.8 etat initial raklap R=%s pos=%s basis={%s} attached=%s freeze=%s flat=%s" % [str(R.name), fmt_v(r_pos0), fmt_basis(r_basis0), str(r_att0), str(r_frz0), str(r_flat0)])
		var v_basis_38: Basis = v.global_basis.orthonormalized()
		R_att.call("attach_to", v, at, n_aim)
		await get_tree().create_timer(1.5).timeout
		var r_basis1: Basis = R.global_basis.orthonormalized()
		var r_y: Vector3 = r_basis1.y.normalized()
		var r_dot: float = r_y.dot(n_aim)
		var r_ang: float = rad_to_deg(acos(clampf(r_dot, -1.0, 1.0)))
		var v_basis_38b: Basis = v.global_basis.orthonormalized()
		var r_vrot: float = basis_angle(v_basis_38, v_basis_38b)
		var r_exp_y: Vector3 = (v_basis_38b * v_basis_38.inverse() * n_aim).normalized()
		var r_dot_rel: float = r_y.dot(r_exp_y)
		var r_ok_dot: bool = r_dot > 0.98 or (r_vrot > 0.5 and r_dot_rel > 0.98)
		var r_ang_change: float = basis_angle(r_basis0, r_basis1)
		var r_path_v: String = str(scene.get_path_to(v))
		check("3.8", R_att.get("attached") == true and str(R_att.get("target_path")) == r_path_v and R.freeze == true and r_ok_dot, "regression raklap (defaut=Flat): attached=%s target='%s' attendu='%s' freeze=%s | y.dot(n)=%.5f (>0.98 attendu) angle_y_n=%.3f deg | dot_rel_vehicule=%.5f v_rot=%.4f deg | angle(avant,apres)=%.3f deg | R.basis={%s}" % [str(R_att.get("attached")), str(R_att.get("target_path")), r_path_v, str(R.freeze), r_dot, r_ang, r_dot_rel, r_vrot, r_ang_change, fmt_basis(r_basis1)])
		R_att.call("detach")
		var r_imm_att: bool = R_att.get("attached") == true
		var r_imm_tgt: String = str(R_att.get("target_path"))
		var r_imm_frz: bool = R.freeze
		await get_tree().create_timer(0.5).timeout
		var r_end_att: bool = R_att.get("attached") == true
		var r_end_frz: bool = R.freeze
		var r_parked: bool = R.has_meta(&"parked_in")
		var r_parked_name: String = ""
		if r_parked and R.get_meta(&"parked_in") is Node:
			r_parked_name = str((R.get_meta(&"parked_in") as Node).name)
		var r_carry_frozen: bool = bool(R.get_meta(&"carry_frozen", false))
		var r_ok38b: bool = (not r_imm_att) and (not r_imm_frz) and (not r_end_att) and ((not r_end_frz) or (r_parked and r_carry_frozen))
		var r_note: String = ""
		if r_end_frz and r_parked and r_carry_frozen:
			r_note = " | re-gelé apres detach par le systeme cargo du vehicule (parked_in=%s, carry_frozen=true), pas par l'Attachable" % r_parked_name
		check("3.8b", r_ok38b, "raklap detache: immediat attached=%s target='%s' freeze=%s | apres 0.5s attached=%s freeze=%s carry_frozen=%s parked_in='%s' freeze_mode=%d pos=%s%s" % [str(r_imm_att), r_imm_tgt, str(r_imm_frz), str(r_end_att), str(r_end_frz), str(r_carry_frozen), r_parked_name, R.freeze_mode, fmt_v(R.global_position), r_note])

	# ================= 3.9 overridden tld_attach.gd loaded =================
	var found: Array = []
	for n in get_tree().root.find_children("*", "", true, false):
		var sp: String = script_path_of(n)
		if sp.ends_with(ATT_SCRIPT_SUFFIX):
			found.append({"node": n, "script": sp})
	var msg39: String = "controleur tld_attach.gd: trouves=%d" % found.size()
	var snap_ok: bool = false
	for e in found:
		var an: Node = e["node"] as Node
		var sn: Variant = an.get("_snap")
		var this_snap_ok: bool = false
		if sn is Dictionary:
			var sd: Dictionary = sn as Dictionary
			this_snap_ok = sd.size() == 2 and sd.has(true) and sd.has(false) and int(sd[true]) == 0 and int(sd[false]) == 1
		if this_snap_ok:
			snap_ok = true
		msg39 += " | noeud=%s script=%s _snap=%s (_snap={true:0,false:1} -> %s) methode__switch=%s" % [str(an.get_path()), str(e["script"]), str(sn), str(this_snap_ok), str(an.has_method("_switch"))]
	check("3.9", found.size() > 0, msg39)
	if found.size() > 0:
		check("3.9b", snap_ok, "etat initial _snap du controleur = {true: 0 (SNAP_FLAT), false: 1 (SNAP_CLOSEST)}: %s" % str(snap_ok))
	else:
		skip("3.9b", "controleur tld_attach.gd introuvable")

	_finish()

func _finish() -> void:
	if fails.is_empty():
		say("RESULT: PASS (%d/%d checks, %d skipped)" % [passed, checks, skipped])
	else:
		say("RESULT: FAIL (%d/%d checks, %d skipped)" % [passed, checks, skipped])
		for x in fails:
			say("ECHEC " + str(x))
	say("DONE")
	if inv_out != null:
		inv_out.close()
	if out != null:
		out.close()
