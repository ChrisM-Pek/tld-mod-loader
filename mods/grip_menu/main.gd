extends Node
## Grip Menu — réglage du grip et des surfaces de The Long Drive depuis le menu du jeu.
##
## Le mod enregistre une page « Grip & surfaces » à trois onglets dans le menu
## « Mods » natif du loader via `ModLoader.register_mod_page(MOD_ID, PAGE_TITLE,
## builder, {order, description})` : elle est accessible depuis le menu principal
## et depuis le menu pause par le bouton « Mods ». Si le loader ne fournit pas
## `register_mod_page` (loader 0.1.0), le mod retombe sur une page directe du
## menu pause via `Menu.add_page(PAGE_ID, PAGE_TITLE, builder, PAGE_ORDER,
## Menu.IN_GAME)`. Il définit aussi des réglages cachés dans l'autoload
## `Settings` (préfixe `grip/`, sauvegardés dans settings.cfg) :
##  - `grip/surf/<surface>/<param>` : table des 12 surfaces × 5 paramètres
##    (grip, side, spin, roll, spray) ;
##  - `grip/sand/<nom>` : fermeté du sable à vitesse, grip à l'arrêt, seuil de
##    surface meuble, dérive au gaz, burnout (11 clés) ;
##  - `grip/car/<nom>` : multiplicateurs par véhicule, modes de comportement,
##    usure des pneus (8 clés). L'usure des pneus (`grip/car/worn_loss`,
##    `grip/car/bare_loss`, plafonnées à 0.9) est relayée vers les réglages
##    `dev/tyre_worn_loss` / `dev/tyre_bare_loss` du jeu (tld_tyres.gd), dont
##    le nœud Tyres réécrit `Vehicle.worn_loss` / `bare_loss` à chaque
##    changement de réglage : on pousse notre valeur dans ces réglages dès que
##    `Tyres.ensure()` les définit, et on adopte la leur quand notre clé n'a
##    pas été réglée.
##
## Ce mod GDScript s'appuie sur la surcharge PCK (mod.pck) :
##  - `res://addons/alapok_vehicle/vehicle_surfaces.gd` : `const VANILLA` (table
##    d'origine) et `static var KINDS` (copie mutable) ; `info(kind)` renvoie la
##    référence mutable du dictionnaire de la surface ;
##  - `res://addons/alapok_vehicle/vehicle.gd` : les constantes réglables sont
##    devenues des `static var` (STAND_GRIP, FIRM_FROM, FIRM_AT, FIRM_AGAIN,
##    LOOSE_TAIL, LOOSE_SPRAY, TAIL_STEER, TAIL_GAS, TAIL_BUILD, TAIL_GONE,
##    BURNOUT_K) ; `worn_loss` et `bare_loss` sont déjà statiques.
##
## Sans cette surcharge, le garde-fou de `_setup()` journalise une erreur et
## désactive le mod sans rien définir ni ajouter au menu.

const SettingRow := preload("res://addons/alapok_menu/setting_row.gd")

# --- Page et clés -----------------------------------------------------------

const MOD_ID := "grip_menu"
const PAGE_ID := "grip"  # id de repli pour un loader 0.1.0 (page directe du menu pause)
const PAGE_TITLE := "Grip & surfaces"
const PAGE_ORDER := 15
const PAGE_DESCRIPTION := "Grip des surfaces, fermeté du sable, dérive au gaz, véhicules et pneus."
const KEY_PREFIX := "grip/"
const SETTINGS_PAGE := "Grip"
const VEHICLE_REFRESH := 0.25

# Réglages « Developer > Tyres » du jeu (tld_tyres.gd) qui pilotent réellement
# Vehicle.worn_loss / bare_loss : Tyres._take_settings() les relit et réécrit
# les deux statiques à chaque Settings.changed. On s'en sert comme canal
# d'application, avec l'écriture directe en secours.
const WORN_SETTING := "dev/tyre_worn_loss"
const BARE_SETTING := "dev/tyre_bare_loss"
const TYRE_LOSS_MAX := 0.9

# --- Données des surfaces ---------------------------------------------------

const SURFACES: Array[String] = ["asphalt", "concrete", "wood", "metal", "rock", "gravel",
	"dirt", "grass", "sand", "mud", "snow", "ice"]
const PARAMS: Array[String] = ["grip", "side", "spin", "roll", "spray"]

const SURFACE_NAMES := {
	"asphalt": "Asphalte",
	"concrete": "Béton",
	"wood": "Bois",
	"metal": "Métal",
	"rock": "Roche",
	"gravel": "Gravier",
	"dirt": "Terre",
	"grass": "Herbe",
	"sand": "Sable",
	"mud": "Boue",
	"snow": "Neige",
	"ice": "Glace",
}

const DEFAULT_SURFACE := "sand"

const PARAM_INFO := {
	"grip": {
		"label": "Grip",
		"min": 0.0,
		"max": 3.0,
		"step": 0.01,
		"tooltip": "Adhérence de la surface (multiplicateur de la force d'appui : sable 0.36, asphalte 1.0).",
	},
	"side": {
		"label": "Grip latéral",
		"min": 0.0,
		"max": 3.0,
		"step": 0.01,
		"tooltip": "Multiplicateur du grip latéral (virages, frein à main).",
	},
	"spin": {
		"label": "Grip en patinage",
		"min": 0.0,
		"max": 1.0,
		"step": 0.01,
		"tooltip": "Part du grip qui reste quand la roue motrice patine (1 = aucune perte).",
	},
	"roll": {
		"label": "Résistance au roulement",
		"min": 0.0,
		"max": 0.3,
		"step": 0.005,
		"tooltip": "Frein moteur proportionnel à la charge de la roue (0 = aucun).",
	},
	"spray": {
		"label": "Projection (spray)",
		"min": 0.0,
		"max": 1.5,
		"step": 0.05,
		"tooltip": "Poussière/projection ; à partir de 0.3 la surface compte comme meuble (dérive au gaz, creusage).",
	},
}

# --- Réglages « Sable & dérive » (11 clés) ----------------------------------

const LOOSE_DEFS := [
	{
		"key": "grip/sand/firm_from",
		"default": 35.0,
		"info": {
			"label": "Fermeté du sable : début",
			"min": 0.0,
			"max": 200.0,
			"step": 1.0,
			"suffix": "  km/h",
			"tooltip": "Vitesse à partir de laquelle le sable devient ferme (le grip rejoint 1.0 progressivement).",
		},
	},
	{
		"key": "grip/sand/firm_at",
		"default": 100.0,
		"info": {
			"label": "Fermeté du sable : complète",
			"min": 0.0,
			"max": 300.0,
			"step": 1.0,
			"suffix": "  km/h",
			"tooltip": "Vitesse à laquelle le sable est complètement ferme (grip 1.0, latéral 1.0).",
		},
	},
	{
		"key": "grip/sand/firm_again",
		"default": 0.3,
		"info": {
			"label": "Redevient meuble après",
			"min": 0.05,
			"max": 2.0,
			"step": 0.05,
			"suffix": "  s",
			"tooltip": "Durée pendant laquelle le sable reste meuble après un patinage, un freinage fort ou une glissade.",
		},
	},
	{
		"key": "grip/sand/stand_grip",
		"default": 0.9,
		"info": {
			"label": "Grip à l'arrêt (minimum)",
			"min": 0.0,
			"max": 3.0,
			"step": 0.01,
			"tooltip": "Grip minimal utilisé quand le véhicule est presque à l'arrêt.",
		},
	},
	{
		"key": "grip/sand/loose_spray",
		"default": 0.3,
		"info": {
			"label": "Seuil de surface meuble (spray)",
			"min": 0.0,
			"max": 1.5,
			"step": 0.05,
			"tooltip": "Les surfaces avec un spray supérieur ou égal à ce seuil comptent comme meubles.",
		},
	},
	{
		"key": "grip/sand/loose_tail",
		"default": 0.45,
		"info": {
			"label": "Grip latéral en dérive",
			"min": 0.0,
			"max": 1.0,
			"step": 0.05,
			"tooltip": "Multiplicateur du grip latéral des roues arrière quand la dérive au gaz est active.",
		},
	},
	{
		"key": "grip/sand/tail_steer",
		"default": 0.5,
		"info": {
			"label": "Dérive : braquage mini",
			"min": 0.0,
			"max": 0.85,
			"step": 0.05,
			"tooltip": "Fraction du braquage maximal à partir de laquelle la dérive au gaz s'active.",
		},
	},
	{
		"key": "grip/sand/tail_gas",
		"default": 0.3,
		"info": {
			"label": "Dérive : gaz mini",
			"min": 0.0,
			"max": 0.75,
			"step": 0.05,
			"tooltip": "Fraction d'accélérateur à partir de laquelle la dérive au gaz s'active.",
		},
	},
	{
		"key": "grip/sand/tail_build",
		"default": 0.6,
		"info": {
			"label": "Dérive : montée",
			"min": 0.05,
			"max": 3.0,
			"step": 0.05,
			"suffix": "  s",
			"tooltip": "Temps de montée de la dérive au gaz.",
		},
	},
	{
		"key": "grip/sand/tail_gone",
		"default": 0.25,
		"info": {
			"label": "Dérive : retour",
			"min": 0.05,
			"max": 3.0,
			"step": 0.05,
			"suffix": "  s",
			"tooltip": "Temps de retour de la dérive au gaz.",
		},
	},
	{
		"key": "grip/sand/burnout_k",
		"default": 0.55,
		"info": {
			"label": "Seuil de burnout",
			"min": 0.0,
			"max": 2.0,
			"step": 0.05,
			"tooltip": "Seuil de couple au-delà duquel frein à main + gaz déclenchent un burnout.",
		},
	},
]

# --- Réglages « Véhicules & pneus » (8 clés) --------------------------------

const CAR_DEFS := [
	{
		"key": "grip/car/grip_mult",
		"default": 1.0,
		"info": {
			"label": "Grip des véhicules (×)",
			"min": 0.1,
			"max": 5.0,
			"step": 0.05,
			"tooltip": "Multiplie le grip de base de chaque véhicule (voiture 1.15, moto 1.6, chariot 1.7).",
		},
	},
	{
		"key": "grip/car/side_mult",
		"default": 1.0,
		"info": {
			"label": "Grip latéral (×)",
			"min": 0.1,
			"max": 5.0,
			"step": 0.05,
			"tooltip": "Multiplie side_grip de chaque véhicule (moto 2.5, chariot 1.8, autres 1.0).",
		},
	},
	{
		"key": "grip/car/handbrake_mult",
		"default": 1.0,
		"info": {
			"label": "Frein à main (×)",
			"min": 0.05,
			"max": 4.0,
			"step": 0.05,
			"tooltip": "Multiplie l'adhérence des roues bloquées au frein à main (0.5 d'origine).",
		},
	},
	{
		"key": "grip/car/min_grip_floor",
		"default": 0.0,
		"info": {
			"label": "Plancher de grip",
			"min": 0.0,
			"max": 2.0,
			"step": 0.01,
			"tooltip": "Grip minimal appliqué à toutes les surfaces (max avec la valeur d'origine du véhicule ; la moto garde 0.62).",
		},
	},
	{
		"key": "grip/car/dig_mode",
		"default": 0,
		"info": {
			"label": "Creusage dans le sable",
			"options": ["D'origine", "Activé", "Désactivé"],
			"tooltip": "dig_in_sand : roues motrices qui creusent et patinent à basse vitesse sur surface meuble (visuel et son).",
		},
	},
	{
		"key": "grip/car/oversteer_mode",
		"default": 0,
		"info": {
			"label": "Dérive au gaz",
			"options": ["D'origine", "Activé", "Désactivé"],
			"tooltip": "power_oversteer : dérive au gaz sur les propulsions ; D'origine = propre à chaque véhicule.",
		},
	},
	{
		"key": "grip/car/worn_loss",
		"default": 0.3,
		"info": {
			"label": "Perte grip pneu usé",
			"min": 0.0,
			"max": 0.9,
			"step": 0.05,
			"tooltip": "Grip perdu par un pneu complètement usé (0.3 = -30 %).",
		},
	},
	{
		"key": "grip/car/bare_loss",
		"default": 0.6,
		"info": {
			"label": "Perte grip jante nue",
			"min": 0.0,
			"max": 0.9,
			"step": 0.05,
			"tooltip": "Grip perdu par une roue sans pneu (0.6 = -60 %).",
		},
	},
]

# --- Regroupement des onglets 1 et 2 de la page ------------------------------
# Chaque groupe donne le titre affiché (Label MenuHeading) et ses clés, dans l'ordre.

const PAGE_GROUPS := [
	{
		"tab": "Sable & dérive",
		"groups": [
			{
				"title": "Fermeté du sable à vitesse",
				"keys": ["grip/sand/firm_from", "grip/sand/firm_at", "grip/sand/firm_again"],
			},
			{
				"title": "À l'arrêt & surfaces meubles",
				"keys": ["grip/sand/stand_grip", "grip/sand/loose_spray"],
			},
			{
				"title": "Dérive au gaz (power oversteer)",
				"keys": ["grip/sand/loose_tail", "grip/sand/tail_steer", "grip/sand/tail_gas",
					"grip/sand/tail_build", "grip/sand/tail_gone"],
			},
			{
				"title": "Burnout",
				"keys": ["grip/sand/burnout_k"],
			},
		],
	},
	{
		"tab": "Véhicules & pneus",
		"groups": [
			{
				"title": "Multiplicateurs (tous les véhicules)",
				"keys": ["grip/car/grip_mult", "grip/car/side_mult", "grip/car/handbrake_mult",
					"grip/car/min_grip_floor"],
			},
			{
				"title": "Comportement",
				"keys": ["grip/car/dig_mode", "grip/car/oversteer_mode"],
			},
			{
				"title": "Pneus",
				"keys": ["grip/car/worn_loss", "grip/car/bare_loss"],
			},
		],
	},
]

# Statiques attendues dans vehicle.gd surchargé (absentes de la table des
# constantes du script : dans la version d'origine ce sont des `const`,
# `worn_loss` et `bare_loss` étant déjà des `static var`).
const VEHICLE_STATICS: Array[String] = ["STAND_GRIP", "FIRM_FROM", "FIRM_AT", "FIRM_AGAIN",
	"LOOSE_TAIL", "LOOSE_SPRAY", "TAIL_STEER", "TAIL_GAS", "TAIL_BUILD", "TAIL_GONE",
	"BURNOUT_K", "worn_loss", "bare_loss"]

# --- État --------------------------------------------------------------------

var _setup_done := false
var _since_vehicles := 0.0
# Vrai pendant l'application initiale de _setup : les statiques Vehicle sont
# écrites, mais on ne pousse pas encore dans les réglages dev (pas encore
# synchronisés, et pas forcément définis).
var _loading := false

# Miroirs des réglages « sable » et « véhicules » (valeurs courantes, en unités
# des réglages : km/h pour firm_from/firm_at).
var _firm_from_kmh := 35.0
var _firm_at_kmh := 100.0
var _grip_mult := 1.0
var _side_mult := 1.0
var _handbrake_mult := 1.0
var _min_floor := 0.0
var _dig_mode := 0
var _oversteer_mode := 0
var _worn_loss: float = 0.3
var _bare_loss: float = 0.6


func _ready() -> void:
	# _ready() du mod : les autoloads du jeu (Settings, Menu, …) n'existent pas
	# encore. On reste actif quand l'arbre est en pause (menu) et on attend leur
	# apparition dans une coroutine différée.
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	_boot.call_deferred()


func _boot() -> void:
	if not is_inside_tree():
		return
	while get_node_or_null("/root/Settings") == null or get_node_or_null("/root/Menu") == null:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	# Une frame de plus : laisse les autoloads finir leur _ready().
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_setup()


func _process(delta: float) -> void:
	if not _setup_done:
		return
	# Les véhicules peuvent apparaître (chargement de sauvegarde, spawn) : on
	# réapplique les multiplicateurs régulièrement.
	_since_vehicles += delta
	if _since_vehicles >= VEHICLE_REFRESH:
		_since_vehicles = 0.0
		_apply_vehicles()


func _setup() -> void:
	if _setup_done:
		return
	_setup_done = true

	# Garde-fou : sans la surcharge PCK, VehicleSurfaces.KINDS est le
	# dictionnaire `const` d'origine (lecture seule) et vehicle.gd n'a pas ses
	# `static var` ; on ne définit rien et on n'ajoute rien au menu.
	if VehicleSurfaces.KINDS.is_read_only():
		ModLoader.log("Grip Menu : mod.pck manquant ou surcharge inactive — mod désactivé.", "ERROR")
		return
	var vs_script: Script = VehicleSurfaces
	var vanilla: Variant = vs_script.get("VANILLA")
	if not vanilla is Dictionary:
		ModLoader.log("Grip Menu : VehicleSurfaces.VANILLA introuvable — mod.pck incomplet, mod désactivé.", "ERROR")
		return
	if not _vehicle_override_ok():
		ModLoader.log("Grip Menu : vehicle.gd surchargé introuvable (static var FIRM_FROM, … absentes) — mod.pck incomplet, mod désactivé.", "ERROR")
		return

	_define_surface_settings(vanilla as Dictionary)
	_define_extra_settings()

	if not Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.connect(_on_setting_changed)
	if not Settings.defined.is_connected(_on_setting_defined):
		Settings.defined.connect(_on_setting_defined)

	# Applique les valeurs courantes (valeurs par défaut ou relues de settings.cfg).
	_loading = true
	for surface: String in SURFACES:
		for param: String in PARAMS:
			var key: String = _surf_key(surface, param)
			_apply(key, Settings.get_value(key))
	for d in LOOSE_DEFS:
		var key: String = str(d["key"])
		_apply(key, Settings.get_value(key))
	for d in CAR_DEFS:
		var key: String = str(d["key"])
		_apply(key, Settings.get_value(key))
	_apply_vehicles()
	_loading = false

	# Si les réglages dev des pneus existent déjà (monde chargé avant nous),
	# applique la même synchronisation que s'ils venaient d'être définis.
	if Settings.has(WORN_SETTING):
		_on_setting_defined(WORN_SETTING)
	if Settings.has(BARE_SETTING):
		_on_setting_defined(BARE_SETTING)

	_register_page()
	_since_vehicles = 0.0
	set_process(true)


func _register_page() -> void:
	# Page de réglages dans le menu Mods natif du loader (0.2.0+) ; repli sur une
	# page directe du menu pause avec un loader plus ancien.
	var builder := Callable(self, "_build_page")
	if ModLoader.has_method("register_mod_page"):
		var ok: bool = ModLoader.register_mod_page(MOD_ID, PAGE_TITLE, builder, {
			"order": PAGE_ORDER,
			"description": PAGE_DESCRIPTION,
		})
		if ok:
			return
	Menu.add_page(PAGE_ID, PAGE_TITLE, builder, PAGE_ORDER, Menu.IN_GAME)


func _define_surface_settings(vanilla: Dictionary) -> void:
	for surface: String in SURFACES:
		var defaults: Variant = vanilla.get(surface)
		var surface_defaults: Dictionary = defaults if defaults is Dictionary else {}
		var display_name: String = str(SURFACE_NAMES.get(surface, surface))
		for param: String in PARAMS:
			var param_info: Dictionary = PARAM_INFO[param]
			var info: Dictionary = {
				"label": str(param_info.get("label", param)),
				"page": SETTINGS_PAGE,
				"group": "Surface " + display_name,
				"tooltip": str(param_info.get("tooltip", "")),
				"min": float(param_info.get("min", 0.0)),
				"max": float(param_info.get("max", 1.0)),
				"step": float(param_info.get("step", 0.01)),
				"hidden": true,
			}
			Settings.define(_surf_key(surface, param), float(surface_defaults.get(param, 0.0)), info)


func _define_extra_settings() -> void:
	# Table clé → {default, info} pour les réglages « sable » et « véhicules ».
	var extras: Dictionary = {}
	for d in LOOSE_DEFS:
		extras[str(d["key"])] = d
	for d in CAR_DEFS:
		extras[str(d["key"])] = d
	# Définition dans l'ordre de la page ; le groupe est le titre affiché.
	for tab_def in PAGE_GROUPS:
		for group in tab_def["groups"]:
			var group_title: String = str(group["title"])
			for key in group["keys"]:
				var key_text: String = str(key)
				if not extras.has(key_text):
					continue
				var entry: Dictionary = extras[key_text]
				var info_data: Variant = entry.get("info")
				var info: Dictionary = (info_data as Dictionary).duplicate(true) if info_data is Dictionary else {}
				info["page"] = SETTINGS_PAGE
				info["hidden"] = true
				info["group"] = group_title
				Settings.define(key_text, entry.get("default"), info)


static func _surf_key(surface: String, param: String) -> String:
	return KEY_PREFIX + "surf/" + surface + "/" + param


static func _vehicle_override_ok() -> bool:
	# Dans vehicle.gd surchargé, les noms de VEHICLE_STATICS sont des `static var`
	# (absents de la table des constantes du script) ; dans la version d'origine
	# les réglables sont des `const`.
	var script: Script = Vehicle
	var constants: Dictionary = script.get_script_constant_map()
	for name: String in VEHICLE_STATICS:
		if constants.has(name) or script.get(name) == null:
			return false
	return true


static func _set_vehicle_static(prop: String, value: Variant) -> void:
	# Écriture dynamique via l'objet Script : dans vehicle.gd d'origine ces noms
	# sont des `const` (une assignation directe `Vehicle.FIRM_FROM = …` serait une
	# erreur de compilation tant que la surcharge PCK n'est pas active). Avec la
	# surcharge ce sont des `static var`, mises à jour exactement comme
	# `Vehicle.FIRM_FROM = …`.
	var script: Script = Vehicle
	script.set(prop, value)


# --- Application des réglages ------------------------------------------------

func _on_setting_changed(key: String, value: Variant) -> void:
	if key == WORN_SETTING:
		_adopt_tyre_loss("grip/car/worn_loss", value, _worn_loss)
	elif key == BARE_SETTING:
		_adopt_tyre_loss("grip/car/bare_loss", value, _bare_loss)
	elif key.begins_with(KEY_PREFIX):
		_apply(key, value)


func _on_setting_defined(key: String) -> void:
	# Tyres.ensure() (tld_world.gd) définit dev/tyre_* puis crée le nœud Tyres
	# dont le _ready() lit ces réglages : appelé pendant define(), on passe donc
	# avant lui.
	if key == WORN_SETTING:
		_sync_tyre_loss("grip/car/worn_loss", WORN_SETTING, _worn_loss)
	elif key == BARE_SETTING:
		_sync_tyre_loss("grip/car/bare_loss", BARE_SETTING, _bare_loss)


func _sync_tyre_loss(key: String, dev_key: String, current: float) -> void:
	if Settings.is_chosen(key):
		# Notre clé a été réglée (ou relue de settings.cfg) : sa valeur prime.
		# Push ciblé : l'autre réglage dev n'est pas touché (il a sa propre
		# synchronisation).
		_push_tyre_losses(key == "grip/car/worn_loss", key == "grip/car/bare_loss")
		return
	# Sinon on adopte la valeur du réglage dev s'il a été réglé (persisté).
	var dev_value: float = clampf(float(Settings.get_value(dev_key, current)), 0.0, TYRE_LOSS_MAX)
	if not is_equal_approx(dev_value, current):
		# Passe par _apply_car → _push_tyre_losses (qui repousse la même valeur).
		Settings.set_value(key, dev_value)


func _adopt_tyre_loss(key: String, value: Variant, current: float) -> void:
	# Le réglage dev vient de changer (curseur Developer, Tyres, reset…) : notre
	# clé suit. set_value avec une valeur identique n'émet pas changed, donc pas
	# de boucle avec _push_tyre_losses.
	var want: float = clampf(float(value), 0.0, TYRE_LOSS_MAX)
	var ours: float = clampf(float(Settings.get_value(key, current)), 0.0, TYRE_LOSS_MAX)
	if not is_equal_approx(want, current) or not is_equal_approx(ours, want):
		Settings.set_value(key, want)


func _push_tyre_losses(push_worn: bool = true, push_bare: bool = true) -> void:
	# Écriture directe (secours : monde sans nœud Tyres) puis relais vers les
	# réglages dev quand ils existent (Tyres._take_settings les relit et réécrit
	# les statiques). Ne jamais appeler set_value sur un réglage dev pas encore
	# défini (warning « not defined (stored anyway) ») : d'où le test has().
	# push_worn / push_bare permettent de ne relayer que la clé qui a changé.
	Vehicle.worn_loss = _worn_loss
	Vehicle.bare_loss = _bare_loss
	if _loading:
		return
	if push_worn and Settings.has(WORN_SETTING):
		Settings.set_value(WORN_SETTING, _worn_loss)
	if push_bare and Settings.has(BARE_SETTING):
		Settings.set_value(BARE_SETTING, _bare_loss)


func _apply(key: String, value: Variant) -> void:
	if value == null or not key.begins_with(KEY_PREFIX):
		return
	if key.begins_with("grip/surf/"):
		var parts: PackedStringArray = key.split("/")
		if parts.size() == 4 and SURFACES.has(parts[2]) and PARAMS.has(parts[3]):
			# info() renvoie la référence mutable du dictionnaire de la surface.
			var table: Dictionary = VehicleSurfaces.info(parts[2])
			table[parts[3]] = float(value)
		return
	if key.begins_with("grip/sand/"):
		_apply_sand(key.trim_prefix("grip/sand/"), value)
	elif key.begins_with("grip/car/"):
		_apply_car(key.trim_prefix("grip/car/"), value)


func _apply_sand(name: String, value: Variant) -> void:
	match name:
		"firm_from":
			_firm_from_kmh = float(value)
			_update_firm_speeds()
		"firm_at":
			_firm_at_kmh = float(value)
			_update_firm_speeds()
		"firm_again":
			_set_vehicle_static("FIRM_AGAIN", float(value))
		"stand_grip":
			_set_vehicle_static("STAND_GRIP", float(value))
		"loose_spray":
			_set_vehicle_static("LOOSE_SPRAY", float(value))
		"loose_tail":
			_set_vehicle_static("LOOSE_TAIL", float(value))
		"tail_steer":
			_set_vehicle_static("TAIL_STEER", Vector2(float(value), maxf(0.9, float(value) + 0.05)))
		"tail_gas":
			_set_vehicle_static("TAIL_GAS", Vector2(float(value), maxf(0.8, float(value) + 0.05)))
		"tail_build":
			_set_vehicle_static("TAIL_BUILD", float(value))
		"tail_gone":
			_set_vehicle_static("TAIL_GONE", float(value))
		"burnout_k":
			_set_vehicle_static("BURNOUT_K", float(value))


func _update_firm_speeds() -> void:
	# FIRM_AT doit rester strictement supérieur à FIRM_FROM (division dans
	# Vehicle._wheels) : au moins 1 km/h d'écart.
	_set_vehicle_static("FIRM_FROM", maxf(_firm_from_kmh, 0.0) / 3.6)
	_set_vehicle_static("FIRM_AT", maxf(_firm_at_kmh, _firm_from_kmh + 1.0) / 3.6)


func _apply_car(name: String, value: Variant) -> void:
	match name:
		"grip_mult":
			_grip_mult = float(value)
			_apply_vehicles()
		"side_mult":
			_side_mult = float(value)
			_apply_vehicles()
		"handbrake_mult":
			_handbrake_mult = float(value)
			_apply_vehicles()
		"min_grip_floor":
			_min_floor = float(value)
			_apply_vehicles()
		"dig_mode":
			_dig_mode = clampi(int(value), 0, 2)
			_apply_vehicles()
		"oversteer_mode":
			_oversteer_mode = clampi(int(value), 0, 2)
			_apply_vehicles()
		"worn_loss":
			_worn_loss = clampf(float(value), 0.0, TYRE_LOSS_MAX)
			_push_tyre_losses(true, false)
		"bare_loss":
			_bare_loss = clampf(float(value), 0.0, TYRE_LOSS_MAX)
			_push_tyre_losses(false, true)


func _apply_vehicles() -> void:
	if not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group(&"vehicle"):
		var v: Node = node as Node
		if v == null or not is_instance_valid(v):
			continue
		if v.get("grip") == null:
			continue
		if not v.has_meta(&"grip_menu_base"):
			# Valeurs d'origine de l'instance, mémorisées une seule fois.
			v.set_meta(&"grip_menu_base", {
				"grip": float(v.get("grip")),
				"side_grip": float(v.get("side_grip")),
				"handbrake_grip": float(v.get("handbrake_grip")),
				"min_ground_grip": float(v.get("min_ground_grip")),
				"dig_in_sand": bool(v.get("dig_in_sand")),
				"power_oversteer": bool(v.get("power_oversteer")),
			})
		var base: Dictionary = v.get_meta(&"grip_menu_base")
		_set_prop_float(v, &"grip", float(base["grip"]) * _grip_mult)
		_set_prop_float(v, &"side_grip", float(base["side_grip"]) * _side_mult)
		_set_prop_float(v, &"handbrake_grip", float(base["handbrake_grip"]) * _handbrake_mult)
		_set_prop_float(v, &"min_ground_grip", maxf(float(base["min_ground_grip"]), _min_floor))
		var dig: bool = bool(base["dig_in_sand"]) if _dig_mode == 0 else _dig_mode == 1
		_set_prop_bool(v, &"dig_in_sand", dig)
		var oversteer: bool = bool(base["power_oversteer"]) if _oversteer_mode == 0 else _oversteer_mode == 1
		_set_prop_bool(v, &"power_oversteer", oversteer)


static func _set_prop_float(v: Node, prop: StringName, want: float) -> void:
	var cur: Variant = v.get(prop)
	if (cur is float or cur is int) and is_equal_approx(float(cur), want):
		return
	v.set(prop, want)


static func _set_prop_bool(v: Node, prop: StringName, want: bool) -> void:
	var cur: Variant = v.get(prop)
	if cur is bool and bool(cur) == want:
		return
	v.set(prop, want)


# --- Page du menu ------------------------------------------------------------

func _build_page() -> Control:
	return GripPage.new()


class GripPage extends VBoxContainer:
	## Page « Grip & surfaces » du menu pause : trois onglets (Surfaces, Sable &
	## dérive, Véhicules & pneus) et un pied de page avec réinitialisation
	## (double clic dans les 3 s). Chaque appel du builder crée une page autonome.

	const CONFIRM_TIME := 3.0
	const RESET_TEXT := "Réinitialiser Grip"
	const CONFIRM_TEXT := "Confirmer la réinitialisation ?"
	const HINT_SURFACES := "Grip = adhérence · Latéral = virages · Patinage = grip restant en wheelspin · Roulement = frein moteur · Projection = poussière (≥ 0.3 : surface meuble)."
	const HINT_FOOTER := "Appliqué immédiatement · sauvegardé dans settings.cfg"

	var _surface: String = DEFAULT_SURFACE
	var _tabs: TabContainer
	var _choice: OptionButton
	var _surface_rows_box: VBoxContainer
	var _surface_rows: Array = []
	var _fixed_rows: Array = []
	var _reset_button: Button
	var _confirm_left := 0.0

	func _init() -> void:
		name = "GripPage"
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		process_mode = Node.PROCESS_MODE_ALWAYS
		_tabs = TabContainer.new()
		_tabs.name = "Tabs"
		_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_child(_tabs)
		_build_surfaces_tab()
		_build_group_tab("LooseScroll", 0)
		_build_group_tab("VehicleScroll", 1)
		_build_footer()

	func _ready() -> void:
		if not Settings.changed.is_connected(_on_settings_changed):
			Settings.changed.connect(_on_settings_changed)

	func _process(delta: float) -> void:
		if _confirm_left > 0.0:
			_confirm_left -= delta
			if _confirm_left <= 0.0:
				_set_confirm(false)

	# --- Construction ---

	func _build_surfaces_tab() -> void:
		var scroll: ScrollContainer = _make_scroll("SurfacesScroll")
		var rows: VBoxContainer = _make_rows()
		scroll.add_child(rows)

		rows.add_child(_make_hint(HINT_SURFACES))

		var chooser: HBoxContainer = HBoxContainer.new()
		var label: Label = Label.new()
		label.text = "Surface"
		chooser.add_child(label)
		_choice = OptionButton.new()
		_choice.name = "SurfaceChoice"
		for surface: String in SURFACES:
			_choice.add_item(str(SURFACE_NAMES.get(surface, surface)))
		_surface = DEFAULT_SURFACE
		_choice.select(maxi(SURFACES.find(_surface), 0))
		_choice.item_selected.connect(_on_surface_selected)
		chooser.add_child(_choice)
		rows.add_child(chooser)

		_surface_rows_box = VBoxContainer.new()
		_surface_rows_box.name = "SurfaceRows"
		_surface_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rows.add_child(_surface_rows_box)
		_rebuild_surface_rows()

		_tabs.add_child(scroll)
		_tabs.set_tab_title(_tabs.get_tab_count() - 1, "Surfaces")

	func _build_group_tab(scroll_name: String, tab_index: int) -> void:
		var tab_def: Dictionary = PAGE_GROUPS[tab_index]
		var scroll: ScrollContainer = _make_scroll(scroll_name)
		var rows: VBoxContainer = _make_rows()
		scroll.add_child(rows)
		for group in tab_def["groups"]:
			var heading: Label = Label.new()
			heading.theme_type_variation = &"MenuHeading"
			heading.text = str(group["title"])
			rows.add_child(heading)
			for key in group["keys"]:
				var key_text: String = str(key)
				var def: SettingDef = Settings.get_def(key_text)
				if def == null:
					continue
				var row = SettingRow.new(def)
				_fixed_rows.append(row)
				rows.add_child(row)
		_tabs.add_child(scroll)
		_tabs.set_tab_title(_tabs.get_tab_count() - 1, str(tab_def["tab"]))

	func _build_footer() -> void:
		var footer: HBoxContainer = HBoxContainer.new()
		footer.name = "Footer"
		add_child(footer)
		_reset_button = Button.new()
		_reset_button.name = "ResetButton"
		_reset_button.text = RESET_TEXT
		_reset_button.pressed.connect(_on_reset_pressed)
		footer.add_child(_reset_button)
		var spacer: Control = Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		footer.add_child(spacer)
		var hint: Label = _make_hint(HINT_FOOTER)
		hint.autowrap_mode = TextServer.AUTOWRAP_OFF
		hint.size_flags_horizontal = Control.SIZE_SHRINK_END
		hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		footer.add_child(hint)

	func _make_scroll(scroll_name: String) -> ScrollContainer:
		var scroll: ScrollContainer = ScrollContainer.new()
		scroll.name = scroll_name
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = true
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		return scroll

	func _make_rows() -> VBoxContainer:
		var rows: VBoxContainer = VBoxContainer.new()
		rows.name = "Rows"
		rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return rows

	func _make_hint(text: String) -> Label:
		var hint: Label = Label.new()
		hint.theme_type_variation = &"MenuHint"
		hint.text = text
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return hint

	# --- Surfaces ---

	func _on_surface_selected(index: int) -> void:
		if index < 0 or index >= SURFACES.size():
			return
		_surface = SURFACES[index]
		_rebuild_surface_rows()

	func _rebuild_surface_rows() -> void:
		for row in _surface_rows:
			if is_instance_valid(row):
				if row.get_parent() == _surface_rows_box:
					_surface_rows_box.remove_child(row)
				row.queue_free()
		_surface_rows.clear()
		for param: String in PARAMS:
			var key: String = KEY_PREFIX + "surf/" + _surface + "/" + param
			var def: SettingDef = Settings.get_def(key)
			if def == null:
				continue
			var row = SettingRow.new(def)
			_surface_rows.append(row)
			_surface_rows_box.add_child(row)

	# --- Réinitialisation ---

	func _on_reset_pressed() -> void:
		if _confirm_left > 0.0:
			_reset_all()
			_set_confirm(false)
		else:
			_set_confirm(true)

	func _set_confirm(confirming: bool) -> void:
		_confirm_left = CONFIRM_TIME if confirming else 0.0
		_reset_button.text = CONFIRM_TEXT if confirming else RESET_TEXT

	func _reset_all() -> void:
		for surface: String in SURFACES:
			for param: String in PARAMS:
				Settings.reset(KEY_PREFIX + "surf/" + surface + "/" + param)
		for d in LOOSE_DEFS:
			Settings.reset(str(d["key"]))
		for d in CAR_DEFS:
			Settings.reset(str(d["key"]))

	# --- Mise à jour des lignes ---

	func _on_settings_changed(key: String, value: Variant) -> void:
		for row in _surface_rows:
			if is_instance_valid(row) and row.def.key == key:
				row.update(value)
				return
		for row in _fixed_rows:
			if is_instance_valid(row) and row.def.key == key:
				row.update(value)
				return