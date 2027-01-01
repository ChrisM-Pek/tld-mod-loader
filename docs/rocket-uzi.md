# Rocket Uzi 1.0.0 — Uzi à roquettes dans la maison de départ (solo + multijoueur)

> **Mise à jour 01/01/2027** : version **1.1.0**, compatible avec la mise à jour du jeu du
> 31/12/2026 : seule la surcharge `tld_firearm.gd` change (refusionnée sur les nouvelles sources :
> `tld_gun_values.gd` / `Data.GUNS`, `RocketData.WEAPON` / `RocketData.SOUNDS` conservés). Les
> fonctionnalités, réglages et tests ci-dessous (version 1.0.0, jeu du 25/12/2026) restent valables.

> Mod TLD Vibe-Loader pour *The Long Drive* (Godot 4.8, loader 0.2.1). Dossier : `mods\rocket_uzi\` (`load_order: 30`). Preuves : `docs\evidence\rocket_uzi\`. Demande utilisateur : « rajoute une arme qui spawn direct dans la maison de départ, je veux un uzi qui tire des rockets » puis « faut la synchro multijoueur absolument ».

## Ce que fait le mod

- **Arme** : *Rocket Uzi*, pistolet-mitrailleur compact bleu-acier (chargeur dans la poignée, crosse repliée, pointe de roquette et bague rouges). Modèle 100 % procédural (primitives + matériaux standards intégrés au `.tscn`, aucun asset externe).
- **Apparition** : à la première entrée dans une partie, l'arme (chargée, 30 roquettes) et 2 chargeurs de rechange pleins apparaissent sur la table de la maison de départ, couchée en travers pour être visible :
  - `RocketUzi` : local `(0.02, 1.03, -3.16)`, rotation `(0, 90, 90)` degrés (repos mesuré ~`(0.02, 0.92–0.95, -3.15)`) ;
  - `RocketUziMag_1` : `(0.34, 1.02, -2.82)` ; `RocketUziMag_2` : `(0.35, 1.02, -3.42)` (chargeurs `geppityu_ammo`, 30 roquettes chacun).
  - Une seule fois par sauvegarde : clé `RocketUziStart` dans `tld_things` (`may_fill` / `fresh` / `add`), jamais dans le monde du menu. En multi, l'hôte remplit la clé (les clients ne la remplissent pas) et la synchro `tld_things` existante distribue les objets.
- **Tir** : automatique, 1 clic maintenu = 1 roquette toutes les 0,25 s (30 roquettes par chargeur).
- **Roquette** : projectile réel (pas de hitscan) à 55 m/s, durée de vie 4 s, mesh + flamme + lumière + traînée de fumée, explosant au premier impact valide ou en fin de vie.
- **Explosion** (rayon 5 m, dégâts 300 × atténuation `clamp(1 - d/5.75, 0.2, 1.0)`) :
  - créatures : `hurt(300 × fall, poussée, cut=1.0, point)` (tue lapins, rats, scorpions, guêpes, ouvriers) puis `shot()` de finition si encore vivante (Wheelborg 250 PV) ;
  - objets cassables : `Breakables.smash` ; vitres : `Glass.blow(scene, at, dir, 1.5)` ;
  - corps rigides non gelés : `Grab._force`, impulsion `min(5200 × fall, masse × 22)` ;
  - **aucun dégât ni poussée sur les joueurs** (tous les nœuds du groupe `player` sont exclus).
- **Effets** : flash de bouche, fumée d'arme, recul de l'arme, explosion lisible (double sphère orange/jaune, lumière 5.0, particules feu + fumée, son `explosiob.ogg` pitch 0.82, libération ~1,9 s) — réglée pour ne pas surexposer les intérieurs clairs.
- **Rechargement** : viser un chargeur `geppityu_ammo` et appuyer sur **R** ; l'ancien chargeur tombe à `Recoil/MagPos` avec ses roquettes restantes. `fa_mag`, `fa_ammo`, `fa_cond_ammo`, `fa_rounds` sont persistés.
- **Commandes** : `F` ramasser, `Tab` équiper en main (mode `FIXED`), **clic gauche** tirer, `R` recharger en visant un chargeur.

## Fichiers et intégration

| Fichier | Rôle |
|---|---|
| `mods\rocket_uzi\mod.json` | manifeste (`load_order: 30`, `entry: main.gd`) |
| `mods\rocket_uzi\main.gd` | apparition dans la maison de départ (sondage 0,2 s, API `tld_things`, aucune surcharge de `tld_start_items.gd`) |
| `mods\rocket_uzi\mod.pck` | PCK du mod (4 scripts compilés + scène d'item) |
| `src\addons\tld_items\tld_firearm.gd` | **seule** surcharge de script du jeu : type `rocket_uzi` (données, sons, chargeur, tir, invite) + couche réseau (3 RPC, fantômes, hôte autoritaire) |
| `src\addons\rocket_uzi\rocket_uzi_data.gd` | constantes, schéma `WEAPON`, `SOUNDS`, `start_items()` |
| `src\addons\rocket_uzi\rocket_uzi_rocket.gd` | projectile (vol, collision balayée, roquette fantôme visuelle en multi) |
| `src\addons\rocket_uzi\rocket_uzi_blast.gd` | effets jetables + `apply_effects()` statique (dégâts/poussées/vitres/cassables, partagé solo/hôte) |
| `src\assets\items\pickupable\firearm\rocket_uzi\rocket_uzi.tscn` | scène d'item `RocketUzi` → `Recoil` → 92 meshes, `Magazine`, `S`, `Flash`, `MagPos`, `RHPos`, `LHPos`, `LHPosR` |

- Aucune autre surcharge : `attach_everything` (20), `grip_menu` (15) et `usure_pneus` (externe) restent intacts ; l'item est découvert par `TldWorld.item_scenes()` et reçoit l'`Attachable` générique.
- Marqueurs : `Recoil/S` bouche `(0, 0.012, -0.375)`, `Recoil/MagPos` `(0, -0.19, 0.125)`, `RHPos` `(0, -0.055, 0.10)` — en main, `RHPos` est à `(0.17, -0.19, -0.24)` dans le repère caméra (écart mesuré 0.0000 m).
- `mod.pck` : **106 508 octets**, SHA-256 `1DB6913940D6FFE6C1EAAAEA589CA0072C34124F9C8C945BF49C6837DCFE2D97`.

## Synchro multijoueur

Principe (même philosophie que les armes hitscan du jeu, où le tireur détecte le tir et l'hôte autorise les dégâts) :

1. **Tir** : le pair qui tire crée sa roquette locale `RocketUziRocket` (`ghost=false`, `rocket_id="<peer>:<ms>:<seq>"`) et diffuse `_rocket_fire_remote(rid, from_world, dir, shooter_peer)` (RPC `any_peer`, reliable, sur le nœud `Firearm`). Chaque autre pair crée une **roquette fantôme visuelle** `RocketUziGhost` (`ghost=true`) qui vole en ligne droite à 55 m/s, sans collision ni dégât, et s'auto-libère après 4 s. Les positions RPC passent par `FloatingOrigin.to_world_of / to_local_of`. L'expéditeur est vérifié (`shooter_peer == multiplayer.get_remote_sender_id()`).
2. **Explosion** : la roquette réelle du tireur détecte l'impact ou la fin de vie (4 s) et appelle `Firearm._rocket_exploded(rid, at, normal, dir)` :
   - **Hôte** : `_rocket_host_blast` applique les effets au sol **une seule fois** (`RocketBlast.apply_effects` : dégâts créatures, cassables, vitres, impulsions `Grab._force`), crée le FX local `RocketBlast` et diffuse `_rocket_blast_remote(rid, at_world, dir, shooter_peer)` (RPC `authority`, reliable).
   - **Client tireur** : crée immédiatement son FX local (réactivité) puis envoie `_rocket_exploded_request(rid, at_world, dir)` à l'hôte (`any_peer`), qui applique les effets au sol, crée son FX et rediffuse `_rocket_blast_remote`. À la réception de ce broadcast, le tireur reconnaît son `rid` dans `_rocket_fx_seen` et **ne rejoue pas** le FX (1 seule explosion visible chez lui) ; les autres clients retirent la roquette fantôme et jouent le FX une fois.
   - **Anti-abus / ordre** : l'hôte vérifie le préfixe `<peer>:` du `rid`, ignore les explosions déjà appliquées (`_rocket_exploded_ids`), borne la distance parcourue par rapport au lancement enregistré (`55 m/s × écoulé + 12 m`), et ignore un `_rocket_fire_remote` arrivé après l'explosion. Les tables `_rocket_ghosts / _rocket_launches / _rocket_exploded_ids / _rocket_fx_seen` sont purgées toutes les 2 s (entrées > 15 s).
   - **Effets sur le monde** : les dégâts créatures, les vitres (`Glass.blow`), les cassables et les impulsions sont appliqués sur l'hôte ; les systèmes réseau existants du jeu (états NetBody, `Net.send_push` vers le propriétaire, RPC verre/cassables, états créatures) les répercutent chez les clients. La synchro existante `_state_remote` du `Firearm` maintient `fa_ammo`/`fa_mag` du chargeur à jour chez les autres pairs.
3. **Hors ligne** : aucun RPC n'est appelé ; `_rocket_exploded` applique directement le blast et le FX locaux (comportement solo inchangé).

Limites multi : les roquettes en vol ne sont pas transférées lors d'une migration d'hôte (elles disparaissent ou expirent en ≤ 4 s) ; le tir reste autoritaire côté tireur pour le point d'impact (comme les balles du jeu) ; les joueurs ne subissent aucun dégât de l'explosion (choix de gameplay) ; un client qui se déconnecte en vol laisse les fantômes s'éteindre seuls.

## Tests réels (The Long Drive, Godot 4.8, loader 0.2.1)

Environnements **isolés** (`APPDATA` temporaire + exécutable renommé `RocketUziSP.exe` / `RocketUziNet.exe`, aucun impact sur le vrai `%APPDATA%\TLD`), pour ne pas être perturbé par une autre session utilisant le vrai dossier :

| Campagne | Résultat | Preuves (`docs\evidence\rocket_uzi\`) |
|---|---|---|
| Solo headless | **79/79 PASS, 0 FAIL** | `headless_rocket_uzi_test.txt`, `headless_godot.log`, `headless_mod_loader.log` |
| Solo fenêtré | **85/85 PASS, 0 FAIL**, 4 captures 3440×1440 | `windowed_rocket_uzi_test.txt`, `windowed_rocket_uzi_{spawn,fps,blast,smoke}.png` |
| Multi hôte+client headless (2 runs identiques) | **HOST 62/62 PASS + CLIENT 14/14 PASS, 0 FAIL** (×2) | `net_host.txt`, `net_client.txt`, `net_godot.log`, `net_mod_loader.log` |
| Sanity solo sans mod de test (3 mods, loader 0.2.1) | OK, 0 erreur | `sanity_godot.log`, `sanity_mod_loader.log` |

Solo (mesures) : apparition 1 fusil + 2 chargeurs (`fa_mag=true, fa_ammo=30, fa_rounds=30`), `may_fill("RocketUziStart")=false`, aucun doublon ; repos `(0.016, 0.942, -3.155)` ; `RHPos` écart 0.0000 m ; explosion 30→29, blast unique 1,91 s, `Needs.health` 100→100, joueur déplacé 0.002 m ; mannequin : `hurt` 1×, 284.35, `cut=1.0`, poussée 21.89 m/s, mannequin à 30 m intact ; tank : `hurt=1 shot=1 damage=11.374` ; rafale 0,85 s = 4 tirs (29→25) ; rechargement 25→30, chargeur consommé, ancien chargeur lâché avec 25 roquettes.

Multi (hôte + client, 4 mods : `grip_menu`, `attach_everything`, `rocket_uzi`, `rocket_uzi_net_test`) — résultats identiques aux 2 runs :
- **H1 — tir de l'hôte** (`rid=1:...:1`) : hôte ammo 30→29, `HostDummy1.hits=1` (268.58, `cut=1.0`), `HostDummyFar.hits=0`, `Needs.health` 100→100 ; hôte local=1, ghost=0, blasts=1, ghost_live=0 ; client ghost=1, local=0, blasts=1, ghost_live=0, position du blast client = hôte (écart 0.0000 m), blast à 0.602 m du centre de la cible (impact sur la face de la boîte 1,2 m).
- **C1 — tir du client** (`rid=<peer>:...:1`) : client ammo 30→29, local=1, ghost=0, blasts=1 (FX hôte dédupliqué), ghost_live=0, `Needs.health` 100→100 ; hôte ghost=1, local=0, blasts=1, `HostDummyClient.hits=1` (268.66, `cut=1.0`), `HostDummy1` toujours 1, ghost retiré ; `NetClientGun` côté hôte `fa_ammo=29` (synchro `_state_remote`).
- **H2 — tir dans le vide (durée de vie 4 s)** : explosion à 4.02 s (run1) / 4.01 s (run2), 252.9 m plus loin ; hôte et client : 1 blast chacun, ghost retiré, ammo 29→28.
- `net_godot.log` : uniquement des erreurs de chargement de monde **du jeu de base** côté client (`Node not found: TldWorld/Fluids|Puddles|Weather|Wasps` pendant `Net: Loading...`), aucune mention `rocket/uzi/blast/ghost/test`, aucun `SCRIPT ERROR`. `mod_loader.log` : 4 mods chargés, PCK 106 508 o monté, aucune erreur.
- Harnais multi : `E:\godot\work\rocket_uzi_net\` (`net_test_mod\main.gd`, `run_net.ps1`, `README_harness.md`, logs `out\run1_* / run2_* / final_*`). Le harnais solo : `E:\godot\work\rocket_uzi_ev\`.
- Note harnais solo : les longues initialisations fenêtrées peuvent regrouper les timers du harnais ; le test attend désormais 0,5 s + le log d'apparition du mod avant ses contrôles T0/T1 (le mod, lui, apparaît au premier tick utile après la maison).

## État final

- Installé dans `%APPDATA%\TLD\mods\rocket_uzi\` : 9/9 fichiers identiques au dépôt (dont `mod.pck` 106 508 o SHA-256 `1DB69139…2D97`), activé (`load_order 30`).
- `saves\` 20/20, `settings.cfg` et `override.cfg` identiques à la sauvegarde de référence (aucun `skip_main_menu`, aucun fichier de test) ; `attach_everything`, `grip_menu`, `usure_pneus` inchangés (`verification_restore.txt`, `final_hashes.txt`).
- Aucun commit git (dépôt partagé avec une autre session qui a publié le loader 0.2.1 ; ses fichiers README/loader/manager ne sont pas touchés ici).
- Autres limites : le compteur de kills `Needs.count("kills")` n'est pas incrémenté par les roquettes ; les dégâts aux véhicules se limitent à l'impulsion ; retirer le mod laisse les objets `rocket_uzi` orphelins dans les anciennes sauvegardes ; valeurs centralisées dans `rocket_uzi_data.gd` (300 dégâts, 30 roquettes, 0,25 s, rayon 5 m, aucun auto-dégât). Un message `tld_fluids.gd::_fill_random` (appel différé sur un conteneur de liquide supprimé au démarrage) apparaît parfois dans le jeu de base, sans lien avec le mod (absent des runs finaux retenus).
