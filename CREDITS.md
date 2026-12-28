# Sources, crédits et remerciements

TLD Vibe-Loader est un chargeur de mods **non officiel** pour *The Long Drive* (Godot 4.8). Ce
document récapitule les projets, outils et bibliothèques qui l'ont inspiré ou qu'il utilise, avec
leur licence et le rôle exact qu'ils jouent dans ce dépôt. Le projet lui-même est publié sous
**CC BY-NC-SA 4.0** (voir [LICENSE](LICENSE)). Les composants tiers mentionnés ici conservent leur
propre licence.

## Tableau récapitulatif

| Composant | Source | Licence | Usage dans TLD Vibe-Loader |
|---|---|---|---|
| **GodotModLoader** | <https://github.com/GodotModding/godot-mod-loader> (wiki : <https://wiki.godotmodding.com/>) | CC0 1.0 Universal (CC0-1.0) | Inspiration et référence conceptuelle uniquement — **aucun code source copié**. |
| **GDRE Tools** (`gdsdecomp`) | <https://github.com/GDRETools/gdsdecomp> | MIT (Copyright (c) 2019 bruvzg) | Outil externe en ligne de commande, **non embarqué ni redistribué** : décompilation des scripts du jeu (rétro-ingénierie documentée) et compilation des scripts `.gd` des mods PCK en `.gdc` lors de l'empaquetage. |
| **Godot Engine 4.8** | <https://godotengine.org> | MIT (Copyright (c) 2014-present Godot Engine contributors ; Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur) | Moteur du jeu, du helper `tools/pck_packer.gd` et des tests. |
| **Dépendances Rust du gestionnaire** (`eframe`, `serde`, `serde_json` et dépendances transitives) | <https://crates.io> — liste verrouillée dans `manager/Cargo.lock` | MIT, Apache-2.0, Unicode-3.0, BSD-2/3-Clause, Zlib, BSL-1.0, ISC, 0BSD, Unlicense/MIT, OFL-1.1 (police embarquée par egui) | Compilation du gestionnaire graphique *TLD Vibe-Loader Manager* (`manager/`). |
| **Mount Anything Everywhere** (Kuri) | Mod Unity pour *The Long Drive* (ID `MountAnythingEverywhere`, v2.11, assembly `Kuri_AttachEverything.dll`) | Droits de son auteur (Kuri) — **aucun code Unity distribué** dans ce dépôt | Idée et conception d'origine du mod `attach_everything` (`mods/attach_everything/`), porté en Godot par réécriture en GDScript. |
| **The Long Drive** | Jeu édité et développé par ses auteurs | Droits de leurs auteurs respectifs | Jeu ciblé par le loader et les mods fournis ; projet **non officiel et non affilié**. |
| **TLD Vibe-Loader** | <https://github.com/ChrisM-Pek/tld-mod-loader> (dépôt public) | CC BY-NC-SA 4.0 | Le projet lui-même (loader, installateur, outils, gestionnaire, documentation). |

## GodotModLoader

- **Dépôt** : <https://github.com/GodotModding/godot-mod-loader>
- **Documentation** : <https://wiki.godotmodding.com/>
- **Licence** : **CC0 1.0 Universal** (fichier `LICENSE` du dépôt ; l'API GitHub renvoie
  `license.spdx_id = CC0-1.0`).
- **Version consultée** : clone local au commit `2fbf7b0671aec9e1999617055e40c275214d3ae9` du
  21/08/2026 (branche `4.x-dev`).

**Rôle : inspiration et référence conceptuelle.** GodotModLoader a servi de modèle mental pour
concevoir un chargeur de mods Godot : un dossier par mod avec un manifeste JSON, des dépendances
entre mods, un ordre de chargement et un script d'entrée.

**Aucun code source n'a été copié.** TLD Vibe-Loader est une implémentation originale et son format
`mod.json` (clés `enabled`, `load_order`, `dependencies`, `entry`, `pck`) lui est propre.
GodotModLoader utilise de son côté `manifest.json` et gère ses dépendances et son ordre via
`manifest.dependencies` / `load_before` et sa classe `_ModLoaderDependency`.

Merci à **GodotModding** et à tous les contributeurs de GodotModLoader.

## GDRE Tools (`gdsdecomp`)

- **Dépôt** : <https://github.com/GDRETools/gdsdecomp>
- **Licence** : **MIT** (Copyright (c) 2019 bruvzg).
- **Version utilisée** : **v2.8.0-beta.2** (`gdre_tools.exe`).

**Rôle : outil externe en ligne de commande, non embarqué ni redistribué dans ce dépôt.** GDRE Tools
n'est pas une dépendance à l'exécution du loader ; il est utilisé en amont pour :

1. la **rétro-ingénierie documentée** dans [docs/reverse-engineering.md](docs/reverse-engineering.md)
   et [docs/game-architecture.md](docs/game-architecture.md) : décompilation des scripts `.gdc` du
   jeu ;
2. la **compilation des scripts `.gd` des mods PCK** en `.gdc` + `.gd.remap` par
   `tools/pack_mod.ps1` (options `--headless --compile=... --bytecode=4.8.0`).

**Aucun code GDRE n'est présent dans le loader, l'installateur ou le gestionnaire.**
`tools/pck_packer.gd` n'utilise que la classe `PCKPacker` de Godot.

Merci aux auteurs de **GDRE Tools / gdsdecomp** et à ses contributeurs.

## Godot Engine 4.8

- **Site** : <https://godotengine.org>
- **Licence** : **MIT** — Copyright (c) 2014-present Godot Engine contributors ; Copyright (c)
  2007-2014 Juan Linietsky, Ariel Manzur.
- **Rôle** : moteur du jeu *The Long Drive* (PCK embarqué) et, pour ce projet, moteur qui exécute le
  loader et les mods, le helper d'empaquetage `tools/pck_packer.gd` (classe `PCKPacker`) et les
  tests de chargement.

Merci à la **Godot Engine Foundation** et à tous les contributeurs de Godot.

## Dépendances Rust du gestionnaire

Le gestionnaire graphique *TLD Vibe-Loader Manager* (`manager/`) est écrit en Rust. Son manifeste
`manager/Cargo.toml` et son fichier de verrouillage `manager/Cargo.lock` (à jour et commité ; le
build se fait avec `cargo build --release --locked`) déclarent :

- **Dépendances directes** :

  | Crate | Version | Licence |
  |---|---|---|
  | `eframe` (egui / eframe) | 0.38 | MIT OR Apache-2.0 |
  | `serde` | 1 (feature `derive`) | MIT OR Apache-2.0 |
  | `serde_json` | 1 (feature `preserve_order`) | MIT OR Apache-2.0 |

- **Dépendances transitives** : 426 paquets au total, sous licences permissives — MIT, Apache-2.0,
  Unicode-3.0, BSD-2-Clause, BSD-3-Clause, Zlib, BSL-1.0 (pour `clipboard-win` / `error-code`),
  ISC, 0BSD, Unlicense/MIT, OFL-1.1 (pour une police embarquée par egui).

La liste exhaustive et verrouillée des paquets et de leurs versions est dans `manager/Cargo.lock`,
et chaque paquet porte sa licence dans ses propres sources. Merci aux auteurs et mainteneurs de ces
crates, en particulier à l'équipe **egui / eframe**.

## Mount Anything Everywhere (Kuri)

- **Auteur** : Kuri.
- **Nature** : mod Unity pour *The Long Drive* — ID `MountAnythingEverywhere`, nom « Mount Anything
  Everywhere », version 2.11, assembly `Kuri_AttachEverything.dll`.
- **Rôle : origine de l'idée et de la conception** du mod `attach_everything` fourni dans
  `mods/attach_everything/` (portage Godot pour TLD Vibe-Loader).

**Ce qui a été repris** : le concept — rendre tous les objets du jeu attachables comme la palette
(`raklap`) en leur donnant le composant d'attache du jeu, pour pouvoir les fixer à peu près
n'importe où (véhicules, murs, sol, autres objets), avec sauvegarde de l'attache.

**Ce qui a été réécrit** : toute la mise en œuvre, en GDScript pour Godot 4.8 — des patchs de trois
scripts du jeu : `addons/tld_items/tld_start_items.gd` (fonction `make_prop` : ajout d'un nœud
`Attachable` `rigid = true`, `sits = true`, `flat = false` à chaque corps d'objet qui n'en a pas
déjà), `addons/tld_items/tld_attach.gd` (cycle du point d'accroche passant toujours par `Flat`) et
`addons/tld_items/tld_attachable.gd` (correctif de collision : un objet attaché à une voiture
n'entre plus en collision avec le véhicule porteur et n'est plus vu par les rayons des roues),
compilés en `.gdc` + `.gd.remap` dans `mod.pck`. **Aucun code Unity n'est embarqué ni distribué** ;
l'analyse du mod d'origine est documentée dans [docs/attach-everything.md](docs/attach-everything.md).

Merci à **Kuri** pour l'idée et le mod d'origine.

## The Long Drive

*The Long Drive* est un jeu édité et développé par ses auteurs ; le jeu et ses scripts décompilés
leur appartiennent.

- **TLD Vibe-Loader est un projet non officiel et non affilié** aux auteurs ou éditeurs du jeu.
- Le dépôt du projet est **public** : <https://github.com/ChrisM-Pek/tld-mod-loader>.
- Les **scripts décompilés du jeu** présents dans `examples/demo_override/src/` (par exemple
  `addons/alapok_human/humans.gd`) et décrits dans la documentation `docs/` restent soumis aux
  droits de leurs auteurs et ne sont présents dans ce dépôt qu'à des fins d'**étude** et
  d'**interopérabilité** des mods avec le jeu.
- Les **captures et journaux de test** présents dans `docs/evidence/` (dont `docs/evidence/attach_ev/`
  pour le mod `attach_everything`) restent soumis aux droits de leurs auteurs et ne sont présents
  dans ce dépôt qu'à des fins d'étude et d'interopérabilité.

## Auteur

- **Chris** (`ChrisM-Pek`), 2026.

## Licence du projet

TLD Vibe-Loader est distribué sous **Creative Commons Attribution — Pas d'Utilisation Commerciale —
Partage dans les Mêmes Conditions 4.0 International (CC BY-NC-SA 4.0)** : voir le texte intégral dans
[LICENSE](LICENSE).

En résumé : modification, fork et partage autorisés avec attribution ; **usage commercial
interdit** ; les œuvres dérivées doivent être partagées sous la même licence (pas de fork fermé).
Les composants tiers listés dans ce document conservent leur propre licence.