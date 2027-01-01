# Grip Menu

Mod pour **TLD Vibe-Loader** (*The Long Drive*, Godot 4.8) qui ajoute une page
**« Grip & surfaces »** au menu **Mods** natif du loader (bouton **« Mods »** du menu principal et du
menu pause) pour régler à chaud le grip des surfaces, la fermeté du sable, la dérive au gaz, les
multiplicateurs par véhicule et l'usure des pneus.
Version actuelle : **1.2.0** (`id` `grip_menu`, `load_order: 15`). Mod **GDScript + PCK** : `main.gd`
et `mod.pck` (surcharge de `vehicle_surfaces.gd` et `vehicle.gd`).

## Ce que fait le mod

- **Page « Grip & surfaces »** enregistrée dans le menu **Mods** natif du loader avec
  `ModLoader.register_mod_page("grip_menu", "Grip & surfaces", builder, {order = 15, description = …})` :
  elle est accessible par le bouton **« Mods »** du menu principal et du menu pause. Ce n'est plus un
  bouton direct du menu pause ; la page directe (`Menu.add_page`, menu pause seulement) ne reste
  que comme repli pour un loader 0.1.0. Trois onglets :
  1. **Surfaces** : sélecteur des 12 surfaces (Asphalte, Béton, Bois, Métal, Roche, Gravier, Terre,
     Herbe, Sable, Boue, Neige, Glace ; Sable par défaut) et 5 réglages par surface : **Grip**,
     **Grip latéral**, **Grip en patinage**, **Résistance au roulement**, **Projection (spray)**.
  2. **Sable & dérive** : fermeté du sable à vitesse, grip à l'arrêt, seuil de surface meuble,
     dérive au gaz (`power_oversteer`) et seuil de burnout.
  3. **Véhicules & pneus** : multiplicateurs appliqués à tous les véhicules (grip, grip latéral,
     frein à main, plancher de grip), modes `dig_in_sand` et `power_oversteer`
     (D'origine / Activé / Désactivé) et pertes de grip des pneus usés ou des jantes nues.
- **Pied de page** : bouton **« Réinitialiser Grip »** (un premier clic demande confirmation, un
  second clic dans les 3 s remet les 79 réglages à leur valeur d'origine) et mention « Appliqué
  immédiatement · sauvegardé dans settings.cfg ».
- **Application immédiate** : chaque changement agit sur la physique en cours de partie, sans
  redémarrage. Les valeurs sont enregistrées dans `%APPDATA%\TLD\settings.cfg` (section `[grip]`) et
  réappliquées à chaque démarrage, même si le menu n'est jamais ouvert.
- **Surcharge PCK** (`mod.pck`) : deux scripts du jeu seulement —
  - `res://addons/alapok_vehicle/vehicle_surfaces.gd` : la table d'origine devient `const VANILLA`
    (lecture seule) et une copie mutable `static var KINDS` est remplie au chargement
    (`_static_init`) ; `info()`, `at()`, `DEFAULT` et `LAYERS` sont inchangés ;
  - `res://addons/alapok_vehicle/vehicle.gd` : 13 constantes passent en `static var` (mêmes noms,
    mêmes valeurs) pour être réglables à chaud : `STAND_GAIN`, `STAND_GRIP`, `FIRM_GROUNDS`,
    `FIRM_FROM`, `FIRM_AT`, `FIRM_AGAIN`, `LOOSE_TAIL`, `LOOSE_SPRAY`, `TAIL_STEER`, `TAIL_GAS`,
    `TAIL_BUILD`, `TAIL_GONE`, `BURNOUT_K`. Aucune autre modification (`worn_loss` et `bare_loss`
    étaient déjà des `static var`).
- Si `mod.pck` est absent ou si un autre mod écrase ces scripts par une version non surchargée, le
  mod se désactive proprement : message d'erreur dans `mod_loader.log`, aucun réglage défini, aucune
  page ajoutée.

## Utilisation

1. Copiez le dossier `mods\grip_menu\` (`mod.json`, `main.gd`, `mod.pck`) dans
   `%APPDATA%\TLD\mods\grip_menu\`.
2. Lancez le jeu. La page est listée dans le bouton **« Mods »** du menu principal et du menu pause.
3. Depuis le menu principal, ou en jeu par **Échap**, ouvrez **Mods** puis cliquez sur
   **« Grip & surfaces »**.
4. Réglez avec les curseurs (ou les boutons de choix pour les modes) : l'effet est immédiat.
   Pour tout remettre d'origine : **« Réinitialiser Grip »**, puis confirmez dans les 3 s. Le bouton
   **« ← Retour »** de la page Mods ramène à la liste des mods.

## Onglet « Surfaces »

Choisissez une surface dans le sélecteur **Surface**, puis réglez ses 5 paramètres :

| Surface | `grip` | `side` | `spin` | `roll` | `spray` |
|---|---|---|---|---|---|
| Asphalte (`asphalt`) | 1.0 | 1.0 | 0.95 | 0.0 | 0.0 |
| Béton (`concrete`) | 0.95 | 1.0 | 0.95 | 0.0 | 0.0 |
| Bois (`wood`) | 0.8 | 1.0 | 0.925 | 0.0 | 0.0 |
| Métal (`metal`) | 0.7 | 1.0 | 0.9 | 0.0 | 0.0 |
| Roche (`rock`) | 0.85 | 1.0 | 0.925 | 0.0 | 0.1 |
| Gravier (`gravel`) | 0.66 | 0.9 | 0.875 | 0.02 | 0.6 |
| Terre (`dirt`) | 0.7 | 0.92 | 0.875 | 0.015 | 0.5 |
| Herbe (`grass`) | 0.6 | 0.9 | 0.85 | 0.015 | 0.3 |
| Sable (`sand`) | 0.36 | 1.2 | 0.93 | 0.035 | 1.0 |
| Boue (`mud`) | 0.34 | 0.8 | 0.8 | 0.07 | 0.8 |
| Neige (`snow`) | 0.3 | 0.85 | 0.825 | 0.035 | 0.7 |
| Glace (`ice`) | 0.1 | 1.0 | 0.9 | 0.0 | 0.0 |

(Valeurs par défaut = table d'origine du jeu, `VehicleSurfaces.VANILLA`.)

| Paramètre | Libellé | Bornes | Pas | Rôle dans la physique |
|---|---|---|---|---|
| `grip` | Grip | 0 – 3 | 0.01 | **Adhérence** de la surface : multiplie la force d'appui de la roue (sable 0.36, asphalte 1.0). |
| `side` | Grip latéral | 0 – 3 | 0.01 | **Multiplicateur latéral** (virages, frein à main) : `f_lat` est proportionnelle à `grip × side`. |
| `spin` | Grip en patinage | 0 – 1 | 0.01 | **Part du grip conservée en patinage** : quand la roue motrice patine, la limite d'adhérence passe de `grip` à `grip × spin` (1 = aucune perte). |
| `roll` | Résistance au roulement | 0 – 0.3 | 0.005 | **Frein moteur proportionnel à la charge** de la roue (0 = aucun). |
| `spray` | Projection (spray) | 0 – 1.5 | 0.05 | **Poussière / projection** ; à partir de **0.3**, la surface compte comme **meuble** pour le creusage dans le sable (seuil fixe 0.3) et pour la dérive au gaz (seuil « Seuil de surface meuble »). |

## Onglet « Sable & dérive »

| Réglage | Défaut | Bornes | Pas | Unité | Clé dans `settings.cfg` |
|---|---|---|---|---|---|
| Fermeté du sable : début | 35.0 | 0 – 200 | 1.0 | km/h | `grip/sand/firm_from` |
| Fermeté du sable : complète | 100.0 | 0 – 300 | 1.0 | km/h | `grip/sand/firm_at` |
| Redevient meuble après | 0.3 | 0.05 – 2.0 | 0.05 | s | `grip/sand/firm_again` |
| Grip à l'arrêt (minimum) | 0.9 | 0 – 3 | 0.01 | — | `grip/sand/stand_grip` |
| Seuil de surface meuble (spray) | 0.3 | 0 – 1.5 | 0.05 | — | `grip/sand/loose_spray` |
| Grip latéral en dérive | 0.45 | 0 – 1 | 0.05 | — | `grip/sand/loose_tail` |
| Dérive : braquage mini | 0.5 | 0 – 0.85 | 0.05 | — | `grip/sand/tail_steer` |
| Dérive : gaz mini | 0.3 | 0 – 0.75 | 0.05 | — | `grip/sand/tail_gas` |
| Dérive : montée | 0.6 | 0.05 – 3.0 | 0.05 | s | `grip/sand/tail_build` |
| Dérive : retour | 0.25 | 0.05 – 3.0 | 0.05 | s | `grip/sand/tail_gone` |
| Seuil de burnout | 0.55 | 0 – 2.0 | 0.05 | — | `grip/sand/burnout_k` |

**Fermeté du sable à vitesse.** Le sable (`sand`) devient **ferme** en roulant : la fermeté est
interpolée linéairement entre **35 km/h** (début) et **100 km/h** (complète) — le grip de la surface
rejoint 1.0 et le multiplicateur latéral revient de 1.2 à 1.0. Le sable **redevient meuble** pendant
**0.3 s** après un patinage (`slip > 0.2`), un freinage fort, une roue bloquée au frein à main ou une
glissade latérale (`> 1.5 m/s`). « Grip à l'arrêt (minimum) » est le grip plancher utilisé à l'arrêt
(sur toutes les surfaces).

**Dérive au gaz.** Sur les propulsions équipées de `power_oversteer`, braquer (au-delà de « braquage
mini ») avec du gaz (au-delà de « gaz mini ») active une dérive : sur les surfaces **meubles**
(`spray` ≥ seuil de surface meuble), les roues arrière perdent la fermeté du sable et leur grip
latéral est multiplié par « Grip latéral en dérive » (0.45 par défaut). « Montée » et « retour »
sont les temps de montée et de retour de la dérive.

## Onglet « Véhicules & pneus »

| Réglage | Défaut | Bornes / options | Pas | Clé dans `settings.cfg` |
|---|---|---|---|---|
| Grip des véhicules (×) | 1.0 | 0.1 – 5.0 | 0.05 | `grip/car/grip_mult` |
| Grip latéral (×) | 1.0 | 0.1 – 5.0 | 0.05 | `grip/car/side_mult` |
| Frein à main (×) | 1.0 | 0.05 – 4.0 | 0.05 | `grip/car/handbrake_mult` |
| Plancher de grip | 0.0 | 0 – 2.0 | 0.01 | `grip/car/min_grip_floor` |
| Creusage dans le sable | D'origine | D'origine / Activé / Désactivé | — | `grip/car/dig_mode` |
| Dérive au gaz | D'origine | D'origine / Activé / Désactivé | — | `grip/car/oversteer_mode` |
| Perte grip pneu usé | 0.3 | 0 – 0.9 | 0.05 | `grip/car/worn_loss` |
| Perte grip jante nue | 0.6 | 0 – 0.9 | 0.05 | `grip/car/bare_loss` |

**Multiplicateurs.** Le mod mémorise les valeurs d'origine de **chaque véhicule** la première fois
qu'il le voit (méta `grip_menu_base`) puis les multiplie : `grip = base × grip_mult`,
`side_grip = base × side_mult`, `handbrake_grip = base × handbrake_mult`, et
`min_ground_grip = max(base, min_grip_floor)` pour le plancher. Les valeurs ainsi mises à l'échelle
sont celles du jeu : voiture 1.15 / 1.0 / 0.5, moto 1.6 / 2.5 / 0.5 avec un plancher de 0.62
(conservé), chariot élévateur 1.7 / 1.8 ; le bus articulé garde son `side_k` de 0.5 sur les roues
arrière. Les modes **Creusage dans le sable** (`dig_in_sand`) et **Dérive au gaz** (`power_oversteer`)
sont « D'origine » par défaut (valeur propre de chaque véhicule) ; « Activé » ou « Désactivé » les
forcent sur tous les véhicules. Les multiplicateurs et les modes sont réappliqués immédiatement à
chaque changement, puis re-balayés toutes les 0.25 s (un véhicule qui apparaît en cours de partie
est pris en compte). « Perte grip pneu usé » et « Perte grip jante nue » règlent la perte de grip
d'un pneu usé à 100 % (−30 % par défaut) et d'une roue sans pneu (−60 % par défaut).

**Pneus.** Dans le jeu, le nœud `Tyres` (`tld_tyres.gd`) réécrit `Vehicle.worn_loss` et
`Vehicle.bare_loss` depuis les réglages **Developer > Tyres** (`dev/tyre_worn_loss`,
`dev/tyre_bare_loss`) à chaque changement de réglage : une écriture directe serait écrasée. Le mod
relaie donc « Perte grip pneu usé » et « Perte grip jante nue » vers ces deux réglages du jeu
(bornés comme eux à **0 – 0.9**, pas 0.05) : régler l'un met l'autre à jour, dans les deux sens
(notre page ou Developer > Tyres) ; « Réinitialiser Grip » remet les deux à 0.3 / 0.6. Sans nœud
`Tyres` (autre carte), le mod écrit directement `Vehicle.worn_loss` / `Vehicle.bare_loss`.

## Persistance

Tous les réglages (79 clés : 60 surfaces + 11 sable & dérive + 8 véhicules) sont enregistrés par
l'autoload `Settings` du jeu sous le préfixe `grip/`, donc dans la section **`[grip]`** de
`%APPDATA%\TLD\settings.cfg` :

```ini
[grip]
surf/sand/grip=0.85
sand/firm_from=60.0
car/grip_mult=1.5
car/dig_mode=2
```

- Les définitions sont **cachées** (`hidden`) : elles n'ajoutent aucun onglet dans la page Réglages du
  jeu ; la seule interface est la page « Grip & surfaces » du menu Mods (menu principal et pause).
- Les clés restées à leur **valeur par défaut** ne sont pas écrites dans `settings.cfg`.
- **Usure des pneus** : « Perte grip pneu usé » et « Perte grip jante nue » sont aussi écrites dans
  les réglages du jeu `dev/tyre_worn_loss` / `dev/tyre_bare_loss` (section `[dev]` de
  `settings.cfg`, ex. `dev/tyre_worn_loss=0.45`) tant qu'elles diffèrent de leur défaut ; elles en
  disparaissent au reset.
- **« Réinitialiser Grip »** remet les 79 clés à leur valeur d'origine ; elles disparaissent alors
  de `settings.cfg` à la sauvegarde suivante (1 s).
- Les valeurs sont **globales** (même profil utilisateur, toutes parties) et réappliquées à chaque
  démarrage, sans ouvrir le menu.

## Installation

Copiez `mods\grip_menu\` (`mod.json`, `main.gd`, `mod.pck`) dans `%APPDATA%\TLD\mods\grip_menu\`,
puis lancez le jeu. Le mod est fourni avec le dépôt mais **n'est pas copié par
`install.ps1 -WithExamples`** ni par le bouton « Installer les mods d'exemple » du gestionnaire
(seuls `hello_world`, `hello_menu` et `demo_override` le sont).

Pour désinstaller : retirez le dossier `%APPDATA%\TLD\mods\grip_menu\` (les clés `[grip]` restantes
sont ignorées). Retirer seulement `mod.pck` désactive proprement le mod (message `ERROR` dans
`mod_loader.log`, aucune page ajoutée).

## Compatibilité et limites

- **Loader** : le menu **Mods** natif demande **TLD Vibe-Loader 0.2.0+**. Le mod s'y enregistre avec
  l'API documentée `ModLoader.register_mod_page(mod_id, title, builder, {order, description})`
  (`"grip_menu"`, `"Grip & surfaces"`, `_build_page`, `{order = 15, description = …}`). Avec un
  loader plus ancien (0.1.0), ou si la page Mods du loader est absente (`register_mod_page` non
  fourni ou en échec), le repli `Menu.add_page("grip", "Grip & surfaces", builder, 15, Menu.IN_GAME)`
  ajoute la page directement au menu pause.
- **Load order 15** : le mod surcharge `addons/alapok_vehicle/vehicle.gd` et
  `addons/alapok_vehicle/vehicle_surfaces.gd`. Tout autre mod qui surcharge l'un de ces deux scripts
  entre en conflit : selon l'ordre de chargement, une seule version du script s'applique. Compatible
  avec `attach_everything` (`load_order: 20`, scripts `tld_items/*` différents).
- **Version de jeu** : la surcharge est calée sur la mise à jour du jeu du **31/12/2026** (branche
  beta `new-test`). Les deux scripts surchargés (`vehicle.gd`, `vehicle_surfaces.gd`) ont été
  refusionnés à 3 voies sur les nouvelles sources du jeu, sans conflit : les correctifs grip,
  sable et usure du mod restent identiques. Une mise à jour ultérieure peut la rendre obsolète
  (le mod se désactive alors proprement si une version non surchargée l'emporte).
- **Réglages locaux** : pas synchronisés en multijoueur.
- **Creusage dans le sable** (`dig_in_sand`) : visuel et son seulement (rotation des roues,
  poussière), aucune force modifiée.
- **Valeurs hors menu** : `STAND_GAIN` et `FIRM_GROUNDS` sont passées en `static var` par la
  surcharge mais ne sont pas exposées ; « Grip à l'arrêt (minimum) » s'applique à toutes les
  surfaces ; les bornes hautes de « braquage mini » et « gaz mini » restent 0.9 et 0.8.
- **Usure des pneus** : les pertes de grip sont bornées à 0.9 dans le menu comme dans
  Developer > Tyres ; modifier `dev/tyre_worn_loss` / `dev/tyre_bare_loss` dans la page Developer
  (ou la section `[dev]` de `settings.cfg`) met à jour « Perte grip pneu usé » / « Perte grip jante
  nue », et inversement.
- Aucune sauvegarde de partie n'est modifiée ; le terrain, les modèles et les autres scripts du jeu
  ne sont pas touchés.

## Reconstruire le PCK

Depuis la racine de `tld-mod-loader` (PowerShell 5.1, Godot 4.8 console et GDRE Tools) :

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools\pack_mod.ps1 -Src mods\grip_menu\src -Out mods\grip_menu\mod.pck
```

Le script compile les deux scripts `src\addons\alapok_vehicle\*.gd` (`vehicle_surfaces.gd`,
`vehicle.gd`) en `.gdc` (bytecode 4.8.0), écrit les `.gd.remap` et empaquette les 4 fichiers dans
`mod.pck`.

## Documentation

Documentation technique complète (mécanique de la physique, les 79 clés avec bornes et pas,
garde-fou, relais de l'usure des pneus) : `tld-mod-loader/docs/grip-menu.md`. Rapport de test en
jeu : `tld-mod-loader/docs/grip-menu-test.md` (28/12/2026 : 72/72 headless, 16/16 persistance,
75/75 fenêtré) ; preuves : `tld-mod-loader/docs/evidence/grip_ev/` (27 fichiers).

## Historique

- **1.2.0 (01/01/2027)** — compatible avec la mise à jour du jeu du 31/12/2026 : `vehicle.gd` et
  `vehicle_surfaces.gd` refusionnés sur les sources du nouveau jeu, PCK recompilé, validé en test
  isolé (0 erreur, page « Grip & surfaces » enregistrée, chargement terminé).
- **1.1.0** — page « Grip & surfaces » enregistrée dans le menu Mods natif du loader (0.2.0+) ;
  version précédente, calée sur le jeu du 25/12/2026.