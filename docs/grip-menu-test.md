# Grip Menu — test en jeu

> **Note (28/12/2026) — portée du rapport** : ce rapport est la validation historique de **Grip
> Menu 1.0.0**, dont la page était ajoutée directement au menu pause. Depuis la version **1.1.0**,
> la page est atteinte par le bouton **« Mods »** natif du loader (enregistrement
> `ModLoader.register_mod_page`) ; les réglages et la physique du mod sont inchangés. Le reste de ce
> rapport n'est pas modifié.

> **Résultat (28/12/2026)** : smoke test de la surcharge PCK **18/18**, run 1 headless **72/72**,
> run 2 persistance **16/16**, run fenêtré 3440×1440 **75/75**, sanity finale
> `2 mod(s) chargé(s) sur 2` ; aucune ligne `ERROR` / `SCRIPT ERROR` dans les journaux. Un bug
> réel (`worn_loss` / `bare_loss` écrasés par le nœud `Tyres` du jeu) a été trouvé au premier run,
> corrigé dans `main.gd` (version finale : 31 230 octets, SHA-256 `1bace726…`) puis revérifié.

Test réel du mod **Grip Menu** v1.0.0 (`mods\grip_menu\`, id `grip_menu`, `load_order: 15`) dans
*The Long Drive* (Godot 4.8-stable, TLD Vibe-Loader 0.1.0), exécuté le **28/12/2026** : smoke test
de la surcharge PCK à 20:43, puis passe complète de 20:58 à 21:09 (run fenêtré 21:06:48, run 1
headless 21:07:28, run 2 headless 21:07:49, sanity 21:08:26, nettoyage 21:09:10). Rapport brut de
la passe : `E:\godot\work\grip_ev\test_report.md` ; preuves : `docs\evidence\grip_ev\` (27 fichiers).

## Objectif

1. **Surcharge PCK** : vérifier que `mod.pck` (surcharge de `res://addons/alapok_vehicle/vehicle_surfaces.gd`
   et `res://addons/alapok_vehicle/vehicle.gd`) est monté par le loader, que `VehicleSurfaces.KINDS`
   est mutable (`VANILLA` reste en lecture seule) et que les `static var` de `Vehicle` sont
   modifiables à chaud.
2. **Contrat du mod** : vérifier en jeu, sans lecture de code seule, que `grip_menu` définit les
   **79 réglages** `grip/…` (60 surfaces, 11 sable & dérive, 8 véhicules) cachés avec les bons
   défauts et bornes, ajoute la page **« Grip & surfaces »** au menu pause (3 onglets, pied de
   page), applique chaque changement immédiatement (surfaces, statiques `Vehicle`, multiplicateurs
   par véhicule, modes, pneus) et réinitialise tout par le bouton à double clic.
3. **Persistance** : vérifier qu'après un premier lancement les valeurs choisies (et elles seules)
   sont écrites dans `%APPDATA%\TLD\settings.cfg` (section `[grip]`), réappliquées au lancement
   suivant sans ouvrir le menu, reflétées dans l'interface, puis effacées par le reset.
4. **Physique** : prouver que les réglages agissent sur la simulation (banc : même véhicule, même
   piste de sable, grip faible 0.05 contre grip fort 3.0).
5. **Captures** : capturer la page du menu pause en 3440×1440 (trois onglets).
6. **Nettoyage** : restaurer `%APPDATA%\TLD`, installer le mod final seul (sans le mod de test),
   vérifier par un lancement de contrôle (sanity) et consigner l'état final.

## Environnement

- **Jeu** : copie sandbox `C:\Users\Chris\AppData\Local\Temp\opencode\tld_sandbox\TheLongDrive.exe`
  (The Long Drive, Godot 4.8-stable official), dossier utilisateur `%APPDATA%\TLD` (= `user://`).
- **Loader** : TLD Vibe-Loader 0.1.0 (`%APPDATA%\TLD\mod_loader\mod_loader.gd`, `override.cfg`
  inchangé, 65 octets).
- **Mods dans `%APPDATA%\TLD\mods`** : `attach_everything` v1.3.4 (permanent, intact) + `grip_menu`
  (load_order 15) + mod(s) de test temporaires : `grip_smoke` (load_order 999, surcharge seule),
  `grip_test` (load_order 100, phase 1 / phase 2), `grip_dbg` (débogage du banc physique, supprimé).
- **Démarrage direct** : `[game] skip_main_menu=true` ajouté temporairement à `settings.cfg` par
  `set_skip.ps1` pour chaque lancement de test (retiré par la restauration).
- **Sauvegarde préalable** : `E:\godot\work\grip_ev\backup\` (`saves\` 20 fichiers, `settings.cfg`,
  `override.cfg`, `state_before.txt` avec SHA-256). Aucun processus TheLongDrive ne tournait avant
  le premier lancement.
- **Version testée** (fichiers du mod, hashes vérifiés dans `verification_nettoyage.txt`) :
  - `main.gd` final (après correctif pneus) : 31 230 octets, 952 lignes, SHA-256
    `1bace72603016f472508c8921349758a6d2dfbe3395585d563036d8c2b37c793` ;
  - `mod.json` : 499 octets, SHA-256 `a165dce3bf775985ba0b2d37d9ad5505950795101e9273c5cb70aabba384e85c` ;
  - `mod.pck` : 106 764 octets, SHA-256 `c7315c746b969d3422c5ba15b86449053822b90f5640a90355751b74263d3ed3`
    (2 `.gdc` + 2 `.gd.remap`, bytecode 4.8.0) ; sources `src\` inchangées.

## Méthode

- **Mod de test temporaire** (`grip_test`, `extends Node`, `process_mode = PROCESS_MODE_ALWAYS`,
  chargé par le loader comme un mod ordinaire) : journal `user://logs/grip_test.txt` (flush à chaque
  ligne, lignes `PASS` / `FAIL` / `INFO` / `SKIP`, puis `RESULT: …` et `DONE`). Harnais
  `E:\godot\work\grip_ev\run.ps1` : lance l'exe sandbox (headless ou fenêtré), attend `DONE`
  (poll 1 s), tue le processus (`Stop-Process`), copie `grip_test.txt`, `godot.log`,
  `mod_loader.log`, `stdout`/`stderr` et les PNG dans `out\`.
- **Smoke test** (`grip_smoke`, `load_order` 999, `mod.pck` du mod seul) : 18 vérifications de la
  surcharge (lecture seule de `VANILLA`, mutabilité de `KINDS`, `info()`, `at()` sur surface
  inconnue, écriture/relecture des `static var` de `Vehicle` et restauration, véhicules du groupe
  `vehicle`).
- **Run 1 (phase 1, headless)** : 72 vérifications — boot et autoloads, surcharge, 79 définitions
  (`hidden`, défauts, bornes, options), page du menu pause (entrée `IN_GAME`, ordre 15, 3 onglets,
  `SurfaceChoice` 12 entrées « Sable » présélectionné, 5 `SettingRow` par surface, lignes des deux
  autres onglets, pied de page), réglages par sliders/boutons, application immédiate (statiques
  `Vehicle`, `info()`, multiplicateurs, modes, pneus), persistance du reset, **test physique**,
  réinitialisation (1er clic = confirmation 3 s, 2e clic = 79 clés aux défauts), persistance (pose
  de 6 réglages, `[grip]` dans `settings.cfg`).
- **Run 2 (phase 2, headless)** : 16 vérifications — relance du jeu après le run 1 (mêmes
  `settings.cfg`) : valeurs relues au boot, appliquées sans ouvrir le menu (`info("sand").grip`,
  statiques, véhicules, pneus), interface qui reflète les valeurs persistées, puis reset et
  disparition de `[grip]` de `settings.cfg`.
- **Run fenêtré (3440×1440, sans argument)** : mêmes vérifications que le run 1 (72) + **3
  captures** (`grip_ev_page*.png`) = 75 checks ; véhicule du monde différent (`StartCar` au lieu de
  `Car01`, cf. `world_seed` aléatoire) et banc physique rejoué sur ce véhicule.
- **Test physique** (dans `grip_test`, détaillé plus bas) : piste de sable dégagée sur le terrain
  naturel + plancher `GripTestFloor`, 90 frames de gaz à `grip` de surface 0.05 puis 3.0.
- **Sanity finale** : lancement headless des seuls mods définitifs (`grip_menu`, `attach_everything`),
  sans mod de test.

## Résultats

### Vue d'ensemble des lancements

| Lancement | Heure (28/12/2026) | Mode | Mod de test | Résultat | Erreurs dans les journaux |
|---|---|---|---|---|---|
| Smoke | 20:43:06 (≈ 8 s) | headless | `grip_smoke` (surcharge seule) | **PASS 18/18**, 0 skipped | 0 erreur, 3 WARNING UID `car04_*` habituels |
| Run fenêtré | 21:06:48 → 21:07:15 (≈ 20 s) | fenêtré 3440×1440 | `grip_test` phase 1 + captures | **PASS 75/75**, 0 skipped | 0 erreur, 3 WARNING UID |
| Run 1 | 21:07:28 → 21:07:48 (≈ 14 s après `DONE`) | headless | `grip_test` phase 1 | **PASS 72/72**, 0 skipped | 0 erreur, 3 WARNING UID |
| Run 2 | 21:07:49 → 21:08:05 (≈ 10 s) | headless | `grip_test` phase 2 (persistance) | **PASS 16/16**, 0 skipped | 0 erreur, 3 WARNING UID |
| Sanity finale | 21:08:26 (≈ 18 s) | headless | aucun (mods définitifs seuls) | `2 mod(s) chargé(s) sur 2` (`grip_menu`, `attach_everything`) | 0 erreur, 3 WARNING UID |

- **`mod_loader.log`** de chaque run : `grip_menu` trouvé (`load_order=15`, entrée `main.gd`), PCK
  `mod.pck` découvert et monté, entrée `main.gd` chargée (nœud `Mod_grip_menu`), `Mod 'grip_menu'
  (Grip Menu v1.0.0) chargé [1/N]` ; `attach_everything` v1.3.4 chargé ; `grip_test` chargé pendant
  les runs ; aucune ligne `ERROR`. En sanity : `2 mod(s) chargé(s) sur 2 dossier(s)`.
- **`godot.log` / `stdout` / `stderr`** : aucune ligne `SCRIPT ERROR`, `ERROR`, `Parse Error`,
  `Failed` ; uniquement les 3 `WARNING` d'UID `car04_*` habituels (`car04_bal`, `car04_jobb`,
  `car04_kmh`).
- **Décompte** : 72 checks en headless ; le contrôle 12 (captures) y est journalisé
  `INFO 12 capture d'ecran ignoree en mode headless` (hors décompte) ; en fenêtré il compte 3
  vérifications (une par PNG), d'où **72 + 3 = 75**.
- **Extrait `settings.cfg` après le run 1** (section `[grip]`) : `surf/sand/grip=0.85`,
  `sand/firm_from=60.0`, `sand/firm_again=0.6000000000000001`, `car/grip_mult=1.5`,
  `car/dig_mode=2`, `car/worn_loss=0.45` — exactement les 6 clés choisies, aucune clé non choisie.
  Le réglage `[dev] tyre_worn_loss=0.45` est écrit par le relais vers `tld_tyres.gd` (correctif
  pneus) et disparaît au reset.

### Tableau des vérifications — run 1 headless (72/72) et fenêtré (75/75)

| N° | Vérification | Résultat | Chiffres clés (run 1 headless ; fenêtré identique sauf mention) |
|---|---|---|---|
| 1.1 | Scène `TldWorld` + autoloads `Settings` / `Menu` | PASS | scène `TldWorld` atteinte en 0,0 s après le boot |
| 1.2 | ≥ 1 véhicule dans le groupe `vehicle` | PASS | 2 (Car01, Bike01 ; fenêtré : StartCar, Bike01) |
| 1.3 | Mod prêt (`Settings.has("grip/surf/sand/grip")`) après ~1 s | PASS | défini en 0,9 s (fenêtré : 1,1 s) |
| 2.1 | `VehicleSurfaces.KINDS` non read-only (`VANILLA` read-only) | PASS | `KINDS.is_read_only()=false`, `VANILLA.is_read_only()=true` |
| 2.2 | `VehicleSurfaces.info("sand").grip` = attendu | PASS | 0.36 (phase 1), 0.85 (phase 2) |
| 2.3 | `VehicleSurfaces.VANILLA["sand"]["grip"] == 0.36` | PASS | 0.36 |
| 2.4 | Statiques `Vehicle` accessibles | PASS | FIRM_FROM 9.7222, FIRM_AT 27.7778, FIRM_AGAIN 0.3, STAND_GAIN 0.3, STAND_GRIP 0.9, LOOSE_TAIL 0.45, LOOSE_SPRAY 0.3, TAIL_STEER (0.5, 0.9), TAIL_GAS (0.3, 0.8), TAIL_BUILD 0.6, TAIL_GONE 0.25, BURNOUT_K 0.55, worn_loss 0.3, bare_loss 0.6 |
| 3.1 | 79 réglages `grip/…` définis, `hidden == true`, défauts corrects | PASS | 79/79 trouvés, 0 écart (60 surfaces + 11 sable + 8 véhicules) |
| 3.2 | Options des modes = `[D'origine, Activé, Désactivé]` | PASS | `dig_mode` et `oversteer_mode` |
| 3.3 | Bornes min/max/step des 18 sliders utilisés par les tests | PASS | ex. `surf/sand/grip` [0.0–3.0 pas 0.01], `sand/firm_from` [0.0–200.0 pas 1.0], `sand/firm_at` [0.0–300.0 pas 1.0], `car/grip_mult` [0.1–5.0 pas 0.05], **`car/worn_loss` et `car/bare_loss` [0.0–0.9 pas 0.05]**, `sand/tail_steer` [0.0–0.85 pas 0.05] |
| 3.4 | Aucun réglage `grip/…` visible dans la page Réglages normale | PASS | 0 visible ; pages visibles : Video, Audio, Controls, Game, Developer, Multiplayer, Character |
| 4.1 | `Menu.open("grip")` : ouvert, page `grip`, arbre en pause | PASS | `is_open=true`, `current_page='grip'`, `paused=true` |
| 4.2 | `Menu.layout` + bouton de navigation `grip` intitulé « Grip & surfaces » | PASS | bouton présent dans `%Nav` |
| 4.3 | Entrée interne : `menus == Menu.IN_GAME`, order 15, builder | PASS | `menus=1 (IN_GAME)`, `order=15` |
| 4.4 | Racine `GripPage` (VBoxContainer) | PASS | `name=GripPage`, classe VBoxContainer |
| 4.5 | `Tabs` : 3 onglets aux titres exacts | PASS | `["Surfaces", "Sable & dérive", "Véhicules & pneus"]` |
| 4.6 | Onglet 0 : `SurfacesScroll` > `Rows` (VBox) | PASS | ScrollContainer + VBox |
| 4.7 | `SurfaceChoice` : 12 entrées, « Sable » présélectionné (index 8) | PASS | 12 items : Asphalte … Glace ; index 8 = Sable |
| 4.8 | `SurfaceRows` : 5 `SettingRow` (sable) avec `HSlider` | PASS | `grip`, `side`, `spin`, `roll`, `spray` |
| 4.9 | Lignes des onglets « Sable & dérive » (2) et « Véhicules & pneus » (3) présentes | PASS | 5 lignes, 0 anomalie (`grip_sand_firm_from`, `grip_sand_burnout_k` ; `grip_car_grip_mult`, `grip_car_dig_mode` à 3 boutons, `grip_car_worn_loss`) |
| 4.10 | `Footer` / `ResetButton` présents | PASS | texte « Réinitialiser Grip » |
| 5.1 | Slider `grip_surf_sand_grip` = 0.8 → Settings et `info("sand").grip` = 0.8 (immédiat, menu ouvert/en pause) | PASS | `paused=true`, Settings 0.8, info 0.8 |
| 5.2 | Slider = 0.05 → 0.05 | PASS | Settings 0.05, info 0.05 |
| 6.1 | `SurfaceChoice.select(9)` + `item_selected.emit(9)` → 5 lignes `mud`, 1re `grip_surf_mud_grip`, slider 0.34 | PASS | noms `grip_surf_mud_*` |
| 6.2 | Slider `mud/grip` = 0.5 → `info("mud").grip == 0.5` | PASS | 0.5 |
| 6.3 | Retour sable (8) + signal → lignes `sand`, slider = valeur courante | PASS | slider 0.05 = valeur courante (puis clé `mud` remise au défaut) |
| 7.1 | `firm_from` 50 → `FIRM_FROM` ≈ 50/3.6 | PASS | 13.8889 |
| 7.2 | `firm_at` 120 → `FIRM_AT` ≈ 120/3.6 | PASS | 33.3333 |
| 7.3 | Sécurité : `firm_from` 200 puis `firm_at` 100 → `FIRM_AT` > `FIRM_FROM` | PASS | 55.5556 / 55.8333 (= 201/3.6) |
| 7.4 | Retour 35 / 100 → 9.7222 / 27.7778 | PASS | 9.7222 / 27.7778 |
| 7.5 | `firm_again` 0.5 → `FIRM_AGAIN` 0.5 | PASS | 0.5 |
| 7.6 | `loose_tail` 0.3 → `LOOSE_TAIL` 0.3 | PASS | 0.3 |
| 7.7 | `tail_steer` 0.6 → `TAIL_STEER` (0.6, 0.9) | PASS | x=0.6, y=0.9 |
| 7.8 | `tail_gas` 0.5 → `TAIL_GAS` (0.5, 0.8) | PASS | x=0.5, y=0.8 |
| 7.9 | `burnout_k` 0.7 → `BURNOUT_K` 0.7 | PASS | 0.7 |
| 7.10 | `stand_grip` 1.2 → `STAND_GRIP` 1.2 | PASS | 1.2 |
| 7.11 | `loose_spray` 0.4 → `LOOSE_SPRAY` 0.4 | PASS | 0.4 |
| 7.12 | `tail_build` 0.9 / `tail_gone` 0.4 | PASS | 0.9 / 0.4 |
| 7.13 | Reset des 11 clés sable → statiques vanilla | PASS | 35/100 km/h, 0.3, 0.9, 0.3, 0.45, (0.5, 0.9), (0.3, 0.8), 0.6, 0.25, 0.55 |
| 8.0 | Méta `&"grip_menu_base"` sur chaque véhicule | PASS | 2/2 |
| 8.1 | `grip_mult` 2.0 → `grip = base × 2.0` (immédiat) | PASS | Car01 1.15→2.3 ; Bike01 1.6→3.2 |
| 8.2 | `side_mult` 1.5 → `side_grip = base × 1.5` | PASS | 1.0→1.5 ; 2.5→3.75 |
| 8.3 | `handbrake_mult` 2.0 → `handbrake_grip = base × 2.0` | PASS | 0.5→1.0 (les deux) |
| 8.4 | `min_grip_floor` 0.5 → `min_ground_grip = max(base, 0.5)` | PASS | Car01 0.5 ; Bike01 0.62 |
| 8.5 | `worn_loss` 0.5 → `Vehicle.worn_loss == 0.5` | PASS | 0.5 (après correctif pneus, cf. historique) |
| 8.6 | `bare_loss` 0.4 → `Vehicle.bare_loss == 0.4` | PASS | 0.4 |
| 8.7 | `dig_mode` 2 (bouton « Désactivé ») → Settings 2, tous `dig_in_sand == false` | PASS | Car01 false, Bike01 false |
| 8.8 | `dig_mode` 1 (bouton « Activé ») → tous `true` | PASS | true / true |
| 8.9 | `dig_mode` 0 (« D'origine ») → base | PASS | Car01 true, Bike01 false |
| 8.10 | `oversteer_mode` 2 → tous `power_oversteer == false` | PASS | false / false |
| 8.11 | `oversteer_mode` 1 → tous `true` | PASS | true / true |
| 8.12 | `oversteer_mode` 0 → base | PASS | Car01 true, Bike01 false |
| 8.13 | Reset des 8 clés véhicule → statiques et véhicules aux bases, non `chosen` | PASS | worn_loss 0.3, bare_loss 0.6 |
| 8.14 | `Menu.close(false)` : menu fermé, arbre reprend | PASS | `is_open=false`, `paused=false` (puis `_unpause()` avant le banc physique) |
| 9.1–9.10 | Physique (8 checks : 9.1, 9.4 à 9.10 ; 9.2 et 9.3 sont des `INFO`) | PASS | voir « Test physique » |
| 10.1 | Valeurs non défaut en place avant reset (sand 0.9, ice 0.2, firm_again 0.5, grip_mult 1.8, dig 2, worn_loss 0.45, tail_gas 0.45) | PASS | appliquées |
| 10.2 | 1er clic `ResetButton` → texte de confirmation, pas de reset | PASS | « Réinitialiser Grip » → « Confirmer la réinitialisation ? » |
| 10.3 | 2e clic → 79 clés aux défauts, `is_chosen == false` | PASS | 0 écart ; texte « Réinitialiser Grip » rétabli |
| 10.4 | Table `KINDS == VANILLA` (60 valeurs) | PASS | 0 écart, sand 0.36 |
| 10.5 | Statiques `Vehicle` vanilla | PASS | FIRM_FROM 9.7222, FIRM_AT 27.7778, FIRM_AGAIN 0.3, STAND_GRIP 0.9, LOOSE_SPRAY 0.3, LOOSE_TAIL 0.45, TAIL_STEER (0.5, 0.9), TAIL_GAS (0.3, 0.8), TAIL_BUILD 0.6, TAIL_GONE 0.25, BURNOUT_K 0.55, worn_loss 0.3, bare_loss 0.6 |
| 10.6 | Véhicules aux bases | PASS | Car01 (1.15, 1.0, 0.5, 0.0, true, true), Bike01 (1.6, 2.5, 0.5, 0.62, false, false) |
| 10.7 | `Settings.save_now()` → `settings.cfg` sans section `[grip]` ni clé `grip` | PASS | aucune trace (600 octets à cet instant) |
| 11.1 | 6 réglages de persistance posés via sliders/bouton | PASS | sand/grip 0.85, firm_from 60, firm_again 0.6, grip_mult 1.5, dig_mode 0→2, worn_loss 0.45 |
| 11.2 | Appliqués : sand 0.85, FIRM_FROM 16.6667, FIRM_AGAIN 0.6, worn_loss 0.45, Car01 grip 1.725, Bike01 2.4, dig false | PASS | aucun écart |
| 11.3 | `settings.cfg` : section `[grip]` avec exactement les 6 clés attendues | PASS | 0 manquante, 0 extra |
| 12 | Captures fenêtrées (3 PNG 3440×1440) — fenêtré uniquement | PASS | 1,90 / 1,95 / 2,03 Mo, 95,4 / 95,3 / 95,5 % pixels non noirs ; onglets Surfaces, Sable & dérive, Véhicules & pneus |

### Persistance — run 2 (16/16 PASS)

Valeurs relues au boot (`Settings.get_value("grip/surf/sand/grip") == 0.85`, `grip_mult == 1.5`,
`firm_from == 60`), sans ouvrir le menu : 3 vérifications de boot (1.1 à 1.3) + 13 vérifications
P.1 à P.13.

| N° | Vérification | Résultat | Chiffres |
|---|---|---|---|
| 1.1–1.3 | Scène `TldWorld` + autoloads, 2 véhicules, `grip_menu` prêt | PASS | prêt en 1,2 s |
| P.1 | 7 valeurs relues au boot | PASS | sand 0.85, firm_from 60, firm_at 100, firm_again 0.6, grip_mult 1.5, dig_mode 2, worn_loss 0.45 |
| P.2 | Surcharge active (`KINDS` non read-only) | PASS | `is_read_only=false` |
| P.3 | `info("sand").grip == 0.85` | PASS | 0.85 (`VANILLA` 0.36) |
| P.4 | `Vehicle.FIRM_FROM ≈ 60/3.6` | PASS | 16.6667 |
| P.5 | `Vehicle.FIRM_AGAIN == 0.6` | PASS | 0.6 |
| P.6 | `Vehicle.worn_loss == 0.45` | PASS | 0.45 |
| P.7 | `Vehicle.bare_loss == 0.6` (défaut non choisi) | PASS | 0.6 |
| P.8 | Véhicules ~1 s après le boot : grip = base × 1.5, `dig_in_sand == false` | PASS | Car01 1.725, Bike01 2.4, dig false |
| P.9 | L'interface (menu pause) reflète les valeurs persistées | PASS | sliders 0.85 / 60 / 0.6 / 1.5 / 0.45, bouton « Désactivé » enfoncé |
| P.10 | 1er clic `ResetButton` → texte de confirmation | PASS | « Confirmer la réinitialisation ? » |
| P.11 | 2e clic → 79 clés aux défauts, non `chosen` | PASS | 0 écart |
| P.12 | Après reset : statiques vanilla, sand 0.36, ice 0.1, véhicules aux bases | PASS | Car01 1.15, Bike01 1.6 |
| P.13 | `Settings.save_now()` → `settings.cfg` sans `[grip]` | PASS | aucune trace (614 octets à cet instant) |

### Test physique

**Banc** (dans `grip_test`, version corrigée — cf. historique) :

- recherche d'une **piste dégagée sur le terrain naturel** (`_find_track`) : anneaux de rayons 24 à
  92 m autour du véhicule (24 angles), piste de 90 m orientée radialement (10 m derrière le point
  de départ, 80 m devant) ; pour chaque candidate : tuiles de collision chargées
  (`has_collision_at`), `height_at` non NaN sur une grille (12 × 5 points, ±7 m), puis
  `intersect_shape` d'un volume de 13 × 9 × 88 m au-dessus du plancher (masque
  `WORLD | PROPS | VEHICLES`, véhicule de test exclu) : **aucun corps du monde** ne doit s'y
  trouver (rayon 24 m retenu, 1 essai) ;
- plancher `GripTestFloor` : `StaticBody3D`, `collision_layer = Layers.WORLD` (1), masque 0,
  `BoxShape3D(14, 0.5, 90)`, méta `&"surface" = "sand"`, dessus à `hmax + 2 m` ;
- véhicule : premier du groupe `vehicle` avec ≥ 2 roues montées et ≥ 1 motrice (run 1 : **Car01**,
  4 roues dont 2 motrices, 734 kg, `engine_force` 1900 N ; fenêtré : **StartCar**, 6 roues dont 4
  motrices, 10 009,5 kg) ; `handbrake_on` (vrai par défaut sur les voitures) et `brakes_when_empty`
  mis à faux le temps du banc, puis restaurés ;
- téléportation 1 m au-dessus du plancher, 100 frames de stabilisation (`sleeping = false`,
  `_rest_t = 0`), pose d'équilibre retenue (`settled_xf`) pour les deux runs ; contrôle : toutes
  les roues montées en contact, `w.surface == "sand"`, `compression > 0`, `ground_body ==
  GripTestFloor`, véhicule immobile, `freeze == false`, `_terrain_wait == false`, arbre non en
  pause ;
- réglages posés par les sliders de la page : `firm_from = 200` km/h, `firm_at = 250` km/h (sable
  non fermé à ces vitesses), puis `grip/surf/sand/grip` = **0.05** (run faible) puis **3.0** (run
  fort) ; à chaque run : remise à la pose d'équilibre, `w.slip = w.wheelspin = 0`, `pedals_apart =
  true`, `gas_pedal = 1.0`, `gear_drive = 1.0`, `brake_pedal = 0.0`, 90 frames physiques en gardant
  `sleeping = false` / `_rest_t = 0`, mesure de la vitesse d'avance et du slip max des roues
  motrices ;
- nettoyage : pédales coupées, véhicule remis à sa transform d'origine, plancher libéré
  (`queue_free`), adaptations restaurées, 3 clés réinitialisées.

**Résultats**

| Grandeur | Run 1 headless (Car01) | Run fenêtré (StartCar) | Critère |
|---|---|---|---|
| Grip sable run faible / fort | 0.05 / 3.0 | 0.05 / 3.0 | réglages appliqués (`info("sand")`, `FIRM_FROM` 55.556 m/s, `FIRM_AT` 69.444 m/s) |
| Roues en contact pendant les runs | 4/4 à chaque frame (min = max = 4) | 6/6 à chaque frame | toutes sur `sand` |
| **Vitesse finale — faible (0.05)** | **0.352 m/s** (1.3 km/h) | **0.355 m/s** (1.3 km/h) | — |
| **Vitesse finale — forte (3.0)** | **3.244 m/s** (11.7 km/h) | **2.939 m/s** (10.6 km/h) | — |
| Écart vitesse forte − faible | **2.891 m/s** | **2.584 m/s** | > 1.0 m/s ✔ |
| **Slip max roues motrices — faible** | **3.000** (wheelspin max 3.00) | **3.000** | > 0.15 ✔ |
| **Slip max roues motrices — forte** | **0.000** (wheelspin max 0.90, creusage visuel) | **0.000** | < 0.1 ✔ |
| Distance parcourue faible / forte | 0.29 m / 2.52 m | 0.30 m / 2.29 m | — |

Les roues non motrices restent à slip 0.000 dans les deux cas ; roues motrices : `slip = 3.000`
et vitesse de roue ≈ 21.35 m/s en faible grip, contre `slip = 0.000` et vitesse de roue ≈ 6.14 m/s
(6.15 m/s en fenêtré) en fort grip. Le contrôle 9.10 vérifie le nettoyage (plancher libéré, 3 clés
revenues aux défauts, véhicule remis à sa transform d'origine, pédales coupées).

### Captures d'écran (run fenêtré)

| Fichier (`docs\evidence\grip_ev\`) | Onglet | Taille | Pixels non noirs |
|---|---|---|---|
| `grip_ev_page.png` | Surfaces (« Sable ») | 1 904 788 o (1,90 Mo) | 95,4 % |
| `grip_ev_page_sand.png` | Sable & dérive | 1 949 670 o (1,95 Mo) | 95,3 % |
| `grip_ev_page_veh.png` | Véhicules & pneus | 2 025 003 o (2,03 Mo) | 95,5 % |

Trois PNG 3440×1440 ; le rapport brut indique qu'ils ont été vérifiés visuellement (page « Grip &
surfaces », onglets et libellés, sélecteur sur « Sable », curseurs, bouton « Réinitialiser Grip »).

## Historique des essais, anomalies et corrections

1. **Premier run 1 (20:48, 65/71 checks de l'époque) — bug réel du mod, corrigé** :
   `worn_loss` / `bare_loss` restaient à 0.3 / 0.6 (FAIL 8.5, 8.6, 10.1, 11.2). Cause : le nœud
   `Tyres` du jeu (`tld_tyres.gd`, créé par `tld_world.gd:969`) écoute `Settings.changed` et
   réécrit `Vehicle.worn_loss` / `Vehicle.bare_loss` depuis les réglages
   `dev/tyre_worn_loss` / `dev/tyre_bare_loss` à chaque changement de réglage ; l'écriture directe
   du mod était écrasée. Correctif dans `main.gd` (workstream A ; fichier final : SHA-256
   `1bace726…`, 31 230 o, daté du 28/12/2026 20:56:48) : bornes de nos sliders ramenées à 0.9 et
   pilotage des réglages `dev/tyre_*` (relais,
   synchronisation dans les deux sens, écriture directe en secours). Revérifié depuis : 8.5, 8.6,
   10.1, 11.2 PASS, y compris après d'autres changements de réglage, et `dev/tyre_*` revient au
   défaut au reset (`settings.cfg` sans `[dev]` après reset).
2. **Banc physique défectueux (premier jet du mod de test)** : le véhicule était téléporté
   au-dessus de son point d'origine, sous l'auvent / la plateforme de la maison (un `StaticBody3D`
   et une planche `RigidBody3D` qui tombait sur le véhicule) ; la voiture s'écrasait sur la planche
   et ne roulait pas (vitesse 0 dans les deux runs, `slip` constant à 3.0). Diagnostiqué par
   raycasts / `intersect_shape` (mod `grip_dbg`), puis corrigé par la recherche de piste dégagée
   sur le terrain naturel (rayons 24–92 m, volume de dégagement), plancher à `hmax + 2 m`, exigence
   de contact 4/4 sur `sand`, pose d'équilibre sans chute, `handbrake_on = false` temporaire et
   remise à zéro des slips. Après correction : 9.1 à 9.10 PASS.
3. **Test 9.9 (`slip_max_fort`) à 0.202 au 2e essai** : artefact de banc — la voiture était
   relâchée de 1 m au début de chaque run (chute + rebond = pic de slip transitoire). Corrigé en
   réutilisant la pose d'équilibre stabilisée (`settled_xf`) : `slip_max_fort = 0.000`, contact
   4/4 pendant tout le run.
4. **Run fenêtré n° 1 (73/75)** : physique non simulée (vitesses 0, `paused=true` dans le contrôle
   9.5) car une perte de focus de la fenêtre avait rouvert le menu pause (gel de la physique).
   Corrigé dans le mod de test : `_unpause()` (ferme le menu si nécessaire et remet `paused =
   false`) au début du banc et à chaque frame des boucles physiques, plus contrôle `paused == false`.
5. **Captures d'écran** : les premières montraient l'écran de chargement du jeu (couches `Loading`
   125 et `LoadCover` 127, nœud `tld_warmup.gd` 120, au-dessus du menu 110). Corrigé en attendant
   la disparition des trois avant d'ouvrir le menu et de capturer ; les captures finales montrent
   les trois onglets.
6. **Deux erreurs de syntaxe du script de test** (variable hors portée, indentation) : détectées
   avant lancement par une vérification Godot `--check-only`, puis corrigées.
7. **Véhicule variable** : le moteur tire un `world_seed` aléatoire à chaque nouveau monde (le run
   fenêtré voit `StartCar` à la place de `Car01` dans le groupe `vehicle`) ; le test s'adapte au
   véhicule présent (≥ 2 roues montées, ≥ 1 motrice), journalise ses caractéristiques et passe
   dans les deux cas.
8. **Sans conséquence** : en headless, le journal contient `SCENE name=TldWorld apres 0.0s` (la
   scène est déjà `TldWorld` quand le mod de test démarre son `_ready`), alors que
   `BOOT … scene=TldMainMenu` est lu avant le changement de scène.

## Nettoyage, restauration et état final

Après les runs : `restore.ps1` (suppression de `grip_menu`, `grip_test`, `grip_smoke`, `grip_dbg`
de `%APPDATA%\TLD\mods`, restauration de `saves\`, `settings.cfg`, `override.cfg` depuis
`backup\`, suppression des journaux de test) → 20/20 saves identiques, `settings.cfg` et
`override.cfg` identiques au backup. Puis installation finale de `grip_menu` seul (`mod.json`,
`main.gd`, `mod.pck` copiés dans `%APPDATA%\TLD\mods\grip_menu`, sans `src\` ni `README.md`),
sanity headless (21:08:26), puis restauration finale (`restore.ps1 -KeepGripMenu`) et suppression
des journaux tournés de la session. État final vérifié dans `verification_nettoyage.txt`
(21:09:10) :

| Élément | État final |
|---|---|
| `saves\` | 20 fichiers, 20/20 SHA-256 identiques au backup |
| `settings.cfg` | 555 o, SHA-256 `b8c3fb2d679e58f6a62d6c499a567543a08303971aa675b3a6769a3ca850cc03` = backup ; ni `skip_main_menu`, ni `[grip]` |
| `override.cfg` | 65 o, SHA-256 `84b7b48d692f205da8f01cf39a9d0898cf10e3f1a41dbe630b009ccac982ee2a` = backup |
| `%APPDATA%\TLD\mods` | `attach_everything` (6 fichiers, hashes inchangés) + `grip_menu` (3 fichiers) ; aucun fichier parasite, aucun mod de test |
| `mods\grip_menu\main.gd` | 31 230 o, SHA-256 `1bace72603016f472508c8921349758a6d2dfbe3395585d563036d8c2b37c793` = dépôt |
| `mods\grip_menu\mod.json` | 499 o, SHA-256 `a165dce3bf775985ba0b2d37d9ad5505950795101e9273c5cb70aabba384e85c` = dépôt |
| `mods\grip_menu\mod.pck` | 106 764 o, SHA-256 `c7315c746b969d3422c5ba15b86449053822b90f5640a90355751b74263d3ed3` = dépôt |
| `%APPDATA%\TLD\logs\` | `godot.log` (2 476 o) et `mod_loader.log` (1 487 o) du sanity uniquement (journaux de test supprimés) |
| Processus TheLongDrive | 0 |

Note : `saves\`, `settings.cfg` et `override.cfg` restaurés portent les dates de modification de la
copie ; les SHA-256 correspondent au backup. `verification_smoke.txt` (20:43:34) confirme de même
l'état propre après le smoke test.

## Extraits bruts

`grip_test_run1_headless.txt` (run 1, extraits) :

```text
BOOT engine=4.8-stable (official) display=headless paused=false scene=TldMainMenu
PASS 1.1 scene TldWorld + autoloads Settings/Menu : scene=TldWorld autoloads=true
PASS 2.1 surcharge active: VehicleSurfaces.KINDS non read-only : KINDS.is_read_only=false VANILLA.is_read_only=true
PASS 3.1 79 reglages grip definis, caches (hidden), valeurs par defaut correctes : trouves=79/79 ecarts=0
PASS 3.4 aucun reglage grip visible dans la page Reglages normale (defs hidden) : visibles=0 pages=["Video", "Audio", "Controls", "Game", "Developer", "Multiplayer", "Character"]
PASS 4.3 page grip: menus == Menu.IN_GAME, order 15, builder present : menus=1 (IN_GAME=1) order=15 a_page=true
PASS 4.5 TabContainer Tabs: 3 onglets aux titres exacts : count=3 titres=["Surfaces", "Sable & dérive", "Véhicules & pneus"]
PASS 4.7 SurfaceChoice: OptionButton 12 entrees, sand preselectionne (index 8) : selected=8 items=["Asphalte", "Béton", ...]
PASS 7.3 securite: firm_from = 200 puis firm_at = 100 -> FIRM_AT > FIRM_FROM : FIRM_FROM=55.5555555555556 FIRM_AT=55.8333333333333 (attendu FIRM_AT >= 201/3.6 = 55.8333333333333)
PASS 8.5 worn_loss = 0.5 -> Vehicle.worn_loss == 0.5 : worn_loss=0.5
PASS 8.6 bare_loss = 0.4 -> Vehicle.bare_loss == 0.4 : bare_loss=0.4
INFO 9.0 vehicule choisi: Car01 (RigidBody3D) roues=4 montees=4 motrices_montees=2 grip=1.15 mass=734.0 engine_force=1900.0
INFO 9.5b run FAIBLE (grip 0.05): vitesse=0.352 m/s (1.3 km/h) slip_max=3.000 slip_final=3.000 wheelspin_max=3.00 distance=0.29 m contact_min=4 contact_max=4
INFO 9.6b run FORT (grip 3.0): vitesse=3.244 m/s (11.7 km/h) slip_max=0.000 slip_final=0.000 wheelspin_max=0.90 distance=2.52 m contact_min=4 contact_max=4
PASS 9.7 vitesse_forte > vitesse_faible + 1.0 m/s : forte=3.244 m/s faible=0.352 m/s ecart=2.891 m/s (seuil 1.0 ; distances 2.52 m / 0.29 m)
PASS 9.8 slip_max_faible > 0.15 : slip_max_faible=3.000 (final=3.000 wheelspin_max=3.00)
PASS 9.9 slip_max_fort < 0.1 : slip_max_fort=0.000 (final=0.000 wheelspin_max=0.90)
PASS 10.2 1er clic ResetButton -> texte de confirmation, pas de reset : texte avant='Réinitialiser Grip' apres='Confirmer la réinitialisation ?' sand=0.9
PASS 10.3 2e clic ResetButton -> 79 cles grip aux defauts et non chosen : ecarts=0 ; texte apres='Réinitialiser Grip'
INFO 11.4 extrait brut settings.cfg: [grip] |  | surf/sand/grip=0.85 | sand/firm_from=60.0 | sand/firm_again=0.6000000000000001 | car/grip_mult=1.5 | car/dig_mode=2 | car/worn_loss=0.45 |
RESULT: PASS (72/72 checks, 0 skipped)
DONE
```

`grip_test_run2_headless.txt` (run 2, extraits) :

```text
PASS P.1 Settings relus au boot: sand/grip=0.85, firm_from=60, firm_at=100, firm_again=0.6, grip_mult=1.5, dig_mode=2, worn_loss=0.45
PASS P.3 VehicleSurfaces.info(sand).grip == 0.85 (valeur persistee appliquee au boot) : grip=0.85 (VANILLA=0.36)
PASS P.6 Vehicle.worn_loss == 0.45 : worn_loss=0.45
PASS P.8 vehicules (~1 s apres boot): meta base presente, grip == base x 1.5, dig_in_sand == false : Car01(grip=1.725 ...) | Bike01(grip=2.4 ...)
PASS P.13 Settings.save_now() apres reset: settings.cfg sans section [grip] : contient_[grip]=false contient_surf/sand=false taille=614
RESULT: PASS (16/16 checks, 0 skipped)
DONE
```

`mod_loader.log` (run 1, 21:07:28) :

```text
[21:07:28] [INFO] Analyse de 3 dossier(s) de mods dans C:/Users/Chris/AppData/Roaming/TLD/mods
[21:07:28] [INFO] Mod 'attach_everything' trouvé : 'Attach Everything' v1.3.4 (load_order=20, dépendances : aucune, entrée : aucune)
[21:07:28] [INFO] Mod 'grip_menu' trouvé : 'Grip Menu' v1.0.0 (load_order=15, dépendances : aucune, entrée : main.gd)
[21:07:28] [INFO] Mod 'grip_test' trouvé : 'Grip Menu Test' v1.0.0 (load_order=100, dépendances : aucune, entrée : main.gd)
[21:07:28] [INFO] Ordre de chargement résolu : grip_menu, attach_everything, grip_test
[21:07:28] [INFO] Mod 'grip_menu' : PCK découverts automatiquement : mod.pck
[21:07:28] [INFO] Mod 'grip_menu' : PCK monté 'mod.pck' (C:/Users/Chris/AppData/Roaming/TLD/mods/grip_menu/mod.pck)
[21:07:29] [INFO] Mod 'grip_menu' : entrée 'main.gd' chargée (nœud 'Mod_grip_menu')
[21:07:29] [INFO] Mod 'grip_menu' (Grip Menu v1.0.0) chargé [1/3]
...
[21:07:30] [INFO] 3 mod(s) chargé(s) sur 3 dossier(s)
```

Sanity finale (`sanity_stdout.txt`, 21:08:26) :

```text
[TLD Vibe-Loader] Mod 'grip_menu' trouvé : 'Grip Menu' v1.0.0 (load_order=15, dépendances : aucune, entrée : main.gd)
[TLD Vibe-Loader] Ordre de chargement résolu : grip_menu, attach_everything
[TLD Vibe-Loader] Mod 'grip_menu' : PCK monté 'mod.pck' (C:/Users/Chris/AppData/Roaming/TLD/mods/grip_menu/mod.pck)
[TLD Vibe-Loader] Mod 'grip_menu' : entrée 'main.gd' chargée (nœud 'Mod_grip_menu')
[TLD Vibe-Loader] Mod 'grip_menu' (Grip Menu v1.0.0) chargé [1/2]
[TLD Vibe-Loader] Mod 'attach_everything' (Attach Everything v1.3.4) chargé [2/2]
[TLD Vibe-Loader] 2 mod(s) chargé(s) sur 2 dossier(s)
```

`godot.log` (tous les runs) : aucune erreur ; 3 `WARNING` d'UID `car04_*` habituels
(`car04_bal.tscn`, `car04_jobb.tscn`, `car04_kmh.tscn`).

## Limites et observations

- Le test « page dans le menu pause uniquement » repose sur l'entrée interne de `Menu`
  (`menus == Menu.IN_GAME`) et sur la présence du bouton de navigation en jeu ; il n'ouvre pas le
  menu principal (changement de scène destructif).
- Le contrôle 12 (captures) n'est exécuté qu'en mode fenêtré (`DisplayServer.get_name() != "headless"`) ;
  en headless il est journalisé « ignorée » et ne compte pas dans les checks (72 headless, 75
  fenêtré).
- La physique dépend du véhicule présent dans la partie générée (`Car01`, 4 roues / 734 kg, ou
  `StartCar`, 6 roues / 10 t, selon le `world_seed` tiré au lancement) : les deux cas passent
  largement les critères (écarts 2,891 et 2,584 m/s ; slips 3,000 contre 0,000). `handbrake_on`
  (vrai par défaut sur les voitures) est neutralisé le temps du banc et restauré.
- Les critères du test physique sont ceux du contrat (écart > 1.0 m/s, slip max faible > 0.15,
  slip max fort < 0.1) ; le banc ajoute l'exigence « toutes les roues en contact sur `sand` pendant
  tout le run » et « pose d'équilibre sans chute ».
- **Le mod `grip_menu` n'écrit aucune ligne `INFO` via `ModLoader.log` en fonctionnement normal**
  (uniquement des `ERROR` de garde-fou) ; la sanity se base donc sur l'absence d'erreur, sur les
  lignes du loader (`PCK monté`, `entrée chargée`, `2 mod(s) chargé(s) sur 2`) et sur le succès des
  runs de test.
- Le lancement fenêtré se fait sans argument (résolution native 3440×1440) ; il faut attendre la
  fin des écrans de chargement du jeu (`Loading`, `LoadCover`, `tld_warmup.gd`) avant de capturer,
  ce que fait le mod de test.
- Le test vérifie la synchronisation des pneus via le relais `dev/tyre_*` (8.5, 8.6, 10.1, 10.5,
  11.2, P.6, P.7, P.12) et la disparition de `[dev]` au reset, mais ne simule pas un monde sans
  nœud `Tyres` (l'écriture directe de secours de `Vehicle.worn_loss` / `bare_loss` n'est couverte
  que par le code et par le passage par le relais).
- Le mod n'a pas été testé dans un vrai menu principal ni en multijoueur (réglages locaux).
- Les sources de la surcharge et le mod ne sont pas commités (dépôt laissé avec `mods\grip_menu\`
  non suivi) ; aucun fichier de code n'a été modifié par la passe de test en dehors du correctif
  `main.gd` du workstream A.

## Preuves (`docs\evidence\grip_ev\`, 27 fichiers)

| Fichier | Taille (o) | Contenu |
|---|---|---|
| `grip_smoke_headless.txt` | 2 143 | Journal du smoke test (`RESULT: PASS (18/18 checks, 0 skipped)`) |
| `smoke_godot.log` | 5 030 | `godot.log` du smoke |
| `smoke_mod_loader.log` | 1 508 | `mod_loader.log` du smoke |
| `verification_smoke.txt` | 3 143 | Vérification de nettoyage après le smoke (20:43:34) |
| `grip_test_run1_headless.txt` | 15 484 | Journal du run 1 (`RESULT: PASS (72/72 checks, 0 skipped)`) |
| `grip_test_run2_headless.txt` | 2 396 | Journal du run 2 (`RESULT: PASS (16/16 checks, 0 skipped)`) |
| `grip_test_windowed.txt` | 16 903 | Journal du run fenêtré (`RESULT: PASS (75/75 checks, 0 skipped)`) |
| `mod_loader_log_run1.log` | 1 784 | `mod_loader.log` du run 1 |
| `mod_loader_log_run2.log` | 1 784 | `mod_loader.log` du run 2 |
| `mod_loader_log_windowed.log` | 1 784 | `mod_loader.log` du run fenêtré |
| `godot_log_run1.log` | 17 692 | `godot.log` du run 1 |
| `godot_log_run2.log` | 4 549 | `godot.log` du run 2 |
| `godot_log_windowed.log` | 18 770 | `godot.log` du run fenêtré |
| `stdout_run1.txt` | 18 531 | Sortie standard du run 1 |
| `stdout_run2.txt` | 4 572 | Sortie standard du run 2 |
| `stdout_windowed.txt` | 20 103 | Sortie standard du run fenêtré |
| `stderr_run1.txt` | 1 056 | Sortie d'erreur du run 1 (3 WARNING UID) |
| `stderr_run2.txt` | 1 056 | Sortie d'erreur du run 2 (3 WARNING UID) |
| `stderr_windowed.txt` | 1 056 | Sortie d'erreur du run fenêtré (3 WARNING UID) |
| `sanity_godot.log` | 2 476 | `godot.log` de la sanity (25 lignes, 0 erreur) |
| `sanity_mod_loader.log` | 1 487 | `mod_loader.log` de la sanity (`2 mod(s) chargé(s) sur 2 dossier(s)`) |
| `sanity_stdout.txt` | 1 577 | Sortie standard de la sanity |
| `sanity_stderr.txt` | 1 056 | Sortie d'erreur de la sanity |
| `verification_nettoyage.txt` | 4 673 | Vérification de l'état final (21:09:10) : saves 20/20, hashes, mods, logs |
| `grip_ev_page.png` | 1 904 788 | Capture 3440×1440 — onglet Surfaces |
| `grip_ev_page_sand.png` | 1 949 670 | Capture 3440×1440 — onglet Sable & dérive |
| `grip_ev_page_veh.png` | 2 025 003 | Capture 3440×1440 — onglet Véhicules & pneus |

Dans `E:\godot\work\grip_ev\` (hors dépôt) : `backup\` (état initial + hashes), `out\` (tous les
runs, y compris la sortie du premier run et les essais corrigés), `grip_test\` (`main.gd`,
`mod.json` du mod de test), `smoke\`, `run.ps1`, `restore.ps1`, `set_skip.ps1`, `backup.ps1`,
`sanity.ps1`, `grip_menu_hashes.txt`, `test_report.md` (rapport brut du workstream B).