# Grip Menu — documentation technique

> **Mise à jour 01/01/2027** : le mod passe en version **1.2.0** pour suivre la mise à jour du jeu du
> 31/12/2026 (PCK de jeu `2026/12/31`) : `vehicle.gd` et `vehicle_surfaces.gd` ont été refusionnés
> sur les nouvelles sources du jeu (aucun changement de fonctionnalité). La documentation ci-dessous
> décrit la version 1.1.0 (jeu du 25/12/2026) ; les renvois `fichier:ligne` s'entendent sur les
> sources décompilées de cette date (`E:\godot\work\game-src`). Voir `mods\grip_menu\README.md`.

> Mod **Grip Menu** (`mods/grip_menu/`, id `grip_menu`, version 1.1.0, `load_order: 15`) pour
> **TLD Vibe-Loader**, sur *The Long Drive* (Godot 4.8, PCK de jeu `2026/12/25`). Ce document décrit
> ce que le mod surcharge, la page « Grip & surfaces » du menu Mods du loader, les mécanismes de physique
> concernés, les 79 clés de réglage (défauts, bornes, pas), la persistance, le relais de l'usure des
> pneus et les limites. Rédigé et vérifié le 28/12/2026 d'après les fichiers réels du mod (`mod.json`,
> `main.gd` final après le correctif pneus, `mod.pck`, `src/`) et les scripts décompilés du jeu
> (`E:\godot\work\game-src`, renvois `fichier:ligne` relatifs à `res://`, voir
> `docs/game-architecture.md`), puis mis à jour après la passe de test. Le rapport de test en jeu
> est `docs/grip-menu-test.md`.

---

## 1. Vue d'ensemble

Grip Menu règle **à chaud** (sans redémarrage ni rechargement de partie) le comportement des
surfaces et des véhicules de *The Long Drive* depuis une page enregistrée dans le menu **Mods**
natif du loader (menu principal et menu pause). Il combine deux pièces :

1. **`mod.pck`** (surcharge de deux scripts du jeu, montée au démarrage par le loader) : la table
   des surfaces et les constantes de glisse du véhicule deviennent modifiables à l'exécution.
2. **`main.gd`** (script d'entrée GDScript pur) : attend les autoloads `Settings` et `Menu`, vérifie
   que la surcharge PCK est active, définit **79 réglages cachés** sous le préfixe `grip/`
   (persistés dans `%APPDATA%\TLD\settings.cfg`), les applique immédiatement (y compris l'usure
   des pneus, relayée vers les réglages `dev/tyre_*` du jeu), et enregistre la page **« Grip &
   surfaces »** dans le menu Mods natif via `ModLoader.register_mod_page("grip_menu", "Grip &
   surfaces", builder, {order = 15, description = …})` (repli pour un loader 0.1.0 :
   `Menu.add_page("grip", "Grip & surfaces", builder, 15, Menu.IN_GAME)`, page directe du menu
   pause).

```
mods\grip_menu\
├─ mod.json
├─ main.gd
├─ mod.pck
├─ README.md
└─ src\addons\alapok_vehicle\
   ├─ vehicle_surfaces.gd
   └─ vehicle.gd
```

| Fichier | Rôle | Taille (28/12/2026) |
|---|---|---|
| `mod.json` | Manifeste : `name` `Grip Menu`, `version` `1.1.0`, `author` `Chris`, `enabled` `true`, `load_order` `15`, `entry` `main.gd`, pas de clé `pck` (le `mod.pck` à la racine est monté automatiquement). | 585 octets |
| `main.gd` | Script d'entrée : garde-fou, définitions `Settings`, application à chaud, relais de l'usure des pneus vers `dev/tyre_*`, page du menu Mods (`GripPage`, enregistrée par `ModLoader.register_mod_page`, repli `Menu.add_page`). UTF-8 sans BOM, fins de ligne LF, tabulations. | 32 228 octets (973 lignes) |
| `mod.pck` | Surcharge compilée (`.gdc` + `.gd.remap`) de `vehicle_surfaces.gd` et `vehicle.gd`. | 106 764 octets |
| `src\addons\alapok_vehicle\vehicle_surfaces.gd` | Source de la surcharge (table `VANILLA` + `static var KINDS`). | 2 153 octets |
| `src\addons\alapok_vehicle\vehicle.gd` | Source de la surcharge (13 `const` → `static var`). | 108 425 octets |
| `README.md` | Mode d'emploi pour l'utilisateur. | — |

---

## 2. Ce que surcharge le PCK

Le PCK contient **quatre fichiers** (`gdre_tools.exe --headless --list-files=mod.pck`) :

```
res://addons/alapok_vehicle/vehicle.gd.remap
res://addons/alapok_vehicle/vehicle.gdc
res://addons/alapok_vehicle/vehicle_surfaces.gd.remap
res://addons/alapok_vehicle/vehicle_surfaces.gdc
```

Il remplace donc exactement deux scripts du jeu, et rien d'autre.

### 2.1 `res://addons/alapok_vehicle/vehicle_surfaces.gd`

Écart avec la version d'origine (`work/game-src/addons/alapok_vehicle/vehicle_surfaces.gd`) :

- deux lignes de commentaire d'en-tête ;
- la table d'origine est renommée `const VANILLA` (même contenu, en lecture seule) ;
- ajout de `static var KINDS := {}` et de `static func _static_init()` qui exécute
  `KINDS = VANILLA.duplicate(true)` au chargement du script.

`DEFAULT` (`"concrete"`), `LAYERS`, `info(kind)` (`KINDS.get(kind, KINDS[DEFAULT])`) et
`at(collider, pos, tree)` sont **inchangés** : `info()` renvoie désormais la référence directe du
dictionnaire mutable de `KINDS`, ce qui permet au mod d'écrire `grip`, `side`, `spin`, `roll`,
`spray` sans recharger le script. Le jeu relit `VehicleSurfaces.info(w.surface)` à chaque tick
physique pour chaque roue en contact (`vehicle.gd:2102`) : une modification de `KINDS` s'applique
donc **immédiatement** à la physique. `at()`, lui, est mis en cache 0,15 s par roue
(`vehicle.gd:2097-2101`).

Table `VANILLA` d'origine (les 12 surfaces et leurs 5 paramètres) :

| Surface | `grip` | `side` | `spin` | `roll` | `spray` | Nom affiché dans le menu |
|---|---|---|---|---|---|---|
| `asphalt` | 1.0 | 1.0 | 0.95 | 0.0 | 0.0 | Asphalte |
| `concrete` | 0.95 | 1.0 | 0.95 | 0.0 | 0.0 | Béton |
| `wood` | 0.8 | 1.0 | 0.925 | 0.0 | 0.0 | Bois |
| `metal` | 0.7 | 1.0 | 0.9 | 0.0 | 0.0 | Métal |
| `rock` | 0.85 | 1.0 | 0.925 | 0.0 | 0.1 | Roche |
| `gravel` | 0.66 | 0.9 | 0.875 | 0.02 | 0.6 | Gravier |
| `dirt` | 0.7 | 0.92 | 0.875 | 0.015 | 0.5 | Terre |
| `grass` | 0.6 | 0.9 | 0.85 | 0.015 | 0.3 | Herbe |
| `sand` | 0.36 | 1.2 | 0.93 | 0.035 | 1.0 | Sable |
| `mud` | 0.34 | 0.8 | 0.8 | 0.07 | 0.8 | Boue |
| `snow` | 0.3 | 0.85 | 0.825 | 0.035 | 0.7 | Neige |
| `ice` | 0.1 | 1.0 | 0.9 | 0.0 | 0.0 | Glace |

### 2.2 `res://addons/alapok_vehicle/vehicle.gd`

Écart avec la version d'origine (`work/game-src/addons/alapok_vehicle/vehicle.gd`, 3 858 lignes) :
deux lignes de commentaire d'en-tête et **13 constantes passées de `const` à `static var`**, mêmes
noms et mêmes valeurs (2 lignes de plus, 3 860 lignes ; aucune autre différence). `worn_loss` (0.3)
et `bare_loss` (0.6) étaient déjà des `static var` dans la version d'origine
(`vehicle.gd:233,235`) : elles ne figurent pas dans le diff.

| `static var` | Valeur d'origine | Ligne d'origine | Rôle | Réglable depuis le menu ? |
|---|---|---|---|---|
| `STAND_GAIN` | `0.3` | 59 | Gain d'adhérence à l'arrêt (maintien latéral et freinage à l'arrêt). | Non |
| `STAND_GRIP` | `0.9` | 88 | Grip minimal retenu à l'arrêt (`max(sf.grip, STAND_GRIP)`). | Oui — `grip/sand/stand_grip` |
| `FIRM_GROUNDS` | `["sand"]` | 94 | Surfaces concernées par la fermeté à vitesse. | Non |
| `FIRM_FROM` | `35.0 / 3.6` (m/s) | 95 | Vitesse où la fermeté du sable commence. | Oui — `grip/sand/firm_from` (km/h) |
| `FIRM_AT` | `100.0 / 3.6` (m/s) | 96 | Vitesse où la fermeté du sable est complète. | Oui — `grip/sand/firm_at` (km/h) |
| `FIRM_AGAIN` | `0.3` (s) | 97 | Durée pendant laquelle le sable reste meuble après un événement. | Oui — `grip/sand/firm_again` |
| `LOOSE_TAIL` | `0.45` | 105 | Multiplicateur du grip latéral en dérive au gaz. | Oui — `grip/sand/loose_tail` |
| `LOOSE_SPRAY` | `0.3` | 106 | Seuil de `spray` à partir duquel une surface est « meuble ». | Oui — `grip/sand/loose_spray` |
| `TAIL_STEER` | `Vector2(0.5, 0.9)` | 107 | Bornes de braquage (début, butée) de la dérive au gaz. | Début seul — `grip/sand/tail_steer` |
| `TAIL_GAS` | `Vector2(0.3, 0.8)` | 108 | Bornes d'accélérateur (début, butée) de la dérive au gaz. | Début seul — `grip/sand/tail_gas` |
| `TAIL_BUILD` | `0.6` (s) | 111 | Temps de montée de la dérive au gaz. | Oui — `grip/sand/tail_build` |
| `TAIL_GONE` | `0.25` (s) | 112 | Temps de retour de la dérive au gaz. | Oui — `grip/sand/tail_gone` |
| `BURNOUT_K` | `0.55` | 236 | Seuil de couple du burnout (frein à main + gaz). | Oui — `grip/sand/burnout_k` |

Tous les usages de ces constantes dans `_wheels(dt)` (`vehicle.gd:1991-2260`, lignes d'origine
2030-2033, 2038-2040, 2133-2165, 2199-2200, 2205-2216, 2241-2255) passent par ces `static var` :
la surcharge suffit à rendre le comportement réglable **sans modifier une ligne de logique**.
`worn_loss` / `bare_loss` sont réglées par `Vehicle.worn_loss` / `Vehicle.bare_loss`
(`grip/car/worn_loss`, `grip/car/bare_loss`), lues par `Vehicle.tyre_grip(w)` (`vehicle.gd:3533-3536`).

### 2.3 Preuves de compilation et d'empaquetage (28/12/2026)

- **`mod.pck`** : 106 764 octets, SHA-256
  `c7315c746b969d3422c5ba15b86449053822b90f5640a90355751b74263d3ed3` ; 4 fichiers (ci-dessus),
  compilés en bytecode 4.8.0 par GDRE (`pack_mod.ps1`).
- **Sources** (UTF-8 sans BOM, fins de ligne LF) :
  - `vehicle.gd` : 108 425 octets, 3 860 lignes, SHA-256
    `97049c6a598282e986aae20698da006f6aa78ae47c461378da94863ca4e5c26c` ;
  - `vehicle_surfaces.gd` : 2 153 octets, SHA-256
    `a5e9e59917477de25f0bca5a16aabfdefa0f1ce12c20f0f42b1da1029f79b588`.
- **`main.gd`** (version 1.1.0, enregistrement dans le menu Mods du loader ; le 1.0.0 après le
  correctif `worn_loss` / `bare_loss` du 28/12/2026 faisait 31 230 octets, 952 lignes, SHA-256
  `1bace72603016f472508c8921349758a6d2dfbe3395585d563036d8c2b37c793`) :
  32 228 octets, 973 lignes, SHA-256
  `d792165e06d3881776f39db180cd6217da8e843244ed8b6e2086bd6d33d56c6f`.
- **`mod.json`** : 585 octets, `version` `1.1.0`, SHA-256
  `2b45d97ed087562fa8cad2bfe0a0ba8c14fdb55d4685f8376998411bb539d47b`.

---

## 3. La page « Grip & surfaces »

Le mod enregistre une **unique page** dans le menu **Mods** natif du loader (bouton « Mods » du menu
principal et du menu pause), via `_register_page()` (`main.gd:504-515`) :

```gdscript
if ModLoader.has_method("register_mod_page"):
	var ok: bool = ModLoader.register_mod_page(MOD_ID, PAGE_TITLE, builder, {
		"order": PAGE_ORDER,
		"description": PAGE_DESCRIPTION,
	})
	if ok:
		return
Menu.add_page(PAGE_ID, PAGE_TITLE, builder, PAGE_ORDER, Menu.IN_GAME)
```

- **Loader 0.2.0+** : `ModLoader.register_mod_page("grip_menu", "Grip & surfaces", Callable(self,
  "_build_page"), {order = 15, description = "Grip des surfaces, fermeté du sable, dérive au gaz,
  véhicules et pneus."})`. La page est listée dans le menu Mods du loader (menu principal et menu
  pause) ; son ouverture affiche `GripPage` dans la page Mods, avec le bouton « ← Retour » du
  loader. Les mods qui enregistrent une page ne sont plus ajoutés comme boutons de premier niveau
  du menu du jeu. Si `register_mod_page` renvoie `false` (page Mods absente ou enregistrement
  refusé), le repli s'applique.
- **Repli loader 0.1.0** (pas de `register_mod_page`) : `Menu.add_page("grip", "Grip & surfaces",
  Callable(self, "_build_page"), 15, Menu.IN_GAME)`. `Menu.IN_GAME` (`menu.gd:45`) : la page
  n'apparaît alors pas dans le menu principal. `Menu.add_page` (`menu.gd:499-500`) enregistre une
  entrée de navigation avec un *builder* ; `Menu.show_page` (`menu.gd:414-442`) appelle le builder
  une fois (`menu.gd:427`), insère le `Control` retourné dans `%Content` et le garde en cache dans
  `_pages["grip"]`.

Dans les deux cas, le builder `_build_page()` renvoie une nouvelle instance de la classe interne
`GripPage extends VBoxContainer` (nom `GripPage`, `PROCESS_MODE_ALWAYS`, taille extensible).

Structure de `GripPage` : un `TabContainer` `Tabs` (3 onglets) et un pied de page `Footer`.

| Onglet | Contenu |
|---|---|
| **Surfaces** (`SurfacesScroll`) | Rappel des paramètres (label `MenuHint` : « Grip = adhérence · Latéral = virages · Patinage = grip restant en wheelspin · Roulement = frein moteur · Projection = poussière (≥ 0.3 : surface meuble). »), sélecteur **`SurfaceChoice`** (`OptionButton` : Asphalte, Béton, Bois, Métal, Roche, Gravier, Terre, Herbe, Sable, Boue, Neige, Glace ; **Sable** par défaut) et 5 lignes de réglage (`SettingRow`) pour la surface choisie, reconstruites à chaque changement de sélection (`SurfaceRows`). |
| **Sable & dérive** (`LooseScroll`) | 4 groupes (`MenuHeading`) : **Fermeté du sable à vitesse** (`firm_from`, `firm_at`, `firm_again`) ; **À l'arrêt & surfaces meubles** (`stand_grip`, `loose_spray`) ; **Dérive au gaz (power oversteer)** (`loose_tail`, `tail_steer`, `tail_gas`, `tail_build`, `tail_gone`) ; **Burnout** (`burnout_k`). 11 lignes. |
| **Véhicules & pneus** (`VehicleScroll`) | 3 groupes : **Multiplicateurs (tous les véhicules)** (`grip_mult`, `side_mult`, `handbrake_mult`, `min_grip_floor`) ; **Comportement** (`dig_mode`, `oversteer_mode`) ; **Pneus** (`worn_loss`, `bare_loss`). 8 lignes. |

- **Lignes de réglage** : chaque ligne est un `SettingRow` du jeu
  (`preload("res://addons/alapok_menu/setting_row.gd")`, `SettingRow.new(def)`, `setting_row.gd:46`)
  construit à partir de la définition `SettingDef` du réglage, avec son libellé, son curseur (ou ses
  boutons de choix pour les modes) et son bouton de remise à zéro. La page écoute
  `Settings.changed` et appelle `row.update(value)` pour tenir les lignes à jour, y compris après
  une réinitialisation.
- **Pied de page** (`Footer`) : bouton **« Réinitialiser Grip »** (`ResetButton`). Un premier clic
  le passe à **« Confirmer la réinitialisation ? »** pendant 3 s (`CONFIRM_TIME = 3.0`, décompté
  dans `_process` de la page, `PROCESS_MODE_ALWAYS` oblige) ; un second clic dans ce délai remet à
  zéro **les 79 clés** via `Settings.reset()` (et le bouton reprend son libellé) ; sans second
  clic, le libellé revient tout seul au bout de 3 s. À droite, mention `MenuHint` :
  **« Appliqué immédiatement · sauvegardé dans settings.cfg »**.

---

## 4. Mécanique de la physique (côté jeu)

Tout se joue dans `Vehicle._wheels(dt)` (`vehicle.gd:1991-2260`), exécuté à chaque tick physique
pour chaque véhicule simulé (`sim = not _remote and not freeze`).

### 4.1 Surface d'une roue et rôle des 5 paramètres

Pour chaque roue en contact : `w.surface = VehicleSurfaces.at(hit_body, hpos, get_tree())`
(`:2101`, méta `surface` du collider ou de ses 3 ancêtres, sinon couche de terrain via `LAYERS`,
sinon `DEFAULT = "concrete"`), puis `sf = VehicleSurfaces.info(w.surface)` (`:2102`).

| Paramètre | Rôle dans la physique | Formules (`vehicle.gd`, lignes d'origine) |
|---|---|---|
| `grip` | **Adhérence** de la surface : multiplicateur de la force d'appui de la roue. `ground = max(sf.grip, min_ground_grip)` (plancher propre au véhicule) ; le grip effectif est `g = grip_vehicule × fs × ground × tyre_k × wet_grip(hpos)`. À l'arrêt, le maintien utilise `g_hold = grip_vehicule × fs × max(sf.grip, STAND_GRIP) × tyre_k`. | `:2133`, `:2142-2145`, `:2163` |
| `side` | **Multiplicateur latéral** : `lat_k = (handbrake_grip si roue bloquée, sinon side_grip) × lerp(sf.side, 1.0, firm) × lerp(1.0, LOOSE_TAIL, tail) × side_k` ; la force latérale est `f_lat = -clamp(vlat / 0.5, -1, 1) × g × lat_k`. Le facteur `side_k` est une méta de roue (bus articulé : 0.5 sur les roues arrière). | `:2148-2151` |
| `spin` | **Part du grip conservée en patinage** : quand la roue motrice patine (`w.slip > 0`), la limite d'adhérence passe de `g` à `gk = g × lerp(1.0, sf.spin, clamp(w.slip × 4, 0, 1))` (1 = aucune perte). | `:2205-2216` |
| `roll` | **Résistance au roulement** proportionnelle à la charge de la roue (`fs`, force de suspension) : `f_long -= clamp(vlong / 0.5, -1, 1) × fs × sf.roll` (0 = aucun frein moteur de surface). | `:2199-2200` |
| `spray` | **Projection / poussière** (`w.spray = sf.spray`) et **seuil de surface meuble** : à partir de `0.3`, la surface compte comme meuble pour le creusage (`dig_in_sand`, seuil littéral `0.3`, `:2241`) et pour la dérive au gaz (seuil réglable `LOOSE_SPRAY`, `:2139`). | `:2139`, `:2207`, `:2241` |

Autres grandeurs non réglables par surface : `tyre_k = Vehicle.tyre_grip(w)` (`1 - bare_loss` pour
une jante nue, sinon `1 - worn_loss × clamp(tyre_wear, 0, 1)`, `:3533-3536`), `wet_grip(hpos)`
(pluie/flaques, `:81-85`), `min_ground_grip` (plancher par véhicule), `handbrake_grip`.
`worn_loss` et `bare_loss` (`grip/car/worn_loss`, `grip/car/bare_loss`) sont réglables globalement
et relayés vers les réglages `dev/tyre_*` du jeu (§ 5.5).

### 4.2 Fermeté du sable à vitesse (`sand`, `FIRM_*`)

Le sable (`FIRM_GROUNDS = ["sand"]`) devient **ferme à vitesse** : la fermeté `firm` interpole
linéairement de 0 à `FIRM_FROM` (35 km/h) à 1 à `FIRM_AT` (100 km/h), à condition que la roue n'ait
pas la méta `loose_t` active :

```
firm = 0
si surface dans FIRM_GROUNDS et loose_t <= 0 :
    firm = clamp((|speed| - FIRM_FROM) / (FIRM_AT - FIRM_FROM), 0, 1)
...
ground = lerp(ground, max(ground, 1.0), firm)     # le grip rejoint 1.0
lat_k  = (...) × lerp(sf.side, 1.0, firm)          # le latéral revient de 1.2 à 1.0
```

(`vehicle.gd:2135-2148` ; `speed` = vitesse longitudinale signée, `:1996`.) Le sable redevient
**meuble** dès que l'un de ces événements survient sur une roue en contact (`:2250-2255`) :

- patinage `w.slip > 0.2` (roue motrice qui patine ou glisse) ;
- freinage fort : `b > 0`, `|vlong| > 1` et `brake_force × b / roues_en_contact > sand_g` (le grip
  d'appui du sable, calculé **avant** fermeté) ;
- roue bloquée au frein à main (`locked`) avec `|vlong| > 0.4` ;
- glissade latérale `|vlat| > 1.5` m/s.

L'événement remet la méta `loose_t` à `FIRM_AGAIN` (0,3 s) ; sinon elle décroît de `dt` à chaque
tick. Tant que `loose_t > 0`, le sable reste meuble quelle que soit la vitesse.

Réglages : `firm_from` et `firm_at` sont saisis en **km/h** et convertis en m/s :
`FIRM_FROM = max(firm_from, 0) / 3.6` et `FIRM_AT = max(firm_at, firm_from + 1) / 3.6` (le jeu
divise par `FIRM_AT - FIRM_FROM` : le mod garantit au moins 1 km/h d'écart) ; `firm_again` →
`FIRM_AGAIN` ; `stand_grip` → `STAND_GRIP` (utilisé à l'arrêt sur **toutes** les surfaces, pas
seulement le sable) ; `loose_spray` → `LOOSE_SPRAY` (seuil de `spray` d'une surface « meuble »).

### 4.3 Dérive au gaz (`power_oversteer`, `LOOSE_TAIL`, `TAIL_*`)

Sur les véhicules dont la propriété `power_oversteer` est vraie (propulsions : `tld_car.gd:3027-3030`
pour `vclass == "car"` et `rear_drive`, `car01_vehicle.gd:1107`), le jeu calcule à chaque tick une
intensité de dérive `_tail` (0..1) :

```
want = clamp((|steer| / max(max_steer, 0.01) - TAIL_STEER.x) / (TAIL_STEER.y - TAIL_STEER.x), 0, 1)
     × clamp((drive - TAIL_GAS.x) / (TAIL_GAS.y - TAIL_GAS.x), 0, 1)
_tail = move_toward(_tail, want, dt / (TAIL_BUILD si want > _tail sinon TAIL_GONE))
```

(`vehicle.gd:2030-2033` ; `drive` = fraction d'accélérateur, `reverse_power` en marche arrière.)
Ensuite, pour chaque roue **motrice et non directrice** dont la surface a `spray >= LOOSE_SPRAY`
(surface meuble) : `tail = _tail`, puis (`:2138-2149`) :

- `firm *= 1.0 - tail` → la fermeté du sable à vitesse est annulée en proportion (la roue arrière
  reste dans le meuble même lancée) ;
- `lat_k *= lerp(1.0, LOOSE_TAIL, tail)` → le grip latéral tombe jusqu'à ×0.45.

Réglages : `loose_tail` → `LOOSE_TAIL` ; `loose_spray` → `LOOSE_SPRAY` ; **`tail_steer`** et
**`tail_gas`** ne règlent que la borne **basse** du créneau (début de la plage) : le mod écrit
`TAIL_STEER = Vector2(valeur, max(0.9, valeur + 0.05))` et
`TAIL_GAS = Vector2(valeur, max(0.8, valeur + 0.05))` — comme les curseurs plafonnent à 0.85 et
0.75, la borne haute reste 0.9 (braquage) et 0.8 (gaz) ; `tail_build` → `TAIL_BUILD` ;
`tail_gone` → `TAIL_GONE`. Le mode `oversteer_mode` force ou coupe `power_oversteer` sur tous les
véhicules (voir § 4.6).

### 4.4 Burnout (`BURNOUT_K`)

Frein à main + gaz (`handbrake_input`, `drive > 0.3`, au moins une roue motrice et une roue en
contact) : `burnout = per > grip × mass × 9.81 / max(wheels.size(), 1) × BURNOUT_K` avec
`per = engine_force × drive / roues_motrices` (`vehicle.gd:2038-2040` ; `wheels.size()` = nombre total
de roues du véhicule, `roues_motrices` = roues motrices montées). Réglage : `burnout_k` →
`BURNOUT_K`.

### 4.5 Creusage dans le sable (`dig_in_sand`)

Propriété d'instance `dig_in_sand` (vraie par défaut, `vehicle.gd:62` ; le vélo `tld_bike.gd:152` la
met à faux). Si `dig_in_sand` et roue motrice et `|drive| > 0.5` et `spray > 0.3` (seuil fixe, non
réglé par `loose_spray`) et
`|vlong| < 6` : `dig = |drive| × spray × (1 - |vlong| / 6) × 0.9` et
`w.wheelspin = max(w.wheelspin, dig)` (`vehicle.gd:2241-2243`). `w.wheelspin` n'alimente que la
rotation visuelle de la roue (`w.speed`, `:2244`) et la projection de poussière : **aucune force
n'est modifiée** (aspect visuel et sonore seulement, comme l'indique l'infobulle du mode). Réglage :
`dig_mode` (0 = valeur d'origine du véhicule, 1 = activé, 2 = désactivé).

### 4.6 Multiplicateurs par véhicule et pneus (`grip/car/*`)

Le mod **ne code aucune valeur par véhicule** : il mémorise les valeurs d'origine de chaque
instance (`grip`, `side_grip`, `handbrake_grip`, `min_ground_grip`, `dig_in_sand`,
`power_oversteer`) dans la méta **`grip_menu_base`** à la première fois qu'il la voit dans le groupe
`vehicle` (`Vehicle._ready` ajoute les groupes `vehicle` et `saveable`, `vehicle.gd:321-324`), puis
applique :

| Réglage | Effet |
|---|---|
| `grip_mult` | `grip = base.grip × grip_mult` |
| `side_mult` | `side_grip = base.side_grip × side_mult` |
| `handbrake_mult` | `handbrake_grip = base.handbrake_grip × handbrake_mult` |
| `min_grip_floor` | `min_ground_grip = max(base.min_ground_grip, min_grip_floor)` |
| `dig_mode` | `dig_in_sand = base.dig_in_sand` (0 = d'origine) ; `true` (1) ; `false` (2) |
| `oversteer_mode` | `power_oversteer = base.power_oversteer` (0 = d'origine) ; `true` (1) ; `false` (2) |
| `worn_loss` | `Vehicle.worn_loss` (statique, lu par `tyre_grip` : perte de grip d'un pneu usé), relayé vers `dev/tyre_worn_loss` (voir § 5.5) |
| `bare_loss` | `Vehicle.bare_loss` (statique, lu par `tyre_grip` : perte de grip d'une jante nue), relayé vers `dev/tyre_bare_loss` (voir § 5.5) |

Valeurs d'origine des véhicules du jeu, pour situer l'effet des multiplicateurs (le mod ne les
change pas ; elles sont multipliées telles quelles) :

| Véhicule (vanilla) | `grip` | `side_grip` | `handbrake_grip` | `min_ground_grip` | `power_oversteer` | `dig_in_sand` | Sources |
|---|---|---|---|---|---|---|---|
| Voiture (`Vehicle` de base, `tld_car.gd`) | 1.15 | 1.0 | 0.5 | 0.0 | vrai si propulsion arrière (`vclass == "car"` et `rear_drive`) ; `car01` : toujours | vrai | `vehicle.gd:54-55,98,114` ; `tld_car.gd:3027-3030` ; `car01_vehicle.gd:1107` |
| Moto / vélo (`tld_bike.gd`, `regibicikli`) | 1.6 | 2.5 | 0.5 | 0.62 | faux | faux | `tld_bike.gd:59-60,152,156-159` |
| Chariot élévateur (`targonca_full`) | 1.7 | 1.8 | 0.5 | 0.0 | valeur de base | vraie valeur de base | `tld_car.gd:917-922` |
| Bus articulé (`bus01_full`) | 1.15 | 1.0 | 0.5 | 0.0 | valeur de base | vraie valeur de base | roues arrière `side_k = 0.5` (`tld_bus_joint.gd:27,70`), non modifié par Grip Menu |

Les écritures ne sont faites que si la valeur change (`is_equal_approx`), ce qui limite les accès
aux propriétés pendant le balayage.

---

## 5. Réglages, clés et persistance

### 5.1 Déclaration, stockage, réinitialisation

- Toutes les clés sont déclarées avec `Settings.define(clé, défaut, info)` (`settings.gd:95-119`) et
  le préfixe **`grip/`**. `info` porte `label`, `tooltip`, `min`, `max`, `step`, `suffix`
  (km/h, s), `options` (modes), **`page = "Grip"`**, un `group` (titre de section) et
  **`hidden = true`**.
- **`hidden = true`** : `SettingDef.is_visible_in()` renvoie faux (`setting_def.gd:153-154`) ; ces
  réglages n'apparaissent donc **pas** dans la page Réglages du jeu (aucun onglet parasite), même si
  leur `page` est `"Grip"`.
- **Persistance** : `Settings` coupe la clé au premier `/` (`_split`, `settings.gd:335-339`) → toutes
  les clés `grip/...` vont dans la section **`[grip]`** de `%APPDATA%\TLD\settings.cfg`
  (`user://settings.cfg`, `SAVE_PATH`, `settings.gd:36`). À la relecture (`_load_file`,
  `settings.gd:324-332`), `Settings` reconstruit `section + "/" + clé` et marque la clé comme
  choisie (`_chosen`).
- **Valeurs par défaut** : pour les surfaces, le défaut est relu dans `VehicleSurfaces.VANILLA` au
  démarrage (`_define_surface_settings`) ; les autres défauts sont dans `main.gd` (`LOOSE_DEFS`,
  `CAR_DEFS`) et reprennent les valeurs d'origine du jeu.
- **Écriture** : `save_now()` (`settings.gd:285-297`) n'écrit **que** les clés choisies dont la
  valeur diffère du défaut (`if not def.persist or not _chosen.has(key) or is_default(key):
  continue`) : les clés laissées par défaut n'apparaissent pas dans `settings.cfg`. La sauvegarde
  est différée de 1 s (`SAVE_DELAY = 1.0`, `_store` `settings.gd:179-180`).
- **Réinitialisation** : `Settings.reset(clé)` (`settings.gd:190-195`) efface `_chosen`, restaure le
  défaut et émet `changed` (donc application immédiate) ; la clé disparaît de `settings.cfg` à la
  sauvegarde suivante. Le bouton « Réinitialiser Grip » boucle sur les 79 clés.
- **Relais pneus** : quand `grip/car/worn_loss` ou `grip/car/bare_loss` est réglée, le mod pousse la
  même valeur dans `dev/tyre_worn_loss` / `dev/tyre_bare_loss`, rangés dans la section `[dev]` de
  `settings.cfg` (ex. `dev/tyre_worn_loss=0.45`) tant qu'ils diffèrent de leur défaut ; ils en
  disparaissent au reset (§ 5.5).
- **Exemple** de section (valeurs choisies, à titre d'illustration) :

```ini
[grip]
surf/sand/grip=0.85
sand/firm_from=60.0
car/grip_mult=1.5
car/dig_mode=2
```

- Au démarrage, `_setup()` relit les valeurs courantes (`Settings.get_value(clé)`, donc les valeurs
  de `settings.cfg` si présentes) et **les applique même si le menu n'est jamais ouvert**.

### 5.2 Surfaces — 60 clés (`grip/surf/<surface>/<param>`)

12 surfaces (`SURFACES` : `asphalt`, `concrete`, `wood`, `metal`, `rock`, `gravel`, `dirt`, `grass`,
`sand`, `mud`, `snow`, `ice`) × 5 paramètres (`PARAMS` : `grip`, `side`, `spin`, `roll`, `spray`).
Défaut de chaque clé = valeur de `VehicleSurfaces.VANILLA` (tableau du § 2.1) ; `group` =
`"Surface <Nom>"` (ex. `Surface Sable`, `Surface Béton`).

| Paramètre | Libellé dans le menu | Min | Max | Pas | Rôle (infobulle) |
|---|---|---|---|---|---|
| `grip` | Grip | 0.0 | 3.0 | 0.01 | Adhérence de la surface (multiplicateur de la force d'appui : sable 0.36, asphalte 1.0). |
| `side` | Grip latéral | 0.0 | 3.0 | 0.01 | Multiplicateur du grip latéral (virages, frein à main). |
| `spin` | Grip en patinage | 0.0 | 1.0 | 0.01 | Part du grip qui reste quand la roue motrice patine (1 = aucune perte). |
| `roll` | Résistance au roulement | 0.0 | 0.3 | 0.005 | Frein moteur proportionnel à la charge de la roue (0 = aucun). |
| `spray` | Projection (spray) | 0.0 | 1.5 | 0.05 | Poussière / projection ; à partir de 0.3 la surface compte comme meuble (dérive au gaz, creusage). |

Les 60 clés sont bornées par `SettingDef.sanitize` (`setting_def.gd:122`) : une valeur hors bornes
dans `settings.cfg` est ramenée dans l'intervalle.

### 5.3 Sable & dérive — 11 clés (`grip/sand/<nom>`)

| Clé | Libellé dans le menu | Défaut | Min | Max | Pas | Suffixe | Effet (statique `Vehicle` ou mètre du mod) |
|---|---|---|---|---|---|---|---|
| `grip/sand/firm_from` | Fermeté du sable : début | 35.0 | 0.0 | 200.0 | 1.0 | `km/h` | `FIRM_FROM = max(valeur, 0) / 3.6` (m/s) |
| `grip/sand/firm_at` | Fermeté du sable : complète | 100.0 | 0.0 | 300.0 | 1.0 | `km/h` | `FIRM_AT = max(valeur, firm_from + 1) / 3.6` (m/s) |
| `grip/sand/firm_again` | Redevient meuble après | 0.3 | 0.05 | 2.0 | 0.05 | `s` | `FIRM_AGAIN` |
| `grip/sand/stand_grip` | Grip à l'arrêt (minimum) | 0.9 | 0.0 | 3.0 | 0.01 | — | `STAND_GRIP` |
| `grip/sand/loose_spray` | Seuil de surface meuble (spray) | 0.3 | 0.0 | 1.5 | 0.05 | — | `LOOSE_SPRAY` |
| `grip/sand/loose_tail` | Grip latéral en dérive | 0.45 | 0.0 | 1.0 | 0.05 | — | `LOOSE_TAIL` |
| `grip/sand/tail_steer` | Dérive : braquage mini | 0.5 | 0.0 | 0.85 | 0.05 | — | `TAIL_STEER = Vector2(valeur, max(0.9, valeur + 0.05))` |
| `grip/sand/tail_gas` | Dérive : gaz mini | 0.3 | 0.0 | 0.75 | 0.05 | — | `TAIL_GAS = Vector2(valeur, max(0.8, valeur + 0.05))` |
| `grip/sand/tail_build` | Dérive : montée | 0.6 | 0.05 | 3.0 | 0.05 | `s` | `TAIL_BUILD` |
| `grip/sand/tail_gone` | Dérive : retour | 0.25 | 0.05 | 3.0 | 0.05 | `s` | `TAIL_GONE` |
| `grip/sand/burnout_k` | Seuil de burnout | 0.55 | 0.0 | 2.0 | 0.05 | — | `BURNOUT_K` |

Ces clés sont écrites sur les `static var` du script `Vehicle` par affectation dynamique
(`Script.set`) : une assignation directe `Vehicle.FIRM_FROM = …` ne compilerait pas avec le
`vehicle.gd` d'origine (constantes), alors que le mod doit pouvoir se charger sans la surcharge
(voir le garde-fou, § 6).

### 5.4 Véhicules & pneus — 8 clés (`grip/car/<nom>`)

| Clé | Libellé dans le menu | Défaut | Bornes / options | Pas | Effet |
|---|---|---|---|---|---|
| `grip/car/grip_mult` | Grip des véhicules (×) | 1.0 | 0.1 – 5.0 | 0.05 | `grip = base × valeur` (tous les véhicules du groupe `vehicle`) |
| `grip/car/side_mult` | Grip latéral (×) | 1.0 | 0.1 – 5.0 | 0.05 | `side_grip = base × valeur` |
| `grip/car/handbrake_mult` | Frein à main (×) | 1.0 | 0.05 – 4.0 | 0.05 | `handbrake_grip = base × valeur` |
| `grip/car/min_grip_floor` | Plancher de grip | 0.0 | 0.0 – 2.0 | 0.01 | `min_ground_grip = max(base, valeur)` (la moto garde 0.62) |
| `grip/car/dig_mode` | Creusage dans le sable | 0 | `0` D'origine · `1` Activé · `2` Désactivé | — | `dig_in_sand` (visuel / son : rotation de roue, poussière) |
| `grip/car/oversteer_mode` | Dérive au gaz | 0 | `0` D'origine · `1` Activé · `2` Désactivé | — | `power_oversteer` |
| `grip/car/worn_loss` | Perte grip pneu usé | 0.3 | 0.0 – 0.9 | 0.05 | `Vehicle.worn_loss` (0.3 = −30 % pour un pneu usé à 100 %), relayé vers `dev/tyre_worn_loss` (§ 5.5) |
| `grip/car/bare_loss` | Perte grip jante nue | 0.6 | 0.0 – 0.9 | 0.05 | `Vehicle.bare_loss` (0.6 = −60 % sans pneu), relayé vers `dev/tyre_bare_loss` (§ 5.5) |

Les deux modes sont des réglages de type `choice` (`options` de trois libellés, `SettingDef._guess_kind`,
`setting_def.gd:106`) ; en mode « D'origine », la valeur propre de chaque véhicule est conservée.
Les bornes de `worn_loss` et `bare_loss` sont **0.0 – 0.9** (pas 0.05), comme celles des réglages
Developer > Tyres du jeu vers lesquels elles sont relayées.

### 5.5 Relais de l'usure des pneus (`grip/car/worn_loss`, `grip/car/bare_loss`)

**Pourquoi.** Dans le jeu, le nœud `Tyres` (script `res://addons/tld_items/tld_tyres.gd`, créé par
`Tyres.ensure(self)` dans `tld_world.gd:969`) définit deux réglages Developer :
`dev/tyre_worn_loss` (défaut 0.3) et `dev/tyre_bare_loss` (défaut 0.6), bornés à **0.0 – 0.9** par
pas de 0.05 (`tld_tyres.gd:24-25,39-49`). Son `_ready()` écoute `Settings.changed` et appelle
`_take_settings()` (`tld_tyres.gd:52-54`), qui réécrit `Vehicle.worn_loss` et `Vehicle.bare_loss`
depuis ces deux réglages à **chaque** changement de réglage (`tld_tyres.gd:57-59`). Une écriture
directe de `Vehicle.worn_loss` / `Vehicle.bare_loss` par le mod était donc écrasée au premier
changement de réglage (échec constaté au premier run de test, corrigé dans le `main.gd` final).

**Mécanisme (`main.gd` final).** Le mod s'en sert comme canal d'application, avec l'écriture directe
en secours :

- constantes `WORN_SETTING = "dev/tyre_worn_loss"`, `BARE_SETTING = "dev/tyre_bare_loss"`,
  `TYRE_LOSS_MAX = 0.9` (`main.gd:54-56`) ; miroirs `_worn_loss` / `_bare_loss` (`main.gd:411-412`) ;
- nos deux curseurs sont bornés à **0.0 – 0.9** (pas 0.05), comme ceux de Developer > Tyres ;
- `_apply_car()` (`main.gd:700-725`) : pour `worn_loss` / `bare_loss`, borne la valeur à
  `TYRE_LOSS_MAX`, met à jour le miroir puis appelle `_push_tyre_losses(true, false)` ou
  `(false, true)` (`main.gd:720-725`) ;
- `_push_tyre_losses(push_worn, push_bare)` (`main.gd:633-646`) : écrit toujours
  `Vehicle.worn_loss` / `Vehicle.bare_loss` (secours pour un monde sans nœud `Tyres`), puis, hors
  application initiale (`_loading`, `main.gd:399,641-642`), pousse la valeur dans le réglage dev
  correspondant **s'il existe** (`Settings.has(...)`, `main.gd:643-646`) — jamais de `set_value`
  sur un réglage dev pas encore défini (évite le warning « not defined (stored anyway) ») ; le nœud
  `Tyres` relit alors la valeur via `_take_settings()`. Seule la clé qui a changé est relayée ;
- `_setup()` connecte aussi `Settings.defined` à `_on_setting_defined` (`main.gd:474-475`) et, une
  fois l'application initiale terminée, appelle `_on_setting_defined` si `dev/tyre_*` existe déjà
  (`main.gd:494-497`) ;
- `_on_setting_defined(key)` (`main.gd:599-606`), appelé pendant le `Settings.define` de
  `Tyres.ensure()` (donc avant le `_ready()` du nœud `Tyres`), exécute `_sync_tyre_loss()` ;
- `_sync_tyre_loss(key, dev_key, current)` (`main.gd:609-620`) : si notre clé `grip/car/...` est
  **choisie** (`Settings.is_chosen(key)`, réglée ou relue de `settings.cfg`), sa valeur prime et est
  poussée dans le réglage dev ; sinon, le mod **adopte** la valeur du réglage dev (bornée à 0.9)
  s'il a été réglé ou persisté (`Settings.set_value(key, dev_value)`, qui repasse par `_apply_car`) ;
- **synchronisation inverse** : `_on_setting_changed()` (`main.gd:590-596`) intercepte
  `dev/tyre_worn_loss` / `dev/tyre_bare_loss` et appelle `_adopt_tyre_loss()` (`main.gd:623-630`) :
  notre clé (et donc la ligne du menu) suit la valeur du réglage dev, bornée à `TYRE_LOSS_MAX` ; un
  `set_value` avec une valeur identique n'émettant pas `changed`, il n'y a pas de boucle avec
  `_push_tyre_losses()` ;
- **réinitialisation** : `Settings.reset()` sur nos deux clés les ramène à 0.3 / 0.6 → `_apply_car`
  → `_push_tyre_losses` → les réglages dev repassent à 0.3 / 0.6 (et, à ces valeurs par défaut, ne
  sont pas écrits dans `settings.cfg`) ;
- **sans nœud `Tyres`** (autre carte) : les réglages `dev/tyre_*` n'existent pas (`Settings.has()`
  faux), l'écriture directe de `Vehicle.worn_loss` / `Vehicle.bare_loss` suffit ; aucun warning au
  démarrage.

---

## 6. Application à chaud et cycle de vie

1. **`_ready()`** du nœud du mod : `process_mode = Node.PROCESS_MODE_ALWAYS` (reste actif quand
   l'arbre est en pause, menu ouvert), `set_process(false)` puis `_boot.call_deferred()`.
2. **`_boot()`** : attend que `/root/Settings` et `/root/Menu` existent (boucle sur
   `get_tree().process_frame`), puis une trame supplémentaire (pour laisser les autoloads finir
   leur `_ready()`), et appelle `_setup()`.
3. **`_setup()` — garde-fou** : trois vérifications avant toute définition. En cas d'échec, le mod
   journalise une erreur avec `ModLoader.log(..., "ERROR")` (donc dans `mod_loader.log`), ne définit
   aucun réglage, n'ajoute aucune page et ne s'active pas.

| Condition | Message dans `mod_loader.log` (niveau `ERROR`) |
|---|---|
| `VehicleSurfaces.KINDS.is_read_only()` (surcharge absente : `mod.pck` manquant ou non monté) | `Grip Menu : mod.pck manquant ou surcharge inactive — mod désactivé.` |
| `VehicleSurfaces.VANILLA` absent ou n'est pas un `Dictionary` | `Grip Menu : VehicleSurfaces.VANILLA introuvable — mod.pck incomplet, mod désactivé.` |
| `_vehicle_override_ok()` faux : l'un des noms `STAND_GRIP`, `FIRM_FROM`, `FIRM_AT`, `FIRM_AGAIN`, `LOOSE_TAIL`, `LOOSE_SPRAY`, `TAIL_STEER`, `TAIL_GAS`, `TAIL_BUILD`, `TAIL_GONE`, `BURNOUT_K`, `worn_loss`, `bare_loss` est encore une constante de `Vehicle` ou est absent | `Grip Menu : vehicle.gd surchargé introuvable (static var FIRM_FROM, … absentes) — mod.pck incomplet, mod désactivé.` |

4. **Définitions** : `_define_surface_settings(VANILLA)` (60 clés) puis `_define_extra_settings()`
   (11 + 8 clés, dans l'ordre des groupes de la page), connexion de `Settings.changed` à
   `_on_setting_changed` et de `Settings.defined` à `_on_setting_defined` (`main.gd:472-475`), puis
   application des valeurs courantes (`_loading = true`, `main.gd:478-490`) : les 79 clés une par
   une (`_apply`) et `_apply_vehicles()`. Si les réglages `dev/tyre_*` du jeu existent déjà, la
   synchronisation des pneus est appliquée aussitôt (`main.gd:494-497`, § 5.5).
5. **Page** : `_register_page()` (`main.gd:499`, définie en `main.gd:504-515`) enregistre la page
   auprès du loader via `ModLoader.register_mod_page("grip_menu", "Grip & surfaces", builder, {order = 15,
   description = …})` (menu Mods natif) et ne retombe sur
   `Menu.add_page("grip", "Grip & surfaces", builder, 15, Menu.IN_GAME)` que si le loader ne fournit
   pas `register_mod_page` (0.1.0) ou refuse l'enregistrement, puis `set_process(true)`.
6. **À chaque changement** (`_on_setting_changed`, `main.gd:590-596`) : `dev/tyre_worn_loss` /
   `dev/tyre_bare_loss` → `_adopt_tyre_loss()` (synchronisation inverse des pneus, § 5.5) ; sinon,
   si la clé commence par `grip/`, `_apply(clé, valeur)` :
   - `grip/surf/<surface>/<param>` → écriture directe `float(valeur)` dans
     `VehicleSurfaces.info(surface)[param]` (dictionnaire mutable de `KINDS`) ;
   - `grip/sand/<nom>` → `_set_vehicle_static(...)` (`FIRM_FROM`/`FIRM_AT` via `_update_firm_speeds`,
     `TAIL_STEER`/`TAIL_GAS` en `Vector2`) ;
   - `grip/car/<nom>` → miroirs (`_grip_mult`, `_side_mult`, `_handbrake_mult`, `_min_floor`,
     `_dig_mode`, `_oversteer_mode`) + `_apply_vehicles()` pour les multiplicateurs et les modes, ou
     `_push_tyre_losses(...)` pour `worn_loss` / `bare_loss` (`main.gd:720-725`, § 5.5).
7. **Balayage périodique** (`_process`, `main.gd:438-446`) : toutes les **0,25 s** (`VEHICLE_REFRESH`), `_apply_vehicles()`
   parcourt `get_tree().get_nodes_in_group(&"vehicle")` : ignore les nœuds invalides ou sans
   propriété `grip` ; mémorise la base (`grip_menu_base`) si absente ; applique les multiplicateurs
   et les modes. Un véhicule apparu après le démarrage (chargement de sauvegarde, spawn) reçoit donc
   les réglages en moins de 0,25 s, et changer un multiplicateur recalcule toujours à partir de la
   base mémorisée (jamais cumulatif).

---

## 7. Installation

1. Copiez le dossier `mods\grip_menu\` (`mod.json`, `main.gd`, `mod.pck`) dans
   `%APPDATA%\TLD\mods\grip_menu\` (le dossier `grip_menu` contient ces trois fichiers à sa racine ;
   `src\` et `README.md` ne sont pas utiles à l'exécution).
2. Lancez le jeu : le loader monte `mod.pck` puis instancie `main.gd` (voir `mod_loader.log`).
3. Depuis le menu principal, ou en jeu par **Échap**, ouvrez **Mods** → **« Grip & surfaces »**
   (repli loader 0.1.0 : **Échap** → **« Grip & surfaces »** directement).

Le mod est fourni avec le dépôt mais **n'est pas copié par `install.ps1 -WithExamples`** ni par le
bouton « Installer les mods d'exemple » du gestionnaire (qui n'embarquent que `hello_world`,
`hello_menu` et `demo_override`). Il est compatible avec `attach_everything` (`load_order` 20,
scripts différents).

---

## 8. Reconstruire le PCK

Depuis la racine de `tld-mod-loader` (PowerShell 5.1, Godot 4.8 console et GDRE Tools, voir
`docs/pack-tool.md`) :

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools\pack_mod.ps1 -Src mods\grip_menu\src -Out mods\grip_menu\mod.pck
```

Le script compile les deux scripts `src\addons\alapok_vehicle\*.gd` en `.gdc` (bytecode 4.8.0),
écrit les `.gd.remap` et empaquette les 4 fichiers dans `mod.pck`.

---

## 9. Compatibilité et limites

- **Conflit de surcharge** : `mod.pck` remplace `res://addons/alapok_vehicle/vehicle.gd` et
  `res://addons/alapok_vehicle/vehicle_surfaces.gd`. Tout autre mod qui surcharge l'un de ces deux
  scripts entre en conflit : selon l'ordre de chargement (`load_order`), une seule version du script
  s'applique. Si la version de Grip Menu l'emporte (elle est montée après un mod de `load_order`
  inférieur), ses `static var` et son `KINDS` mutable sont nécessaires au fonctionnement ; si un mod
  de `load_order` supérieur écrase `vehicle.gd` par une version d'origine, le garde-fou de
  `_setup()` désactive proprement Grip Menu (message d'erreur, aucune page). **Compatible avec
  `attach_everything`** (`load_order: 20`), qui surcharge `tld_items/tld_start_items.gd`,
  `tld_attach.gd` et `tld_attachable.gd` (aucun fichier commun).
- **Version de jeu** : la surcharge est calée sur la version `2026/12/25` du jeu
  (`project.godot:21-22`). Une mise à jour du jeu peut modifier `vehicle.gd` ou
  `vehicle_surfaces.gd` et rendre la surcharge obsolète (voire incompatible) ; il faudra alors
  reconstruire le PCK depuis les nouveaux scripts décompilés.
- **Réglages locaux** : les valeurs sont stockées dans `%APPDATA%\TLD\settings.cfg` et ne sont
  **pas synchronisées en multijoueur**. Seuls les véhicules présents dans le groupe `vehicle` de la
  scène locale sont modifiés ; les valeurs de `VehicleSurfaces.KINDS` et les `static var` de
  `Vehicle` sont communes à tous les véhicules de la scène.
- **`dig_in_sand`** n'agit que sur le **visuel et le son** (rotation de roue, poussière) : le
  creusage ne modifie aucune force.
- **`STAND_GRIP`** (`grip/sand/stand_grip`) s'applique au maintien à l'arrêt sur **toutes** les
  surfaces, pas seulement le sable. `STAND_GAIN` et `FIRM_GROUNDS` sont passées en `static var`
  dans la surcharge mais ne sont pas exposées dans le menu (valeurs d'origine conservées).
- **Usure des pneus** : `grip/car/worn_loss` et `grip/car/bare_loss` sont bornées à **0.0 – 0.9**,
  comme les réglages Developer > Tyres du jeu (`dev/tyre_worn_loss`, `dev/tyre_bare_loss`), vers
  lesquels le mod les relaie (§ 5.5). Modifier `dev/tyre_*` (curseur Developer > Tyres ou section
  `[dev]` de `settings.cfg`) met à jour la clé `grip/car/...` correspondante et la ligne du menu,
  et inversement ; sans nœud `Tyres` (autre carte), l'écriture directe des statiques de `Vehicle`
  s'applique.
- **Sans `mod.pck`** (fichier retiré) : le mod se désactive proprement (message `ERROR` dans
  `mod_loader.log`, aucun réglage défini, aucune page ajoutée) ; les clés `[grip]` déjà présentes
  dans `settings.cfg` sont simplement ignorées.
- **Portée** : les réglages de surfaces s'appliquent aux roues en contact des véhicules
  **simulés localement** (`sim = not _remote and not freeze`, `vehicle.gd:1992`), donc les véhicules
  du joueur et les véhicules locaux ; un véhicule distant en multijoueur n'est pas simulé
  localement. Ces réglages ne touchent ni au terrain, ni aux modèles, ni aux autres scripts du jeu.
- **Sauvegardes** : aucune donnée n'est ajoutée aux sauvegardes de partie ; les réglages sont
  globaux pour le profil utilisateur.

---

## 10. Tests

Le rapport de test en jeu est **`docs/grip-menu-test.md`** ; les preuves (sorties de test,
journaux, captures) sont dans **`docs/evidence/grip_ev/`** (27 fichiers).

Résultats (28/12/2026, exe sandbox, Godot 4.8-stable, TLD Vibe-Loader 0.1.0) : smoke test de la
surcharge **18/18**, run 1 headless **72/72**, run 2 persistance **16/16**, run fenêtré 3440×1440
**75/75**, sanity finale `2 mod(s) chargé(s) sur 2` (`grip_menu` + `attach_everything`) ; aucune
ligne `ERROR` / `SCRIPT ERROR` dans les journaux (seuls les 3 `WARNING` d'UID `car04_*` habituels).
Physique (sable non fermé, 90 frames de gaz) : le grip 3.0 donne 3.244 m/s (slip 0.000) contre
0.352 m/s (slip 3.000) au grip 0.05 sur Car01 (4/4 roues sur `sand`) ; 2.939 contre 0.355 m/s sur
StartCar (6/6 roues) en fenêtré. Le premier run avait révélé un bug réel (`worn_loss` /
`bare_loss` écrasés par le nœud `Tyres`), corrigé dans le `main.gd` final (31 230 octets, SHA-256
`1bace726…`), puis revérifié.

Ces résultats portent sur la version **1.0.0** (page ajoutée directement au menu pause, TLD
Vibe-Loader 0.1.0) : ils restent valables pour la **1.1.0**, qui ne change que l'enregistrement de la
page (menu Mods du loader, `ModLoader.register_mod_page`, repli `Menu.add_page`), `mod.json` et la
documentation — réglages, interface `GripPage` et physique sont inchangés.

Historique détaillé, tableau des 72 + 16 + 75 vérifications et limites : `docs/grip-menu-test.md`.

---

## 11. Références

| Sujet | Fichier (relatif à `res://` sauf mention) | Lignes |
|---|---|---|
| Table des surfaces, `info`, `at` | `addons/alapok_vehicle/vehicle_surfaces.gd` | tout le fichier (courte) |
| Constantes de glisse et usure des pneus | `addons/alapok_vehicle/vehicle.gd` | 54-59, 88, 94-114, 233-236 |
| Physique des roues (`_wheels`) | `addons/alapok_vehicle/vehicle.gd` | 1991-2260 |
| `tyre_grip` | `addons/alapok_vehicle/vehicle.gd` | 3533-3536 |
| Groupes `vehicle` / `saveable` | `addons/alapok_vehicle/vehicle.gd` | 321-324 |
| Définition et stockage des réglages | `addons/alapok_core/settings.gd` | 36-37, 95-119, 159-195, 285-297, 324-339 |
| Clés `info` et `hidden` | `addons/alapok_core/setting_def.gd` | 15-17, 34, 89, 106, 122, 153-154 |
| Page du menu (`add_page`, `show_page`) | `addons/alapok_menu/menu.gd` | 45, 414-442, 499-500 |
| Ligne de réglage | `addons/alapok_menu/setting_row.gd` | 46, 167 |
| Valeurs par véhicule (contexte vanilla) | `addons/tld_items/tld_car.gd`, `tld_bike.gd`, `tld_bus_joint.gd`, `car01_vehicle.gd` | `tld_car.gd:917-922,3027-3030` ; `tld_bike.gd:59-60,152,156-159` ; `tld_bus_joint.gd:27,70` ; `car01_vehicle.gd:1107` |
| Usure des pneus (côté jeu) | `addons/tld_items/tld_tyres.gd`, `tld_world.gd` | `tld_tyres.gd:24-25,39-49,52-59` ; `tld_world.gd:969` |
| Architecture du jeu | `docs/game-architecture.md` | § Véhicules et conduite, Réglages, Menu et outils de développement |
| Rapport de test | `docs/grip-menu-test.md`, `docs/evidence/grip_ev/` | — |
| Mod (dépôt) | `mods/grip_menu/main.gd` (`:54-56`, `:399-412`, `:449-515`, `:590-646`, `:700-725`, `:774-973`), `mod.json`, `mod.pck`, `src/…`, `README.md` | — |
| Enregistrement de la page (`register_mod_page`) | `loader/mod_loader.gd` (dépôt), autoload `ModLoader` du loader 0.2.0 | — |