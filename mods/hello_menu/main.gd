extends Node
## Hello Menu — mod pour TLD Vibe-Loader (The Long Drive, Godot 4.8).
##
## Affiche « Hello World » dans le menu principal du jeu, juste sous le titre
## « The Long Drive » (en haut à droite), avec le même style orange que celui-ci.
##
## Comment ça marche :
##  - le menu du jeu est l'autoload `Menu` (addons/alapok_menu/menu.gd) ;
##  - son interface est le Control `Menu.layout`, construit au premier affichage ;
##  - `Menu.opened` / `Menu.closed` / `Menu.page_changed` préviennent des
##    changements, et `_process` sert de filet de sécurité ;
##  - on est dans le menu principal quand `Menu.is_open()` et `Menu.is_main_menu()`
##    sont vrais et qu'aucune sous-page (Réglages, etc.) n'est ouverte
##    (`Menu.current_page() == ""`).
## Le mod ne modifie aucun fichier du jeu : il ajoute simplement un Label.

const HELLO_TEXT := "Hello World"
const LABEL_NAME := "VibeHelloWorld"
const FONT_SIZE := 30
# Mêmes couleurs que le titre « The Long Drive » (tld_menu_style.gd).
const COLOR_FILL := Color(0.92, 0.42, 0.06)
const COLOR_OUTLINE := Color(0.35, 0.12, 0.0, 0.8)
const OUTLINE_SIZE := 5

var _label: Label = null


func _ready() -> void:
	# Le menu peut mettre l'arbre en pause : on reste actif malgré tout.
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not Menu.opened.is_connected(_on_menu_changed):
		Menu.opened.connect(_on_menu_changed)
	if not Menu.closed.is_connected(_on_menu_changed):
		Menu.closed.connect(_on_menu_changed)
	if not Menu.page_changed.is_connected(_on_menu_page_changed):
		Menu.page_changed.connect(_on_menu_page_changed)
	_sync()


func _process(_delta: float) -> void:
	# Filet de sécurité peu coûteux : réaccorde l'étiquette à l'état réel du menu.
	_sync()


func _on_menu_changed() -> void:
	_sync()


func _on_menu_page_changed(_page: String) -> void:
	_sync()


func _sync() -> void:
	var show_it: bool = Menu.is_open() and Menu.is_main_menu() and Menu.current_page() == ""
	if show_it:
		var layout: Control = Menu.layout
		if layout == null or not is_instance_valid(layout):
			return
		if _label == null or not is_instance_valid(_label) or _label.get_parent() != layout:
			_label = layout.get_node_or_null(LABEL_NAME) as Label
			if _label == null:
				_label = _make_label()
				layout.add_child(_label)
				_place_label(_label)
			_label.text = HELLO_TEXT
			_label.visible = true
		elif _label != null and is_instance_valid(_label):
			_label.visible = false


func _make_label() -> Label:
	var label := Label.new()
	label.name = LABEL_NAME
	label.text = HELLO_TEXT
	# Texte non interactif : les clics passent au menu en dessous.
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Style repris de « The Long Drive » (tld_menu_style.gd : TldName).
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", COLOR_FILL)
	label.add_theme_color_override("font_outline_color", COLOR_OUTLINE)
	label.add_theme_constant_override("outline_size", OUTLINE_SIZE)
	return label


func _place_label(label: Label) -> void:
	# Même largeur et même alignement que le titre, une ligne en dessous
	# (le titre TldName occupe offset_top 10 → offset_bottom 54).
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	label.offset_left = -520.0
	label.offset_right = -18.0
	label.offset_top = 54.0
	label.offset_bottom = 98.0
