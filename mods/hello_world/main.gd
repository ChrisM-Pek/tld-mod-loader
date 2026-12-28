extends Node
## Mod d'exemple "Hello World" pour The Long Drive (Godot 4.8), pour TLD Vibe-Loader.
## Mod en GDScript pur, sans PCK : mod.json + main.gd suffisent.
## Le loader instancie ce script et l'ajoute sous l'autoload ModLoader ;
## son _ready() s'execute AVANT les autoloads du jeu et avant la scene principale.

const MOD_ID := "hello_world"

# Recu dans mod_loaded() pendant l'initialisation du loader (avant _ready()).
var _info_chargement: Dictionary = {}


func _ready() -> void:
	# Le nom global ModLoader est disponible ici (pas dans _init() ni dans mod_loaded()).
	ModLoader.log("[hello_world] _ready() : le mod tourne avant les autoloads du jeu (TLD Vibe-Loader).")
	# On relit notre propre fiche mod.json via l'API du loader.
	var info: Dictionary = ModLoader.get_mod(MOD_ID)
	var nom_mod: String = str(info.get("name", "Hello World"))
	var version_mod: String = str(info.get("version", "?"))
	ModLoader.log("[hello_world] get_mod('%s') -> %s v%s" % [MOD_ID, nom_mod, version_mod])
	if not _info_chargement.is_empty():
		ModLoader.log("[hello_world] mod_loaded() avait recu : %s v%s" % [str(_info_chargement.get("name", "?")), str(_info_chargement.get("version", "?"))])

	# Preuve de chargement : un petit fichier marqueur dans user://mods/hello_world/.
	var chemin: String = "user://mods/hello_world/loaded_marker.txt"
	var contenu: String = "date=%s\nmoteur=%s\nmod=%s\nversion=%s\n" % [
		Time.get_datetime_string_from_system(false, true),
		str(Engine.get_version_info().get("string", "inconnue")),
		nom_mod,
		version_mod,
	]
	var fichier: FileAccess = FileAccess.open(chemin, FileAccess.WRITE)
	if fichier != null:
		fichier.store_string(contenu)
		fichier.close()
		ModLoader.log("[hello_world] marqueur ecrit : %s" % ProjectSettings.globalize_path(chemin))
	else:
		ModLoader.log("[hello_world] impossible d'ecrire %s (erreur %d)" % [chemin, FileAccess.get_open_error()], "WARN")


func mod_loaded(info: Dictionary) -> void:
	# Hook optionnel appele par le loader pendant son _init(), juste apres l'ajout du noeud.
	# Le nom global ModLoader n'existe pas encore ici : on garde l'info pour _ready() et on utilise print().
	_info_chargement = info
	print("[hello_world] mod_loaded() recu : %s v%s" % [str(info.get("name", "?")), str(info.get("version", "?"))])
