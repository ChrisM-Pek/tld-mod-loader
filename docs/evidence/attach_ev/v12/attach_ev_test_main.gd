extends Node
# attach_ev_test - temporary functional test mod for Attach Everything v1.2.0 (correctif collision roue)
# v2 du script de test : reveille le vehicule (veh.sleeping=false) juste apres chaque attache pour que
# _park() n'escamote pas _wheels() (les rayons de roues ne sont lances que vehicule eveille), et echantillonne
# la stabilite a chaque frame physique.
# Writes every result line to user://logs/attach_ev_test.txt (flushed) and the inventory to user://logs/attach_ev_inventory_v12.txt

const OUT_PATH := "user://logs/attach_ev_test.txt"
const INV_PATH := "user://logs/attach_ev_inventory_v12.txt"
const ATTACHABLE_SUFFIX := "addons/tld_items/tld_attachable.gd"
const L_PROPS := 2      # Layers.PROPS
const L_ITEMS := 10     # Layers.PROPS | Layers.INTERACT

var out: FileAccess
var inv_out: FileAccess
var t0: int = 0
var checks: int = 0
var passed: int = 0
var skipped: int = 0
var fails: Array = []
var scene: Node = null
var finished: bool = false

func _ready() -> void:
	out = FileAccess.open(OUT_PATH, FileAccess.WRITE)
	inv_out = FileAccess.open(INV_PATH, FileAccess.WRITE)
	t0 = Time.get_ticks_msec()
	_watchdog()
	_run()

func _watchdog() -> void:
	await get_tree().create_timer(165.0, true, false, true).timeout
	if not finished:
		say("RESULT: FAIL (watchdog: script interrompu avant la fin, %d/%d checks)" % [passed, checks])
		say("DONE")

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

func fmt_basis(b: Basis) -> String:
	return "x=(%.3f,%.3f,%.3f) y=(%.3f,%.3f,%.3f) z=(%.3f,%.3f,%.3f)" % [b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z]

func fmt_v(v: Vector3) -> String:
	return "(%.3f,%.3f,%.3f)" % [v.x, v.y, v.z]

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

func thing_bodies() -> Array:
	var list: Array = []
	for n in get_tree().get_nodes_in_group(&"thing"):
		if n is RigidBody3D and is_instance_valid(n) and not n.is_queued_for_deletion() and n.is_inside_tree():
			list.append(n)
	return list

func wheels_of(veh: Node) -> Array:
	var wl: Variant = veh.get(&"wheels")
	if wl is Array:
		return wl as Array
	return []

func wheels_mounted_count(veh: Node) -> int:
	var n: int = 0
	for w in wheels_of(veh):
		if w != null and is_instance_valid(w) and w.get("mounted") == true:
			n += 1
	return n

func wheels_contact_count(veh: Node) -> int:
	var n: int = 0
	for w in wheels_of(veh):
		if w != null and is_instance_valid(w) and w.get("contact") == true:
			n += 1
	return n

func wheels_take_body(veh: Node, body: Node) -> Array:
	var bad: Array = []
	var i: int = 0
	for w in wheels_of(veh):
		if w != null and is_instance_valid(w) and w.get("ground_body") == body:
			bad.append("%d:%s" % [i, str(w.name)])
		i += 1
	return bad

func gb_desc(o: Variant) -> String:
	if o == null:
		return "null"
	if not is_instance_valid(o):
		return "<freed>"
	if o is Node:
		return "%s(%s)" % [str((o as Node).name), (o as Node).get_class()]
	return str(o)

func wheel_info(veh: Node) -> String:
	var parts: Array = []
	var i: int = 0
	for w in wheels_of(veh):
		if w == null or not is_instance_valid(w):
			parts.append("[%d]=<invalid>" % i)
		else:
			parts.append("[%d]%s mounted=%s contact=%s pos=%s ground_body=%s" % [i, str(w.name), str(w.get("mounted")), str(w.get("contact")), fmt_v(w.global_position), gb_desc(w.get("ground_body"))])
		i += 1
	return "n=%d | %s" % [wheels_of(veh).size(), join_s(parts)]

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

# Reveille le vehicule : tant qu'il dort, vehicle._physics_process() sort dans _park() avant _wheels(),
# donc les rayons de roues ne sont pas lances. sleeping=false -> _park() laisse _wheels() tourner ~0.5 s
# (le temps que _rest_t depasse 0.5 s et que le vehicule se rendorme de lui-meme).
func wake_car(veh: RigidBody3D, tag: String) -> void:
	var was_sleeping: bool = veh.sleeping
	if veh.sleeping:
		veh.sleeping = false
	await get_tree().physics_frame
	await get_tree().physics_frame
	say("INFO %s reveil vehicule %s: sleeping_avant=%s sleeping_apres=%s (veh.sleeping=false -> _wheels() tourne; le vehicule se rendort seul apres ~0.5s)" % [tag, str(veh.name), str(was_sleeping), str(veh.sleeping)])

# Echantillonne la stabilite a chaque frame physique. track = objet A surveille dans wheel.ground_body.
func measure_stability(veh: RigidBody3D, dur: float, track: Node = null) -> Dictionary:
	var p0: Vector3 = veh.global_position
	var b0: Basis = veh.global_basis.orthonormalized()
	var max_v: float = 0.0
	var max_vy: float = 0.0
	var max_w: float = 0.0
	var min_y: float = p0.y
	var max_y: float = p0.y
	var wheel_hits: int = 0
	var samples: int = 0
	var awake: int = 0
	var t_start: int = Time.get_ticks_usec()
	var last_tick: int = t_start
	var max_dt: float = 0.0
	var t: float = 0.0
	while t < dur:
		await get_tree().physics_frame
		if not is_instance_valid(veh) or not veh.is_inside_tree():
			break
		var now: int = Time.get_ticks_usec()
		var dt: float = float(now - last_tick) / 1000000.0
		last_tick = now
		if dt > max_dt:
			max_dt = dt
		t = float(now - t_start) / 1000000.0
		if not veh.sleeping:
			awake += 1
		var lv: Vector3 = veh.linear_velocity
		var av: Vector3 = veh.angular_velocity
		max_v = maxf(max_v, lv.length())
		max_vy = maxf(max_vy, absf(lv.y))
		max_w = maxf(max_w, av.length())
		min_y = minf(min_y, veh.global_position.y)
		max_y = maxf(max_y, veh.global_position.y)
		if track != null:
			for w in wheels_of(veh):
				if w != null and is_instance_valid(w) and w.get("ground_body") == track:
					wheel_hits += 1
		samples += 1
	var p1: Vector3 = veh.global_position
	var b1: Basis = veh.global_basis.orthonormalized()
	return {
		"dur": dur, "t": t, "samples": samples, "max_dt": max_dt, "awake": awake,
		"max_v": max_v, "max_vy": max_vy, "max_w": max_w,
		"move": p0.distance_to(p1), "rot": basis_angle(b0, b1),
		"dy": p1.y - p0.y, "min_dy": min_y - p0.y, "max_dy": max_y - p0.y,
		"p0": p0, "p1": p1, "wheel_hits": wheel_hits
	}

func stability_verdict(m: Dictionary) -> Dictionary:
	var ok_move: bool = float(m["move"]) < 0.30
	var ok_rot: bool = float(m["rot"]) < 3.0
	var ok_v: bool = float(m["max_v"]) < 1.0
	var ok_vy: bool = float(m["max_vy"]) < 0.6
	return {"ok": ok_move and ok_rot and ok_v and ok_vy, "ok_move": ok_move, "ok_rot": ok_rot, "ok_v": ok_v, "ok_vy": ok_vy}

func fmt_stab(m: Dictionary, v: Dictionary) -> String:
	return "deplacement=%.4f m (<0.30: %s) rotation=%.4f deg (<3.0: %s) max_vitesse=%.4f m/s (<1.0: %s) max_vitesse_y=%.4f m/s (<0.6: %s) | max_omega=%.4f rad/s dy_final=%.4f m dy_min=%.4f m dy_max=%.4f m | duree=%.2fs echantillons=%d frames_eveille=%d dt_max=%.3f | p0=%s p1=%s | roues_prenant_A=%d" % [float(m["move"]), str(v["ok_move"]), float(m["rot"]), str(v["ok_rot"]), float(m["max_v"]), str(v["ok_v"]), float(m["max_vy"]), str(v["ok_vy"]), float(m["max_w"]), float(m["dy"]), float(m["min_dy"]), float(m["max_dy"]), float(m["t"]), int(m["samples"]), int(m["awake"]), float(m["max_dt"]), fmt_v(m["p0"]), fmt_v(m["p1"]), int(m["wheel_hits"])]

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
	var scene_name0: String = "null"
	if scene != null:
		scene_name0 = str(scene.name)
	say("INFO monde pret apres %.1fs t=%.1fs tld_things=%s bodies_thing=%d scene=%s" % [waited, elapsed(), (str(things_node.get_path()) if things_node != null else "null"), nb_wait, scene_name0])
	if things_node == null or nb_wait < 20 or scene == null:
		check("2.1", false, "monde non pret apres 150s (tld_things=%s bodies=%d scene=%s)" % [str(things_node != null), nb_wait, scene_name0])
		_finish()
		return
	await get_tree().create_timer(5.0).timeout
	scene = get_tree().current_scene
	if scene == null:
		check("2.1", false, "current_scene null apres stabilisation")
		_finish()
		return
	say("INFO stabilisation 5.0s terminee t=%.1fs scene=%s path=%s" % [elapsed(), str(scene.name), str(scene.get_path())])

	# ---- 2. inventory ----
	var bodies: Array = thing_bodies()
	if inv_out != null:
		inv_out.store_line("=== inventaire attach_ev v12 %s scene=%s bodies=%d ===" % [Time.get_datetime_string_from_system(), str(scene.name), bodies.size()])
	var total: int = bodies.size()
	var skeleton: int = 0
	var no_att: Array = []
	var with_att: int = 0
	var named_att: int = 0
	var named_stuck: int = 0
	var generic: Array = []
	var gen_bad: Array = []
	var raklap_n: int = 0
	var szel_n: int = 0
	var orn_n: int = 0
	var scr_n: int = 0
	var att_script_n: int = 0
	var att_has_carrier: int = 0
	var att_has_keepoff: int = 0
	var att_first_script: String = ""
	var idx: int = 0
	for b in bodies:
		idx += 1
		var bb: RigidBody3D = b as RigidBody3D
		var bp: String = thing_path(bb)
		var bk: String = thing_kind(bb)
		var bf: String = bp.get_file()
		var atts: Array = att_nodes(bb)
		var atts_desc: String = ""
		for a in atts:
			var an: Node = a as Node
			att_script_n += 1
			var scr: Variant = an.get_script()
			if att_first_script == "":
				att_first_script = script_path_of(an)
			if script_has_func(scr, "_carrier_vehicle"):
				att_has_carrier += 1
			if script_has_func(scr, "_keep_off"):
				att_has_keepoff += 1
			if an.name == &"Attachable":
				named_att += 1
			elif an.name == &"Stuck":
				named_stuck += 1
			atts_desc += " " + str(an.name) + "[" + flags(an) + "]"
		if inv_out != null:
			inv_out.store_line("#%d name=%s class=%s mass=%.3f freeze=%s layer=%d mask=%d meta=%s kind='%s' path='%s' pos=%s atts=%d%s" % [idx, str(bb.name), bb.get_class(), float(bb.mass), str(bb.freeze), bb.collision_layer, bb.collision_mask, str(bb.has_meta(&"thing")), bk, bp, fmt_v(bb.global_position), atts.size(), atts_desc])
		if bk == "skeleton":
			skeleton += 1
			continue
		if atts.is_empty():
			no_att.append(str(bb.name))
			continue
		with_att += 1
		if bf == "raklap.tscn":
			raklap_n += 1
			continue
		if bf == "szelveny.tscn":
			szel_n += 1
			continue
		if bf.begins_with("attachable0"):
			orn_n += 1
			continue
		if bf == "screwdriver.tscn":
			scr_n += 1
			continue
		for a in atts:
			var an4: Node = a as Node
			if an4.name == &"Attachable" and is_attachable_script(an4) and an4.get("sits") == true and an4.get("rigid") == true:
				generic.append({"body": bb, "att": an4})
				if an4.get("flat") != false:
					gen_bad.append(str(bb.name) + " " + flags(an4))
	if inv_out != null:
		inv_out.flush()
	say("INFO 2.0 inventaire: total=%d skeleton=%d avec_attachable=%d nommes_Attachable=%d nommes_Stuck=%d | raklap=%d szelveny=%d ornements_attachable0x=%d tournevis=%d" % [total, skeleton, with_att, named_att, named_stuck, raklap_n, szel_n, orn_n, scr_n])
	check("2.1", total >= 20, "corps dans le groupe thing: total=%d (>=20 attendu)" % total)
	check("2.2", no_att.is_empty(), "objets non-skeleton sans Attachable: count=%d %s" % [no_att.size(), str(no_att)])
	say("INFO 2.3 generiques: n=%d non_conformes=%d qq=%s" % [generic.size(), gen_bad.size(), str(gen_bad.slice(0, 5))])
	check("2.3", not generic.is_empty() and gen_bad.is_empty(), "Attachable generiques (sits=true rigid=true, hors raklap/szelveny) tous flat=false: n=%d non_conformes=%d %s" % [generic.size(), gen_bad.size(), str(gen_bad.slice(0, 5))])
	say("INFO 2.4 surcharge tld_attachable v1.2.0: noeuds_attachable=%d script_avec__carrier_vehicle=%d script_avec__keep_off=%d script_ex='%s'" % [att_script_n, att_has_carrier, att_has_keepoff, att_first_script])

	# ---- 3. vehicle & wheels ----
	var vehicles: Array = []
	for vv in get_tree().get_nodes_in_group(&"vehicle"):
		if vv is RigidBody3D and is_instance_valid(vv) and not vv.is_queued_for_deletion() and vv.is_inside_tree():
			vehicles.append(vv)
	var vlist: Array = []
	for vv2 in vehicles:
		vlist.append("%s(%s, wheels=%d, montees=%d, sleeping=%s)" % [str(vv2.name), vv2.get_class(), wheels_of(vv2).size(), wheels_mounted_count(vv2), str(vv2.sleeping)])
	say("INFO 3.0 vehicules du groupe vehicle: n=%d %s" % [vehicles.size(), str(vlist)])

	var veh: RigidBody3D = null
	for vv3 in vehicles:
		if wheels_mounted_count(vv3) >= 1:
			veh = vv3 as RigidBody3D
			break
	if veh == null:
		check("3.0", false, "aucun vehicule du groupe vehicle avec roues montees (vehicules=%d %s)" % [vehicles.size(), str(vlist)])
		_finish()
		return

	var wheel: Node3D = null
	for w in wheels_of(veh):
		if w != null and is_instance_valid(w) and w.get("mounted") == true:
			wheel = w as Node3D
			break

	var ghost_v: Variant = veh.get(&"ghost")
	var ghost_is_pb: bool = ghost_v != null and is_instance_valid(ghost_v) and ghost_v is PhysicsBody3D and ghost_v is Node3D
	var ghost_desc: String = "absent"
	if ghost_is_pb:
		var g3: Node3D = ghost_v as Node3D
		ghost_desc = "%s(%s) path='%s' rid=%s top_level=%s layer=%d" % [str(g3.name), g3.get_class(), str(scene.get_path_to(g3)), str((ghost_v as PhysicsBody3D).get_rid()), str(g3.top_level), g3.collision_layer]
	say("INFO 3.0 vehicule retenu=%s(%s) pos=%s mass=%.1f freeze=%s sleeping=%s wheels=%d montees=%d ghost=%s" % [str(veh.name), veh.get_class(), fmt_v(veh.global_position), veh.mass, str(veh.freeze), str(veh.sleeping), wheels_of(veh).size(), wheels_mounted_count(veh), ghost_desc])
	say("INFO 3.0 roues de %s: %s" % [str(veh.name), wheel_info(veh)])

	if wheel == null:
		check("3.0", false, "aucune roue montee trouvee sur %s" % str(veh.name))
		_finish()
		return

	# baseline stability (0.5 s)
	var vb_pre: Basis = veh.global_basis.orthonormalized()
	var vp_pre: Vector3 = veh.global_position
	await get_tree().create_timer(0.5).timeout
	var v_rot_base: float = basis_angle(vb_pre, veh.global_basis)
	var v_move_base: float = vp_pre.distance_to(veh.global_position)
	var vpos0: Vector3 = veh.global_position
	var vrot0: Basis = veh.global_basis.orthonormalized()
	var vvel0: float = veh.linear_velocity.length()
	say("INFO stabilite initiale: rot=%.4f deg deplacement=%.4f m (0.5s) vvel=%.4f m/s omega=%.4f rad/s sleeping=%s pos=%s" % [v_rot_base, v_move_base, vvel0, veh.angular_velocity.length(), str(veh.sleeping), fmt_v(vpos0)])

	# select A: lightest free generic item (mass <= 5 kg, not frozen, not attached, not /parts/, not vehicle)
	var cands: Array = []
	for g in generic:
		var gb: RigidBody3D = g["body"] as RigidBody3D
		var ga: Node = g["att"] as Node
		if not is_instance_valid(gb) or not gb.is_inside_tree() or gb.is_queued_for_deletion():
			continue
		if not is_instance_valid(ga):
			continue
		if ga.get("attached") == true or gb.freeze:
			continue
		if gb.is_in_group(&"vehicle"):
			continue
		if thing_path(gb).contains("/parts/"):
			continue
		if float(gb.mass) > 5.0:
			continue
		cands.append(g)
	say("INFO 3.0 candidats objets generiques libres (non geles, non attaches, hors /parts/, masse<=5kg, hors vehicule): %d" % cands.size())
	if cands.is_empty():
		check("3.0", false, "aucun candidat objet generique libre pour A")
		_finish()
		return
	cands.sort_custom(_cmp_cand)
	var A: RigidBody3D = cands[0]["body"] as RigidBody3D
	var A_att: Node = cands[0]["att"] as Node
	var A_pos0: Vector3 = A.global_position
	var A_layer0: int = A.collision_layer
	var A_mask0: int = A.collision_mask
	var wp: Vector3 = wheel.global_position
	var ghost_note: String = "ghost ok"
	if not ghost_is_pb:
		ghost_note = "ghost ABSENT"
	check("3.0", true, "vehicule=%s(%s) wheels=%d montees=%d sleeping=%s | roue=%s pos=%s | A=%s mass=%.3f path='%s' pos=%s freeze=%s layer=%d mask=%d att={%s} | candidats=%d | %s" % [str(veh.name), veh.get_class(), wheels_of(veh).size(), wheels_mounted_count(veh), str(veh.sleeping), str(wheel.name), fmt_v(wp), str(A.name), A.mass, thing_path(A), fmt_v(A_pos0), str(A.freeze), A_layer0, A_mask0, flags(A_att), cands.size(), ghost_note])

	var A_rid: RID = A.get_rid()
	var veh_rid: RID = veh.get_rid()
	var exp_veh_path: String = str(scene.get_path_to(veh))

	# ================= TEST 1 : attache SUR la roue (scenario du bug) =================
	say("INFO TEST 1 attache de A=%s sur la roue %s du vehicule %s: A_att.attach_to(veh, %s, UP) sans arg snap (defaut CLOSEST) t=%.1fs" % [str(A.name), str(wheel.name), str(veh.name), fmt_v(wp), elapsed()])
	A_att.call("attach_to", veh, wp, Vector3.UP)
	await get_tree().create_timer(0.6).timeout
	await get_tree().physics_frame

	var ex41: Variant = veh.get(&"_ray_exclude")
	var wq41: Variant = veh.get(&"_wheel_q")
	var e42_ex: bool = ex41 is Array and (ex41 as Array).has(A_rid)
	var e42_size: int = -1
	if ex41 is Array:
		e42_size = (ex41 as Array).size()
	var wq41_pre_msg: String = "_wheel_q null/absent"
	if wq41 != null and is_instance_valid(wq41) and wq41.get("exclude") is Array:
		var wqa_pre: Array = wq41.get("exclude") as Array
		wq41_pre_msg = "taille=%d contient_A.rid=%s" % [wqa_pre.size(), str(wqa_pre.has(A_rid))]
	say("INFO TEST 1 apres 0.6s (vehicule encore endormi, avant reveil): veh.sleeping=%s _ray_exclude=%s | _wheel_q.exclude: %s" % [str(veh.sleeping), str(ex41), wq41_pre_msg])

	# 4.1 (etat de l'attache)
	var e41_att: bool = A_att.get("attached") == true
	var e41_tgt: bool = str(A_att.get("target_path")) == exp_veh_path
	var e41_frz: bool = A.freeze == true
	var e41_dist: float = A.global_position.distance_to(wheel.global_position)
	check("4.1", e41_att and e41_tgt and e41_frz and e41_dist < 1.0, "attache sur la roue: attached=%s target='%s' attendu='%s' freeze=%s | A.pos=%s roue.pos=%s ecart=%.4f m (<1.0 attendu) A_rel_vehicule=%s | freeze_mode=%d" % [str(e41_att), str(A_att.get("target_path")), exp_veh_path, str(e41_frz), fmt_v(A.global_position), fmt_v(wheel.global_position), e41_dist, fmt_v(veh.to_local(A.global_position)), A.freeze_mode])

	# 4.3 collision exceptions of A (avant reveil)
	var exc41: Array = A.get_collision_exceptions()
	var e43_veh: bool = exc_has_rid(exc41, veh_rid)

	# reveil : pour que vehicle._wheels() lance reellement les rayons de roues avec A attache sur la roue
	await wake_car(veh, "TEST 1")

	# 4.2 _ray_exclude / _wheel_q.exclude (vehicule eveille : _wheels() vient de recharger _wheel_q.exclude = _ray_exclude)
	var wq41_msg: String = "_wheel_q absent/null"
	var e42_wq: bool = false
	if wq41 == null:
		wq41_msg = "_wheel_q est null"
	elif is_instance_valid(wq41):
		var wq_ex: Variant = wq41.get("exclude")
		if wq_ex is Array:
			e42_wq = (wq_ex as Array).has(A_rid)
			wq41_msg = "_wheel_q.exclude: taille=%d contient_A.rid=%s meme_instance_que__ray_exclude=%s elements=%s" % [(wq_ex as Array).size(), str(e42_wq), str(is_same(wq_ex, ex41)), str(wq_ex as Array)]
		else:
			wq41_msg = "_wheel_q.exclude non-Array: " + str(wq_ex)
	else:
		wq41_msg = "_wheel_q invalide/freed"
	var e42_ok: bool = e42_ex and (wq41 == null or e42_wq)
	check("4.2", e42_ok, "le vehicule ignore A dans ses raycasts (vehicule eveille, _wheels() actif): _ray_exclude is_Array=%s taille=%d contient_A.rid=%s elements=%s | %s" % [str(ex41 is Array), e42_size, str(e42_ex), str(ex41), wq41_msg])

	check("4.3", e43_veh, "exceptions de collision de A: n=%d contient_veh(rid)=%s veh=%s(%s) liste=%s" % [exc41.size(), str(e43_veh), str(veh.name), veh.get_class(), str(exc_desc(exc41))])

	# 4.4 no wheel takes A for ground (immediate, vehicule eveille)
	var w_bad41: Array = wheels_take_body(veh, A)
	check("4.4", w_bad41.is_empty(), "aucune roue ne prend A pour le sol (instantane, vehicule eveille sleeping=%s): roues_en_contact=%d roues_avec_ground_body==A: %d %s | %s" % [str(veh.sleeping), wheels_contact_count(veh), w_bad41.size(), str(w_bad41), wheel_info(veh)])

	# 4.5 car stability 2.0 s (echantillonnage a chaque frame physique ; les ~28 premieres frames sont eveillees, _wheels() lance ses rayons)
	var m45: Dictionary = await measure_stability(veh, 2.0, A)
	var v45: Dictionary = stability_verdict(m45)
	check("4.5", bool(v45["ok"]), "stabilite voiture 2.0s (attache sur la roue): " + fmt_stab(m45, v45))
	check("4.4b", int(m45["wheel_hits"]) == 0, "aucune roue n'a pris A pour le sol pendant la fenetre de 2.0s: prelevements_roue_ground_body==A=%d | %s" % [int(m45["wheel_hits"]), wheel_info(veh)])

	# 4.6 A stays a solid for everything else
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = A.get_world_3d().direct_space_state
	var sph: SphereShape3D = SphereShape3D.new()
	sph.radius = 0.35
	var q46: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q46.shape = sph
	q46.transform = Transform3D(Basis(), A.global_position)
	q46.collision_mask = L_PROPS
	q46.collide_with_bodies = true
	q46.collide_with_areas = false
	q46.exclude = []
	var hits46: Array = space.intersect_shape(q46, 32)
	var e46_found: bool = false
	var e46_cols: Array = []
	for h in hits46:
		if not (h is Dictionary):
			continue
		var hd: Dictionary = h as Dictionary
		var col: Variant = hd.get("collider")
		var ridv: Variant = hd.get("rid")
		var is_a: bool = typeof(ridv) == TYPE_RID and ridv == A_rid
		if col is Node and is_instance_valid(col) and col == A:
			is_a = true
		if is_a:
			e46_found = true
		if col is Node and is_instance_valid(col):
			var cn: Node = col as Node
			var tag: String = ""
			if is_a:
				tag = "[A]"
			e46_cols.append("%s(%s)%s" % [str(cn.name), cn.get_class(), tag])
		else:
			e46_cols.append(str(col))
	var e46_layer: bool = A.collision_layer == L_ITEMS
	var e46_mask: bool = A.collision_mask == 0
	check("4.6", e46_layer and e46_mask and e46_found, "A reste un solide pour le reste: collision_layer=%d (attendu 10=PROPS|INTERACT: %s; avant attache=%d) collision_mask=%d (attendu 0: %s; avant=%d) | intersect_shape sphere r=0.35 masque=PROPS(2) centre=A.pos=%s: resultats=%d contient_A=%s colliders=%s | exceptions(A).size=%d | freeze=%s" % [A.collision_layer, str(e46_layer), A_layer0, A.collision_mask, str(e46_mask), A_mask0, fmt_v(A.global_position), hits46.size(), str(e46_found), str(e46_cols), A.get_collision_exceptions().size(), str(A.freeze)])

	# ================= TEST 2 : detachement =================
	A_att.call("detach")
	await get_tree().create_timer(0.6).timeout
	await get_tree().physics_frame
	await get_tree().physics_frame
	# 5.1
	var e51: bool = A_att.get("attached") == false and A.freeze == false
	check("5.1", e51, "detachement: attached=%s freeze=%s target='%s' pos=%s" % [str(A_att.get("attached")), str(A.freeze), str(A_att.get("target_path")), fmt_v(A.global_position)])
	# 5.2 (reveil pour que _wheels() recharge _wheel_q.exclude depuis _ray_exclude)
	await wake_car(veh, "TEST 2")
	var ex51: Variant = veh.get(&"_ray_exclude")
	var e52_size: int = -1
	if ex51 is Array:
		e52_size = (ex51 as Array).size()
	var e52_has: bool = ex51 is Array and (ex51 as Array).has(A_rid)
	var e52: bool = ex51 is Array and not e52_has
	var wq51: Variant = veh.get(&"_wheel_q")
	var wq51_msg: String = "_wheel_q null/absent"
	if wq51 != null and is_instance_valid(wq51) and wq51.get("exclude") is Array:
		var wqa51: Array = wq51.get("exclude") as Array
		wq51_msg = "_wheel_q.exclude contient_A.rid=%s (taille=%d)" % [str(wqa51.has(A_rid)), wqa51.size()]
	check("5.2", e52, "_ray_exclude ne contient plus A.rid: is_Array=%s contient_A.rid=%s taille=%d elements=%s | %s" % [str(ex51 is Array), str(e52_has), e52_size, str(ex51), wq51_msg])
	# 5.3
	var exc51: Array = A.get_collision_exceptions()
	var e53_has: bool = exc_has_rid(exc51, veh_rid) or exc_has_body(exc51, veh)
	check("5.3", not e53_has, "exceptions de collision de A sans veh: n=%d contient_veh=%s liste=%s" % [exc51.size(), str(e53_has), str(exc_desc(exc51))])

	# ================= TEST 3 : attache via une piece du vehicule (veh.ghost) =================
	if not ghost_is_pb:
		check("6.1", false, "veh.ghost introuvable ou non PhysicsBody3D sur %s: %s" % [str(veh.name), ghost_desc])
		skip("6.2", "ghost absent")
		skip("6.3", "ghost absent")
		skip("6.4", "ghost absent")
		skip("6.5", "ghost absent")
	else:
		var gh: PhysicsBody3D = ghost_v as PhysicsBody3D
		var gh_rid: RID = gh.get_rid()
		var exp_gh_path: String = str(scene.get_path_to(gh))
		say("INFO TEST 3 attache de A=%s sur veh.ghost=%s(%s) path='%s' rid=%s: A_att.attach_to(ghost, %s, UP) sans arg snap t=%.1fs" % [str(A.name), str(gh.name), gh.get_class(), exp_gh_path, str(gh_rid), fmt_v(wp), elapsed()])
		A_att.call("attach_to", gh, wp, Vector3.UP)
		await get_tree().create_timer(0.6).timeout
		await get_tree().physics_frame
		# 6.1
		var e61_att: bool = A_att.get("attached") == true
		var e61_tgt: bool = str(A_att.get("target_path")) == exp_gh_path
		var e61_frz: bool = A.freeze == true
		check("6.1", e61_att and e61_tgt and e61_frz, "attache via veh.ghost: attached=%s target='%s' attendu='%s' freeze=%s | A.pos=%s ghost.pos=%s ecart=%.4f m" % [str(e61_att), str(A_att.get("target_path")), exp_gh_path, str(e61_frz), fmt_v(A.global_position), fmt_v(gh.global_position), A.global_position.distance_to(gh.global_position)])
		# 6.2
		var exc61: Array = A.get_collision_exceptions()
		var e62_gh: bool = exc_has_rid(exc61, gh_rid) or exc_has_body(exc61, gh)
		var e62_veh: bool = exc_has_rid(exc61, veh_rid) or exc_has_body(exc61, veh)
		check("6.2", e62_gh and e62_veh, "exceptions de collision de A: n=%d contient_ghost=%s contient_veh=%s ghost=%s(%s) veh=%s(%s) liste=%s" % [exc61.size(), str(e62_gh), str(e62_veh), str(gh.name), gh.get_class(), str(veh.name), veh.get_class(), str(exc_desc(exc61))])
		# reveil puis 6.3
		await wake_car(veh, "TEST 3")
		var ex61: Variant = veh.get(&"_ray_exclude")
		var e63_ex: bool = ex61 is Array and (ex61 as Array).has(A_rid)
		var e63_size: int = -1
		if ex61 is Array:
			e63_size = (ex61 as Array).size()
		var wq61: Variant = veh.get(&"_wheel_q")
		var e63_wq: bool = false
		var e63_wq_msg: String = "_wheel_q null/absent"
		if wq61 != null and is_instance_valid(wq61) and wq61.get("exclude") is Array:
			var wqa61: Array = wq61.get("exclude") as Array
			e63_wq = wqa61.has(A_rid)
			e63_wq_msg = "_wheel_q.exclude contient_A.rid=%s (taille=%d)" % [str(e63_wq), wqa61.size()]
		check("6.3", e63_ex and (wq61 == null or e63_wq), "_ray_exclude du vehicule contient A.rid (vehicule eveille): is_Array=%s contient_A.rid=%s taille=%d elements=%s | %s" % [str(ex61 is Array), str(e63_ex), e63_size, str(ex61), e63_wq_msg])
		# 6.4 stability 1.2 s (echantillonnage par frame physique)
		var m64: Dictionary = await measure_stability(veh, 1.2, A)
		var v64: Dictionary = stability_verdict(m64)
		check("6.4", bool(v64["ok"]), "stabilite voiture 1.2s (attache via veh.ghost): " + fmt_stab(m64, v64))
		check("6.4b", int(m64["wheel_hits"]) == 0, "aucune roue n'a pris A pour le sol pendant la fenetre 6.4: prelevements_roue_ground_body==A=%d | %s" % [int(m64["wheel_hits"]), wheel_info(veh)])
		# 6.5 detach + cleanup
		A_att.call("detach")
		await get_tree().create_timer(0.6).timeout
		await get_tree().physics_frame
		await wake_car(veh, "TEST 3 detach")
		var ex65: Variant = veh.get(&"_ray_exclude")
		var e65_ex_has: bool = ex65 is Array and (ex65 as Array).has(A_rid)
		var e65_ex: bool = ex65 is Array and not e65_ex_has
		var e65_wq_msg: String = "_wheel_q null/absent"
		var e65_wq_ok: bool = true
		var wq65: Variant = veh.get(&"_wheel_q")
		if wq65 != null and is_instance_valid(wq65) and wq65.get("exclude") is Array:
			var wqa65: Array = wq65.get("exclude") as Array
			e65_wq_ok = not wqa65.has(A_rid)
			e65_wq_msg = "_wheel_q.exclude contient_A.rid=%s (taille=%d)" % [str(wqa65.has(A_rid)), wqa65.size()]
		var exc65: Array = A.get_collision_exceptions()
		var e65_veh: bool = not exc_has_rid(exc65, veh_rid) and not exc_has_body(exc65, veh)
		var e65_gh: bool = not exc_has_rid(exc65, gh_rid) and not exc_has_body(exc65, gh)
		var e65_att: bool = A_att.get("attached") == false
		var e65_frz: bool = A.freeze == false
		check("6.5", e65_ex and e65_wq_ok and e65_veh and e65_gh and e65_att and e65_frz, "detach apres attache via ghost: _ray_exclude is_Array=%s contient_A.rid=%s | %s | exceptions sans veh=%s sans ghost=%s (n=%d liste=%s) | attached=%s freeze=%s target='%s'" % [str(ex65 is Array), str(e65_ex_has), e65_wq_msg, str(e65_veh), str(e65_gh), exc65.size(), str(exc_desc(exc65)), str(A_att.get("attached")), str(A.freeze), str(A_att.get("target_path"))])

	# ================= TEST 4 : attache normale sur le toit/caisse (hors roue) =================
	var at4: Vector3 = veh.global_position + Vector3(0.0, 1.9, 0.0)
	say("INFO TEST 4 attache normale de A=%s sur %s hors roue: A_att.attach_to(veh, %s, UP) sans arg snap t=%.1fs" % [str(A.name), str(veh.name), fmt_v(at4), elapsed()])
	A_att.call("attach_to", veh, at4, Vector3.UP)
	await get_tree().create_timer(1.0).timeout
	await get_tree().physics_frame
	await wake_car(veh, "TEST 4")
	# 7.1 attach checks
	var ex71: Variant = veh.get(&"_ray_exclude")
	var e71_ex: bool = ex71 is Array and (ex71 as Array).has(A_rid)
	var e71_size: int = -1
	if ex71 is Array:
		e71_size = (ex71 as Array).size()
	var wq71: Variant = veh.get(&"_wheel_q")
	var e71_wq: bool = false
	var e71_wq_msg: String = "_wheel_q null/absent"
	if wq71 != null and is_instance_valid(wq71) and wq71.get("exclude") is Array:
		var wqa71: Array = wq71.get("exclude") as Array
		e71_wq = wqa71.has(A_rid)
		e71_wq_msg = "_wheel_q.exclude contient_A.rid=%s (taille=%d)" % [str(e71_wq), wqa71.size()]
	var exc71: Array = A.get_collision_exceptions()
	var e71_veh: bool = exc_has_rid(exc71, veh_rid) or exc_has_body(exc71, veh)
	var e71_att: bool = A_att.get("attached") == true
	var e71_tgt: bool = str(A_att.get("target_path")) == exp_veh_path
	var e71_frz: bool = A.freeze == true
	check("7.1", e71_att and e71_tgt and e71_frz and e71_ex and e71_veh and (wq71 == null or e71_wq), "attache normale (hors roue) a veh.pos+(0,1.9,0)=%s: attached=%s target='%s' attendu='%s' freeze=%s | _ray_exclude is_Array=%s contient_A.rid=%s taille=%d | exceptions n=%d contient_veh=%s liste=%s | %s | A.pos=%s rel_veh=%s" % [fmt_v(at4), str(e71_att), str(A_att.get("target_path")), exp_veh_path, str(e71_frz), str(ex71 is Array), str(e71_ex), e71_size, exc71.size(), str(e71_veh), str(exc_desc(exc71)), e71_wq_msg, fmt_v(A.global_position), fmt_v(veh.to_local(A.global_position))])
	# 7.2 stability 1.0 s
	var m72: Dictionary = await measure_stability(veh, 1.0, A)
	var v72: Dictionary = stability_verdict(m72)
	check("7.2", bool(v72["ok"]), "stabilite voiture 1.0s (attache normale hors roue): " + fmt_stab(m72, v72))
	# detach + cleanup
	A_att.call("detach")
	await get_tree().create_timer(0.5).timeout
	await get_tree().physics_frame
	await wake_car(veh, "TEST 4 detach")
	var ex73: Variant = veh.get(&"_ray_exclude")
	var e73_has: bool = ex73 is Array and (ex73 as Array).has(A_rid)
	var e73_ex: bool = ex73 is Array and not e73_has
	var e73_size: int = -1
	if ex73 is Array:
		e73_size = (ex73 as Array).size()
	var wq73: Variant = veh.get(&"_wheel_q")
	var e73_wq_ok: bool = true
	var e73_wq_msg: String = "_wheel_q null/absent"
	if wq73 != null and is_instance_valid(wq73) and wq73.get("exclude") is Array:
		var wqa73: Array = wq73.get("exclude") as Array
		e73_wq_ok = not wqa73.has(A_rid)
		e73_wq_msg = "_wheel_q.exclude contient_A.rid=%s (taille=%d)" % [str(wqa73.has(A_rid)), wqa73.size()]
	var exc73: Array = A.get_collision_exceptions()
	var e73_veh: bool = not exc_has_rid(exc73, veh_rid) and not exc_has_body(exc73, veh)
	check("7.3", e73_ex and e73_wq_ok and e73_veh and A_att.get("attached") == false and A.freeze == false, "detach apres attache normale: _ray_exclude is_Array=%s contient_A.rid=%s taille=%d | %s | exceptions sans veh=%s (n=%d liste=%s) | attached=%s freeze=%s target='%s'" % [str(ex73 is Array), str(e73_has), e73_size, e73_wq_msg, str(e73_veh), exc73.size(), str(exc_desc(exc73)), str(A_att.get("attached")), str(A.freeze), str(A_att.get("target_path"))])
	# 7.4 final state of A
	check("7.4", A_att.get("attached") == false and A.freeze == false and str(A_att.get("target_path")) == "", "etat final de A (detache): attached=%s freeze=%s target='%s' pos=%s" % [str(A_att.get("attached")), str(A.freeze), str(A_att.get("target_path")), fmt_v(A.global_position)])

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
	if inv_out != null:
		inv_out.close()
	if out != null:
		out.close()