extends Node
## TLD Vibe-Loader (autoload ModLoader) — chargeur de mods au démarrage (Godot 4.8, export release).
##
## Amorçage : le projet déclare application/config/project_settings_override="user://override.cfg".
## Le fichier utilisateur override.cfg contient :
##     [autoload_prepend]
##     ModLoader="*user://mod_loader/mod_loader.gd"
## L'engine enregistre alors cet autoload EN PREMIER. Son _init() s'exécute avant le
## chargement des scripts des autoloads du jeu : c'est là que les PCK sont montés
## (ProjectSettings.load_resource_pack) pour que les scripts du jeu, chargés ensuite,
## voient déjà les fichiers surchargés.
##
## Contraintes d'ordre (main.cpp de Godot 4.8) :
##  - dans _init() : get_tree() est null, les autres autoloads ne sont pas encore chargés,
##    le nom global ModLoader n'est pas encore assigné (utiliser self) ;
##  - les enfants ajoutés ici (scripts d'entrée des mods) ne reçoivent _enter_tree/_ready
##    que lorsque ModLoader est ajouté à /root. Vérifié en 4.8 : tous les autoloads sont
##    d'abord instanciés (GameFirst._init...), puis ajoutés à /root (tous les _enter_tree
##    dans l'ordre), et seulement ensuite les _ready se propagent : enfants de ModLoader,
##    ModLoader._ready(), puis _ready() des autoloads du jeu, puis la scène principale ;
##  - une entrée de mod peut donc utiliser le nom global ModLoader dès son _ready()
##    (assigné après ModLoader._init()), mais pas dans son _init() ni dans le crochet
##    mod_loaded() (appelés pendant ModLoader._init()).
##
## Chargement en deux phases (_load_all) pour que les entrées voient l'état final des scripts :
##  - phase 1 : montage de TOUS les PCK des mods, dans l'ordre résolu, sans charger aucune
##    entrée. La précédence des surcharges est inchangée (un mod plus tardif écrase un mod
##    plus tôt) ;
##  - phase 2 : chargement/instanciation des scripts d'entrée, dans l'ordre résolu.
## Pourquoi : compiler le script d'entrée d'un mod GDScript pur peut résoudre des types du jeu
## (ex. usure_pneus, load_order 0, référence Vehicle/VehicleWheel) et mettre en cache les
## scripts d'origine (vehicle.gd, vehicle_surfaces.gd...) AVANT qu'un mod PCK ultérieur
## (ex. grip_menu, load_order 15) ne les surcharge ; monter son PCK ensuite ne remplace plus
## les scripts déjà en cache. En phase 2, tous les PCK sont montés : chaque entrée compile
## contre l'état final, quel que soit son load_order.
##
## Ce fichier est autonome : aucune dépendance à d'autres scripts, aucune référence au jeu.

signal mods_loaded(mods: Array)
signal mod_pages_changed()

const LOADER_VERSION := "0.2.2"
const MODS_DIR := "user://mods"
const LOG_PATH := "user://logs/mod_loader.log"

const MODS_MENU_ID := "mods"
const MODS_MENU_TITLE := "Mods"
const MODS_MENU_ORDER := 20

const LEVEL_INFO := "INFO"
const LEVEL_WARN := "WARN"
const LEVEL_ERROR := "ERROR"

# État interne (l'API publique renvoie toujours des copies).
var _mods: Array = []
var _mods_by_id: Dictionary = {}
var _mod_pages: Dictionary = {}
var _log_file: FileAccess = null
var _scanned_dirs: int = 0


# ---------------------------------------------------------------------------
# Cycle de vie
# ---------------------------------------------------------------------------

func _init() -> void:
	# Autoload "prepend" : tout le chargement se fait ici, avant les autoloads du jeu.
	_open_log()
	_log_banner()
	_load_all()


func _ready() -> void:
	# Le _ready() de nos enfants (entrées des mods) vient de s'exécuter. Les autoloads du
	# jeu sont déjà dans l'arbre (_enter_tree fait) mais leur _ready() n'a pas encore tourné.
	# On installe la page native « Mods » du menu du jeu, puis on écrit le résumé, on
	# referme le journal et on émet le signal.
	_install_mods_menu()
	self.log("%d mod(s) chargé(s) sur %d dossier(s)" % [_mods.size(), _scanned_dirs])
	if _log_file != null:
		_log_file.flush()
		_log_file.close()
		_log_file = null
	mods_loaded.emit(get_mods())


# ---------------------------------------------------------------------------
# API publique
# ---------------------------------------------------------------------------

@warning_ignore("shadowed_global_identifier")
func log(message: String, level: String = "INFO") -> void:
	# Écrit "[HH:MM:SS] [NIVEAU] message" dans LOG_PATH (flush immédiat) et sur la console.
	var lvl := level.to_upper()
	if lvl != LEVEL_INFO and lvl != LEVEL_WARN and lvl != LEVEL_ERROR:
		lvl = LEVEL_INFO
	var line := "[%s] [%s] %s" % [Time.get_time_string_from_system(), lvl, message]
	_write_log_line(line)
	if lvl == LEVEL_ERROR:
		printerr("[TLD Vibe-Loader] " + message)
	else:
		print("[TLD Vibe-Loader] " + message)


func get_mods() -> Array:
	# Copie profonde : l'appelant ne peut pas corrompre l'état interne.
	return _mods.duplicate(true)


func get_mod(id: String) -> Dictionary:
	if _mods_by_id.has(id):
		var info: Dictionary = _mods_by_id[id]
		return info.duplicate(true)
	return {}


func is_mod_loaded(id: String) -> bool:
	return _mods_by_id.has(id)


func get_mod_count() -> int:
	return _mods.size()


func register_mod_page(mod_id: String, title: String, builder: Callable, options: Dictionary = {}) -> bool:
	# Enregistre (ou remplace) la page de réglages d'un mod chargé. La page est listée dans
	# la page native « Mods » du menu du jeu ; le builder est appelé sans argument et doit
	# retourner un Control. Fonctionne même sans menu du jeu (projets de test).
	var id := mod_id.strip_edges()
	if id.is_empty():
		self.log("Menu Mods : register_mod_page() refusé — identifiant de mod vide", LEVEL_WARN)
		return false
	if not _mods_by_id.has(id):
		self.log("Mod '%s' : register_mod_page() refusé — mod inconnu ou non chargé" % id, LEVEL_WARN)
		return false
	if not builder.is_valid():
		self.log("Mod '%s' : register_mod_page() refusé — builder invalide" % id, LEVEL_WARN)
		return false
	var info: Dictionary = _mods_by_id[id]
	var page_title := title.strip_edges()
	if page_title.is_empty():
		page_title = str(info.get("name", id)).strip_edges()
		if page_title.is_empty():
			page_title = id
	var description := str(info.get("description", ""))
	if options.has("description") and options["description"] != null:
		var dv: Variant = options["description"]
		if dv is String:
			description = dv
		else:
			self.log("Mod '%s' : page de réglages, 'description' doit être une chaîne (reçue %s) — description du manifeste utilisée" % [id, type_string(typeof(dv))], LEVEL_WARN)
	var page_order := 50.0
	if options.has("order") and options["order"] != null:
		var ov: Variant = options["order"]
		if ov is int or ov is float:
			page_order = float(ov)
		elif ov is String:
			var s: String = (ov as String).strip_edges()
			if s.is_valid_float():
				self.log("Mod '%s' : page de réglages, 'order' fourni en chaîne ('%s') converti en nombre" % [id, s], LEVEL_WARN)
				page_order = s.to_float()
			else:
				self.log("Mod '%s' : page de réglages, 'order' doit être un nombre (reçu %s) — 50 utilisé" % [id, type_string(typeof(ov))], LEVEL_WARN)
		else:
			self.log("Mod '%s' : page de réglages, 'order' doit être un nombre (reçu %s) — 50 utilisé" % [id, type_string(typeof(ov))], LEVEL_WARN)
	# Une seule page par mod : un nouvel enregistrement remplace l'ancien.
	_mod_pages[id] = {
		"mod_id": id,
		"title": page_title,
		"description": description,
		"order": page_order,
		"builder": builder,
	}
	self.log("Mod '%s' : page de réglages '%s' enregistrée pour le menu Mods" % [id, page_title])
	mod_pages_changed.emit()
	return true


func unregister_mod_page(mod_id: String) -> bool:
	var id := mod_id.strip_edges()
	if not _mod_pages.has(id):
		return false
	_mod_pages.erase(id)
	self.log("Mod '%s' : page de réglages retirée du menu Mods" % id)
	mod_pages_changed.emit()
	return true


func has_mod_page(mod_id: String) -> bool:
	return _mod_pages.has(mod_id.strip_edges())


func get_mod_pages() -> Array:
	# Copie de chaque page (sans le builder), triée par ordre, titre puis mod_id.
	var pages: Array = []
	for id in _mod_pages:
		var e: Dictionary = _mod_pages[id]
		var info: Dictionary = _mods_by_id.get(id, {})
		var mod_name := str(info.get("name", id))
		if mod_name.strip_edges().is_empty():
			mod_name = str(id)
		var mod_version := str(info.get("version", "0.0.0"))
		if mod_version.strip_edges().is_empty():
			mod_version = "0.0.0"
		pages.append({
			"mod_id": str(id),
			"title": str(e["title"]),
			"description": str(e["description"]),
			"order": _normalize_number(float(e["order"])),
			"mod_name": mod_name,
			"mod_version": mod_version,
		})
	pages.sort_custom(_compare_mod_pages)
	return pages


# ---------------------------------------------------------------------------
# Pages de réglages des mods et menu Mods natif
# ---------------------------------------------------------------------------

func _get_mod_page(mod_id: String) -> Dictionary:
	# Copie de l'entrée interne, builder inclus (réservé à la page native Mods).
	var id := mod_id.strip_edges()
	if not _mod_pages.has(id):
		return {}
	var e: Dictionary = _mod_pages[id]
	return {
		"mod_id": str(e["mod_id"]),
		"title": str(e["title"]),
		"description": str(e["description"]),
		"order": float(e["order"]),
		"builder": e["builder"],
	}


func _compare_mod_pages(a: Dictionary, b: Dictionary) -> bool:
	# Ordre croissant sur order, puis titre (insensible à la casse), puis mod_id.
	var oa: float = float(a["order"])
	var ob: float = float(b["order"])
	if oa != ob:
		return oa < ob
	var ta := str(a["title"]).to_lower()
	var tb := str(b["title"]).to_lower()
	if ta != tb:
		return ta < tb
	return str(a["mod_id"]) < str(b["mod_id"])


func _install_mods_menu() -> void:
	# Ajoute la page native « Mods » au menu du jeu (/root/Menu, autoload alapok_menu)
	# s'il existe. Sans ce menu (projet de test), on se contente d'une ligne INFO.
	var menu := get_node_or_null("/root/Menu")
	if menu == null:
		self.log("Autoload Menu introuvable : bouton Mods natif non installé")
		return
	if not menu.has_method("add_page"):
		self.log("Menu du jeu : méthode add_page() introuvable — page native « Mods » non installée", LEVEL_WARN)
		return
	var both := 3
	var menu_script: Variant = menu.get_script()
	if menu_script is Script:
		var consts: Dictionary = (menu_script as Script).get_script_constant_map()
		if consts.has("IN_GAME") and consts.has("IN_MAIN"):
			both = int(consts["IN_GAME"]) | int(consts["IN_MAIN"])
	menu.call("add_page", MODS_MENU_ID, MODS_MENU_TITLE, Callable(self, "_build_mods_page"), MODS_MENU_ORDER, both)
	self.log("Menu du jeu : page native « Mods » ajoutée (id 'mods', ordre 20, menu principal + pause)")


func _build_mods_page() -> Control:
	return ModsPage.new(self)


# ---------------------------------------------------------------------------
# Journalisation interne
# ---------------------------------------------------------------------------

func _open_log() -> void:
	var logs_dir := LOG_PATH.get_base_dir()
	if not DirAccess.dir_exists_absolute(logs_dir):
		DirAccess.make_dir_recursive_absolute(logs_dir)
	# WRITE tronque le journal existant au démarrage.
	_log_file = FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if _log_file == null:
		push_warning("[TLD Vibe-Loader] Impossible d'ouvrir le journal %s (erreur %d)" % [LOG_PATH, FileAccess.get_open_error()])


func _write_log_line(line: String) -> void:
	if _log_file == null:
		# Journal refermé après _ready() : on le rouvre en ajout pour les logs tardifs.
		if FileAccess.file_exists(LOG_PATH):
			_log_file = FileAccess.open(LOG_PATH, FileAccess.READ_WRITE)
			if _log_file != null:
				_log_file.seek_end()
		if _log_file == null:
			DirAccess.make_dir_recursive_absolute(LOG_PATH.get_base_dir())
			_log_file = FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if _log_file != null:
		_log_file.store_line(line)
		_log_file.flush()


func _log_banner() -> void:
	self.log("============================================================")
	self.log("TLD Vibe-Loader %s — Godot %s" % [LOADER_VERSION, str(Engine.get_version_info().get("string", "?"))])
	self.log("Dossier des mods : %s" % ProjectSettings.globalize_path(MODS_DIR))
	self.log("Date : %s" % Time.get_datetime_string_from_system(false, true))
	self.log("============================================================")


# ---------------------------------------------------------------------------
# Chargement : scan -> résolution de l'ordre -> montage de tous les PCK -> entrées
# ---------------------------------------------------------------------------

func _load_all() -> void:
	_ensure_mods_dir()
	var scan := _scan_mods()
	var candidates: Array = scan["candidates"]
	var ordered := _resolve_order(candidates, scan["disabled_ids"], scan["failed_ids"])
	if ordered.is_empty():
		self.log("Aucun mod à charger")
	else:
		var ids := PackedStringArray()
		for cand in ordered:
			ids.append(str(cand["id"]))
		self.log("Ordre de chargement résolu : " + ", ".join(ids))
	# Phase 1 : montage de tous les PCK, dans l'ordre résolu, sans charger aucune entrée.
	# Un mod dont le montage échoue (ou dont une dépendance n'est pas chargée) n'entre pas
	# dans loaded_ids : ses dépendants seront sautés en phase 1 comme avant.
	var loaded_ids: Dictionary = {}
	var mounted: Array = []
	for cand in ordered:
		if _mount_mod_pcks(cand, loaded_ids):
			loaded_ids[str(cand["info"]["id"])] = true
			mounted.append(cand)

	# Phase 2 : toutes les surcharges PCK sont en place ; on charge maintenant les scripts
	# d'entrée, dans l'ordre résolu. Un échec d'entrée n'empêche pas le mod d'être compté
	# chargé (l'entrée est ignorée, comportement inchangé).
	for cand in mounted:
		_load_mod_entry(cand)
		var info: Dictionary = cand["info"]
		# order reste -1 pendant _load_entry / mod_loaded ; il n'est fixé qu'ici.
		info["order"] = _mods.size()
		_mods.append(info)
		_mods_by_id[info["id"]] = info
		self.log("Mod '%s' (%s v%s) chargé [%d/%d]" % [info["id"], info["name"], info["version"], _mods.size(), ordered.size()])


func _ensure_mods_dir() -> void:
	if not DirAccess.dir_exists_absolute(MODS_DIR):
		var err := DirAccess.make_dir_recursive_absolute(MODS_DIR)
		if err != OK:
			self.log("Impossible de créer le dossier des mods %s (erreur %d)" % [MODS_DIR, err], LEVEL_ERROR)
		else:
			self.log("Dossier des mods créé : %s" % ProjectSettings.globalize_path(MODS_DIR))


func _scan_mods() -> Dictionary:
	var result := {
		"candidates": [],
		"disabled_ids": {},
		"failed_ids": {},
	}
	var dir := DirAccess.open(MODS_DIR)
	if dir == null:
		self.log("Impossible d'ouvrir le dossier des mods %s (erreur %d)" % [MODS_DIR, DirAccess.get_open_error()], LEVEL_ERROR)
		return result
	var names: Array = []
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if entry.begins_with("."):
			entry = dir.get_next()
			continue
		if dir.current_is_dir():
			names.append(entry)
		else:
			self.log("Entrée ignorée dans %s : '%s' n'est pas un dossier" % [MODS_DIR, entry], LEVEL_INFO)
		entry = dir.get_next()
	dir.list_dir_end()
	# Tri alphabétique pour un comportement déterministe (les ids servent aussi de départage).
	names.sort()
	_scanned_dirs = names.size()
	self.log("Analyse de %d dossier(s) de mods dans %s" % [names.size(), ProjectSettings.globalize_path(MODS_DIR)])
	for id in names:
		_scan_one_mod(str(id), result)
	return result


func _scan_one_mod(id: String, result: Dictionary) -> void:
	var cands: Array = result["candidates"]
	var disabled_ids: Dictionary = result["disabled_ids"]
	var failed_ids: Dictionary = result["failed_ids"]
	var mod_dir := MODS_DIR + "/" + id
	var manifest_path := mod_dir + "/mod.json"
	if not FileAccess.file_exists(manifest_path):
		self.log("Mod '%s' ignoré : mod.json manquant" % id, LEVEL_WARN)
		failed_ids[id] = "mod.json manquant"
		return
	var manifest_text := FileAccess.get_file_as_string(manifest_path)
	if manifest_text.is_empty() and FileAccess.get_open_error() != OK:
		self.log("Mod '%s' ignoré : lecture impossible de mod.json (erreur %d)" % [id, FileAccess.get_open_error()], LEVEL_ERROR)
		failed_ids[id] = "mod.json illisible"
		return
	var json := JSON.new()
	var err := json.parse(manifest_text)
	if err != OK:
		self.log("Mod '%s' ignoré : mod.json invalide (ligne %d : %s)" % [id, json.get_error_line(), json.get_error_message()], LEVEL_ERROR)
		failed_ids[id] = "mod.json invalide"
		return
	var data: Variant = json.data
	if not (data is Dictionary):
		self.log("Mod '%s' ignoré : mod.json doit contenir un objet JSON (reçu %s)" % [id, type_string(typeof(data))], LEVEL_ERROR)
		failed_ids[id] = "mod.json non-objet"
		return
	var dict: Dictionary = data

	# Champs du manifeste (tous optionnels ; mauvais type => avertissement + valeur par défaut).
	var mod_name := _manifest_string(dict, "name", id, id)
	if mod_name.strip_edges().is_empty():
		mod_name = id
	var version := _manifest_string(dict, "version", "0.0.0", id)
	if version.strip_edges().is_empty():
		version = "0.0.0"
	var author := _manifest_string(dict, "author", "", id)
	var description := _manifest_string(dict, "description", "", id)

	if not _manifest_bool(dict, "enabled", true, id):
		self.log("Mod '%s' ('%s' v%s) désactivé (enabled=false) — ignoré" % [id, mod_name, version], LEVEL_INFO)
		disabled_ids[id] = true
		return

	var load_order_num := _manifest_load_order(dict, id)
	var deps := _manifest_dependencies(dict, id)
	var pck_info := _manifest_pck(dict, id)
	var entry := _manifest_entry(dict, mod_dir, id)

	var info := {
		"id": id,
		"name": mod_name,
		"version": version,
		"author": author,
		"description": description,
		"dir": mod_dir,
		"abs_dir": ProjectSettings.globalize_path(mod_dir),
		"load_order": _normalize_number(load_order_num),
		"pck": [],
		"entry": entry,
		"order": -1,
	}
	var cand := {
		"id": id,
		"info": info,
		"deps": deps,
		"pck_spec": pck_info["list"],
		"pck_auto": pck_info["auto"],
		"sort_order": load_order_num,
	}
	cands.append(cand)
	var deps_txt := "aucune"
	if not deps.is_empty():
		deps_txt = ", ".join(PackedStringArray(deps))
	self.log("Mod '%s' trouvé : '%s' v%s (load_order=%s, dépendances : %s, entrée : %s)" % [
		id, mod_name, version, str(info["load_order"]), deps_txt, entry if entry != "" else "aucune"
	])


# ---------------------------------------------------------------------------
# Lecture tolérante du manifeste
# ---------------------------------------------------------------------------

func _manifest_string(data: Dictionary, key: String, default_value: String, id: String) -> String:
	if not data.has(key) or data[key] == null:
		return default_value
	var v: Variant = data[key]
	if v is String:
		return v
	self.log("Mod '%s' : mod.json, le champ '%s' doit être une chaîne (reçu %s) — valeur par défaut utilisée" % [id, key, type_string(typeof(v))], LEVEL_WARN)
	return default_value


func _manifest_bool(data: Dictionary, key: String, default_value: bool, id: String) -> bool:
	if not data.has(key) or data[key] == null:
		return default_value
	var v: Variant = data[key]
	if v is bool:
		return v
	self.log("Mod '%s' : mod.json, le champ '%s' doit être un booléen (reçu %s) — valeur par défaut utilisée" % [id, key, type_string(typeof(v))], LEVEL_WARN)
	return default_value


func _manifest_load_order(data: Dictionary, id: String) -> float:
	if not data.has("load_order") or data["load_order"] == null:
		return 0.0
	var v: Variant = data["load_order"]
	if v is int or v is float:
		return float(v)
	if v is String:
		var s: String = (v as String).strip_edges()
		if s.is_valid_float():
			self.log("Mod '%s' : mod.json, 'load_order' fourni en chaîne ('%s') converti en nombre" % [id, s], LEVEL_WARN)
			return s.to_float()
	self.log("Mod '%s' : mod.json, 'load_order' doit être un nombre (reçu %s) — 0 utilisé" % [id, type_string(typeof(v))], LEVEL_WARN)
	return 0.0


func _manifest_dependencies(data: Dictionary, id: String) -> Array:
	var deps: Array = []
	if not data.has("dependencies") or data["dependencies"] == null:
		return deps
	var v: Variant = data["dependencies"]
	if not (v is Array):
		self.log("Mod '%s' : mod.json, 'dependencies' doit être un tableau (reçu %s) — ignoré" % [id, type_string(typeof(v))], LEVEL_WARN)
		return deps
	var seen: Dictionary = {}
	for item in (v as Array):
		if item is String:
			var dep_id: String = (item as String).strip_edges()
			if dep_id.is_empty():
				self.log("Mod '%s' : mod.json, dépendance vide ignorée" % id, LEVEL_WARN)
				continue
			if not seen.has(dep_id):
				seen[dep_id] = true
				deps.append(dep_id)
		else:
			self.log("Mod '%s' : mod.json, dépendance non-chaîne ignorée (%s)" % [id, str(item)], LEVEL_WARN)
	return deps


func _manifest_pck(data: Dictionary, id: String) -> Dictionary:
	# Retourne {"list": Array[String], "auto": bool}. Absent ou vide => découverte automatique.
	if not data.has("pck") or data["pck"] == null:
		return {"list": [], "auto": true}
	var v: Variant = data["pck"]
	if v is String:
		var s: String = (v as String).strip_edges()
		if s.is_empty():
			return {"list": [], "auto": true}
		return {"list": [s], "auto": false}
	if v is Array:
		var list: Array = []
		for item in (v as Array):
			if item is String and not (item as String).strip_edges().is_empty():
				list.append((item as String).strip_edges())
			else:
				self.log("Mod '%s' : mod.json, entrée 'pck' invalide ignorée (%s)" % [id, str(item)], LEVEL_WARN)
		if list.is_empty():
			return {"list": [], "auto": true}
		return {"list": list, "auto": false}
	self.log("Mod '%s' : mod.json, 'pck' doit être une chaîne ou un tableau (reçu %s) — découverte automatique utilisée" % [id, type_string(typeof(v))], LEVEL_WARN)
	return {"list": [], "auto": true}


func _manifest_entry(data: Dictionary, mod_dir: String, id: String) -> String:
	# Clé "entry" absente => "main.gd" s'il existe dans le dossier du mod.
	# Clé "entry" présente avec "" => aucune entrée.
	if data.has("entry") and data["entry"] != null:
		var v: Variant = data["entry"]
		if v is String:
			return (v as String).strip_edges()
		self.log("Mod '%s' : mod.json, 'entry' doit être une chaîne (reçu %s) — comportement par défaut (main.gd) appliqué" % [id, type_string(typeof(v))], LEVEL_WARN)
	if FileAccess.file_exists(mod_dir + "/main.gd"):
		return "main.gd"
	return ""


func _normalize_number(v: float) -> Variant:
	# JSON.parse renvoie tous les nombres en float : on restitue un int quand c'est entier.
	if is_equal_approx(v, round(v)):
		return int(round(v))
	return v


# ---------------------------------------------------------------------------
# Résolution de l'ordre de chargement (dépendances + load_order + id)
# ---------------------------------------------------------------------------

func _compare_candidates(a: Dictionary, b: Dictionary) -> bool:
	# Ordre croissant sur load_order, départage alphabétique sur l'id.
	var oa: float = a["sort_order"]
	var ob: float = b["sort_order"]
	if oa != ob:
		return oa < ob
	return str(a["id"]) < str(b["id"])


func _resolve_order(candidates: Array, disabled_ids: Dictionary, failed_ids: Dictionary) -> Array:
	# Résolution déterministe : on choisit répétitivement le premier candidat (dans l'ordre
	# (load_order, id)) dont toutes les dépendances sont déjà placées. S'il n'y en a aucun,
	# les mods restants échouent (cycle ou dépendance en échec) et sont tous ignorés.
	var remaining: Array = candidates.duplicate()
	remaining.sort_custom(_compare_candidates)
	var placed: Dictionary = {}
	var ordered: Array = []
	while not remaining.is_empty():
		var picked := -1
		for i in range(remaining.size()):
			var cand: Dictionary = remaining[i]
			var ready := true
			for dep in cand["deps"]:
				if not placed.has(str(dep)):
					ready = false
					break
			if ready:
				picked = i
				break
		if picked == -1:
			break
		var chosen: Dictionary = remaining[picked]
		remaining.remove_at(picked)
		placed[chosen["id"]] = true
		ordered.append(chosen)
	if not remaining.is_empty():
		_report_unresolved(remaining, disabled_ids, failed_ids)
	return ordered


func _report_unresolved(remaining: Array, disabled_ids: Dictionary, failed_ids: Dictionary) -> void:
	var remaining_by_id: Dictionary = {}
	for cand in remaining:
		remaining_by_id[cand["id"]] = cand
	for cand in remaining:
		var id := str(cand["id"])
		var reasons: Array = []
		for dep in cand["deps"]:
			var dep_id := str(dep)
			if remaining_by_id.has(dep_id):
				if dep_id == id:
					reasons.append("cycle de dépendances (le mod dépend de lui-même)")
				elif _dep_reaches(dep_id, id, remaining_by_id):
					reasons.append("cycle de dépendances (impliquant '%s')" % dep_id)
				else:
					reasons.append("dépend de '%s' qui n'a pas pu être chargé (cycle ou dépendance en échec)" % dep_id)
			elif disabled_ids.has(dep_id):
				reasons.append("dépend du mod '%s' qui est désactivé (enabled=false)" % dep_id)
			elif failed_ids.has(dep_id):
				reasons.append("dépend du mod '%s' qui a échoué au chargement (%s)" % [dep_id, str(failed_ids[dep_id])])
			else:
				reasons.append("dépend du mod '%s' qui est introuvable" % dep_id)
		if reasons.is_empty():
			reasons.append("dépendances non résolues")
		self.log("Mod '%s' ignoré : %s" % [id, " ; ".join(PackedStringArray(reasons))], LEVEL_ERROR)


func _dep_reaches(start_id: String, target_id: String, remaining_by_id: Dictionary) -> bool:
	# Vrai si start_id dépend (transitivement) de target_id parmi les mods restants.
	var stack: Array = [start_id]
	var visited: Dictionary = {}
	while not stack.is_empty():
		var cur := str(stack.pop_back())
		if cur == target_id:
			return true
		if visited.has(cur):
			continue
		visited[cur] = true
		if remaining_by_id.has(cur):
			for dep in remaining_by_id[cur]["deps"]:
				if not visited.has(str(dep)):
					stack.append(str(dep))
	return false


# ---------------------------------------------------------------------------
# Montage des PCK et chargement des entrées
# ---------------------------------------------------------------------------

func _discover_pcks(mod_dir: String) -> Array:
	var found: Array = []
	var dir := DirAccess.open(mod_dir)
	if dir == null:
		return found
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if not entry.begins_with(".") and not dir.current_is_dir() and entry.to_lower().ends_with(".pck"):
			found.append(entry)
		entry = dir.get_next()
	dir.list_dir_end()
	found.sort()
	return found


func _resolve_mod_relative(mod_dir: String, rel: String) -> String:
	# Construit un chemin user:// sûr à l'intérieur du dossier du mod ; "" si le chemin
	# est absolu, sort du dossier ou est vide.
	var r := rel.replace("\\", "/").strip_edges()
	if r.is_empty() or r.is_absolute_path() or r.begins_with("res://") or r.begins_with("user://"):
		return ""
	for part in r.split("/"):
		if part == "..":
			return ""
	while r.begins_with("./"):
		r = r.substr(2)
	if r.is_empty():
		return ""
	return mod_dir + "/" + r


func _mount_mod_pcks(cand: Dictionary, loaded_ids: Dictionary) -> bool:
	# Phase 1 d'un mod : contrôle des dépendances puis montage de tous ses PCK, dans l'ordre,
	# avec remplacement des fichiers existants. Aucun script d'entrée n'est chargé ici : les
	# entrées sont compilées en phase 2, une fois tous les PCK de tous les mods montés.
	var info: Dictionary = cand["info"]
	var id := str(info["id"])

	# Dépendances : si l'une n'a pas été chargée (échec au montage par ex.), on saute ce mod.
	for dep in cand["deps"]:
		if not loaded_ids.has(str(dep)):
			self.log("Mod '%s' ignoré : sa dépendance '%s' n'a pas été chargée" % [id, str(dep)], LEVEL_ERROR)
			return false

	# PCK : montage dans l'ordre, avec remplacement des fichiers existants.
	var pck_rels: Array = []
	var pck_list: Array = cand["pck_spec"]
	if cand["pck_auto"]:
		pck_list = _discover_pcks(str(info["dir"]))
		if not pck_list.is_empty():
			self.log("Mod '%s' : PCK découverts automatiquement : %s" % [id, ", ".join(PackedStringArray(pck_list))])
	for rel in pck_list:
		var rel_s := str(rel)
		var full := _resolve_mod_relative(str(info["dir"]), rel_s)
		if full.is_empty():
			self.log("Mod '%s' ignoré : chemin de PCK invalide '%s'" % [id, rel_s], LEVEL_ERROR)
			return false
		if not FileAccess.file_exists(full):
			self.log("Mod '%s' ignoré : PCK introuvable '%s' (%s)" % [id, rel_s, ProjectSettings.globalize_path(full)], LEVEL_ERROR)
			return false
		# load_resource_pack attend un chemin réel : on globalise user:// vers un chemin absolu.
		var abs_path := ProjectSettings.globalize_path(full)
		var mounted := ProjectSettings.load_resource_pack(abs_path, true)
		if not mounted:
			self.log("Mod '%s' ignoré : échec du montage du PCK '%s' (%s)" % [id, rel_s, abs_path], LEVEL_ERROR)
			return false
		pck_rels.append(rel_s)
		self.log("Mod '%s' : PCK monté '%s' (%s)" % [id, rel_s, abs_path])
	info["pck"] = pck_rels
	return true


func _load_mod_entry(cand: Dictionary) -> void:
	# Phase 2 d'un mod : chargement de son script d'entrée (s'il y en a un), après que tous
	# les PCK sont montés. Un échec d'entrée est journalisé par _load_entry et le mod reste
	# compté chargé (mêmes logs/conditions qu'avant).
	var info: Dictionary = cand["info"]
	var entry_rel := str(info["entry"])
	if entry_rel != "":
		_load_entry(info, entry_rel)


func _load_entry(info: Dictionary, entry_rel: String) -> void:
	var id := str(info["id"])
	var path := _resolve_mod_relative(str(info["dir"]), entry_rel)
	if path.is_empty():
		self.log("Mod '%s' : chemin de script d'entrée invalide '%s' — entrée ignorée" % [id, entry_rel], LEVEL_ERROR)
		return
	if not FileAccess.file_exists(path):
		self.log("Mod '%s' : script d'entrée introuvable '%s' — entrée ignorée" % [id, path], LEVEL_ERROR)
		return
	# Script chargé depuis user:// : le template release accepte le texte GDScript.
	var res: Resource = ResourceLoader.load(path)
	if res == null:
		self.log("Mod '%s' : impossible de charger le script d'entrée '%s' — entrée ignorée" % [id, path], LEVEL_ERROR)
		return
	if not (res is GDScript):
		self.log("Mod '%s' : l'entrée '%s' n'est pas un script GDScript — entrée ignorée" % [id, entry_rel], LEVEL_ERROR)
		return
	var script: GDScript = res
	if not script.can_instantiate():
		self.log("Mod '%s' : le script d'entrée '%s' ne peut pas être instancié — entrée ignorée" % [id, entry_rel], LEVEL_ERROR)
		return
	var inst: Variant = script.new()
	if inst == null:
		self.log("Mod '%s' : le script d'entrée '%s' n'a retourné aucune instance — entrée ignorée" % [id, entry_rel], LEVEL_ERROR)
		return
	if not (inst is Node):
		self.log("Mod '%s' : l'entrée '%s' doit étendre Node — entrée ignorée" % [id, entry_rel], LEVEL_ERROR)
		return
	var node: Node = inst
	# Le node est ajouté comme enfant de ModLoader (pas encore dans l'arbre). Son _ready()
	# s'exécutera quand ModLoader entrera dans /root : après le _enter_tree des autoloads
	# du jeu, mais avant leur _ready().
	node.name = "Mod_" + _sanitize_node_name(id)
	add_child(node)
	self.log("Mod '%s' : entrée '%s' chargée (nœud '%s')" % [id, entry_rel, str(node.name)])
	if node.has_method("mod_loaded"):
		# Crochet optionnel, appelé juste après add_child (le nom global ModLoader n'existe
		# pas encore ici : utiliser l'argument info ou différer via call_deferred).
		node.call("mod_loaded", info.duplicate(true))


func _sanitize_node_name(id: String) -> String:
	# Retire les caractères interdits dans un nom de Node (. : @ / " %).
	var out := ""
	for i in range(id.length()):
		var ch := id.substr(i, 1)
		if ch == "." or ch == ":" or ch == "@" or ch == "/" or ch == "\"" or ch == "%":
			out += "_"
		else:
			out += ch
	return out


# ---------------------------------------------------------------------------
# Page native « Mods » (contenu ajouté au menu du jeu par _install_mods_menu)
# ---------------------------------------------------------------------------

class ModsPage extends VBoxContainer:
	## Contenu de la page native « Mods ». Liste les mods ayant enregistré une page de
	## réglages via ModLoader.register_mod_page() et affiche la page du mod choisi.
	## Uniquement des Controls Godot standard + variations de thème du jeu (MenuHeading,
	## MenuHint) : aucune dépendance à un script du jeu.

	var _loader = null
	var _open_id: String = ""

	var _list_view: VBoxContainer
	var _intro_label: Label
	var _scroll: ScrollContainer
	var _list: VBoxContainer
	var _count_label: Label
	var _page_view: VBoxContainer
	var _back_button: Button
	var _page_title: Label
	var _page_host: VBoxContainer

	func _init(loader) -> void:
		_loader = loader
		name = "ModsPage"
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		process_mode = Node.PROCESS_MODE_ALWAYS

		# Vue liste.
		_list_view = VBoxContainer.new()
		_list_view.name = "ModsListView"
		_list_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_list_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_child(_list_view)

		_intro_label = Label.new()
		_intro_label.name = "ModsIntro"
		_intro_label.theme_type_variation = "MenuHint"
		_intro_label.text = "Choisissez un mod pour ouvrir ses réglages."
		_intro_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_intro_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_list_view.add_child(_intro_label)

		_scroll = ScrollContainer.new()
		_scroll.name = "ModListScroll"
		_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_scroll.follow_focus = true
		_list_view.add_child(_scroll)

		_list = VBoxContainer.new()
		_list.name = "ModList"
		_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_scroll.add_child(_list)

		_count_label = Label.new()
		_count_label.name = "ModsCount"
		_count_label.theme_type_variation = "MenuHint"
		_list_view.add_child(_count_label)

		# Vue page de mod.
		_page_view = VBoxContainer.new()
		_page_view.name = "ModPageView"
		_page_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_page_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_page_view.visible = false
		add_child(_page_view)

		var header := HBoxContainer.new()
		header.name = "ModPageHeader"
		_page_view.add_child(header)

		_back_button = Button.new()
		_back_button.name = "BackButton"
		_back_button.text = "← Retour"
		_back_button.pressed.connect(_on_back_pressed)
		header.add_child(_back_button)

		_page_title = Label.new()
		_page_title.name = "ModPageTitle"
		_page_title.theme_type_variation = "MenuHeading"
		_page_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_page_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		header.add_child(_page_title)

		_page_host = VBoxContainer.new()
		_page_host.name = "ModPageHost"
		_page_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_page_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_page_view.add_child(_page_host)


	func _ready() -> void:
		if _loader != null and _loader.has_signal("mod_pages_changed"):
			var cb := Callable(self, "_on_pages_changed")
			if not _loader.is_connected("mod_pages_changed", cb):
				_loader.connect("mod_pages_changed", cb)
		_rebuild_list()


	func on_shown() -> void:
		# Appelé par le menu du jeu chaque fois que la page est affichée : retour à la liste.
		_show_list()


	func _on_pages_changed() -> void:
		# Un mod a enregistré, remplacé ou retiré sa page de réglages.
		if _open_id != "":
			var entry: Dictionary = _loader._get_mod_page(_open_id)
			if entry.is_empty():
				_show_list()
			elif is_instance_valid(_page_title):
				_page_title.text = str(entry["title"])
		else:
			_rebuild_list()


	func _on_back_pressed() -> void:
		_show_list(_open_id)


	func _safe_id(mod_id: String) -> String:
		# Caractères interdits dans un nom de Node (. : @ / " %) et espaces remplacés par '_'.
		var out := ""
		for i in range(mod_id.length()):
			var ch := mod_id.substr(i, 1)
			if ch == "." or ch == ":" or ch == "@" or ch == "/" or ch == "\"" or ch == "%" or ch.strip_edges().is_empty():
				out += "_"
			else:
				out += ch
		return out


	func _clear_children(node: Node) -> void:
		# remove_child puis queue_free : les noms sont immédiatement réutilisables.
		if not is_instance_valid(node):
			return
		for child in node.get_children():
			node.remove_child(child)
			child.queue_free()


	func _rebuild_list() -> void:
		if not is_instance_valid(_list):
			return
		_clear_children(_list)
		var pages: Array = _loader.get_mod_pages()
		var has_pages := not pages.is_empty()
		if is_instance_valid(_intro_label):
			_intro_label.visible = has_pages
		if not has_pages:
			var empty := Label.new()
			empty.name = "ModsEmpty"
			empty.theme_type_variation = "MenuHint"
			empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			empty.text = "Aucun mod avec des réglages pour le moment.\nLes mods qui ajoutent une page de réglages via ModLoader.register_mod_page() apparaissent ici automatiquement."
			_list.add_child(empty)
		else:
			for page in pages:
				var entry: Dictionary = page
				var mod_id := str(entry["mod_id"])
				var safe := _safe_id(mod_id)
				var btn := Button.new()
				btn.name = "Entry_" + safe
				btn.text = str(entry["title"])
				btn.tooltip_text = str(entry["description"])
				btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				btn.set_meta(&"mod_id", mod_id)
				btn.pressed.connect(_open_page.bind(mod_id))
				_list.add_child(btn)
				var info := Label.new()
				info.name = "EntryInfo_" + safe
				info.theme_type_variation = "MenuHint"
				info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				info.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var info_text := "%s v%s" % [str(entry["mod_name"]), str(entry["mod_version"])]
				var desc := str(entry["description"])
				if not desc.is_empty():
					info_text += " — " + desc
				info.text = info_text
				_list.add_child(info)
		if is_instance_valid(_count_label):
			_count_label.text = "%d mod(s) avec réglages sur %d chargé(s)" % [pages.size(), _loader.get_mod_count()]


	func _open_page(mod_id: String) -> void:
		var entry: Dictionary = _loader._get_mod_page(mod_id)
		if entry.is_empty():
			_rebuild_list()
			return
		_clear_children(_page_host)
		var builder: Callable = entry["builder"]
		var content: Variant = null
		if builder.is_valid():
			content = builder.call()
		if content is Control:
			var control: Control = content
			control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			control.size_flags_vertical = Control.SIZE_EXPAND_FILL
			_page_host.add_child(control)
			if control.has_method("on_shown"):
				control.call("on_shown")
		else:
			var err_label := Label.new()
			err_label.name = "ModPageError"
			err_label.theme_type_variation = "MenuHint"
			err_label.text = "Ce mod n'a pas pu ouvrir sa page de réglages."
			_page_host.add_child(err_label)
			_loader.log("Menu Mods : le builder de réglages de '%s' n'a pas retourné un Control" % mod_id, "WARN")
		_page_title.text = str(entry["title"])
		_open_id = str(entry["mod_id"])
		_list_view.visible = false
		_page_view.visible = true
		if is_instance_valid(_back_button):
			_back_button.grab_focus.call_deferred()


	func _show_list(return_focus_id := "") -> void:
		_clear_children(_page_host)
		_open_id = ""
		_page_view.visible = false
		_list_view.visible = true
		_rebuild_list()
		if return_focus_id != "":
			var btn := _list.get_node_or_null("Entry_" + _safe_id(return_focus_id))
			if btn is Control:
				(btn as Control).grab_focus.call_deferred()