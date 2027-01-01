# Rocket Uzi

Mod pour **The Long Drive** (Godot 4.8) via **TLD Vibe-Loader** : un Uzi automatique qui tire des roquettes explosives.

Version actuelle : **1.1.0** — compatible avec la mise à jour du jeu du **31/12/2026** : la
surcharge `tld_firearm.gd` est resynchronisée sur les nouvelles sources du jeu (catalogue `Data.GUNS`
de `tld_gun_values.gd`, nouveaux champs `show_gun`/`_sounds`/`_w` du jeu conservés).

## Présentation

- Arme automatique tiree au clic gauche (une roquette par appui, cadence minimale 0,25 s), 30 roquettes par chargeur.
- Munitions : les chargeurs `geppityu_ammo` du jeu (type de munition 4), pris en charge par la surcharge de `tld_firearm.gd`.
- Chaque roquette est un vrai projectile rapide (55 m/s, 4 s de vie) avec mesh, flamme, lumiere et trainee de fumee ; elle explose au premier impact ou en fin de vie.
- Explosion : rayon 5 m, degats 300 avec attenuation selon la distance ; casse les vitres et les objets cassables, projette les objets et vehicules (RigidBody3D), tue ou blesse les creatures (les plus robustes comme le Wheelborg sont achevees). Aucun degat ni poussee sur le joueur local ni sur l'arme tenue.
- Apparition : sur la table de la maison de depart, l'arme chargee (30 roquettes dans le chargeur) et 2 chargeurs pleins de rechange, une seule fois par sauvegarde. Les sauvegardes existantes recoivent l'equipement a la premiere ouverture ; une fois ramasse, il est sauvegarde comme n'importe quel objet.

## Contrôles

| Action | Touche |
|---|---|
| Ramasser l'arme | Interagir (comme tout objet) |
| Équiper / ranger | Tab (emplacement d'arme tenue) |
| Tirer | Clic gauche (maintenir pour un tir automatique) |
| Recharger | Viser un chargeur au sol et appuyer sur **R** (le chargeur vide tombe au sol) |
| Recharger sans viser | **R** si un chargeur plein se trouve dans une case de l'inventaire (HUD) |

## Fichiers et surcharge

Le PCK (`mod.pck`) embarque :

| Chemin `res://` | Rôle |
|---|---|
| `addons/tld_items/tld_firearm.gd` | **Seul fichier de jeu surcharge** : prise en charge du type d'arme `rocket_uzi` (schema `RocketData.WEAPON`, rechargement par chargeur, branche de tir `_fire_rocket`). |
| `addons/rocket_uzi/rocket_uzi_data.gd` | Constantes, schema `WEAPON`, liste des objets de depart. |
| `addons/rocket_uzi/rocket_uzi_rocket.gd` | Projectile, collision, explosion (degats, propulsion, vitres). |
| `addons/rocket_uzi/rocket_uzi_blast.gd` | Effets jetables de l'explosion (boule de feu, lumiere, particules, son). |
| `assets/items/pickupable/firearm/rocket_uzi/rocket_uzi.tscn` | Scene de l'item (visuels, marqueurs `Recoil/S`, `Recoil/MagPos`, `Recoil/Magazine`, `RHPos`, `LHPos`, `LHPosR`). |

`main.gd` (hors PCK) ajoute l'arme et les deux chargeurs dans le repere `StartItems` via l'API `tld_things` (`fresh` + `add`, cle `RocketUziStart`), sans surcharger `tld_start_items.gd`.

Ordre de chargement : 30 (après Attach Everything 20 et Grip Menu 15) ; aucun fichier qu'ils surchargent n'est modifie.

## Installation

1. Copier le dossier `rocket_uzi` (avec `mod.json`, `main.gd` et `mod.pck`) dans `%APPDATA%\TLD\mods\`.
2. Lancer le jeu via TLD Vibe-Loader (ou installer le mod avec le manager).
3. Vérifier dans le journal (`user://logs/mod_loader.log`) la ligne `Rocket Uzi: arme + chargeurs ajoutes dans la maison de depart`.

Pour reconstruire le PCK après modification des sources :

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<loader>\tools\pack_mod.ps1" ^
  -Src "<mod>\src" -Out "<mod>\mod.pck"
```

## Limites

- Pas de synchronisation multijoueur des roquettes ni des explosions pour les autres clients (les dégâts et effets ne sont calculés que côté joueur courant / hôte) ; les objets de départ sont en revanche ajoutés par l'hôte via `tld_things`.
- Les positions de depart sur la table sont reglables dans `rocket_uzi_data.gd` (`start_items()`) si la table ou la maison change.
- Retirer le mod laisse les objets Rocket Uzi orphelins dans les anciennes sauvegardes (ils ne s'equipent plus et ne se rechargent plus).
- Les réglages de portée, cadence, rayon et dégâts sont des constantes de `rocket_uzi_data.gd` (pas de page de réglages).

## Crédits

- *The Long Drive* (Ryabinin Andrey / Genesz) pour le jeu et ses scripts.
- TLD Vibe-Loader pour le chargeur de mods.
- Idée et portage : Chris.

## Historique

- **1.1.0 (01/01/2027)** — compatible avec la mise à jour du jeu du 31/12/2026 : `tld_firearm.gd`
  refusionné à 3 voies sur les sources du nouveau jeu (`tld_gun_values.gd` / `Data.GUNS` à la place
  de `tld_firearms_data.gd`, `RocketData.WEAPON` et `RocketData.SOUNDS` conservés), PCK recompilé,
  validé en test isolé (0 erreur, mod chargé, chargement terminé).
- **1.0.0 (28/12/2026)** — version initiale.