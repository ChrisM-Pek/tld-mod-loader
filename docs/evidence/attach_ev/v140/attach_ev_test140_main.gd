extends Node
# attach_ev_test140 - temporary runtime test mod for Attach Everything v1.4.0
# Tests the aim assist on attached objects:
#   T1 attach + AEDetach Usable lifecycle, T2 player/interactor readiness, T3 aim at attached object -> target = AEDetach,
#   T4 assist where the vanilla ray hits the vehicle, T5 no assist far from the object, T6 held != null -> no assist,
#   T7 E Detach, T8 F pick up while attached, T9 _ae_box_t unit tests, T10 vanilla prompt intact after detach.
# Writes every line to user://logs/attach_ev_test140.txt (flushed) and prints it too.

const OUT_PATH := "user://logs/attach_ev_test140.txt"
const ATTACH_SRC := "addons/tld_items/tld_attach.gd"
const INTER_SRC := "addons/alapok_character/interactor.gd"
const RAY_MASK := 1 | 2 | 8 | 16  # Layers.WORLD | PROPS | INTERACT | VEHICLES
const WALK_MODE := 0
const WORLD_WAIT_S := 100.0
const WATCHDOG_S := 170.0

var out: FileAccess
var t0: int = 0
var checks: int = 0
var passed: int = 0
var skipped: int = 0
var fails: Array = []
var scene: Node = null
var finished: bool = false
var attach_node: Node = null
var world: World3D = null
var player: Node = null
var inter: Node = null
var ctrl: Node = null
var skip_rids: Array[RID] = []
var sc_script: Script = null
var veh: RigidBody3D = null
var op: Node3D = null
var A: RigidBody3D = null
var A_att: Node = null
var face_n: Vector3 = Vector3.ZERO
var face_pt: Vector3 = Vector3.ZERO
var face_bxf: Transform3D = Transform3D()
var face_ax: int = 0
var box: AABB = AABB()
var a_rid: RID


func _ready() -> void:
	process_priority = 1000
	out = FileAccess.open(OUT_PATH, FileAccess.WRITE)
	t0 = Time.get_ticks_msec()
	_watchdog()
	_run()


func _watchdog() -> void:
	await get_tree().create_timer(WATCHDOG_S, true, false, true).timeout
	if not finished:
		finished = true
		set_process(false)
		say("TIMEOUT t=%.1fs apres %d/%d checks (%d skipped)" % [elapsed(), passed, checks, skipped])
		say("RESULT: FAIL (%d/%d checks, %d skipped) - watchdog timeout" % [passed, checks, skipped])
		for f in fails:
			say("FAILED: " + str(f))
		say("DONE")
		if out != null:
			out.flush()
			out.close()


func say(s: String) -> void:
	if out != null:
		out.store_line(s)
		out.flush()
	print("[attach_ev_test140] " + s)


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
	return "origin=%s bx=%s by=%s bz=%s" % [fmt_v(t.origin), fmt_v(t.basis.x), fmt_v(t.basis.y), fmt_v(t.basis.z)]


func script_path_of(n: Node) -> String:
	var s: Variant = n.get_script() if n != null and is_instance_valid(n) else null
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


func count_aedetach(n: Node) -> int:
	var c: int = 0
	for ch in n.get_children():
		if str(ch.name).begins_with("AEDetach"):
			c += 1
	return c


func is_usable_like(u: Node) -> bool:
	return u != null and u.has_signal(&"used") and u.has_method("get_interact_text") and u.has_method("start") and u.has_method("can_use")


func _find_interactor(p: Node) -> Node:
	if p == null or not is_instance_valid(p):
		return null
	var direct: Node = p.get_node_or_null(^"Interactor")
	if direct != null:
		return direct
	var fc: Node = p.find_child("Interactor", true, false)
	if fc != null:
		return fc
	for c in p.get_children():
		if script_path_of(c).ends_with("interactor.gd"):
			return c
	return null


func world_ray(from: Vector3, dir: Vector3, dist: float, excl: Array[RID]) -> Dictionary:
	if world == null:
		return {}
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + dir * dist, RAY_MASK, excl)
	q.hit_from_inside = false
	q.hit_back_faces = true
	q.collide_with_areas = true
	q.collide_with_bodies = true
	return world.direct_space_state.intersect_ray(q)


func aabb_dist(b: AABB, p: Vector3) -> float:
	var c: Vector3 = p.clamp(b.position, b.end)
	return c.distance_to(p)


func a_center() -> Vector3:
	if A == null or not is_instance_valid(A):
		return Vector3.ZERO
	if A_att != null and is_instance_valid(A_att) and A_att.has_method("ae_box"):
		var bv: Variant = A_att.call("ae_box")
		if bv is AABB:
			return A.global_transform * (((bv as AABB) as AABB).get_center())
	return A.global_position


func eye_now() -> Vector3:
	if ctrl == null or not is_instance_valid(ctrl):
		return Vector3.ZERO
	var v: Variant = ctrl.call("eye_position_physics")
	if v is Vector3:
		return v as Vector3
	var g: Variant = ctrl.get("global_position")
	return g as Vector3 if g is Vector3 else Vector3.ZERO


func set_aim_dir(d: Vector3) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	var dn: Vector3 = d.normalized()
	var fl: Vector2 = Vector2.ZERO
	var flv: Variant = ctrl.get("free_look")
	if flv is Vector2:
		fl = flv as Vector2
	var yaw: float = atan2(-dn.x, -dn.z) - fl.x
	var pit: float = asin(clampf(dn.y, -1.0, 1.0)) - fl.y
	pit = clampf(pit, -1.55, 1.55)
	ctrl.set("yaw", yaw)
	ctrl.set("pitch", pit)


func aim_resid(pt: Vector3) -> float:
	if ctrl == null or not is_instance_valid(ctrl):
		return 180.0
	var e: Vector3 = eye_now()
	var want: Vector3 = (pt - e).normalized()
	var lb: Variant = ctrl.call("look_basis_physics")
	if not (lb is Basis):
		return 180.0
	var got: Vector3 = -((lb as Basis).z.normalized())
	var r1: float = rad_to_deg(acos(clampf(got.dot(want), -1.0, 1.0)))
	var ar: Variant = ctrl.call("aim_ray")
	if ar is Array and (ar as Array).size() >= 2 and (ar as Array)[1] is Vector3:
		var ad: Vector3 = ((ar as Array)[1] as Vector3).normalized()
		var r2: float = rad_to_deg(acos(clampf(ad.dot(want), -1.0, 1.0)))
		return maxf(r1, r2)
	return r1


func aim_at(pt: Vector3, frames: int) -> float:
	for i in frames:
		if ctrl == null or not is_instance_valid(ctrl):
			break
		set_aim_dir(pt - eye_now())
		await get_tree().physics_frame
	return aim_resid(pt)


func place_eye(desired: Vector3) -> float:
	for i in 5:
		if ctrl == null or not is_instance_valid(ctrl):
			break
		var e: Vector3 = eye_now()
		var d: Vector3 = desired - e
		if d.length() < 0.0005:
			break
		var g: Variant = ctrl.get("global_position")
		if not (g is Vector3):
			break
		ctrl.set("global_position", (g as Vector3) + d)
		await get_tree().physics_frame
	return eye_now().distance_to(desired)


func _tangent_basis(b: Basis, n: Vector3) -> Array:
	var inv: Basis = b.orthonormalized().inverse()
	var nl: Vector3 = (inv * n).normalized()
	var axes: Array[Vector3] = [Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0)]
	var bi: int = 0
	var bd: float = 2.0
	for i in 3:
		var dd: float = absf(axes[i].dot(nl))
		if dd < bd:
			bd = dd
			bi = i
	var t1: Vector3 = (axes[bi] - nl * axes[bi].dot(nl)).normalized()
	var t2: Vector3 = nl.cross(t1).normalized()
	return [t1, t2]


func _cmp_away(a: Dictionary, b: Dictionary) -> bool:
	return float(a["away"]) > float(b["away"])


func _cmp_cand(x: Dictionary, y: Dictionary) -> bool:
	var mx: float = float((x["body"] as RigidBody3D).mass)
	var my: float = float((y["body"] as RigidBody3D).mass)
	if absf(mx - my) > 1e-9:
		return mx < my
	return str((x["body"] as Node).name) < str((y["body"] as Node).name)


func _cmp_open_first(a: Variant, b: Variant) -> bool:
	var ao: bool = absf(float((a as Node).get("open_angle"))) > 0.0001
	var bo: bool = absf(float((b as Node).get("open_angle"))) > 0.0001
	return ao and not bo


func pick_face(v: RigidBody3D, opn: Node3D) -> Dictionary:
	var bxv: Variant = opn.call("boxes")
	if not (bxv is Array):
		return {}
	var bl: Array = bxv as Array
	var nb: int = mini(bl.size(), 4)
	for bi in nb:
		var e: Variant = bl[bi]
		if not (e is Array) or (e as Array).size() < 2:
			continue
		if not ((e as Array)[0] is Vector3) or not ((e as Array)[1] is Transform3D):
			continue
		var sz: Vector3 = (e as Array)[0] as Vector3
		var lxf: Transform3D = (e as Array)[1] as Transform3D
		if sz.x <= 0.001 or sz.y <= 0.001 or sz.z <= 0.001:
			continue
		var bxf: Transform3D = opn.global_transform * lxf
		var ax: int = sz.min_axis_index()
		var cand: Array = []
		for sgn in [1.0, -1.0]:
			var nm: Vector3 = (bxf.basis[ax].normalized() * float(sgn)).normalized()
			var fp: Vector3 = (bxf * Vector3.ZERO) + nm * sz[ax] * 0.5
			var away: float = nm.dot(fp - v.global_position)
			cand.append({"sgn": float(sgn), "n": nm, "fp": fp, "away": away})
		cand.sort_custom(_cmp_away)
		for cd in cand:
			var nm2: Vector3 = cd["n"]
			var fp2: Vector3 = cd["fp"]
			var from: Vector3 = fp2 + nm2 * 1.3
			var hit: Dictionary = world_ray(from, -nm2, 1.4, skip_rids)
			var okh: bool = false
			var col: Variant = hit.get("collider")
			if not hit.is_empty() and col is Node and is_instance_valid(col):
				var cn: Node = col as Node
				okh = cn == v or v.is_ancestor_of(cn)
			if okh:
				return {"box": bi, "ax": ax, "sgn": float(cd["sgn"]), "n": nm2, "fp": fp2, "bxf": bxf, "sz": sz, "hit": hit}
			say("INFO face rejetee: box=%d ax=%d sign=%+.0f away=%.3f fp=%s -> %s" % [bi, ax, float(cd["sgn"]), float(cd["away"]), fmt_v(fp2), ("rayon vide" if hit.is_empty() else ("touche %s dist=%.3f" % [obj_desc(col), from.distance_to(hit.get("position", from))]))])
	return {}


func t4_scan(reach_f: float, eye: Vector3) -> Dictionary:
	var B: Basis = A.global_basis.orthonormalized()
	var C: Vector3 = A.global_transform * box.get_center()
	var tb: Array = _tangent_basis(B, face_n)
	var t1l: Vector3 = tb[0]
	var t2l: Vector3 = tb[1]
	var w1: Vector3 = (B * t1l).normalized()
	var w2: Vector3 = (B * t2l).normalized()
	var he: Vector3 = box.size * 0.5
	var hu: float = he.x * absf(t1l.x) + he.y * absf(t1l.y) + he.z * absf(t1l.z)
	var hv: float = he.x * absf(t2l.x) + he.y * absf(t2l.y) + he.z * absf(t2l.z)
	var base: Array[Vector3] = []
	for iu in 3:
		for iv in 3:
			base.append(C + w1 * ((float(iu) - 1.0) * hu) + w2 * ((float(iv) - 1.0) * hv))
	for sx in [-1, 0, 1]:
		for sy in [-1, 0, 1]:
			for sz in [-1, 0, 1]:
				if sx == 0 and sy == 0 and sz == 0:
					continue
				var dloc: Vector3 = Vector3(float(sx) * he.x, float(sy) * he.y, float(sz) * he.z)
				base.append(C + w1 * dloc.dot(t1l) + w2 * dloc.dot(t2l))
	var pts: Array[Vector3] = []
	for bp in base:
		pts.append(bp)
		for mag in [0.02, 0.035, 0.05, 0.065, 0.08]:
			var mv: float = float(mag)
			pts.append(bp + w1 * mv)
			pts.append(bp - w1 * mv)
			pts.append(bp + w2 * mv)
			pts.append(bp - w2 * mv)
	var u: Node = A.get_node_or_null(^"AEDetach")
	var cnt: Dictionary = {"points": 0, "empty": 0, "hit_A": 0, "hit_veh": 0, "hit_other": 0, "assist_u": 0, "assist_other": 0}
	var wit: Dictionary = {}
	for pt in pts:
		var dv: Vector3 = pt - eye
		if dv.length_squared() < 1e-8:
			continue
		var dir: Vector3 = dv.normalized()
		cnt["points"] = int(cnt["points"]) + 1
		var raw: Dictionary = world_ray(eye, dir, reach_f, skip_rids)
		if raw.is_empty():
			cnt["empty"] = int(cnt["empty"]) + 1
			continue
		var col: Variant = raw.get("collider")
		if col == A or (col is Node and is_instance_valid(col) and A.is_ancestor_of(col as Node)):
			cnt["hit_A"] = int(cnt["hit_A"]) + 1
			continue
		if col is Node and is_instance_valid(col) and (col == veh or veh.is_ancestor_of(col as Node)):
			cnt["hit_veh"] = int(cnt["hit_veh"]) + 1
		else:
			cnt["hit_other"] = int(cnt["hit_other"]) + 1
		var ast: Variant = inter.call("_ae_attached", eye, dir, raw)
		if ast != null and ast == u:
			cnt["assist_u"] = int(cnt["assist_u"]) + 1
			if wit.is_empty():
				var hp: Vector3 = raw.get("position", eye) as Vector3
				wit = {"pt": pt, "dir": dir, "raw": raw, "ast": ast, "d_hit": eye.distance_to(hp)}
		else:
			cnt["assist_other"] = int(cnt["assist_other"]) + 1
	return {"witness": wit, "counts": cnt}


func call_box_t(b: AABB, xf: Transform3D, o: Vector3, d: Vector3, margin: float) -> Dictionary:
	var r: Variant = null
	if inter != null and is_instance_valid(inter):
		r = inter.call("_ae_box_t", b, xf, o, d, margin)
		if r != null and (r is float or r is int):
			return {"ok": true, "v": float(r), "via": "inter.call"}
	if sc_script == null:
		var res: Resource = load("res://addons/alapok_character/interactor.gd")
		if res is Script:
			sc_script = res as Script
	if sc_script != null:
		r = sc_script.call("_ae_box_t", b, xf, o, d, margin)
		if r != null and (r is float or r is int):
			return {"ok": true, "v": float(r), "via": "script.call"}
	return {"ok": false, "v": INF, "via": "none"}


func _box_v(r: Dictionary) -> float:
	return float(r.get("v", INF)) if bool(r.get("ok", false)) else INF


func _run_t9() -> void:
	var bx: AABB = AABB(Vector3(-0.1, -0.1, -0.1), Vector3(0.2, 0.2, 0.2))
	var xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(10.0, 0.0, 0.0))
	var pz: Vector3 = Vector3(0.0, 0.0, 1.0)
	var r1: Dictionary = call_box_t(bx, xf, Vector3(10.0, 0.0, -2.0), pz, 0.08)
	var via: String = str(r1.get("via", "none")) if bool(r1.get("ok", false)) else "none"
	var r2: Dictionary = call_box_t(bx, xf, Vector3(10.0, 0.15, -2.0), pz, 0.08)
	var r3: Dictionary = call_box_t(bx, xf, Vector3(10.0, 0.2, -2.0), pz, 0.08)
	if via == "none" and bool(r2.get("ok", false)):
		via = str(r2.get("via", "none"))
	if via == "none" and bool(r3.get("ok", false)):
		via = str(r3.get("via", "none"))
	if via == "none":
		check("T9.a", false, "_ae_box_t non appelable (inter.call, script.call, load interactor.gd)")
		skip("T9.b", "idem T9.a")
		skip("T9.c", "idem T9.a")
		skip("T9.d", "idem T9.a")
		return
	var t1: float = _box_v(r1)
	var t2: float = _box_v(r2)
	var t3: float = _box_v(r3)
	check("T9.a", absf(t1 - 1.82) <= 0.02 and not is_inf(t2) and t2 > 0.0 and is_inf(t3), "_ae_box_t via %s, boite 0.2 au cube en (10,0,0), marge 0.08: rayon (10,0,-2)+Z -> %.4f (attendu ~1.82 +/-0.02) | y=0.15 (dans la marge) -> %.4f (fini attendu) | y=0.2 (hors marge) -> %s (INF attendu)" % [via, t1, t2, str(t3)])
	var bxr: AABB = AABB(Vector3(-0.1, -0.1, -0.2), Vector3(0.2, 0.2, 0.4))
	var xfr: Transform3D = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(10.0, 0.0, 0.0))
	var rb1: Dictionary = call_box_t(bxr, xfr, Vector3(8.0, 0.0, 0.0), Vector3(1.0, 0.0, 0.0), 0.08)
	var rb2: Dictionary = call_box_t(bxr, xfr, Vector3(10.25, 0.0, -2.0), pz, 0.08)
	var rb3: Dictionary = call_box_t(bxr, xfr, Vector3(10.35, 0.0, -2.0), pz, 0.08)
	var u1: float = _box_v(rb1)
	var u2: float = _box_v(rb2)
	var u3: float = _box_v(rb3)
	check("T9.b", absf(u1 - 1.72) <= 0.02 and absf(u2 - 1.82) <= 0.02 and is_inf(u3), "boite (0.2,0.2,0.4) tournee 90 deg autour de Y (grand axe local Z -> monde X) en (10,0,0), marge 0.08: rayon (8,0,0)+X -> %.4f (attendu ~1.72 +/-0.02) | rayon x=10.25 +Z -> %.4f (attendu ~1.82, touche le grand cote) | rayon x=10.35 +Z -> %s (INF attendu)" % [u1, u2, str(u3)])
	var rc1: Dictionary = call_box_t(bx, xf, Vector3(10.0, 0.0, 0.0), pz, 0.08)
	var rc2: Dictionary = call_box_t(bx, xf, Vector3(10.0, 0.15, 0.0), pz, 0.08)
	var c1: float = _box_v(rc1)
	var c2: float = _box_v(rc2)
	check("T9.c", absf(c1) < 0.0001 and absf(c2) < 0.0001, "origine dans la boite -> %.5f (0 attendu) | origine dans la marge seulement (10,0.15,0) -> %.5f (0 attendu)" % [c1, c2])
	var rd: Dictionary = call_box_t(bx, xf, Vector3(10.0, 0.0, -2.0), Vector3(0.0, 0.0, -1.0), 0.08)
	var td: float = _box_v(rd)
	check("T9.d", is_inf(td), "rayon (10,0,-2) dir -Z (s'eloigne) -> %s (INF attendu)" % str(td))


func _pick_c_item() -> RigidBody3D:
	var held_now: Variant = inter.get("held")
	var ref: Vector3 = ctrl.get("global_position") as Vector3 if ctrl != null else Vector3.ZERO
	var best: RigidBody3D = null
	var best_d: float = INF
	for b in thing_bodies():
		var bb: RigidBody3D = b as RigidBody3D
		if bb == A or bb == veh or bb == held_now or bb.is_in_group(&"vehicle"):
			continue
		if bb.freeze:
			continue
		if bb.get("can_be_picked_up") == false:
			continue
		if thing_path(bb).contains("/parts/"):
			continue
		if float(bb.mass) > 5.0:
			continue
		var att: Node = bb.get_node_or_null(^"Attachable")
		if att != null and is_instance_valid(att) and att.get("attached") == true:
			continue
		var dd: float = bb.global_position.distance_to(ref)
		if dd < best_d:
			best_d = dd
			best = bb
	return best


func _skip_player_tests(reason: String) -> void:
	for id in ["T3", "T4", "T5", "T6", "T7", "T8", "T10"]:
		skip(id, reason)


func _run() -> void:
	var vi: Dictionary = Engine.get_version_info()
	say("BOOT t=%.1fs engine=%s display=%s headless=%s pid=%d test=attach_ev_test140" % [elapsed(), str(vi.get("string", "?")), DisplayServer.get_name(), str(DisplayServer.get_name() == "headless"), OS.get_process_id()])

	# ---- T0 world ----
	var waited: float = 0.0
	while waited < WORLD_WAIT_S:
		if get_tree().get_first_node_in_group(&"tld_things") != null and thing_bodies().size() >= 20:
			break
		await get_tree().create_timer(0.5).timeout
		waited += 0.5
	var things_node: Node = get_tree().get_first_node_in_group(&"tld_things")
	var nb_wait: int = thing_bodies().size()
	scene = get_tree().current_scene
	if things_node == null or nb_wait < 20 or scene == null:
		check("T0.a", false, "monde non pret apres %.1fs (tld_things=%s bodies=%d scene=%s)" % [waited, str(things_node != null), nb_wait, str(scene != null)])
		_finish()
		return
	await get_tree().create_timer(5.0).timeout
	scene = get_tree().current_scene
	if scene == null:
		check("T0.a", false, "current_scene null apres stabilisation")
		_finish()
		return
	check("T0.a", true, "monde pret: tld_things=%s bodies=%d scene=%s stabilisation 5s (t=%.1fs)" % [str(things_node.get_path()), thing_bodies().size(), str(scene.name), elapsed()])

	find_attach()
	say("INFO T0 controleur tld_attach.gd: %s" % (obj_desc(attach_node) if attach_node != null else "introuvable (non bloquant)"))

	player = get_tree().get_first_node_in_group(&"player")
	skip_rids = []
	if player is CollisionObject3D:
		skip_rids.append((player as CollisionObject3D).get_rid())
	inter = _find_interactor(player) if player != null else null

	# ---- T0.b vehicle + opening + verified outer face ----
	var vehicles: Array = []
	for vv in get_tree().get_nodes_in_group(&"vehicle"):
		if vv is Node3D and is_instance_valid(vv) and not vv.is_queued_for_deletion() and vv.is_inside_tree():
			vehicles.append(vv)
	var veh_cands: Array = []
	for vv3 in vehicles:
		if not (vv3 is RigidBody3D):
			continue
		var ops3: Variant = vv3.get(&"openings")
		if not (ops3 is Array):
			continue
		var good: Array = []
		for o in (ops3 as Array):
			if o != null and is_instance_valid(o) and o is Node3D and o.get("mounted") == true:
				var bxv: Variant = o.call("boxes")
				if bxv is Array and not (bxv as Array).is_empty():
					good.append(o)
		if not good.is_empty():
			veh_cands.append({"veh": vv3, "ops": good})
	say("INFO T0 vehicules dans le groupe=%d, avec ouvrant monte a boxes=%d" % [vehicles.size(), veh_cands.size()])
	var face: Dictionary = {}
	for vc in veh_cands:
		var v3: RigidBody3D = vc["veh"] as RigidBody3D
		var good2: Array = vc["ops"] as Array
		good2.sort_custom(_cmp_open_first)
		world = v3.get_world_3d()
		for o3 in good2:
			var f3: Dictionary = pick_face(v3, o3 as Node3D)
			if not f3.is_empty():
				veh = v3
				op = o3 as Node3D
				face = f3
				break
		if veh != null:
			break
	if veh == null:
		check("T0.b", false, "aucun vehicule/ouvrant avec face exterieure verifiee par raycast (vehicules=%d, candidats=%d)" % [vehicles.size(), veh_cands.size()])
		_finish()
		return
	face_n = face["n"]
	face_pt = face["fp"]
	face_bxf = face["bxf"]
	face_ax = int(face["ax"])
	var fh: Dictionary = face["hit"]
	check("T0.b", true, "vehicule=%s(%s) ouvrant='%s' title='%s' open_angle=%.3f | box=%d ax=%d sign=%+.0f normal=%s face_pt=%s | rayon de verification: %s dist=%.3f" % [str(veh.name), veh.get_class(), str(op.name), str(op.get("title")), float(op.get("open_angle")), int(face["box"]), face_ax, float(face["sgn"]), fmt_v(face_n), fmt_v(face_pt), obj_desc(fh.get("collider")), (face_pt + face_n * 1.3).distance_to(fh.get("position", face_pt))])

	# ---- T0.c item A ----
	var held_pre: Variant = inter.get("held") if inter != null else null
	var cands: Array = []
	for b3 in thing_bodies():
		var bb: RigidBody3D = b3 as RigidBody3D
		if bb == veh or bb.is_in_group(&"vehicle") or bb == held_pre:
			continue
		if bb.freeze or bb.get("can_be_picked_up") == false:
			continue
		var att3: Node = bb.get_node_or_null(^"Attachable")
		if att3 == null or not is_instance_valid(att3):
			continue
		if att3.get("sits") != true or att3.get("flat") != false or att3.get("attached") == true:
			continue
		if thing_path(bb).contains("/parts/") or float(bb.mass) > 5.0:
			continue
		if not att3.has_method("attach_to") or not att3.has_method("detach") or not att3.has_method("ae_box"):
			continue
		var has_mesh: bool = false
		for mm in bb.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = mm as MeshInstance3D
			if mi != null and mi.mesh != null and mi.get_aabb().size.length() > 0.001:
				has_mesh = true
				break
		if not has_mesh:
			continue
		cands.append({"body": bb, "att": att3})
	say("INFO T0 candidats A (groupe thing, Attachable sits=true flat=false non attache + ae_box, non gele, hors /parts/, masse<=5kg, mesh non vide): %d" % cands.size())
	if cands.is_empty():
		check("T0.c", false, "aucun candidat objet A")
		_finish()
		return
	cands.sort_custom(_cmp_cand)
	A = cands[0]["body"] as RigidBody3D
	A_att = cands[0]["att"] as Node
	a_rid = A.get_rid()
	var pre_no_cargo: bool = A.has_meta(&"no_cargo")
	var pre_never_parked: bool = A.has_meta(&"never_parked")
	check("T0.c", true, "A=%s mass=%.3f path='%s' pos=%s freeze=%s att={sits=%s rigid=%s flat=%s attached=%s} | metas avant: no_cargo=%s never_parked=%s" % [str(A.name), A.mass, thing_path(A), fmt_v(A.global_position), str(A.freeze), str(A_att.get("sits")), str(A_att.get("rigid")), str(A_att.get("flat")), str(A_att.get("attached")), str(pre_no_cargo), str(pre_never_parked)])

	# ---- T1 attach + Usable lifecycle ----
	var b_pre: Basis = A.global_basis.orthonormalized()
	say("INFO T1 attach_to(op='%s', face_pt=%s, normal=%s) t=%.1fs | A.pos avant=%s b_pre=%s" % [str(op.name), fmt_v(face_pt), fmt_v(face_n), elapsed(), fmt_v(A.global_position), fmt_t(A.global_transform)])
	A_att.call("attach_to", op, face_pt, face_n)
	await get_tree().create_timer(0.7).timeout
	await get_tree().physics_frame
	var t1_att: bool = A_att.get("attached") == true
	var t1_grp: bool = A_att.is_in_group(&"ae_attached")
	check("T1.a", t1_att and t1_grp, "attache: attached=%s (true attendu) in_group('ae_attached')=%s (true attendu) | target_path='%s' | A.pos=%s freeze=%s" % [str(A_att.get("attached")), str(t1_grp), str(A_att.get("target_path")), fmt_v(A.global_position), str(A.freeze)])
	var u: Node = A.get_node_or_null(^"AEDetach")
	var n_aed: int = count_aedetach(A)
	var u_mode: Variant = u.get("mode") if u != null else null
	var u_text: Variant = u.get("text") if u != null else null
	var u_en: Variant = u.get("enabled") if u != null else null
	var u_cd: Variant = u.get("cooldown") if u != null else null
	var u_meta: bool = u != null and u.has_meta(&"pick_up_parent") and u.get_meta(&"pick_up_parent") == true
	var u_ok: bool = u != null and is_usable_like(u) and u_mode is int and int(u_mode) == 0 and str(u_text) == "Detach" and u_en == true and u_meta and u.get_parent() == A
	check("T1.b", u_ok and n_aed == 1, "Usable AEDetach: node=%s usable=%s mode=%s (0 attendu) text='%s' (Detach attendu) enabled=%s pick_up_parent=true:%s parent_est_A=%s cooldown=%s | enfants AEDetach*=%d (1 attendu)" % [obj_desc(u), str(u != null and is_usable_like(u)), str(u_mode), str(u_text), str(u_en), str(u_meta), str(u != null and u.get_parent() == A), str(u_cd), n_aed])
	var boxv: Variant = A_att.call("ae_box") if A_att.has_method("ae_box") else null
	var box_ok: bool = boxv is AABB and ((boxv as AABB).size as Vector3).length() > 0.01
	if boxv is AABB:
		box = boxv as AABB
	check("T1.c", box_ok, "ae_box(): %s size=%s centre=%s (AABB de taille > 0.01 attendu)" % [str(boxv is AABB), fmt_v(box.size), fmt_v(box.get_center())])
	var ang1: float = basis_angle(b_pre, A.global_basis)
	check("T1.d", ang1 < 0.5, "pose attachee inchangee: angle(b_pre, A.global_basis)=%.4f deg (<0.5 attendu) | A.pos apres=%s" % [ang1, fmt_v(A.global_position)])
	check("T1.e", A.has_meta(&"no_cargo") == true, "metas: A.no_cargo=%s (true attendu) never_parked=%s" % [str(A.has_meta(&"no_cargo")), str(A.has_meta(&"never_parked"))])

	var attached_ok: bool = t1_att and u != null and is_instance_valid(u)

	# ---- T2 player / interactor ----
	var reason: String = ""
	if not attached_ok:
		reason = "T1 en echec (attached=%s, AEDetach=%s)" % [str(t1_att), str(u != null)]
	if reason != "":
		skip("T2.a", reason)
		skip("T2.b", reason)
		skip("T2.c", reason)
		skip("T2.d", reason)
	else:
		player = get_tree().get_first_node_in_group(&"player")
		inter = _find_interactor(player) if player != null else null
		var ok2a: bool = player != null and inter != null and is_instance_valid(inter)
		check("T2.a", ok2a, "joueur=%s Interactor=%s script='%s' controller=%s" % [(obj_desc(player) if player != null else "null"), (obj_desc(inter) if inter != null else "null"), (script_path_of(inter) if inter != null else ""), (obj_desc(inter.get("controller")) if inter != null and inter.get("controller") != null else "null")])
		if not ok2a:
			reason = "joueur ou Interactor absent"
			skip("T2.b", reason)
			skip("T2.c", reason)
			skip("T2.d", reason)
		elif not (inter.has_method("_ae_attached") and inter.has_method("_ae_box_t")):
			check("T2.b", false, "Interactor (script '%s') sans _ae_attached=%s ou _ae_box_t=%s (v1.4.0 non actif ?)" % [script_path_of(inter), str(inter.has_method("_ae_attached")), str(inter.has_method("_ae_box_t"))])
			reason = "Interactor sans _ae_attached/_ae_box_t"
			skip("T2.c", reason)
			skip("T2.d", reason)
		else:
			check("T2.b", true, "Interactor (script '%s') expose _ae_attached et _ae_box_t | reach=%s" % [script_path_of(inter), str(inter.get("reach"))])
			ctrl = player
			ctrl.set_physics_process(false)
			skip_rids = []
			if ctrl is CollisionObject3D:
				skip_rids.append((ctrl as CollisionObject3D).get_rid())
			var desired: Vector3 = face_pt + face_n * 1.30
			ctrl.set("global_position", desired - Vector3.UP * 1.57)
			var err_eye: float = await place_eye(desired)
			var mode_v: Variant = ctrl.get("mode")
			var e2: Vector3 = eye_now()
			say("INFO T2 joueur: pos=%s oeil=%s (desire %s err=%.4f m) yaw=%.4f pitch=%.4f mode=%s free_look=%s" % [fmt_v(ctrl.get("global_position") as Vector3), fmt_v(e2), fmt_v(desired), err_eye, float(ctrl.get("yaw")), float(ctrl.get("pitch")), str(mode_v), str(ctrl.get("free_look"))])
			if not (mode_v is int and int(mode_v) == WALK_MODE):
				skip("T2.c", "mode joueur=%s != WALK (0) : tests joueur T3..T8/T10 ignores" % str(mode_v))
				skip("T2.d", "idem T2.c")
				reason = "joueur pas en mode WALK (mode=%s)" % str(mode_v)
			else:
				check("T2.c", err_eye < 0.02, "joueur gele (set_physics_process(false)), mode=WALK (0), oeil a %.4f m de face_pt (face_pt + normal*1.30), err=%.4f m (<0.02 attendu)" % [e2.distance_to(face_pt), err_eye])
				var res2: float = await aim_at(a_center(), 3)
				check("T2.d", res2 < 1.0, "aim_at(centre de A) -> residu %.4f deg entre -look_basis_physics().z / aim_ray() et la direction voulue (<1 attendu) | eye=%s cible=%s" % [res2, fmt_v(eye_now()), fmt_v(a_center())])

	if reason != "":
		_skip_player_tests(reason)
		_run_t9()
		_finish()
		return

	await _run_t3_t8()
	_run_t9()
	await _run_t10()
	_finish()


func _run_t3_t8() -> void:
	var u: Node = A.get_node_or_null(^"AEDetach")
	var reach_f: float = 2.5
	var rv: Variant = inter.get("reach")
	if rv is float or rv is int:
		reach_f = float(rv)

	# ---- T3 aim at object center -> target = Detach Usable ----
	var pt3: Vector3 = a_center()
	var res3: float = 0.0
	for i in 12:
		res3 = await aim_at(pt3, 1)
	var tg3: Variant = inter.get("target")
	var tx3: String = str(inter.call("_text_for", tg3)) if tg3 != null else ""
	check("T3.a", tg3 == u and tx3 == "Detach", "viser le centre de A: target=%s (attendu AEDetach=%s) text='%s' (attendu 'Detach') | residu=%.4f deg | centre=%s oeil=%s" % [obj_desc(tg3), obj_desc(u), tx3, res3, fmt_v(pt3), fmt_v(eye_now())])

	# ---- T4 assist where the vanilla ray hits the vehicle ----
	var e4: Vector3 = eye_now()
	var sc4: Dictionary = t4_scan(reach_f, e4)
	var c4: Dictionary = sc4["counts"]
	var wit4: Dictionary = sc4["witness"]
	say("INFO T4 balayage %s" % str(c4))
	if wit4.is_empty():
		skip("T4.a", "aucun point ou le rayon vanilla touche autre chose que A et _ae_attached renvoie AEDetach (compteurs=%s)" % str(c4))
	else:
		say("INFO T4 temoin: pt=%s rayon vanilla -> %s a %.3f m | assisted=%s" % [fmt_v(wit4["pt"] as Vector3), obj_desc((wit4["raw"] as Dictionary).get("collider")), float(wit4["d_hit"]), obj_desc(wit4["ast"])])
		for i in 12:
			res3 = await aim_at(wit4["pt"] as Vector3, 1)
		var tg4: Variant = inter.get("target")
		var tx4: String = str(inter.call("_text_for", tg4)) if tg4 != null else ""
		var e4b: Vector3 = eye_now()
		var d4b: Vector3 = ((wit4["pt"] as Vector3) - e4b).normalized()
		var raw4: Dictionary = world_ray(e4b, d4b, reach_f, skip_rids)
		var ast4: Variant = inter.call("_ae_attached", e4b, d4b, raw4)
		check("T4.a", tg4 == u and tx4 == "Detach", "temoin (rayon vanilla sur %s, pas A): target=%s text='%s' assisted=%s (attendu AEDetach/'Detach') | residu=%.4f deg | compteurs=%s" % [obj_desc((wit4["raw"] as Dictionary).get("collider")), obj_desc(tg4), tx4, obj_desc(ast4), res3, str(c4)])

	# ---- T5 negative: no assist far from the object ----
	var e5: Vector3 = eye_now()
	var ax1: Vector3 = (face_bxf.basis[(face_ax + 1) % 3] as Vector3).normalized()
	var ax2: Vector3 = (face_bxf.basis[(face_ax + 2) % 3] as Vector3).normalized()
	var wbox: AABB = A.global_transform * box
	var cand5: Array = []
	for axv in [ax1, ax2]:
		for sgn in [1.0, -1.0]:
			for dd in [0.4, 0.7, 1.0, 1.3]:
				var pt5: Vector3 = face_pt + (axv as Vector3) * float(sgn) * float(dd)
				var dv5: Vector3 = pt5 - e5
				if dv5.length_squared() < 1e-6:
					continue
				var dir5: Vector3 = dv5.normalized()
				var raw5: Dictionary = world_ray(e5, dir5, reach_f, skip_rids)
				if raw5.is_empty():
					continue
				var col5: Variant = raw5.get("collider")
				if not (col5 is Node and is_instance_valid(col5)):
					continue
				var cn5: Node = col5 as Node
				if not (cn5 == veh or veh.is_ancestor_of(cn5)):
					continue
				var hp5: Vector3 = raw5.get("position", e5) as Vector3
				var db5: float = aabb_dist(wbox, hp5)
				if db5 < 0.8:
					continue
				if inter.call("_ae_attached", e5, dir5, raw5) != null:
					continue
				cand5.append({"pt": pt5, "col": cn5, "hp": hp5, "db": db5})
	say("INFO T5 candidats valides (rayon vanilla sur veh, >=0.8 m de A, sans assistance): %d / 16" % cand5.size())
	var t5_done: bool = false
	var t5_last: String = ""
	var n5_try: int = 0
	for c5 in cand5:
		if n5_try >= 6 or t5_done:
			break
		n5_try += 1
		var pt5b: Vector3 = c5["pt"] as Vector3
		var res5: float = 0.0
		for i in 10:
			res5 = await aim_at(pt5b, 1)
		var tg5: Variant = inter.get("target")
		var tx5: String = str(inter.call("_text_for", tg5)) if tg5 != null else ""
		var e5b: Vector3 = eye_now()
		var d5b: Vector3 = (pt5b - e5b).normalized()
		var raw5b: Dictionary = world_ray(e5b, d5b, reach_f, skip_rids)
		var ast5b: Variant = inter.call("_ae_attached", e5b, d5b, raw5b)
		var hp5b: Vector3 = raw5b.get("position", e5b) as Vector3
		t5_last = "essai %d: pt=%s rayon=%s a %.3f m (dist boite A=%.3f m) assisted=%s target=%s text='%s' residu=%.3f" % [n5_try, fmt_v(pt5b), obj_desc(raw5b.get("collider")), e5b.distance_to(hp5b), aabb_dist(wbox, hp5b), obj_desc(ast5b), obj_desc(tg5), tx5, res5]
		if ast5b != null or tg5 == u:
			check("T5.a", false, "assistance indue loin de l'objet: " + t5_last)
			t5_done = true
		elif tg5 != null:
			check("T5.a", true, "pas d'assistance loin de l'objet: " + t5_last)
			t5_done = true
	if not t5_done:
		if cand5.is_empty():
			skip("T5.a", "aucun point du vehicule a >=0.8 m de A avec rayon vanilla sur veh et sans assistance (16 points testes)")
		else:
			check("T5.a", false, "candidats valides mais target null partout (dernier: %s)" % t5_last)

	# ---- T6 held != null -> no assist ----
	if inter.get("held") != null:
		inter.call("drop")
		await get_tree().create_timer(0.4).timeout
	var c_item: RigidBody3D = _pick_c_item()
	if c_item == null:
		skip("T6.a", "aucun objet libre C disponible (groupe thing, non gele, non attache, masse<=5, hors /parts/)")
		skip("T6.b", "idem T6.a")
	else:
		var pt6: Vector3 = a_center()
		await aim_at(pt6, 2)
		var e6: Vector3 = eye_now()
		var c_home: Vector3 = c_item.global_position
		var c_dist: float = e6.distance_to(pt6)
		c_item.linear_velocity = Vector3.ZERO
		c_item.angular_velocity = Vector3.ZERO
		c_item.global_position = e6 + (pt6 - e6).normalized() * clampf(c_dist * 0.45, 0.9, 1.25)
		c_item.reset_physics_interpolation()
		await get_tree().physics_frame
		inter.call("pick_up", c_item)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var held_ok: bool = inter.get("held") == c_item
		say("INFO T6 C=%s mass=%.3f pos initiale=%s -> place a %s | pick_up(C): held=%s" % [obj_desc(c_item), c_item.mass, fmt_v(c_home), fmt_v(c_item.global_position), obj_desc(inter.get("held"))])
		var res6: float = 0.0
		for i in 8:
			res6 = await aim_at(pt6, 1)
		var e6b: Vector3 = eye_now()
		var d6: Vector3 = (pt6 - e6b).normalized()
		var ex6: Array[RID] = []
		ex6.append_array(skip_rids)
		ex6.append(c_item.get_rid())
		var raw6: Dictionary = world_ray(e6b, d6, reach_f, ex6)
		var ast6: Variant = inter.call("_ae_attached", e6b, d6, raw6)
		var tg6: Variant = inter.get("target")
		var tx6: String = str(inter.call("_text_for", tg6)) if tg6 != null else ""
		check("T6.a", held_ok and ast6 == null and tg6 != u, "main occupee (held=%s) en visant A: assisted=%s (null attendu) target=%s text='%s' (attendu != AEDetach=%s) | residu=%.3f" % [obj_desc(inter.get("held")), obj_desc(ast6), obj_desc(tg6), tx6, obj_desc(u), res6])
		inter.call("drop")
		await get_tree().create_timer(0.4).timeout
		check("T6.b", inter.get("held") == null, "apres drop + 0.4s: held=%s (null attendu)" % obj_desc(inter.get("held")))
		if is_instance_valid(c_item) and inter.get("held") != c_item:
			c_item.linear_velocity = Vector3.ZERO
			c_item.angular_velocity = Vector3.ZERO
			c_item.global_position = c_home
			c_item.reset_physics_interpolation()
			say("INFO T6 C replace a sa position initiale %s" % fmt_v(c_home))
			await get_tree().physics_frame

	# ---- T7 E Detach ----
	if inter.get("held") != null:
		inter.call("drop")
		await get_tree().create_timer(0.4).timeout
	var u7: Node = A.get_node_or_null(^"AEDetach")
	var pt7: Vector3 = a_center()
	var fr7: int = 0
	var got7: bool = false
	var res7: float = 0.0
	for i in 20:
		res7 = await aim_at(pt7, 1)
		fr7 = i + 1
		if u7 != null and inter.get("target") == u7:
			got7 = true
			break
	var tg7: Variant = inter.get("target")
	check("T7.a", got7, "visee de AEDetach avant E: target=%s text='%s' en %d frames (<=20) | residu=%.4f deg" % [obj_desc(tg7), (str(inter.call("_text_for", tg7)) if tg7 != null else ""), fr7, res7])
	if u7 == null:
		skip("T7.b", "AEDetach absent avant _use")
		skip("T7.c", "idem")
		skip("T7.d", "idem")
		skip("T7.e", "idem")
		skip("T7.f", "idem")
	else:
		var pos_before: Vector3 = A.global_position
		var vel_max: float = 0.0
		inter.call("_use", u7, true)
		var frames7: int = int(round(0.9 * float(Engine.physics_ticks_per_second)))
		for i in frames7:
			await get_tree().physics_frame
			if A == null or not is_instance_valid(A):
				break
			vel_max = maxf(vel_max, A.linear_velocity.length())
		var pos_after: Vector3 = A.global_position
		var moved: float = pos_before.distance_to(pos_after)
		check("T7.b", A_att.get("attached") == false and A.freeze == false, "apres _use(u, true) + 0.9s: attached=%s (false attendu) freeze=%s (false attendu) target_path='%s'" % [str(A_att.get("attached")), str(A.freeze), str(A_att.get("target_path"))])
		var n_aed7: int = count_aedetach(A)
		check("T7.c", A.get_node_or_null(^"AEDetach") == null and n_aed7 == 0 and not A_att.is_in_group(&"ae_attached"), "nettoyage Usable: noeud AEDetach=%s enfants AEDetach*=%d (0 attendu) in_group('ae_attached')=%s" % [str(A.get_node_or_null(^"AEDetach")), n_aed7, str(A_att.is_in_group(&"ae_attached"))])
		var exc7: Array = A.get_collision_exceptions()
		var exc7_has: bool = exc_has_rid(exc7, veh.get_rid()) or exc_has_body(exc7, veh)
		var rex7: Variant = veh.get("_ray_exclude")
		var rex7_arr: bool = rex7 is Array
		var rex7_has: bool = rex7_arr and (rex7 as Array).has(a_rid)
		check("T7.d", not A.has_meta(&"no_cargo") and not A.has_meta(&"never_parked") and not exc7_has and not rex7_has, "metas: no_cargo=%s never_parked=%s (false attendu) | exceptions A contient veh=%s (false attendu, n=%d %s) | veh._ray_exclude is_Array=%s contient A.rid=%s" % [str(A.has_meta(&"no_cargo")), str(A.has_meta(&"never_parked")), str(exc7_has), exc7.size(), str(exc_desc(exc7)), str(rex7_arr), str(rex7_has)])
		check("T7.e", moved > 0.02 or vel_max > 0.01, "A bouge apres detachement: pos avant=%s apres=%s delta=%.4f m vel_max=%.4f m/s (delta>0.02 ou vel>0.01 attendu) | dist(A, face_pt)=%.4f m" % [fmt_v(pos_before), fmt_v(pos_after), moved, vel_max, pos_after.distance_to(face_pt)])
		var res7b: float = 0.0
		for i in 10:
			res7b = await aim_at(a_center(), 1)
		var tg7b: Variant = inter.get("target")
		var tx7b: String = str(inter.call("_text_for", tg7b)) if tg7b != null else ""
		var d7b: float = eye_now().distance_to(a_center())
		if tg7b == A:
			check("T7.f", true, "apres detachement, re-viser A -> target=%s text='%s' (Pick up attendu) dist=%.3f m residu=%.3f" % [obj_desc(tg7b), tx7b, d7b, res7b])
		elif tg7b == null and d7b > reach_f:
			skip("T7.f", "A est tombe hors de portee (dist=%.3f m > reach %.2f m) -> target null" % [d7b, reach_f])
		else:
			check("T7.f", false, "apres detachement, re-viser A -> target=%s text='%s' dist=%.3f m (A attendu) residu=%.3f" % [obj_desc(tg7b), tx7b, d7b, res7b])

	# ---- T8 F Pick up while attached (re-attach) ----
	A_att.call("attach_to", op, face_pt, face_n)
	await get_tree().create_timer(0.7).timeout
	await get_tree().physics_frame
	var t8_att: bool = A_att.get("attached") == true
	var t8_grp: bool = A_att.is_in_group(&"ae_attached")
	var u2: Node = A.get_node_or_null(^"AEDetach")
	var n_aed8: int = count_aedetach(A)
	check("T8.a", t8_att and t8_grp and u2 != null and is_usable_like(u2) and n_aed8 == 1, "re-attache: attached=%s (true attendu) in_group=%s AEDetach=%s usable=%s enfants AEDetach*=%d (1 attendu) | A.pos=%s" % [str(A_att.get("attached")), str(t8_grp), obj_desc(u2), str(u2 != null and is_usable_like(u2)), n_aed8, fmt_v(A.global_position)])
	var pt8: Vector3 = a_center()
	var d8e: float = eye_now().distance_to(pt8)
	if d8e > 2.3 or d8e < 0.5:
		say("INFO T8 A re-attache a %.3f m de l'oeil -> repositionnement de l'oeil a centre(A) + normal*1.30" % d8e)
		await place_eye(pt8 + face_n * 1.30)
		pt8 = a_center()
		say("INFO T8 apres repositionnement: oeil=%s dist=%.3f m" % [fmt_v(eye_now()), eye_now().distance_to(pt8)])
	var fr8: int = 0
	var got8: bool = false
	var res8: float = 0.0
	for i in 20:
		res8 = await aim_at(pt8, 1)
		fr8 = i + 1
		if u2 != null and inter.get("target") == u2:
			got8 = true
			break
	var tg8: Variant = inter.get("target")
	check("T8.b", got8 and u2 != null, "visee du nouveau AEDetach: target=%s text='%s' en %d frames (<=20) | residu=%.4f deg | dist=%.3f m" % [obj_desc(tg8), (str(inter.call("_text_for", tg8)) if tg8 != null else ""), fr8, res8, eye_now().distance_to(pt8)])
	if A_att.get("attached") == true:
		inter.call("pick_up", A)
		await get_tree().create_timer(0.5).timeout
		var h8: Variant = inter.get("held")
		var n_aed8b: int = count_aedetach(A)
		check("T8.c", h8 == A and A_att.get("attached") == false and A.get_node_or_null(^"AEDetach") == null and n_aed8b == 0 and not A_att.is_in_group(&"ae_attached"), "pick_up(A) en etant attache + 0.5s: held=%s (A attendu) attached=%s (false attendu) AEDetach=%s enfants=%d in_group=%s | freeze=%s" % [obj_desc(h8), str(A_att.get("attached")), str(A.get_node_or_null(^"AEDetach")), n_aed8b, str(A_att.is_in_group(&"ae_attached")), str(A.freeze)])
		inter.call("drop")
		await get_tree().create_timer(0.8).timeout
		var n_aed8c: int = count_aedetach(A)
		check("T8.d", inter.get("held") == null and A_att.get("attached") == false and A.freeze == false and A.get_node_or_null(^"AEDetach") == null and n_aed8c == 0, "apres drop + 0.8s: held=%s (null attendu) attached=%s (false attendu) freeze=%s (false attendu) AEDetach=%s enfants=%d" % [obj_desc(inter.get("held")), str(A_att.get("attached")), str(A.freeze), str(A.get_node_or_null(^"AEDetach")), n_aed8c])
	else:
		skip("T8.c", "A pas attache avant pick_up (T8.a en echec)")
		skip("T8.d", "idem T8.c")


func _run_t10() -> void:
	# ---- T10 vanilla prompt intact after detach (aim at the opening face) ----
	var reach10: float = 2.5
	var rv10: Variant = inter.get("reach")
	if rv10 is float or rv10 is int:
		reach10 = float(rv10)
	var pts: Array[Vector3] = [face_pt]
	var ax1: Vector3 = (face_bxf.basis[(face_ax + 1) % 3] as Vector3).normalized()
	var ax2: Vector3 = (face_bxf.basis[(face_ax + 2) % 3] as Vector3).normalized()
	pts.append(face_pt + ax1 * 0.15)
	pts.append(face_pt - ax1 * 0.15)
	pts.append(face_pt + ax2 * 0.15)
	pts.append(face_pt - ax2 * 0.15)
	var done: bool = false
	var saw_a: bool = false
	var any_null: bool = false
	var last: String = ""
	var n_try: int = 0
	for pt10 in pts:
		if done:
			break
		n_try += 1
		var res10: float = 0.0
		for i in 12:
			res10 = await aim_at(pt10, 1)
		var tg10: Variant = inter.get("target")
		var tx10: String = str(inter.call("_text_for", tg10)) if tg10 != null else ""
		var e10: Vector3 = eye_now()
		var d10: Vector3 = (pt10 - e10).normalized()
		var ast10: Variant = inter.call("_ae_attached", e10, d10, world_ray(e10, d10, reach10, skip_rids))
		last = "pt=%s target=%s text='%s' assisted=%s residu=%.3f" % [fmt_v(pt10), obj_desc(tg10), tx10, obj_desc(ast10), res10]
		var u_now: Node = A.get_node_or_null(^"AEDetach") if A != null and is_instance_valid(A) else null
		if tg10 == A and ast10 == null:
			saw_a = true
		elif tg10 == null and ast10 == null:
			any_null = true
		elif tg10 != null and ast10 == null and (u_now == null or tg10 != u_now):
			check("T10.a", tx10 != "", "invite vanilla intacte apres detachement (viser face_pt): " + last)
			done = true
		else:
			check("T10.a", false, "assistance ou AEDetach residuel apres detachement: " + last)
			done = true
	if not done:
		if saw_a and not any_null:
			skip("T10.a", "A libre traine dans l'axe de visee (dernier: %s)" % last)
		elif n_try > 0 and last != "":
			check("T10.a", false, "aucune invite vanilla sur face_pt ni ses voisins (%d essais) | dernier: %s" % [n_try, last])
		else:
			skip("T10.a", "aucun essai")


func _finish() -> void:
	if finished:
		return
	finished = true
	set_process(false)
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
