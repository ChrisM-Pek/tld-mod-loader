extends Node
# attach_ev_test134 - temporary runtime test mod for Attach Everything v1.3.4
# v1.3.4 = v1.3.3 + G-detach in addons/tld_items/tld_attach.gd only:
#   DETACH_REACH = 2.8, DETACH_ANGLE = 0.26, _detach_nearest() -> Node, _detach_from_ray(eye, dir) -> Node,
#   _unhandled_input: tld_grab without a held attachable and Interactor.held == null -> detach the nearest attached object.
# This test does NOT rely on any v1.4.0 marker (no AEDetach Usable, no ae_attached group, no _ae_attached / _ae_box_t).
# Checks: T0 setup, T1 attach A on an opening outer face, T2 _detach_from_ray pure geometry (hit, angle limit, reach limit,
# opposite direction, near/inside), T3 closest-to-centre among two attached objects, T4 _detach_nearest with the real
# viewport camera, T5 full detach through the G path, T6 re-attach A + detach B, T7 held gate (headless skip),
# T8 attach lifecycle unchanged. Every line goes to user://logs/attach_ev_test134.txt (flushed) and to print().

const OUT_PATH := "user://logs/attach_ev_test134.txt"
const ATTACH_SRC := "addons/tld_items/tld_attach.gd"
const RAY_MASK := 1 | 2 | 8 | 16  # Layers.WORLD | PROPS | INTERACT | VEHICLES
const WORLD_WAIT_S := 100.0
const WATCHDOG_S := 170.0
const EXP_REACH := 2.8
const EXP_ANGLE := 0.26
const ALONG_MIN := 0.05
const BAND := 0.01  # v1.3.4 DETACH_ANGLE tie band of _detach_from_ray
const SNAP_FLAT := 0
const SNAP_CLOSEST := 1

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
var world: World3D = null
var player: Node = null
var inter: Node = null
var ctrl: Node = null
var skip_rids: Array[RID] = []
var veh: RigidBody3D = null
var op: Node3D = null
var A: RigidBody3D = null
var A_att: Node = null
var B: RigidBody3D = null
var B_att: Node = null
var a_rid: RID
var b_rid: RID
var pre_layer: int = 0
var pre_mask: int = 0
var pre_no_cargo: bool = false
var pre_never_parked: bool = false
var b_ok: bool = false
var face_n: Vector3 = Vector3.ZERO
var face_pt: Vector3 = Vector3.ZERO
var face_bxf: Transform3D = Transform3D()
var face_ax: int = 0
var fp_loc: Vector3 = Vector3.ZERO
var fn_loc: Vector3 = Vector3.UP
var t1_loc: Vector3 = Vector3.RIGHT
var t2_loc: Vector3 = Vector3.FORWARD
var h1: float = 0.0
var h2: float = 0.0
var mod_reach: float = EXP_REACH
var mod_angle: float = EXP_ANGLE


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
	print("[attach_ev_test134] " + s)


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


func fmt_v(v: Vector3) -> String:
	return "(%.4f,%.4f,%.4f)" % [v.x, v.y, v.z]


func fmt_t(t: Transform3D) -> String:
	return "origin=%s bx=%s by=%s bz=%s" % [fmt_v(t.origin), fmt_v(t.basis.x), fmt_v(t.basis.y), fmt_v(t.basis.z)]


func script_path_of(n: Node) -> String:
	if n == null or not is_instance_valid(n):
		return ""
	var s: Variant = n.get_script()
	if s != null and s is Script:
		return str((s as Script).resource_path)
	return ""


func sc_method(sc: Script, m: String) -> bool:
	if sc == null:
		return false
	for d in sc.get_script_method_list():
		if d is Dictionary and str((d as Dictionary).get("name", "")) == m:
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


func snap_str(v: Variant) -> String:
	if v is Dictionary:
		var dd: Dictionary = v as Dictionary
		return "{true: %s, false: %s}" % [str(dd.get(true)), str(dd.get(false))]
	return str(v)


func count_aedetach(n: Node) -> int:
	var c: int = 0
	for ch in n.get_children():
		if str(ch.name).begins_with("AEDetach"):
			c += 1
	return c


func find_attach() -> void:
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var n: Variant = stack.pop_back()
		if not (n is Node):
			continue
		var nn: Node = n as Node
		if script_path_of(nn).ends_with(ATTACH_SRC):
			attach_node = nn
			attach_script = nn.get_script() as Script
			return
		for c in nn.get_children():
			stack.append(c)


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


# ---------------------------------------------------------------------------------------------------------------
# Geometry reference (mirrors the v1.3.4 selector of tld_attach.gd, used to know the expected winner)
# ---------------------------------------------------------------------------------------------------------------

func world_box(b: Node) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	if b == null or not is_instance_valid(b):
		return box
	for mm in b.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mm as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		if not mi.is_visible_in_tree():
			continue
		var bb: AABB = mi.global_transform * mi.get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	for c in b.get_children():
		var cs: CollisionShape3D = c as CollisionShape3D
		if cs == null or cs.shape == null or cs.disabled:
			continue
		var cb: AABB = cs.global_transform * cs.shape.get_debug_mesh().get_aabb()
		box = cb if first else box.merge(cb)
		first = false
	return box if not first else AABB()


# Exact copy of tld_attach.gd v1.3.4 _box_closest (alternating projections, 10 iterations, early break 0.0005).
func box_along_perp(box: AABB, eye: Vector3, dir: Vector3) -> Dictionary:
	var s: float = (box.get_center() - eye).dot(dir)
	var q: Vector3 = box.get_center()
	for i in 10:
		var p: Vector3 = eye + dir * s
		q = p.clamp(box.position, box.end)
		var ns: float = (q - eye).dot(dir)
		if absf(ns - s) < 0.0005:
			s = ns
			break
		s = ns
	var v: Vector3 = q - eye
	var along: float = v.dot(dir)
	var perp: float = (v - dir * along).length()
	return {"along": along, "perp": perp, "angle": atan2(perp, along)}


func _cmp_angle_along(x: Variant, y: Variant) -> bool:
	var a: Dictionary = x as Dictionary
	var b: Dictionary = y as Dictionary
	var aa: float = float(a["angle"])
	var ab: float = float(b["angle"])
	if absf(aa - ab) > 1e-9:
		return aa < ab
	var la: float = float(a["along"])
	var lb: float = float(b["along"])
	if absf(la - lb) > 1e-9:
		return la < lb
	return str((a["node"] as Node).name) < str((b["node"] as Node).name)


func _cmp_away(a: Dictionary, b: Dictionary) -> bool:
	return float(a["away"]) > float(b["away"])


func _cmp_cand(x: Variant, y: Variant) -> bool:
	var a: Dictionary = x as Dictionary
	var b: Dictionary = y as Dictionary
	var ca: int = int(a["compact"])
	var cb: int = int(b["compact"])
	if ca != cb:
		return ca < cb
	var ma: float = float((a["body"] as RigidBody3D).mass)
	var mb: float = float((b["body"] as RigidBody3D).mass)
	if absf(ma - mb) > 1e-9:
		return ma < mb
	return str((a["body"] as Node).name) < str((b["body"] as Node).name)


func _cmp_open_first(a: Variant, b: Variant) -> bool:
	var ao: bool = absf(float((a as Node).get("open_angle"))) > 0.0001
	var bo: bool = absf(float((b as Node).get("open_angle"))) > 0.0001
	return ao and not bo


func ref_select(eye: Vector3, dir: Vector3) -> Dictionary:
	var res: Dictionary = {"winner": null, "unambig": true, "n_att": 0, "near": []}
	if dir.length_squared() < 0.25:
		return res
	var d: Vector3 = dir.normalized()
	var near: Array = []
	var n_att: int = 0
	var best: Variant = null
	var best_ang: float = mod_angle
	var best_along: float = INF
	var fragile: String = ""
	# Same iteration order (group tld_attachable) and same incremental rule as v1.3.4 _detach_from_ray:
	#   if best == null or ang < best_ang - BAND or (ang <= best_ang + BAND and along < best_along): best = candidate
	for n in get_tree().get_nodes_in_group(&"tld_attachable"):
		if n == null or not is_instance_valid(n) or n.is_queued_for_deletion() or not n.is_inside_tree():
			continue
		if n.get("attached") != true:
			continue
		var bv: Variant = n.get("body")
		if not (bv is RigidBody3D):
			continue
		var b: RigidBody3D = bv as RigidBody3D
		if not is_instance_valid(b) or not b.is_inside_tree() or b.is_queued_for_deletion():
			continue
		n_att += 1
		var bx: AABB = world_box(b)
		if bx.size.length_squared() < 1e-10:
			continue
		var ap: Dictionary = box_along_perp(bx, eye, d)
		var al: float = float(ap["along"])
		var pe: float = float(ap["perp"])
		var an: float = float(ap["angle"])
		var ok_r: bool = al >= ALONG_MIN and al <= mod_reach
		var ok_a: bool = an <= mod_angle
		var e: Dictionary = {"node": n, "body": b, "along": al, "perp": pe, "angle": an, "ok_r": ok_r, "ok_a": ok_a}
		if ok_r and an <= 0.6:
			near.append(e)
		if not (ok_r and ok_a):
			continue
		if best == null:
			best = e
			best_ang = an
			best_along = al
			continue
		var nm_s: String = str((e["node"] as Node).name)
		var big: bool = an < best_ang - BAND
		var inband: bool = (not big) and an <= best_ang + BAND
		if big or (inband and al < best_along):
			if big:
				if (best_ang - BAND) - an < 0.002 and fragile == "":
					fragile = "grand saut de justesse (%s, marge %.5f rad)" % [nm_s, (best_ang - BAND) - an]
			else:
				if best_along - al < 0.01 and fragile == "":
					fragile = "departage par along de justesse (%s, marge %.5f m)" % [nm_s, best_along - al]
				if absf(an - (best_ang + BAND)) < 0.002 and fragile == "":
					fragile = "bord de bande +0.01 de justesse (%s)" % nm_s
			best = e
			best_ang = an
			best_along = al
		elif inband:
			if al - best_along < 0.01 and fragile == "":
				fragile = "rejet par along de justesse (%s, marge %.5f m)" % [nm_s, al - best_along]
		else:
			if an - (best_ang + BAND) < 0.002 and fragile == "":
				fragile = "hors bande de justesse (%s, marge %.5f rad)" % [nm_s, an - (best_ang + BAND)]
	near.sort_custom(_cmp_angle_along)
	res["n_att"] = n_att
	res["near"] = near
	if best == null:
		return res
	var wd: Dictionary = best as Dictionary
	res["winner"] = wd
	# robustness: another valid candidate close to the final winner's angle/along makes the outcome fragile -> SKIP
	var w_ang: float = float(wd["angle"])
	var w_al: float = float(wd["along"])
	for xv in near:
		var xd: Dictionary = xv as Dictionary
		if xd["node"] == wd["node"] or not (bool(xd["ok_r"]) and bool(xd["ok_a"])):
			continue
		if float(xd["angle"]) <= w_ang + 0.011 and float(xd["along"]) < w_al + 0.02 and fragile == "":
			fragile = "autre candidat proche du vainqueur (%s angle=%.4f along=%.3f)" % [str((xd["node"] as Node).name), float(xd["angle"]), float(xd["along"])]
	res["unambig"] = fragile == ""
	res["fragile"] = fragile
	return res


func sel_desc(sel: Dictionary) -> String:
	var near: Array = sel["near"] as Array
	var parts: Array = []
	var nmax: int = mini(near.size(), 5)
	for i in nmax:
		var d: Dictionary = near[i] as Dictionary
		var rej: String = ""
		if not bool(d["ok_a"]):
			rej = " [rejete:angle]"
		elif not bool(d["ok_r"]):
			rej = " [rejete:portee]"
		parts.append("%s angle=%.4frad(%.2fdeg) along=%.3f perp=%.3f%s" % [str((d["node"] as Node).name), float(d["angle"]), rad_to_deg(float(d["angle"])), float(d["along"]), float(d["perp"]), rej])
	if near.size() > nmax:
		parts.append("... (+%d)" % (near.size() - nmax))
	var head: String = "attendu=null"
	var w: Variant = sel["winner"]
	if w != null:
		var wd: Dictionary = w as Dictionary
		head = "attendu=%s angle=%.4frad(%.2fdeg) along=%.3f perp=%.3f unambig=%s" % [str((wd["node"] as Node).name), float(wd["angle"]), rad_to_deg(float(wd["angle"])), float(wd["along"]), float(wd["perp"]), str(bool(sel["unambig"]))]
	var fr: String = str(sel.get("fragile", ""))
	return "%s | attaches=%d dans_portee_et_angle<=0.6=%d: %s%s" % [head, int(sel["n_att"]), near.size(), ("; ".join(PackedStringArray(parts)) if not parts.is_empty() else "aucun"), ((" | fragile: " + fr) if fr != "" else "")]


func ref_direct(sel: Dictionary, node: Node) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	var w: Variant = sel.get("winner", null)
	if w == null:
		return false
	return (w as Dictionary)["node"] == node and bool(sel.get("unambig", false))


func ref_angle_for(sel: Dictionary, node: Node) -> float:
	for x in (sel["near"] as Array):
		var d: Dictionary = x as Dictionary
		if d["node"] == node:
			return float(d["angle"])
	return 9.0


func try_ray(eye: Vector3, target_center: Vector3) -> Dictionary:
	var dv: Vector3 = target_center - eye
	if dv.length_squared() < 1e-8:
		return {"eye": eye, "dir": Vector3.FORWARD, "sel": ref_select(eye, Vector3.FORWARD)}
	var dn: Vector3 = dv.normalized()
	return {"eye": eye, "dir": dn, "sel": ref_select(eye, dn)}


func cur_face() -> Dictionary:
	if op != null and is_instance_valid(op) and op.is_inside_tree():
		var gt: Transform3D = op.global_transform
		var bn: Basis = gt.basis.orthonormalized()
		return {"p": gt * fp_loc, "n": (bn * fn_loc).normalized(), "t1": (bn * t1_loc).normalized(), "t2": (bn * t2_loc).normalized(), "live": true}
	return {"p": face_pt, "n": face_n, "t1": (face_bxf.basis[(face_ax + 1) % 3] as Vector3).normalized(), "t2": (face_bxf.basis[(face_ax + 2) % 3] as Vector3).normalized(), "live": false}


func choose_eye(target_center: Vector3, expected: Node) -> Dictionary:
	var cf: Dictionary = cur_face()
	var fn: Vector3 = cf["n"] as Vector3
	var fp: Vector3 = cf["p"] as Vector3
	var opts: Array = [fp + fn * 1.30, target_center - fn * 1.30, fp + fn * 0.80, fp + fn * 1.80]
	for i in opts.size():
		var tr: Dictionary = try_ray(opts[i] as Vector3, target_center)
		if ref_direct(tr["sel"] as Dictionary, expected):
			if i != 0:
				say("INFO oeil ajuste: option %d %s retenue au lieu de face_pt+normal*1.30=%s" % [i, fmt_v(opts[i] as Vector3), fmt_v(opts[0] as Vector3)])
			return tr
	say("INFO aucun des %d yeux candidats ne designe %s sans ambiguite -> oeil par defaut face_pt+normal*1.30" % [opts.size(), obj_desc(expected)])
	return try_ray(opts[0] as Vector3, target_center)


func pick_biased(eye: Vector3, d_fav: Vector3, d_oth: Vector3, expected: Node) -> Dictionary:
	for wv in [0.75, 0.85, 0.95, 1.0]:
		var w: float = float(wv)
		var dv: Vector3 = d_fav * w + d_oth * (1.0 - w)
		if dv.length_squared() < 1e-8:
			continue
		var dn: Vector3 = dv.normalized()
		var sel: Dictionary = ref_select(eye, dn)
		if ref_direct(sel, expected):
			return {"dir": dn, "sel": sel, "w_fav": w, "w_oth": 1.0 - w}
	return {}


# ---------------------------------------------------------------------------------------------------------------
# Player / camera helpers (same approach as attach_ev_test140)
# ---------------------------------------------------------------------------------------------------------------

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
	return rad_to_deg(acos(clampf(got.dot(want), -1.0, 1.0)))


func place_eye(desired: Vector3) -> float:
	for i in 6:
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


# ---------------------------------------------------------------------------------------------------------------
# Setup helpers
# ---------------------------------------------------------------------------------------------------------------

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
			var nm2: Vector3 = cd["n"] as Vector3
			var fp2: Vector3 = cd["fp"] as Vector3
			var from: Vector3 = fp2 + nm2 * 1.3
			var hit: Dictionary = world_ray(from, -nm2, 1.4, skip_rids)
			var okh: bool = false
			var col: Variant = hit.get("collider")
			if not hit.is_empty() and col is Node and is_instance_valid(col):
				var cn: Node = col as Node
				okh = cn == v or v.is_ancestor_of(cn)
			if okh:
				return {"box": bi, "ax": ax, "sgn": float(cd["sgn"]), "n": nm2, "fp": fp2, "bxf": bxf, "sz": sz, "lxf": lxf, "hit": hit}
			say("INFO face rejetee: box=%d ax=%d sign=%+.0f away=%.3f fp=%s -> %s" % [bi, ax, float(cd["sgn"]), float(cd["away"]), fmt_v(fp2), ("rayon vide" if hit.is_empty() else ("touche %s dist=%.3f" % [obj_desc(col), from.distance_to(hit.get("position", from))]))])
	return {}


func item_candidate(bb: RigidBody3D, held_now: Variant) -> Dictionary:
	if bb == null or not is_instance_valid(bb) or bb == veh or bb.is_in_group(&"vehicle"):
		return {}
	if held_now != null and bb == held_now:
		return {}
	if bb.freeze:
		return {}
	if bb.get("can_be_picked_up") == false:
		return {}
	var tp: String = thing_path(bb)
	if tp.contains("/parts/") or tp.contains("attach_ev_test"):
		return {}
	if float(bb.mass) > 5.0:
		return {}
	var att: Node = bb.get_node_or_null(^"Attachable")
	if att == null or not is_instance_valid(att):
		return {}
	if att.get("sits") != true or att.get("flat") != false or att.get("attached") == true:
		return {}
	if not att.has_method("attach_to") or not att.has_method("detach"):
		return {}
	var has_mesh: bool = false
	for mm in bb.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mm as MeshInstance3D
		if mi != null and mi.mesh != null and mi.is_visible_in_tree() and mi.get_aabb().size.length() > 0.001:
			has_mesh = true
			break
	if not has_mesh:
		return {}
	var bx: AABB = world_box(bb)
	if bx.size.length() <= 0.01:
		return {}
	var maxd: float = maxf(bx.size.x, maxf(bx.size.y, bx.size.z))
	return {"body": bb, "att": att, "box": bx, "compact": (0 if maxd <= 0.8 else 1)}


# ---------------------------------------------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------------------------------------------

func _run() -> void:
	var vi: Dictionary = Engine.get_version_info()
	say("BOOT t=%.1fs engine=%s display=%s headless=%s pid=%d test=attach_ev_test134" % [elapsed(), str(vi.get("string", "?")), DisplayServer.get_name(), str(DisplayServer.get_name() == "headless"), OS.get_process_id()])

	# ---- T0.a world ----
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
	player = get_tree().get_first_node_in_group(&"player")
	inter = _find_interactor(player) if player != null else null
	skip_rids = []
	if player is CollisionObject3D:
		skip_rids.append((player as CollisionObject3D).get_rid())
	say("INFO joueur=%s Interactor=%s | controleur tld_attach.gd=%s" % [(obj_desc(player) if player != null else "null"), (obj_desc(inter) if inter != null else "null"), (obj_desc(attach_node) if attach_node != null else "introuvable")])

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
	face_n = face["n"] as Vector3
	face_pt = face["fp"] as Vector3
	face_bxf = face["bxf"] as Transform3D
	face_ax = int(face["ax"])
	var lxf: Transform3D = face["lxf"] as Transform3D
	var szf: Vector3 = face["sz"] as Vector3
	var sgf: float = float(face["sgn"])
	fn_loc = (lxf.basis[face_ax].normalized() * sgf).normalized()
	fp_loc = lxf.origin + fn_loc * szf[face_ax] * 0.5
	t1_loc = lxf.basis[(face_ax + 1) % 3].normalized()
	t2_loc = lxf.basis[(face_ax + 2) % 3].normalized()
	h1 = szf[(face_ax + 1) % 3] * 0.5
	h2 = szf[(face_ax + 2) % 3] * 0.5
	var cf0: Dictionary = cur_face()
	var fdiff: float = (cf0["p"] as Vector3).distance_to(face_pt) + (cf0["n"] as Vector3).distance_to(face_n)
	var fh: Dictionary = face["hit"]
	check("T0.b", true, "vehicule=%s(%s) ouvrant='%s' title='%s' open_angle=%.3f | box=%d ax=%d sign=%+.0f normal=%s face_pt=%s | box size=%s h1=%.4f h2=%.4f | rayon de verification: %s dist=%.3f | coherence repere local=%.6f" % [str(veh.name), veh.get_class(), str(op.name), str(op.get("title")), float(op.get("open_angle")), int(face["box"]), face_ax, sgf, fmt_v(face_n), fmt_v(face_pt), fmt_v(szf), h1, h2, obj_desc(fh.get("collider")), (face_pt + face_n * 1.3).distance_to(fh.get("position", face_pt)), fdiff])

	# ---- T0.c / T0.d attach controller (v1.3.4 selectors + v1.3.3 markers) ----
	if attach_node == null:
		check("T0.c", false, "controleur tld_attach.gd introuvable (aucun noeud avec script '*%s')" % ATTACH_SRC)
		skip("T0.d", "controleur tld_attach.gd introuvable")
		_finish()
		return
	var cmap: Dictionary = {}
	if attach_script != null:
		var cmv: Variant = attach_script.get_script_constant_map()
		if cmv is Dictionary:
			cmap = cmv as Dictionary
	var dr_v: Variant = cmap.get("DETACH_REACH", null)
	var da_v: Variant = cmap.get("DETACH_ANGLE", null)
	if dr_v == null:
		dr_v = attach_node.get("DETACH_REACH")
	if da_v == null:
		da_v = attach_node.get("DETACH_ANGLE")
	var dr_num: bool = dr_v is float or dr_v is int
	var da_num: bool = da_v is float or da_v is int
	if dr_num:
		mod_reach = float(dr_v)
	if da_num:
		mod_angle = float(da_v)
	var dr_ok: bool = dr_num and absf(float(dr_v) - EXP_REACH) < 1e-6
	var da_ok: bool = da_num and absf(float(da_v) - EXP_ANGLE) < 1e-6
	var hm_ray: bool = attach_node.has_method("_detach_from_ray")
	var hm_near: bool = attach_node.has_method("_detach_nearest")
	check("T0.c", hm_ray and hm_near and dr_ok and da_ok, "controleur=%s script='%s' | _detach_from_ray=%s _detach_nearest=%s | DETACH_REACH=%s (%.2f attendu, ok=%s) DETACH_ANGLE=%s (%.2f attendu, ok=%s) | constantes lues via get_script_constant_map (%d cles)" % [obj_desc(attach_node), script_path_of(attach_node), str(hm_ray), str(hm_near), str(dr_v), EXP_REACH, str(dr_ok), str(da_v), EXP_ANGLE, str(da_ok), cmap.size()])
	var snap0: Variant = attach_node.get("_snap")
	var snap_ok: bool = snap0 is Dictionary and int((snap0 as Dictionary).get(true, -1)) == SNAP_FLAT and int((snap0 as Dictionary).get(false, -1)) == SNAP_CLOSEST
	var has_reset: bool = attach_node.has_method("_reset_snap") or sc_method(attach_script, "_reset_snap")
	var has_opening: bool = attach_node.has_method("_opening_of") or sc_method(attach_script, "_opening_of")
	check("T0.d", has_reset and has_opening and snap_ok, "marqueurs v1.3.3 intacts: _reset_snap=%s _opening_of=%s _snap=%s (attendu {true: 0, false: 1})" % [str(has_reset), str(has_opening), snap_str(snap0)])
	if not hm_ray:
		say("INFO _detach_from_ray absent du controleur (v1.3.4 non actif ?) -> T0.e..T8 ignores")
		for id in ["T0.e", "T1.a", "T1.b", "T1.c", "T1.d", "T2.a", "T2.b", "T2.c", "T2.d", "T2.e", "T3.a", "T3.b", "T3.c", "T3.d", "T4.a", "T5.0", "T5.a", "T5.b", "T5.c", "T5.d", "T6.a", "T6.b", "T6.c", "T6.d", "T7.a", "T8.a", "T8.b", "T8.c"]:
			skip(id, "_detach_from_ray absent (v1.3.4 non actif ?)")
		_finish()
		return

	# ---- T0.e items A and B ----
	var held_pre: Variant = inter.get("held") if inter != null and is_instance_valid(inter) else null
	var cands: Array = []
	for b3 in thing_bodies():
		var cd: Dictionary = item_candidate(b3 as RigidBody3D, held_pre)
		if not cd.is_empty():
			cands.append(cd)
	say("INFO T0 candidats objets (groupe thing, Attachable sits=true flat=false non attache, non gele, hors /parts/, masse<=5kg, can_be_picked_up!=false, mesh non vide, non tenu): %d" % cands.size())
	if cands.size() < 2:
		check("T0.e", false, "moins de 2 objets candidats (%d)" % cands.size())
		_finish()
		return
	cands.sort_custom(_cmp_cand)
	A = cands[0]["body"] as RigidBody3D
	A_att = cands[0]["att"] as Node
	B = cands[1]["body"] as RigidBody3D
	B_att = cands[1]["att"] as Node
	a_rid = A.get_rid()
	b_rid = B.get_rid()
	pre_layer = A.collision_layer
	pre_mask = A.collision_mask
	pre_no_cargo = A.has_meta(&"no_cargo")
	pre_never_parked = A.has_meta(&"never_parked")
	var boxA0: AABB = cands[0]["box"] as AABB
	var boxB0: AABB = cands[1]["box"] as AABB
	check("T0.e", A != B and A_att != B_att, "A=%s mass=%.3f path='%s' pos=%s freeze=%s att={sits=%s rigid=%s flat=%s attached=%s} box0 size=%s centre=%s layer=%d mask=%d metas{no_cargo=%s never_parked=%s} | B=%s mass=%.3f path='%s' pos=%s freeze=%s att={sits=%s rigid=%s flat=%s attached=%s} box0 size=%s centre=%s layer=%d mask=%d metas{no_cargo=%s never_parked=%s}" % [str(A.name), A.mass, thing_path(A), fmt_v(A.global_position), str(A.freeze), str(A_att.get("sits")), str(A_att.get("rigid")), str(A_att.get("flat")), str(A_att.get("attached")), fmt_v(boxA0.size), fmt_v(boxA0.get_center()), pre_layer, pre_mask, str(pre_no_cargo), str(pre_never_parked), str(B.name), B.mass, thing_path(B), fmt_v(B.global_position), str(B.freeze), str(B_att.get("sits")), str(B_att.get("rigid")), str(B_att.get("flat")), str(B_att.get("attached")), fmt_v(boxB0.size), fmt_v(boxB0.get_center()), B.collision_layer, B.collision_mask, str(B.has_meta(&"no_cargo")), str(B.has_meta(&"never_parked"))])

	await _stage_t1_t2()
	await _stage_t3()
	await _stage_t4()
	await _stage_t5()
	await _stage_t6()
	skip("T7.a", "gate tenu par _unhandled_input (tld_grab + Core.mouse_should_be_captured()) non testable en headless: souris non capturee, aucun event injecte")
	await _stage_t8()
	_finish()


func _stage_t1_t2() -> void:
	# ---- T1 attach A ----
	var cf1: Dictionary = cur_face()
	var fp1: Vector3 = cf1["p"] as Vector3
	var fn1: Vector3 = cf1["n"] as Vector3
	var b_pre: Basis = A.global_basis.orthonormalized()
	say("INFO T1 attach_to(op='%s', face_pt=%s, normal=%s) t=%.1fs | A.pos avant=%s b_pre=%s layer=%d mask=%d" % [str(op.name), fmt_v(fp1), fmt_v(fn1), elapsed(), fmt_v(A.global_position), fmt_t(A.global_transform), pre_layer, pre_mask])
	A_att.call("attach_to", op, fp1, fn1)
	await get_tree().create_timer(0.7).timeout
	await get_tree().physics_frame
	var t1a: bool = A_att.get("attached") == true
	check("T1.a", t1a, "attache A sur l'ouvrant: attached=%s (true attendu) target_path='%s' | A.pos=%s freeze=%s layer=%d mask=%d" % [str(A_att.get("attached")), str(A_att.get("target_path")), fmt_v(A.global_position), str(A.freeze), A.collision_layer, A.collision_mask])
	var aed: Node = A.get_node_or_null(^"AEDetach")
	var n_aed: int = count_aedetach(A)
	var grp: bool = A_att.is_in_group(&"ae_attached")
	check("T1.b", aed == null and n_aed == 0 and not grp, "aucun marqueur v1.4.0: A.get_node_or_null('AEDetach')=%s enfants AEDetach*=%d (0 attendu) A_att.is_in_group('ae_attached')=%s (false attendu)" % [obj_desc(aed), n_aed, str(grp)])
	var nc1: bool = A.has_meta(&"no_cargo")
	var np1: bool = A.has_meta(&"never_parked")
	check("T1.c", nc1, "meta apres attache: A.no_cargo=%s (true attendu) never_parked=%s | avant attache: no_cargo=%s never_parked=%s" % [str(nc1), str(np1), str(pre_no_cargo), str(pre_never_parked)])
	var boxA: AABB = world_box(A)
	var centerA: Vector3 = boxA.get_center()
	check("T1.d", boxA.size.length() > 0.01, "boite monde de A (union MeshInstance3D visibles + CollisionShape3D enfants, meme regle que le selecteur G): size=%s centre=%s (taille > 0.01 attendue) | A.pos=%s" % [fmt_v(boxA.size), fmt_v(centerA), fmt_v(A.global_position)])

	# ---- T2 _detach_from_ray pure geometry ----
	var trA: Dictionary = choose_eye(centerA, A_att)
	var E_A: Vector3 = trA["eye"] as Vector3
	var dA: Vector3 = trA["dir"] as Vector3
	var selA: Dictionary = trA["sel"] as Dictionary
	var cf2: Dictionary = cur_face()
	var fp2: Vector3 = cf2["p"] as Vector3
	var fn2: Vector3 = cf2["n"] as Vector3
	say("INFO T2 oeil=%s (face_pt=%s normal=%s; face_pt+normal*1.30=%s) | centreA=%s dirA=%s | ref: %s" % [fmt_v(E_A), fmt_v(fp2), fmt_v(fn2), fmt_v(fp2 + fn2 * 1.30), fmt_v(centerA), fmt_v(dA), sel_desc(selA)])
	var res2a: Variant = attach_node.call("_detach_from_ray", E_A, dA)
	if ref_direct(selA, A_att):
		check("T2.a", res2a == A_att, "rayon oeil -> centre A: _detach_from_ray=%s (attendu A=%s) | eye=%s dir=%s | %s" % [obj_desc(res2a), obj_desc(A_att), fmt_v(E_A), fmt_v(dA), sel_desc(selA)])
	else:
		skip("T2.a", "geometrie non univoque pour A (ref: %s) | resultat=%s" % [sel_desc(selA), obj_desc(res2a)])

	# T2.b angle limit
	var axis: Vector3 = dA.cross(cf2["t1"] as Vector3)
	if axis.length() < 0.05:
		axis = dA.cross(cf2["t2"] as Vector3)
	if axis.length() < 0.05:
		axis = dA.cross(Vector3.UP)
	axis = axis.normalized()
	var chosen: Dictionary = {}
	for sgn in [1.0, -1.0]:
		var k: int = 0
		while k < 8 and chosen.is_empty():
			var a_try: float = mod_angle + 0.08 + float(k) * 0.05
			var d_try: Vector3 = dA.rotated(axis, a_try * float(sgn))
			var sel_try: Dictionary = ref_select(E_A, d_try)
			var a_ang: float = ref_angle_for(sel_try, A_att)
			if sel_try["winner"] == null and a_ang > mod_angle + 0.02:
				chosen = {"dir": d_try, "rot": a_try * float(sgn), "sel": sel_try, "a_ang": a_ang}
			k += 1
	if chosen.is_empty():
		skip("T2.b", "aucune direction tournee (axe=%s, +-%.2f.. rad) n'ecarte A (> %.2f rad) sans designer un autre objet attache" % [fmt_v(axis), mod_angle + 0.08, mod_angle])
	else:
		var d2b: Vector3 = chosen["dir"] as Vector3
		var res2b: Variant = attach_node.call("_detach_from_ray", E_A, d2b)
		check("T2.b", res2b == null, "angle limite: dir tournee de %+.4f rad (%+.2f deg) autour de %s (axe perpendiculaire a dA): angle(A)=%.4f rad (%.2f deg) > DETACH_ANGLE=%.2f -> _detach_from_ray=%s (null attendu) | dir=%s | %s" % [float(chosen["rot"]), rad_to_deg(float(chosen["rot"])), fmt_v(dA), float(chosen["a_ang"]), rad_to_deg(float(chosen["a_ang"])), mod_angle, obj_desc(res2b), fmt_v(d2b), sel_desc(chosen["sel"] as Dictionary)])

	# T2.c reach limit
	var cA_now: Vector3 = world_box(A).get_center()
	var e_far: Vector3 = fp2 + fn2 * 4.0
	var d_far: Vector3 = (cA_now - e_far).normalized()
	var sel_far: Dictionary = ref_select(e_far, d_far)
	var k_far: int = 0
	while sel_far["winner"] != null and k_far < 16:
		e_far = e_far + fn2 * 0.5
		d_far = (cA_now - e_far).normalized()
		sel_far = ref_select(e_far, d_far)
		k_far += 1
	var ap_far: Dictionary = box_along_perp(world_box(A), e_far, d_far)
	if sel_far["winner"] != null:
		skip("T2.c", "un objet attache reste selectionnable depuis l'oeil eloigne %s: %s" % [fmt_v(e_far), sel_desc(sel_far)])
	else:
		var res2c: Variant = attach_node.call("_detach_from_ray", e_far, d_far)
		var far_note: String = "" if k_far == 0 else " + normal*%.2f (eloigne pour rester hors portee)" % (float(k_far) * 0.5)
		check("T2.c", res2c == null, "limite de portee: oeil=%s (face_pt + normal*4.00%s) dir=%s vers centre A=%s: along(A)=%.4f m > DETACH_REACH=%.2f -> _detach_from_ray=%s (null attendu) | %s" % [fmt_v(e_far), far_note, fmt_v(d_far), fmt_v(cA_now), float(ap_far["along"]), mod_reach, obj_desc(res2c), sel_desc(sel_far)])

	# T2.d opposite direction
	var d_back: Vector3 = -dA
	var sel_back: Dictionary = ref_select(E_A, d_back)
	if sel_back["winner"] != null:
		skip("T2.d", "un objet attache est selectionnable en sens oppose: %s" % sel_desc(sel_back))
	else:
		var res2d: Variant = attach_node.call("_detach_from_ray", E_A, d_back)
		check("T2.d", res2d == null, "sens oppose: eye=%s dir=-dA=%s -> _detach_from_ray=%s (null attendu) | %s" % [fmt_v(E_A), fmt_v(d_back), obj_desc(res2d), sel_desc(sel_back)])

	# T2.e near / inside
	var cA_e: Vector3 = world_box(A).get_center()
	var e_near: Vector3 = cA_e + fn2 * 0.5
	var d_near: Vector3 = -fn2
	var sel_near: Dictionary = ref_select(e_near, d_near)
	var res2e: Variant = attach_node.call("_detach_from_ray", e_near, d_near)
	if ref_direct(sel_near, A_att):
		check("T2.e", res2e == A_att, "oeil proche: eye=centre A + normal*0.5=%s dir=-normal=%s -> _detach_from_ray=%s (attendu A=%s) | %s" % [fmt_v(e_near), fmt_v(d_near), obj_desc(res2e), obj_desc(A_att), sel_desc(sel_near)])
	else:
		skip("T2.e", "attente non univoque (ref: %s) | resultat=%s" % [sel_desc(sel_near), obj_desc(res2e)])


func _stage_t3() -> void:
	# ---- T3 closest to centre among TWO attached objects ----
	b_ok = false
	var cf3: Dictionary = cur_face()
	var fp3: Vector3 = cf3["p"] as Vector3
	var fn3: Vector3 = cf3["n"] as Vector3
	var t1w: Vector3 = cf3["t1"] as Vector3
	var t2w: Vector3 = cf3["t2"] as Vector3
	var opts: Array = []
	var d1: float = minf(0.45, h1 - 0.05)
	var d2: float = minf(0.45, h2 - 0.05)
	if d1 >= 0.25:
		opts.append({"t": t1w, "dt": d1, "sgn": 1.0, "label": "t1+"})
		opts.append({"t": t1w, "dt": d1, "sgn": -1.0, "label": "t1-"})
	if d2 >= 0.25:
		opts.append({"t": t2w, "dt": d2, "sgn": 1.0, "label": "t2+"})
		opts.append({"t": t2w, "dt": d2, "sgn": -1.0, "label": "t2-"})
	var centerB: Vector3 = Vector3.ZERO
	var boxB: AABB = AABB()
	var essais: Array = []
	var chosen_lbl: String = ""
	var dist_final: float = -1.0
	for ov in opts:
		if B == null or not is_instance_valid(B) or B_att == null or not is_instance_valid(B_att) or A == null or not is_instance_valid(A):
			break
		var o: Dictionary = ov as Dictionary
		var dtv: float = float(o["dt"])
		var pt2: Vector3 = fp3 + (o["t"] as Vector3) * dtv * float(o["sgn"])
		B_att.call("attach_to", op, pt2, fn3)
		await get_tree().create_timer(0.7).timeout
		await get_tree().physics_frame
		var bx: AABB = world_box(B)
		var cb: Vector3 = bx.get_center()
		var cA_now: Vector3 = world_box(A).get_center()
		var dd: float = cb.distance_to(cA_now)
		var att_ok: bool = B_att.get("attached") == true
		var line: String = "%s dt=%.3f pt=%s -> B.attached=%s centreB=%s sizeB=%s dist(centreA,centreB)=%.4f m" % [str(o["label"]), dtv, fmt_v(pt2), str(att_ok), fmt_v(cb), fmt_v(bx.size), dd]
		essais.append(line)
		say("INFO T3 essai B: " + line)
		if att_ok and dd >= 0.45 and dd <= 1.4:
			b_ok = true
			centerB = cb
			boxB = bx
			chosen_lbl = str(o["label"])
			dist_final = dd
			break
		if att_ok:
			B_att.call("detach")
			await get_tree().create_timer(0.5).timeout
			await get_tree().physics_frame
	var b_att_now: Variant = B_att.get("attached") if B_att != null and is_instance_valid(B_att) else "invalide"
	check("T3.a", b_ok, "second objet B=%s attache sur l'ouvrant: B.attached=%s | centreB=%s sizeB=%s dist(centreA,centreB)=%.4f m (0.45..1.4 attendu) | essai retenu: %s | essais: %s" % [obj_desc(B), str(b_att_now), fmt_v(centerB), fmt_v(boxB.size), dist_final, (chosen_lbl if chosen_lbl != "" else "aucun"), (" || ".join(PackedStringArray(essais)) if not essais.is_empty() else "aucun (options de decalage: %d, h1=%.4f h2=%.4f)" % [opts.size(), h1, h2])])
	if not b_ok:
		skip("T3.b", "T3.a en echec (B non attache a 0.45..1.4 m de A)")
		skip("T3.c", "T3.a en echec")
		skip("T3.d", "T3.a en echec")
		return
	var trB: Dictionary = choose_eye(centerB, B_att)
	var E3: Vector3 = trB["eye"] as Vector3
	var dB: Vector3 = trB["dir"] as Vector3
	var cA_cur: Vector3 = world_box(A).get_center()
	var dA3: Vector3 = (cA_cur - E3).normalized()
	var selB: Dictionary = trB["sel"] as Dictionary
	say("INFO T3 deux objets attaches: centreA=%s centreB=%s | oeil=%s | dA=%s dB=%s angle(dA,dB)=%.4f rad (%.2f deg) | ref rayon B: %s" % [fmt_v(cA_cur), fmt_v(centerB), fmt_v(E3), fmt_v(dA3), fmt_v(dB), dA3.angle_to(dB), rad_to_deg(dA3.angle_to(dB)), sel_desc(selB)])
	var solB: Dictionary = pick_biased(E3, dB, dA3, B_att)
	if solB.is_empty():
		skip("T3.b", "aucun rayon biaise vers B (poids 0.75/0.85/0.95/1.0) ne designe B sans ambiguite | centreB=%s oeil=%s dA=%s dB=%s" % [fmt_v(centerB), fmt_v(E3), fmt_v(dA3), fmt_v(dB)])
	else:
		var d3b: Vector3 = solB["dir"] as Vector3
		var r3b: Variant = attach_node.call("_detach_from_ray", E3, d3b)
		check("T3.b", r3b == B_att, "rayon biaise vers B (poids B=%.2f A=%.2f): dir=%s -> _detach_from_ray=%s (attendu B=%s) | %s" % [float(solB["w_fav"]), float(solB["w_oth"]), fmt_v(d3b), obj_desc(r3b), obj_desc(B_att), sel_desc(solB["sel"] as Dictionary)])
	var solA: Dictionary = pick_biased(E3, dA3, dB, A_att)
	if solA.is_empty():
		skip("T3.c", "aucun rayon biaise vers A (poids 0.75/0.85/0.95/1.0) ne designe A sans ambiguite | centreA=%s oeil=%s dA=%s dB=%s" % [fmt_v(cA_cur), fmt_v(E3), fmt_v(dA3), fmt_v(dB)])
	else:
		var d3c: Vector3 = solA["dir"] as Vector3
		var r3c: Variant = attach_node.call("_detach_from_ray", E3, d3c)
		check("T3.c", r3c == A_att, "rayon biaise vers A (poids A=%.2f B=%.2f): dir=%s -> _detach_from_ray=%s (attendu A=%s) | %s" % [float(solA["w_fav"]), float(solA["w_oth"]), fmt_v(d3c), obj_desc(r3c), obj_desc(A_att), sel_desc(solA["sel"] as Dictionary)])
	var dsum: Vector3 = dA3 + dB
	if dsum.length() < 0.02:
		skip("T3.d", "directions A et B opposees (dA+dB ~ 0): pas de rayon milieu")
	else:
		var dm: Vector3 = dsum.normalized()
		var selm: Dictionary = ref_select(E3, dm)
		var rm: Variant = attach_node.call("_detach_from_ray", E3, dm)
		if not bool(selm["unambig"]):
			skip("T3.d", "rayon milieu (dA+dB normalise)=%s: attente ambigue (bande de 0.01 rad) -> resultat=%s | %s" % [fmt_v(dm), obj_desc(rm), sel_desc(selm)])
		elif selm["winner"] == null:
			skip("T3.d", "rayon milieu (dA+dB normalise)=%s: aucun candidat -> resultat=%s | %s" % [fmt_v(dm), obj_desc(rm), sel_desc(selm)])
		else:
			var expm: Variant = (selm["winner"] as Dictionary)["node"]
			check("T3.d", rm == expm, "rayon milieu (dA+dB normalise)=%s: _detach_from_ray=%s attendu=%s (plus petit angle, calcule par le test) | %s" % [fmt_v(dm), obj_desc(rm), obj_desc(expm), sel_desc(selm)])


func _stage_t4() -> void:
	# ---- T4 _detach_nearest with the real viewport camera (player) ----
	player = get_tree().get_first_node_in_group(&"player")
	inter = _find_interactor(player) if player != null else null
	if player == null or not is_instance_valid(player) or not (player is Node3D):
		skip("T4.a", "joueur introuvable (groupe player)")
		return
	ctrl = player
	if not ctrl.has_method("eye_position_physics") or not ctrl.has_method("look_basis_physics"):
		skip("T4.a", "joueur sans eye_position_physics / look_basis_physics (script='%s')" % script_path_of(ctrl))
		return
	if not (ctrl.get("global_position") is Vector3):
		skip("T4.a", "joueur sans global_position Vector3")
		return
	var cf: Dictionary = cur_face()
	var desired: Vector3 = (cf["p"] as Vector3) + (cf["n"] as Vector3) * 1.30
	ctrl.set_physics_process(false)
	ctrl.set("global_position", desired - Vector3.UP * 1.57)
	var err_eye: float = await place_eye(desired)
	say("INFO T4 joueur=%s Interactor=%s pos=%s oeil=%s (desire %s err=%.4f m) yaw=%.4f pitch=%.4f mode=%s free_look=%s" % [obj_desc(player), (obj_desc(inter) if inter != null else "null"), fmt_v(ctrl.get("global_position") as Vector3), fmt_v(eye_now()), fmt_v(desired), err_eye, float(ctrl.get("yaw")), float(ctrl.get("pitch")), str(ctrl.get("mode")), str(ctrl.get("free_look"))])
	if err_eye > 0.05:
		skip("T4.a", "oeil joueur non place a face_pt+normal*1.30 (err=%.4f m > 0.05, mode=%s)" % [err_eye, str(ctrl.get("mode"))])
		return
	var cA: Vector3 = world_box(A).get_center() if A != null and is_instance_valid(A) else Vector3.ZERO
	if A == null or not is_instance_valid(A):
		skip("T4.a", "A invalide")
		return
	for i in 15:
		set_aim_dir(cA - eye_now())
		await get_tree().physics_frame
	var resid_player: float = aim_resid(cA)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or not is_instance_valid(cam) or not cam.is_inside_tree():
		skip("T4.a", "get_viewport().get_camera_3d() == null en headless (residu joueur=%.4f deg)" % resid_player)
		return
	var cpos: Vector3 = cam.global_position
	var cdir: Vector3 = (-cam.global_basis.z).normalized()
	var want: Vector3 = (cA - cpos).normalized()
	var resid_cam: float = rad_to_deg(acos(clampf(cdir.dot(want), -1.0, 1.0)))
	say("INFO T4 camera: path='%s' pos=%s dir=%s | residu cam vs centre A=%.4f deg (joueur=%.4f deg) | dist(cam, centreA)=%.4f m dist(cam, face_pt)=%.4f m" % [str(cam.get_path()), fmt_v(cpos), fmt_v(cdir), resid_cam, resid_player, cpos.distance_to(cA), cpos.distance_to(cf["p"] as Vector3)])
	if resid_cam > 4.0:
		skip("T4.a", "camera non alignee sur le centre de A: residu %.4f deg > 4 deg (pas de test _detach_nearest)" % resid_cam)
		return
	if cpos.distance_to(cA) > 2.75 or cpos.distance_to(cA) < 0.05:
		skip("T4.a", "camera a %.4f m du centre de A (hors [0.05, 2.75] m): test non concluant" % cpos.distance_to(cA))
		return
	var sel: Dictionary = ref_select(cpos, cdir)
	var res: Variant = attach_node.call("_detach_nearest")
	if not bool(sel["unambig"]):
		skip("T4.a", "_detach_nearest: attente ambigue pour le rayon camera -> resultat=%s | %s" % [obj_desc(res), sel_desc(sel)])
		return
	var exp: Variant = (sel["winner"] as Dictionary)["node"] if sel["winner"] != null else null
	check("T4.a", res == exp, "_detach_nearest via camera reelle: resultat=%s attendu=%s (A=%s B=%s) | cam pos=%s dir=%s residu=%.4f deg | %s" % [obj_desc(res), obj_desc(exp), obj_desc(A_att), obj_desc(B_att), fmt_v(cpos), fmt_v(cdir), resid_cam, sel_desc(sel)])


func _stage_t5() -> void:
	# ---- T5 full detach through the G path ----
	if A == null or not is_instance_valid(A) or A_att == null or not is_instance_valid(A_att):
		skip("T5.0", "A/A_att invalide")
		skip("T5.a", "A/A_att invalide")
		skip("T5.b", "A/A_att invalide")
		skip("T5.c", "A/A_att invalide")
		skip("T5.d", "A/A_att invalide")
		return
	var cf: Dictionary = cur_face()
	var E: Vector3 = (cf["p"] as Vector3) + (cf["n"] as Vector3) * 1.30
	var cA: Vector3 = world_box(A).get_center()
	var dA: Vector3 = (cA - E).normalized()
	var sel: Dictionary = ref_select(E, dA)
	if not ref_direct(sel, A_att):
		var E2: Vector3 = cA - (cf["n"] as Vector3) * 1.30
		var d2: Vector3 = (cA - E2).normalized()
		var sel2: Dictionary = ref_select(E2, d2)
		if ref_direct(sel2, A_att):
			E = E2
			dA = d2
			sel = sel2
			say("INFO T5 oeil ajuste (centre A - normal*1.30): %s" % fmt_v(E))
	var res: Variant = attach_node.call("_detach_from_ray", E, dA)
	check("T5.0", res == A_att, "selection G de A: _detach_from_ray(eye=%s, dir=%s vers centre A=%s) -> %s (attendu A=%s) | %s" % [fmt_v(E), fmt_v(dA), fmt_v(cA), obj_desc(res), obj_desc(A_att), sel_desc(sel)])
	if res != A_att:
		skip("T5.a", "T5.0 en echec (selection G de A ratee)")
		skip("T5.b", "T5.0 en echec")
		skip("T5.c", "T5.0 en echec")
		skip("T5.d", "T5.0 en echec")
		return
	var pos_before: Vector3 = A.global_position
	var vel_max: float = 0.0
	(res as Node).call("detach")
	var frames: int = int(round(0.9 * float(Engine.physics_ticks_per_second)))
	for i in frames:
		await get_tree().physics_frame
		if A == null or not is_instance_valid(A):
			break
		vel_max = maxf(vel_max, A.linear_velocity.length())
	if A == null or not is_instance_valid(A) or A_att == null or not is_instance_valid(A_att):
		skip("T5.a", "A/A_att invalide apres detach + 0.9s")
		skip("T5.b", "A/A_att invalide apres detach + 0.9s")
		skip("T5.c", "A/A_att invalide apres detach + 0.9s")
		skip("T5.d", "A/A_att invalide apres detach + 0.9s")
		return
	var pos_after: Vector3 = A.global_position
	var moved: float = pos_before.distance_to(pos_after)
	var att5: bool = A_att.get("attached") == true
	var frz5: bool = A.freeze
	check("T5.a", not att5 and not frz5, "apres G-detach (_detach_from_ray -> detach()) + 0.9s: attached=%s (false attendu) freeze=%s (false attendu) target_path='%s' | pos avant=%s apres=%s" % [str(A_att.get("attached")), str(A.freeze), str(A_att.get("target_path")), fmt_v(pos_before), fmt_v(pos_after)])
	var exc: Array = A.get_collision_exceptions()
	var exc_has: bool = exc_has_rid(exc, veh.get_rid()) or exc_has_body(exc, veh)
	var rex: Variant = veh.get("_ray_exclude")
	var rex_arr: bool = rex is Array
	var rex_has: bool = rex_arr and (rex as Array).has(a_rid)
	var nc5: bool = A.has_meta(&"no_cargo")
	var np5: bool = A.has_meta(&"never_parked")
	check("T5.b", not nc5 and not np5 and not exc_has and not rex_has, "nettoyage: no_cargo=%s never_parked=%s (false attendus; avant attache no_cargo=%s) | exceptions A contient veh=%s (false attendu, n=%d %s) | veh._ray_exclude is_Array=%s contient A.rid=%s" % [str(nc5), str(np5), str(pre_no_cargo), str(exc_has), exc.size(), str(exc_desc(exc)), str(rex_arr), str(rex_has)])
	var b_att5: bool = B_att != null and is_instance_valid(B_att) and B_att.get("attached") == true
	var b_att5_s: String = str(B_att.get("attached")) if B_att != null and is_instance_valid(B_att) else "invalide"
	check("T5.c", (moved > 0.02 or vel_max > 0.01) and b_att5, "A bouge apres detachement: delta=%.4f m vel_max=%.4f m/s (delta>0.02 ou vel>0.01 attendu) | B intact: B_att.attached=%s (true attendu)" % [moved, vel_max, b_att5_s])
	var ly: int = A.collision_layer
	var mk: int = A.collision_mask
	var ok_ly: bool = ly != 0 and (pre_layer == 0 or ly == pre_layer)
	var ok_mk: bool = (mk & 1) != 0 and (mk & 2) != 0 and (pre_mask == 0 or mk == pre_mask)
	check("T5.d", ok_ly and ok_mk, "collision restauree: layer=%d (avant attache=%d, !=0 attendu) mask=%d (avant=%d, bits WORLD&1=%s PROPS&2=%s attendus, egalite avant=%s)" % [ly, pre_layer, mk, pre_mask, str((mk & 1) != 0), str((mk & 2) != 0), str(pre_mask == 0 or mk == pre_mask)])
	# INFO only: A is no longer attached, so the selector must not return it any more
	var cf2: Dictionary = cur_face()
	var e2: Vector3 = (cf2["p"] as Vector3) + (cf2["n"] as Vector3) * 1.30
	var cA2: Vector3 = world_box(A).get_center()
	var d2b: Vector3 = (cA2 - e2).normalized()
	var r2: Variant = attach_node.call("_detach_from_ray", e2, d2b)
	say("INFO T5 apres detachement: _detach_from_ray(E=%s, dir=%s vers centre A actuel=%s) -> %s | ref: %s" % [fmt_v(e2), fmt_v(d2b), fmt_v(cA2), obj_desc(r2), sel_desc(ref_select(e2, d2b))])


func _stage_t6() -> void:
	# ---- T6 re-attach A + detach B ----
	if A == null or not is_instance_valid(A) or A_att == null or not is_instance_valid(A_att):
		skip("T6.a", "A/A_att invalide")
		skip("T6.b", "A/A_att invalide")
		skip("T6.c", "A/A_att invalide")
		skip("T6.d", "A/A_att invalide")
		return
	var cf: Dictionary = cur_face()
	A_att.call("attach_to", op, cf["p"], cf["n"])
	await get_tree().create_timer(0.7).timeout
	await get_tree().physics_frame
	check("T6.a", A_att.get("attached") == true, "re-attache A (2e cycle) + 0.7s: attached=%s (true attendu) target_path='%s' | A.pos=%s freeze=%s | centre A actuel=%s" % [str(A_att.get("attached")), str(A_att.get("target_path")), fmt_v(A.global_position), str(A.freeze), fmt_v(world_box(A).get_center())])
	var b_valid: bool = B != null and is_instance_valid(B) and B_att != null and is_instance_valid(B_att) and B_att.get("attached") == true
	if not b_valid:
		skip("T6.b", "B non attache (T3.a en echec ou B invalide)")
		skip("T6.c", "B non attache (T3.a en echec ou B invalide)")
	else:
		var cB: Vector3 = world_box(B).get_center()
		var trB: Dictionary = choose_eye(cB, B_att)
		var EB: Vector3 = trB["eye"] as Vector3
		var dB: Vector3 = trB["dir"] as Vector3
		var selB: Dictionary = trB["sel"] as Dictionary
		var rB: Variant = attach_node.call("_detach_from_ray", EB, dB)
		check("T6.b", rB == B_att, "detach B via G: _detach_from_ray(eye=%s, dir=%s vers centre B=%s) -> %s (attendu B=%s) | %s" % [fmt_v(EB), fmt_v(dB), fmt_v(cB), obj_desc(rB), obj_desc(B_att), sel_desc(selB)])
		if rB == B_att:
			var pb: Vector3 = B.global_position
			(rB as Node).call("detach")
			await get_tree().create_timer(0.9).timeout
			await get_tree().physics_frame
			if B == null or not is_instance_valid(B) or B_att == null or not is_instance_valid(B_att) or A_att == null or not is_instance_valid(A_att):
				skip("T6.c", "B/B_att ou A_att invalide apres detach + 0.9s")
			else:
				var a_still: bool = A_att.get("attached") == true
				var b_off: bool = B_att.get("attached") == false
				check("T6.c", b_off and a_still, "apres detach B + 0.9s: B.attached=%s (false attendu) B.freeze=%s B.delta_pos=%.4f m | A intact: A.attached=%s (true attendu)" % [str(B_att.get("attached")), str(B.freeze), pb.distance_to(B.global_position), str(A_att.get("attached"))])
		else:
			skip("T6.c", "T6.b en echec: B non detache (detach() non appele sur un autre noeud que B)")
	if A == null or not is_instance_valid(A):
		skip("T6.d", "A invalide apres T6.c")
		return
	var trA: Dictionary = choose_eye(world_box(A).get_center(), A_att)
	var EA: Vector3 = trA["eye"] as Vector3
	var dA2: Vector3 = trA["dir"] as Vector3
	var rA: Variant = attach_node.call("_detach_from_ray", EA, dA2)
	if rA == A_att:
		(rA as Node).call("detach")
		await get_tree().create_timer(0.9).timeout
		await get_tree().physics_frame
		var a_off: bool = A_att.get("attached") == false
		var b_ok_v: bool = B_att != null and is_instance_valid(B_att)
		var b_off2: bool = b_ok_v and B_att.get("attached") == false
		check("T6.d", a_off and b_off2, "detach A via G (_detach_from_ray(eye=%s, dir=%s) -> A + detach()) + 0.9s: A.attached=%s B.attached=%s (false attendus) | A.freeze=%s B.freeze=%s" % [fmt_v(EA), fmt_v(dA2), str(A_att.get("attached")), (str(B_att.get("attached")) if b_ok_v else "invalide"), str(A.freeze), (str(B.freeze) if B != null and is_instance_valid(B) else "invalide")])
	else:
		check("T6.d", false, "selection G de A en echec apres re-attache: _detach_from_ray(eye=%s, dir=%s) -> %s (attendu A=%s) | %s" % [fmt_v(EA), fmt_v(dA2), obj_desc(rA), obj_desc(A_att), sel_desc(trA["sel"] as Dictionary)])


func _stage_t8() -> void:
	# ---- T8 no regression on the attach state (3rd cycle + _reset_snap + clean detach) ----
	if A == null or not is_instance_valid(A) or A_att == null or not is_instance_valid(A_att):
		skip("T8.a", "A/A_att invalide")
		skip("T8.b", "A/A_att invalide")
		skip("T8.c", "A/A_att invalide")
		return
	var cf: Dictionary = cur_face()
	A_att.call("attach_to", op, cf["p"], cf["n"])
	await get_tree().create_timer(0.7).timeout
	await get_tree().physics_frame
	var att8: bool = A_att.get("attached") == true
	var nc8: bool = A.has_meta(&"no_cargo")
	var np8: bool = A.has_meta(&"never_parked")
	check("T8.a", att8 and nc8, "re-attache A (3e cycle) + 0.7s: attached=%s (true attendu) A.no_cargo=%s (true attendu) never_parked=%s target_path='%s'" % [str(A_att.get("attached")), str(nc8), str(np8), str(A_att.get("target_path"))])
	var snapv: Variant = attach_node.get("_snap")
	if snapv is Dictionary:
		var sd: Dictionary = snapv as Dictionary
		sd[false] = SNAP_FLAT
		var before_v: int = int(sd.get(false, -1))
		attach_node.call("_reset_snap", A_att)
		var after_v: int = int(sd.get(false, -1))
		var after_t: int = int(sd.get(true, -1))
		check("T8.b", before_v == SNAP_FLAT and after_v == SNAP_CLOSEST and after_t == SNAP_FLAT, "_reset_snap(A_att flat=%s): _snap[false] force a %d (FLAT) -> apres=%d (1=CLOSEST attendu), _snap[true]=%d (0 attendu) | _snap=%s" % [str(A_att.get("flat")), before_v, after_v, after_t, snap_str(attach_node.get("_snap"))])
	else:
		check("T8.b", false, "_snap n'est pas un Dictionary: %s" % str(snapv))
	var cA3: Vector3 = world_box(A).get_center()
	var trA: Dictionary = choose_eye(cA3, A_att)
	var EA: Vector3 = trA["eye"] as Vector3
	var dA3: Vector3 = trA["dir"] as Vector3
	var rA: Variant = attach_node.call("_detach_from_ray", EA, dA3)
	if rA == A_att:
		var p8: Vector3 = A.global_position
		(rA as Node).call("detach")
		await get_tree().create_timer(0.9).timeout
		await get_tree().physics_frame
		var exc8: Array = A.get_collision_exceptions()
		var exc8_has: bool = exc_has_rid(exc8, veh.get_rid()) or exc_has_body(exc8, veh)
		var rex8: Variant = veh.get("_ray_exclude")
		var rex8_has: bool = rex8 is Array and (rex8 as Array).has(a_rid)
		var nc8b: bool = A.has_meta(&"no_cargo")
		var np8b: bool = A.has_meta(&"never_parked")
		var ok8: bool = A_att.get("attached") == false and A.freeze == false and not nc8b and not np8b and not exc8_has and not rex8_has
		check("T8.c", ok8, "detach via G (_detach_from_ray(eye=%s, dir=%s) -> A + detach()) + 0.9s: attached=%s (false attendu) freeze=%s (false attendu) no_cargo=%s never_parked=%s (false attendus) exceptions A contient veh=%s (false attendu) veh._ray_exclude contient A.rid=%s (false attendu) | layer=%d mask=%d delta_pos=%.4f m" % [fmt_v(EA), fmt_v(dA3), str(A_att.get("attached")), str(A.freeze), str(nc8b), str(np8b), str(exc8_has), str(rex8_has), A.collision_layer, A.collision_mask, p8.distance_to(A.global_position)])
	else:
		skip("T8.c", "selection G de A en echec apres re-attache: _detach_from_ray(eye=%s, dir=%s) -> %s (attendu A=%s) | %s" % [fmt_v(EA), fmt_v(dA3), obj_desc(rA), obj_desc(A_att), sel_desc(trA["sel"] as Dictionary)])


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
