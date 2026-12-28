extends Node
## Order Grip Test - harnais de test temporaire (a supprimer apres la passe grip_order_ev).
## Entree de mod load_order 5 (avant grip_menu, load_order 15).
##
## Reproduit le danger d'origine : ce script d'entree est compile tres tot et utilise
## les classes du jeu comme types (Vehicle, VehicleWheel) + VehicleSurfaces a l'execution.
## Avec le loader 0.2.0 (montage PCK + entree mod par mod), la compilation de l'entree
## d'usure_pneus (load_order 0) puis de celle-ci mettait en cache vehicle.gd et
## vehicle_surfaces.gd d'origine AVANT le montage du PCK de grip_menu (load_order 15) :
## la surcharge de grip_menu n'etait plus active. Avec le loader 0.2.1 (deux phases :
## tous les PCK montes, puis les entrees compilees), ces types se resolvent sur l'etat final.
##
## Journalise dans user://logs/grip_order_test.txt (flush a chaque ligne) et sur stdout.

const OUT_PATH := "user://logs/grip_order_test.txt"
const LOADER_LOG := "user://logs/mod_loader.log"
const EXPECTED_MOD_COUNT := 5
const EXPECTED_ORDER := ["usure_pneus", "zz_order_grip_test", "grip_menu", "attach_everything", "rocket_uzi"]
const EXPECTED_LOAD_ORDERS := [0.0, 5.0, 15.0, 20.0, 30.0]
const EXPECTED_VERSIONS := {
	"usure_pneus": ["Usure des pneus", "1.0.0"],
	"zz_order_grip_test": ["Order Grip Test", "1.0.0"],
	"grip_menu": ["Grip Menu", "1.1.0"],
	"attach_everything": ["Attach Everything", "1.3.4"],
	"rocket_uzi": ["Rocket Uzi", "1.0.0"],
}
const GRIP_PAGE_TITLE := "Grip & surfaces"
const USURE_PAGE_TITLE := "Usure des pneus"
const VEHICLE_STATICS := ["STAND_GRIP", "FIRM_FROM", "FIRM_AT", "FIRM_AGAIN", "LOOSE_SPRAY", "BURNOUT_K"]

## Types du jeu resolus a la COMPILATION de cette entree (danger reproduit).
var _veh: Vehicle = null
var _wheel: VehicleWheel = null

var _out: FileAccess = null
var _t0 := 0
var _total := 0
var _pass := 0
var _fails: Array = []
var _done := false
var _headless := false


## Sonde de typage (jamais appelee) : force la resolution de Vehicle / VehicleWheel.
static func _probe_types(v: Vehicle, w: VehicleWheel) -> int:
	var n := 0
	if v != null:
		n += 1
	if w != null:
		n += 2
	return n


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_t0 = Time.get_ticks_msec()
	_headless = DisplayServer.get_name() == "headless"
	_emit("BOOT engine=%s display=%s headless=%s pid=%d" % [str(Engine.get_version_info().get("string", "?")), DisplayServer.get_name(), str(_headless), OS.get_process_id()])
	_boot.call_deferred()
	_watchdog.call_deferred()


func _emit(line: String) -> void:
	print("[grip_order_test] " + line)
	if _out == null:
		_out = FileAccess.open(OUT_PATH, FileAccess.WRITE)
	if _out != null:
		_out.store_line(line)
		_out.flush()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _elapsed() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0


func _read_text(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path)


func _check(label: String, ok: bool, detail: String = "") -> void:
	_total += 1
	if ok:
		_pass += 1
		_emit("PASS " + label)
	else:
		var why := detail if detail != "" else "condition fausse"
		_fails.append(label)
		_emit("FAIL %s :: %s" % [label, why])


func _watchdog() -> void:
	await _wait(90.0)
	if _done:
		return
	_check("watchdog", false, "verifications non terminees apres 90 s")
	_finish()


func _boot() -> void:
	# Attend les autoloads du jeu (comme grip_menu._boot) puis la premiere frame de jeu.
	var t := Time.get_ticks_msec()
	while get_node_or_null("/root/Settings") == null or get_node_or_null("/root/Menu") == null:
		await _wait(0.05)
		if not is_inside_tree():
			return
		if Time.get_ticks_msec() - t > 30000:
			break
	_emit("INFO autoloads presents t=%.1fs Settings=%s Menu=%s" % [_elapsed(), str(get_node_or_null("/root/Settings") != null), str(get_node_or_null("/root/Menu") != null)])
	# Attend que usure_pneus et grip_menu aient execute leur _setup() (pages enregistrees),
	# ou qu'une erreur Grip Menu soit journalisee, max 30 s.
	var t2 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t2 < 30000:
		var both_pages: bool = ModLoader.has_mod_page("usure_pneus") and ModLoader.has_mod_page("grip_menu")
		var grip_err := _read_text(LOADER_LOG).contains("Grip Menu :")
		if both_pages or grip_err:
			break
		await _wait(0.1)
		if not is_inside_tree():
			return
	# Laisse les dernieres lignes de journal s'ecrire.
	await _wait(2.0)
	if not is_inside_tree():
		return
	_emit("INFO setup attendu t=%.1fs has_page_grip=%s has_page_usure=%s" % [_elapsed(), str(ModLoader.has_mod_page("grip_menu")), str(ModLoader.has_mod_page("usure_pneus"))])
	_run_checks()
	_finish()


func _run_checks() -> void:
	# 1. Version du loader.
	var ml_script: Script = ModLoader.get_script() as Script
	var ml_consts: Dictionary = {}
	if ml_script != null:
		ml_consts = ml_script.get_script_constant_map()
	var lv: Variant = ml_consts.get("LOADER_VERSION", null)
	_check("loader_version_0.2.1", typeof(lv) == TYPE_STRING and str(lv) == "0.2.1", "LOADER_VERSION=%s (attendu 0.2.1)" % str(lv))
	_emit("INFO loader_version=%s" % str(lv))

	# 2. Mods charges.
	var mods: Array = ModLoader.get_mods()
	var ids: Array = []
	var orders: Array = []
	for m in mods:
		if m is Dictionary:
			var d: Dictionary = m
			ids.append(str(d.get("id", "")))
			orders.append(d.get("order", null))
	var count: int = int(ModLoader.get_mod_count())
	_check("mods_count_5", count == EXPECTED_MOD_COUNT and mods.size() == EXPECTED_MOD_COUNT, "get_mod_count()=%d get_mods().size()=%d attendu=%d ids=%s" % [count, mods.size(), EXPECTED_MOD_COUNT, str(ids)])
	var ids_str := ",".join(PackedStringArray(ids))
	var exp_str := ",".join(PackedStringArray(EXPECTED_ORDER))
	_emit("INFO mods_ids=%s" % ids_str)
	_check("mods_order_expected", ids_str == exp_str, "ids=%s attendu=%s" % [ids_str, exp_str])
	_check("mods_no_rocket_uzi_test", not ids_str.contains("rocket_uzi_test"), "rocket_uzi_test present dans les mods charges: %s" % ids_str)
	var orders_parts: Array = []
	for o in orders:
		orders_parts.append(str(o))
	var orders_str := ",".join(PackedStringArray(orders_parts))
	_check("mods_order_index", orders_str == "0,1,2,3,4", "order=%s attendu 0,1,2,3,4" % orders_str)
	var lo_ok := orders.size() == EXPECTED_ORDER.size()
	var lo_seen: Array = []
	for i in range(mini(mods.size(), EXPECTED_ORDER.size())):
		var d: Dictionary = mods[i]
		var lo: float = float(d.get("load_order", -999.0))
		lo_seen.append(lo)
		if absf(lo - float(EXPECTED_LOAD_ORDERS[i])) > 0.0001:
			lo_ok = false
	_check("mods_load_order_values", lo_ok and lo_seen.size() == EXPECTED_ORDER.size(), "load_order=%s attendu=%s" % [str(lo_seen), str(EXPECTED_LOAD_ORDERS)])
	var meta_ok := true
	var meta_seen: Array = []
	for m in mods:
		if not (m is Dictionary):
			meta_ok = false
			continue
		var md: Dictionary = m
		var mid := str(md.get("id", ""))
		var nm := str(md.get("name", ""))
		var ver := str(md.get("version", ""))
		meta_seen.append("%s|%s|v%s|load_order=%s|pck=%s|entry=%s" % [mid, nm, ver, str(md.get("load_order", "?")), str(md.get("pck", [])), str(md.get("entry", ""))])
		if not EXPECTED_VERSIONS.has(mid):
			meta_ok = false
		else:
			var ev: Array = EXPECTED_VERSIONS[mid]
			if nm != str(ev[0]) or ver != str(ev[1]):
				meta_ok = false
	for line in meta_seen:
		_emit("INFO mod " + str(line))
	_check("mods_names_versions", meta_ok, "details: %s" % str(meta_seen))
	_check("mods_all_loaded_flag", ModLoader.is_mod_loaded("usure_pneus") and ModLoader.is_mod_loaded("zz_order_grip_test") and ModLoader.is_mod_loaded("grip_menu") and ModLoader.is_mod_loaded("attach_everything") and ModLoader.is_mod_loaded("rocket_uzi"), "is_mod_loaded faux pour un des 5 mods")
	var pck_ok := mods.size() == EXPECTED_MOD_COUNT
	var entry_ok := mods.size() == EXPECTED_MOD_COUNT
	for m in mods:
		if not (m is Dictionary):
			continue
		var dd: Dictionary = m
		var id2 := str(dd.get("id", ""))
		var pck: Array = dd.get("pck", [])
		var ent := str(dd.get("entry", ""))
		var want_pck := id2 == "grip_menu" or id2 == "attach_everything" or id2 == "rocket_uzi"
		if want_pck and not (pck.size() == 1 and str(pck[0]) == "mod.pck"):
			pck_ok = false
		if not want_pck and not pck.is_empty():
			pck_ok = false
		var want_entry := id2 != "attach_everything"
		if want_entry and ent != "main.gd":
			entry_ok = false
		if not want_entry and ent != "":
			entry_ok = false
	_check("mods_pck_manifest", pck_ok, "pck inattendus: %s" % str(meta_seen))
	_check("mods_entry_manifest", entry_ok, "entry inattendue: %s" % str(meta_seen))

	# 3. VehicleSurfaces surcharge par le PCK de grip_menu.
	var vs_script: Script = VehicleSurfaces
	var vs_path := vs_script.resource_path if vs_script != null else ""
	var kinds: Variant = vs_script.get("KINDS") if vs_script != null else null
	var vanilla: Variant = vs_script.get("VANILLA") if vs_script != null else null
	var kinds_count := -1
	var vanilla_count := -1
	if kinds is Dictionary:
		kinds_count = (kinds as Dictionary).size()
	if vanilla is Dictionary:
		vanilla_count = (vanilla as Dictionary).size()
	_emit("INFO VehicleSurfaces script=%s KINDS=%s(%d) VANILLA=%s(%d)" % [vs_path, type_string(typeof(kinds)), kinds_count, type_string(typeof(vanilla)), vanilla_count])
	var kinds_mutable := kinds is Dictionary and not (kinds as Dictionary).is_read_only()
	var kinds_ro_txt := "n/a"
	if kinds is Dictionary:
		kinds_ro_txt = str((kinds as Dictionary).is_read_only())
	_check("surfaces_kinds_mutable", kinds_mutable, "KINDS type=%s is_read_only=%s (attendu Dictionary modifiable, surcharge PCK active)" % [type_string(typeof(kinds)), kinds_ro_txt])
	var vanilla_ro := vanilla is Dictionary and (vanilla as Dictionary).is_read_only()
	var vanilla_ro_txt := "n/a"
	if vanilla is Dictionary:
		vanilla_ro_txt = str((vanilla as Dictionary).is_read_only())
	_check("surfaces_vanilla_readonly", vanilla_ro, "VANILLA type=%s is_read_only=%s (attendu Dictionary const en lecture seule)" % [type_string(typeof(vanilla)), vanilla_ro_txt])
	var info_sand: Variant = VehicleSurfaces.info("sand")
	var sand_info := -1.0
	if info_sand is Dictionary:
		sand_info = float((info_sand as Dictionary).get("grip", -1.0))
	_check("surfaces_sand_grip_default", absf(sand_info - 0.36) < 0.001, "VehicleSurfaces.info('sand').grip=%s attendu 0.36" % str(sand_info))
	_emit("INFO surfaces sand_grip=%.4f kinds_count=%d vanilla_count=%d" % [sand_info, kinds_count, vanilla_count])
	var vs_loaded: Resource = load("res://addons/alapok_vehicle/vehicle_surfaces.gd")
	_emit("INFO VehicleSurfaces load(vehicle_surfaces.gd) is_same=%s" % str(is_same(vs_loaded, vs_script)))

	# 4. Vehicle surcharge par le PCK de grip_menu (vehicle.gd : const -> static var).
	var v_script: Script = Vehicle
	var v_path := v_script.resource_path if v_script != null else ""
	var v_consts: Dictionary = v_script.get_script_constant_map() if v_script != null else {}
	var consts_left: Array = []
	for nm2 in VEHICLE_STATICS:
		if v_consts.has(nm2):
			consts_left.append(nm2)
	_check("vehicle_consts_not_const", consts_left.is_empty(), "noms encore presents dans la table des constantes de vehicle.gd (surcharge inactive ?): %s" % str(consts_left))
	var loaded_vehicle: Resource = load("res://addons/alapok_vehicle/vehicle.gd")
	var loaded_ok := false
	if loaded_vehicle is Script:
		var lc: Dictionary = (loaded_vehicle as Script).get_script_constant_map()
		loaded_ok = not lc.has("FIRM_FROM") and not lc.has("STAND_GRIP") and not lc.has("BURNOUT_K")
	_emit("INFO Vehicle script=%s load(vehicle.gd) is_same=%s consts_left=%s" % [v_path, str(is_same(loaded_vehicle, v_script)), str(consts_left)])
	_check("vehicle_script_override_active", loaded_ok and v_path == "res://addons/alapok_vehicle/vehicle.gd", "load(vehicle.gd) surcharge=%s path=%s consts_left=%s" % [str(loaded_ok), v_path, str(consts_left)])
	var stand_grip := float(Vehicle.STAND_GRIP)
	var firm_from := float(Vehicle.FIRM_FROM)
	var firm_at := float(Vehicle.FIRM_AT)
	var worn_loss := float(Vehicle.worn_loss)
	var bare_loss := float(Vehicle.bare_loss)
	_emit("INFO Vehicle statics STAND_GRIP=%.4f FIRM_FROM=%.4f FIRM_AT=%.4f worn_loss=%.4f bare_loss=%.4f" % [stand_grip, firm_from, firm_at, worn_loss, bare_loss])
	_check("vehicle_stand_grip_0.9", absf(stand_grip - 0.9) < 0.001, "Vehicle.STAND_GRIP=%s attendu 0.9" % str(stand_grip))
	_check("vehicle_firm_from_default", absf(firm_from - 35.0 / 3.6) < 0.01, "Vehicle.FIRM_FROM=%s attendu %.4f (35 km/h)" % [str(firm_from), 35.0 / 3.6])
	_check("vehicle_worn_loss_0.3", absf(worn_loss - 0.3) < 0.001, "Vehicle.worn_loss=%s attendu 0.3" % str(worn_loss))
	_check("vehicle_bare_loss_0.6", absf(bare_loss - 0.6) < 0.001, "Vehicle.bare_loss=%s attendu 0.6" % str(bare_loss))
	var dyn_stand: Variant = v_script.get("STAND_GRIP") if v_script != null else null
	var dyn_firm: Variant = v_script.get("FIRM_FROM") if v_script != null else null
	var dyn_ok := dyn_stand != null and dyn_firm != null and absf(float(dyn_stand) - stand_grip) < 0.0001 and absf(float(dyn_firm) - firm_from) < 0.0001
	_check("vehicle_statics_dynamic_read", dyn_ok, "script.get STAND_GRIP=%s FIRM_FROM=%s attendu %.4f / %.4f" % [str(dyn_stand), str(dyn_firm), stand_grip, firm_from])

	# 5. Pages du menu Mods (grip_menu + usure_pneus).
	_check("page_grip_present", ModLoader.has_mod_page("grip_menu"), "has_mod_page('grip_menu')=false")
	_check("page_usure_present", ModLoader.has_mod_page("usure_pneus"), "has_mod_page('usure_pneus')=false")
	var pages: Array = ModLoader.get_mod_pages()
	var pages_desc: Array = []
	var pg: Dictionary = {}
	var pu: Dictionary = {}
	for p in pages:
		if p is Dictionary:
			var pd: Dictionary = p
			pages_desc.append("%s|%s|order=%s|mod=%s v%s" % [str(pd.get("mod_id", "")), str(pd.get("title", "")), str(pd.get("order", "")), str(pd.get("mod_name", "")), str(pd.get("mod_version", ""))])
			if str(pd.get("mod_id", "")) == "grip_menu":
				pg = pd
			elif str(pd.get("mod_id", "")) == "usure_pneus":
				pu = pd
	_emit("INFO pages(%d)=%s" % [pages.size(), str(pages_desc)])
	_check("pages_count_2", pages.size() == 2, "get_mod_pages().size()=%d attendu 2 : %s" % [pages.size(), str(pages_desc)])
	var grip_page_ok := not pg.is_empty() and str(pg.get("title", "")) == GRIP_PAGE_TITLE and str(pg.get("mod_version", "")) == "1.1.0" and str(pg.get("mod_name", "")) == "Grip Menu" and absf(float(pg.get("order", -1.0)) - 15.0) < 0.0001
	_check("page_grip_details", grip_page_ok, "page grip_menu=%s attendu titre '%s', order 15, mod 'Grip Menu' v1.1.0" % [str(pg), GRIP_PAGE_TITLE])
	var usure_page_ok := not pu.is_empty() and str(pu.get("title", "")) == USURE_PAGE_TITLE and absf(float(pu.get("order", -1.0)) - 50.0) < 0.0001 and str(pu.get("mod_version", "")) == "1.0.0"
	_check("page_usure_details", usure_page_ok, "page usure_pneus=%s attendu titre '%s', order 50, v1.0.0" % [str(pu), USURE_PAGE_TITLE])
	var sorted_ok := pages.size() == 2 and pages[0] is Dictionary and pages[1] is Dictionary and str((pages[0] as Dictionary).get("mod_id", "")) == "grip_menu" and str((pages[1] as Dictionary).get("mod_id", "")) == "usure_pneus"
	_check("pages_sorted_grip_then_usure", sorted_ok, "ordre des pages=%s attendu grip_menu (15) puis usure_pneus (50)" % str(pages_desc))

	# 6. Journal du loader.
	var log_txt := _read_text(LOADER_LOG)
	var log_lines: PackedStringArray = log_txt.split("\n")
	var error_lines: Array = []
	var warn_lines: Array = []
	for ln in log_lines:
		if ln.contains("[ERROR]"):
			error_lines.append(ln)
		elif ln.contains("[WARN]"):
			warn_lines.append(ln)
	_emit("INFO mod_loader.log bytes=%d lines=%d errors=%d warns=%d" % [log_txt.length(), log_lines.size(), error_lines.size(), warn_lines.size()])
	if not error_lines.is_empty():
		for el in error_lines:
			_emit("INFO log_error_line: " + str(el))
	_check("log_loader_banner_0.2.1", log_txt.contains("TLD Vibe-Loader 0.2.1"), "banniere 'TLD Vibe-Loader 0.2.1' absente")
	_check("log_grip_page_registered", log_txt.contains("Mod 'grip_menu' : page de réglages 'Grip & surfaces' enregistrée pour le menu Mods"), "ligne d'enregistrement de la page 'Grip & surfaces' absente")
	_check("log_usure_page_registered", log_txt.contains("Mod 'usure_pneus' : page de réglages 'Usure des pneus' enregistrée pour le menu Mods"), "ligne d'enregistrement de la page 'Usure des pneus' absente")
	_check("log_no_error_line", error_lines.is_empty(), "lignes [ERROR] presentes: %s" % str(error_lines))
	_check("log_no_grip_pck_missing", not log_txt.contains("Grip Menu : mod.pck manquant"), "message 'Grip Menu : mod.pck manquant' present dans le journal")
	_check("log_no_grip_error_at_all", not log_txt.contains("Grip Menu :"), "un message 'Grip Menu :' est present dans le journal")
	_check("log_mod_count_line_5_of_5", log_txt.contains("5 mod(s) chargé(s) sur 5 dossier(s)"), "ligne '5 mod(s) chargé(s) sur 5 dossier(s)' absente")
	_check("log_order_resolved", log_txt.contains("Ordre de chargement résolu : usure_pneus, zz_order_grip_test, grip_menu, attach_everything, rocket_uzi"), "ligne 'Ordre de chargement resolu' attendue absente")
	_check("log_no_entry_failure", not log_txt.contains("entrée ignorée") and not log_txt.contains("impossible de charger"), "echec de chargement d'entree dans le journal")
	var i_pck_grip := log_txt.find("Mod 'grip_menu' : PCK monté 'mod.pck'")
	var i_pck_attach := log_txt.find("Mod 'attach_everything' : PCK monté 'mod.pck'")
	var i_pck_rocket := log_txt.find("Mod 'rocket_uzi' : PCK monté 'mod.pck'")
	var i_entry_usure := log_txt.find("Mod 'usure_pneus' : entrée 'main.gd' chargée")
	var i_entry_test := log_txt.find("Mod 'zz_order_grip_test' : entrée 'main.gd' chargée")
	var i_entry_grip := log_txt.find("Mod 'grip_menu' : entrée 'main.gd' chargée")
	var i_entry_rocket := log_txt.find("Mod 'rocket_uzi' : entrée 'main.gd' chargée")
	_emit("INFO log indices: pck_grip=%d pck_attach=%d pck_rocket=%d entry_usure=%d entry_test=%d entry_grip=%d entry_rocket=%d" % [i_pck_grip, i_pck_attach, i_pck_rocket, i_entry_usure, i_entry_test, i_entry_grip, i_entry_rocket])
	_check("log_pck_lines_present", i_pck_grip >= 0 and i_pck_attach >= 0 and i_pck_rocket >= 0, "lignes PCK monte manquantes: grip=%d attach=%d rocket=%d" % [i_pck_grip, i_pck_attach, i_pck_rocket])
	_check("log_entry_lines_present", i_entry_usure >= 0 and i_entry_test >= 0 and i_entry_grip >= 0 and i_entry_rocket >= 0, "lignes d'entree chargee manquantes: usure=%d test=%d grip=%d rocket=%d" % [i_entry_usure, i_entry_test, i_entry_grip, i_entry_rocket])
	_check("log_grip_pck_before_usure_entry", i_pck_grip >= 0 and i_entry_usure >= 0 and i_pck_grip < i_entry_usure, "indice PCK grip=%d, entree usure_pneus=%d (PCK doit precéder)" % [i_pck_grip, i_entry_usure])
	_check("log_grip_pck_before_test_entry", i_pck_grip >= 0 and i_entry_test >= 0 and i_pck_grip < i_entry_test, "indice PCK grip=%d, entree zz_order_grip_test=%d (PCK doit preceder)" % [i_pck_grip, i_entry_test])
	_check("log_grip_pck_before_grip_entry", i_pck_grip >= 0 and i_entry_grip >= 0 and i_pck_grip < i_entry_grip, "indice PCK grip=%d, entree grip_menu=%d (PCK doit preceder)" % [i_pck_grip, i_entry_grip])
	var i_last_pck := maxi(i_pck_grip, maxi(i_pck_attach, i_pck_rocket))
	var i_first_entry := -1
	for idx_v in [i_entry_usure, i_entry_test, i_entry_grip, i_entry_rocket]:
		if int(idx_v) >= 0 and (i_first_entry < 0 or int(idx_v) < i_first_entry):
			i_first_entry = int(idx_v)
	_check("log_all_pck_before_any_entry", i_last_pck >= 0 and i_first_entry >= 0 and i_last_pck < i_first_entry, "dernier PCK=%d, premiere entree=%d (deux phases : tous les PCK avant toute entree)" % [i_last_pck, i_first_entry])
	_emit("INFO log last_pck=%d first_entry=%d" % [i_last_pck, i_first_entry])
	var seq := [
		"Mod 'usure_pneus' (Usure des pneus v1.0.0) chargé [1/5]",
		"Mod 'zz_order_grip_test' (Order Grip Test v1.0.0) chargé [2/5]",
		"Mod 'grip_menu' (Grip Menu v1.1.0) chargé [3/5]",
		"Mod 'attach_everything' (Attach Everything v1.3.4) chargé [4/5]",
		"Mod 'rocket_uzi' (Rocket Uzi v1.0.0) chargé [5/5]",
	]
	var prev := -1
	var seq_ok := true
	var seq_idx: Array = []
	for s in seq:
		var idx2: int = log_txt.find(str(s))
		seq_idx.append(idx2)
		if idx2 < 0 or idx2 <= prev:
			seq_ok = false
		if idx2 >= 0:
			prev = idx2
	_check("log_loaded_sequence_1_to_5", seq_ok, "indices des lignes 'charge [n/5]'=%s" % str(seq_idx))
	# L'usure s'est chargee normalement (module GDScript pur, sans PCK).
	var usure_log_ok := log_txt.contains("[usure_pneus] pret :") and log_txt.contains("[usure_pneus] page de reglages")
	_check("usure_loaded_normally", ModLoader.is_mod_loaded("usure_pneus") and ModLoader.has_mod_page("usure_pneus") and usure_log_ok, "is_mod_loaded=%s has_mod_page=%s log_usure=%s" % [str(ModLoader.is_mod_loaded("usure_pneus")), str(ModLoader.has_mod_page("usure_pneus")), str(usure_log_ok)])


func _finish() -> void:
	if _done:
		return
	_done = true
	_emit("RESULT: %d/%d PASS, %d FAIL" % [_pass, _total, _total - _pass])
	_emit("DONE")
	if _out != null:
		_out.flush()
		_out.close()
		_out = null
