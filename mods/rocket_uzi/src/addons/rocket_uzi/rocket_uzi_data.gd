extends RefCounted
## Rocket Uzi (mod) - donnees partagees.
## Constantes de l'arme, schema WEAPON lu par tld_firearm.gd (surcharge), objets
## ajoutes dans la maison de depart. Aucun etat mutable ici : start_items()
## renvoie des dictionnaires neufs a chaque appel.

const KIND := "rocket_uzi"
const SCENE := "res://assets/items/pickupable/firearm/rocket_uzi/rocket_uzi.tscn"
const MAG_SCENE := "res://assets/items/pickupable/ammo/geppityu_ammo/geppityu_ammo.tscn"
const START_KEY := "RocketUziStart"
const MAG_ROUNDS := 30

# Roquette et explosion.
const ROCKET_SPEED := 55.0
const ROCKET_LIFETIME := 4.0
const LAUNCH_OFFSET := 0.5
const BLAST_RADIUS := 5.0
const BLAST_DAMAGE := 300.0
const BLAST_SHOT_DAMAGE := 12.0
const BLAST_SHOT_KNOCK := 6.0
const BLAST_FORCE := 5200.0
const BLAST_MAX_SPEED := 22.0
const BLAST_GLASS_RADIUS := 1.5
const BLAST_UP := 0.3

const BLAST_SOUND := "res://assets/shared/sounds/explosiob.ogg"

const SND := "res://assets/items/pickupable/firearm/_shared/"
const SOUNDS := {
	shot = "res://assets/items/pickupable/firearm/_shared/shotgunsound.ogg",
	open = SND + "bbgun_open.ogg",
	open_end = SND + "bbgun_close.ogg",
	close = SND + "bbgun_close.ogg",
	move = SND + "bbgun_move.ogg",
	reload = SND + "bbgun_reload.ogg",
}

# Schema complet attendu par tld_firearm.gd (memes cles que "geppityu" dans
# tld_firearms_data.gd, plus "mag_swap" et "rocket" qui activent le rechargement
# par chargeur et le tir de roquette). Les noeuds cites existent dans
# rocket_uzi.tscn : Recoil (racine visuelle), Recoil/S (bouche), Recoil/MagPos,
# Recoil/Magazine ; RHPos, LHPos et LHPosR sont cherches sous la racine.
const WEAPON := {
	"kind": "rocket_uzi",
	"mass": 3.0,
	"shot_count": 1,
	"spread": 0.0,
	"shoot": ["eq", 0.0, 0.0],
	"reload": ["eq", 0.0, 0.0],
	"fr_speed": -0.01,
	"breaks": false,
	"use_x": false,
	"use_y": false,
	"automatic": true,
	"min_shoot_time": 0.25,
	"audio": 1.0,
	"barrels": [],
	"moving": [],
	"triggers": [],
	"trigger_triggers": [],
	"cond": [],
	"recoil": ["Recoil", [0.0, 0.008, -0.055], [-4.0, 0.0, 0.0], 0.24,
		[[0.0, 0.0, 4.0, 4.0], [0.25, 1.0, 0.0, 0.0], [0.75, 0.0, 0.0, 0.0], [1.0, 0.0, 0.0, 0.0]]],
	"muzzle": "Recoil/S",
	"ammo_max": 30,
	"ammo_type": 4,
	"ammo_item": "geppityu_ammo",
	"flash_time": 0.15,
	"mag": "Recoil/Magazine",
	"mag_pos": "Recoil/MagPos",
	"mag_swap": true,
	"rocket": true,
	"bullets": [],
}

# Objets a ajouter dans la maison de depart (repere StartItems). rot en degres
# (euler X, Y, Z). meta = metadonnees du RigidBody3D cree par tld_things.
# Plateau de la table de cuisine : x -0.45..0.45, z -2.45..-3.85, dessus y=0.865
# (repere StartItems). Le fusil est couche sur le flanc, profil visible de face
# depuis le point d'apparition : canon vers la gauche, crosse/chargeur vers
# l'avant de la table (x local -0.39..0.24, z -3.26..-2.94), les deux chargeurs
# de rechange a sa droite.
static func start_items() -> Array:
	return [
		{
			"id": "RocketUzi",
			"scene": SCENE,
			"pos": Vector3(0.02, 1.03, -3.16),
			"rot": Vector3(0.0, 90.0, 90.0),
			"meta": {"fa_mag": true, "fa_ammo": MAG_ROUNDS, "fa_cond_ammo": MAG_ROUNDS},
		},
		{
			"id": "RocketUziMag_1",
			"scene": MAG_SCENE,
			"pos": Vector3(0.34, 1.02, -2.82),
			"rot": Vector3(0.0, 25.0, 0.0),
			"meta": {"fa_rounds": MAG_ROUNDS},
		},
		{
			"id": "RocketUziMag_2",
			"scene": MAG_SCENE,
			"pos": Vector3(0.35, 1.02, -3.42),
			"rot": Vector3(0.0, -40.0, 0.0),
			"meta": {"fa_rounds": MAG_ROUNDS},
		},
	]
