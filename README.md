# TLD Vibe-Loader — mod loader pour The Long Drive (version Godot 4.8)

**TLD Vibe-Loader** est un chargeur de mods au démarrage pour *The Long Drive* (Godot 4.8.stable,
PCK embarqué dans l'exécutable). Version **0.2.0**.

> Dépôt GitHub : [ChrisM-Pek/tld-mod-loader](https://github.com/ChrisM-Pek/tld-mod-loader) — release
> [v0.2.0](https://github.com/ChrisM-Pek/tld-mod-loader/releases/tag/v0.2.0) : archive
> `TLD-Vibe-Loader-v0.2.0.zip`, exécutable `TLD-Vibe-Loader-Manager.exe` et `SHA256SUMS.txt`.

Il s'installe **100 % côté utilisateur**, dans le dossier de données du jeu `%APPDATA%\TLD`
(`user://`) : le dossier Steam du jeu n'est **jamais modifié**, aucune sauvegarde ni aucun réglage
du jeu n'est touché. Toute l'installation tient dans un fichier de configuration utilisateur
(`override.cfg`) et un dossier `mod_loader\`, et se retire proprement avec un seul script.

- Mods **GDScript pur** : un dossier avec `mod.json` + `main.gd`, sans PCK.
- Mods **PCK** : surcharge de fichiers du jeu (scripts, données, ressources) avec
  `ProjectSettings.load_resource_pack`, montés **avant** que le jeu ne charge ses propres autoloads.
- **Menu « Mods » natif** : le loader ajoute lui-même un bouton **Mods** au menu du jeu (menu principal
  et menu pause) qui ouvre la liste des mods fournissant des réglages (ex. Grip Menu) et leurs pages.
  Ce n'est pas un mod : il n'apparaît pas dans la liste des mods (`get_mods()`). Un mod enregistre sa
  page avec `ModLoader.register_mod_page(...)` — voir [Écrire un mod](#écrire-un-mod) et
  `docs\mods-menu.md`.
- **Mods fournis** : `attach_everything` (PCK) rend tous les objets attachables — voir
  [Mod fourni — attach_everything](#mod-fourni--attach_everything) ; `grip_menu` (GDScript + PCK)
  fournit la page « Grip & surfaces » (grip des surfaces, sable, véhicules, pneus), accessible par le
  bouton **Mods** du menu principal ou du menu pause — voir
  [Mod fourni — Grip Menu](#mod-fourni--grip-menu-grip_menu).
- Journalisation claire dans `%APPDATA%\TLD\logs\mod_loader.log` et `godot.log`.
- **Gestionnaire graphique (Rust)** : *TLD Vibe-Loader Manager* (`dist\TLD-Vibe-Loader-Manager.exe`),
  application Windows native pour activer/désactiver les mods, régler leur ordre de chargement,
  suivre l'état du loader et du journal, et lancer le jeu.

---

## Sommaire

1. [Comment ça marche](#comment-ça-marche)
2. [Prérequis](#prérequis)
3. [Installation](#installation)
4. [Désinstallation](#désinstallation)
5. [Gestionnaire graphique — TLD Vibe-Loader Manager](#gestionnaire-graphique--tld-vibe-loader-manager)
6. [Arborescence des fichiers](#arborescence-des-fichiers)
7. [Écrire un mod](#écrire-un-mod)
8. [Les mods d'exemple](#les-mods-dexemple)
9. [Mod fourni — attach_everything](#mod-fourni--attach_everything)
10. [Mod fourni — Grip Menu (`grip_menu`)](#mod-fourni--grip-menu-grip_menu)
11. [Journaux et dépannage](#journaux-et-dépannage)
12. [Limites connues et suite](#limites-connues-et-suite)
13. [Sources, crédits et remerciements](#sources-crédits-et-remerciements)
14. [Licence](#licence)

---

## Comment ça marche

1. **Point d'entrée officiel de Godot.** Le projet du jeu déclare
   `application/config/project_settings_override="user://override.cfg"`. Au démarrage, le moteur lit
   donc `%APPDATA%\TLD\override.cfg` et fusionne son contenu dans les paramètres du projet
   (`ProjectSettings`), par-dessus ceux du jeu.
2. **Autoload préposé.** L'installateur ajoute dans ce fichier :

   ```ini
   [autoload_prepend]
   ModLoader="*user://mod_loader/mod_loader.gd"
   ```

   Grâce à la section `[autoload_prepend]`, Godot enregistre le singleton `ModLoader` **avant tous
   les autoloads du jeu**. Aucun fichier du jeu n'est modifié : c'est un mécanisme standard du moteur,
   qui ne fait qu'ajouter une entrée à la liste des autoloads.
3. **Chargement dans `_init()`.** Le script `mod_loader.gd` est un simple `extends Node`. Son
   `_init()` s'exécute avant que les scripts des autoloads du jeu ne soient chargés. C'est là que
   TLD Vibe-Loader :
   - scanne `user://mods` (un sous-dossier par mod, avec `mod.json`) ;
   - résout l'ordre de chargement (`load_order`, puis dépendances, puis ordre alphabétique) ;
   - monte les PCK de chaque mod, dans l'ordre, avec `ProjectSettings.load_resource_pack(chemin, true)`
     (le second argument `true` remplace les fichiers déjà présents : un PCK monté plus tard écrase
     ceux montés avant) ;
   - instancie le script d'entrée de chaque mod (`Node` nommé `Mod_<id>`) et l'ajoute comme enfant
     du nœud `ModLoader`.
4. **Entrée dans l'arbre et `_ready()`.** Godot instancie d'abord tous les autoloads, puis les ajoute
   à `/root`, puis propage les `_ready()`. Résultat : le `_ready()` des scripts d'entrée des mods
   s'exécute **avant** le `_ready()` de tous les autoloads du jeu et **avant** la scène principale.

   ```
   ModLoader._init()  →  _init() des autoloads du jeu  →  _enter_tree  →  _ready() des mods
                      →  ModLoader._ready()  →  _ready() des autoloads du jeu  →  scène principale
   ```

   Les PCK étant montés dès `ModLoader._init()`, un script `.gdc` fourni par un PCK (avec son
   `.gd.remap`) remplace celui du jeu **avant** que le jeu ne le charge : on peut donc surcharger
   aussi bien du contenu que des scripts, y compris des autoloads du jeu.
5. **Page native « Mods » du menu du jeu.** À la fin de son `_ready()` — après le `_ready()` des
   scripts d'entrée des mods, mais **avant** le `_ready()` des autoloads du jeu — ModLoader ajoute au
   menu du jeu (autoload `Menu`, `/root/Menu`), s'il existe, une page native :
   `Menu.add_page("mods", "Mods", builder, 20, BOTH)` (masque `IN_GAME | IN_MAIN` lu dans les
   constantes du script du menu, `3` par défaut ; ordre `20`, juste après Réglages). Le bouton
   **Mods** apparaît dans le menu principal et dans le menu pause ; il liste les mods qui y ont
   enregistré une page de réglages via `ModLoader.register_mod_page(id, titre, builder, options)`
   (ex. `grip_menu` → « Grip & surfaces »). La liste peut rester vide (message « Aucun mod avec des
   réglages pour le moment. »). Dans un projet sans menu du jeu (`/root/Menu` absent), rien n'est
   ajouté : une simple ligne INFO est journalisée. Le signal `mods_loaded` est émis **après** cette
   installation.

En résumé : `override.cfg` → `[autoload_prepend]` → `ModLoader` avant les autoloads du jeu →
montage des PCK → scripts d'entrée des mods → page native « Mods » ajoutée au menu du jeu.
**Aucun fichier du jeu n'est modifié.**

> **Cohabitation de `override.cfg` avec le jeu.** Le jeu utilise aussi ce fichier pour ses réglages de
> projet (renderer / `rendering_method`, pilote graphique : `addons/alapok_core/settings.gd`, fonction
> `_save_override`, et `docs/game-architecture.md`). Il le lit avec `ConfigFile` et le réécrit (normalisé :
> ligne vide après l'en-tête de section) à la sortie propre ou quand un tel réglage change ; notre section
> `[autoload_prepend]` et la ligne `ModLoader` sont préservées — vérifié en runs réels : `docs/test-report.md`
> (§8 et §10) et `docs/evidence/override.cfg` (65 octets, les deux mods se chargent au lancement suivant).
> En pratique : ligne vide ou sections de réglages à côté de `[autoload_prepend]` sont normales ; ne
> supprimez pas le fichier tant que les mods doivent se charger ; relancer `install.ps1` la rajoute si besoin.

---

## Prérequis

- Windows avec *The Long Drive* installé via Steam (Godot 4.8.stable, PCK embarqué).
- **Windows PowerShell 5.1** (`powershell.exe`), déjà présent sur Windows. Le script
  `installer\install.ps1` est écrit pour PowerShell 5.1 et sa source est 100 % ASCII.
- Droit d'écrire dans `%APPDATA%\TLD` (dossier utilisateur courant) — **aucun droit administrateur
  n'est nécessaire**.
- Pour **construire** des mods PCK uniquement : Godot 4.8 console et GDRE Tools (voir
  [Surcharger un fichier du jeu](#surcharger-un-fichier-du-jeu-avec-un-pck) et `docs\pack-tool.md`).
  Les mods GDScript purs n'en ont pas besoin.

---

## Installation

Depuis la racine du dépôt (ou du dossier extrait de l'archive) :

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\installer\install.ps1" -WithExamples
```

`-ExecutionPolicy Bypass` évite tout blocage lié à la politique d'exécution PowerShell, sans rien
changer à la configuration du système.

### Paramètres de `install.ps1`

| Paramètre | Effet |
|---|---|
| *aucun* | Installe le loader (et seulement le loader). |
| `-WithExamples` | Copie aussi les mods d'exemple `hello_world`, `hello_menu` et `demo_override` dans `mods\` (remplace les versions déjà présentes). |
| `-Root <chemin>` | Dossier utilisateur cible (par défaut `%APPDATA%\TLD`). Utile pour tester sans toucher au vrai dossier du jeu. |
| `-Uninstall` | Désinstalle le loader (voir [Désinstallation](#désinstallation)). |
| `-Purge` | Avec `-Uninstall` uniquement : supprime aussi `mods\` et `logs\mod_loader.log`. |

### Ce que fait l'installation

1. Copie **tous** les fichiers de `tld-mod-loader\loader\` vers `%APPDATA%\TLD\mod_loader\`
   (le dossier est créé si besoin, les fichiers existants sont écrasés). Le chemin source est résolu
   par rapport à l'emplacement de `install.ps1` : gardez l'arborescence du projet intacte.
2. Crée `%APPDATA%\TLD\mods\` et `%APPDATA%\TLD\logs\` s'ils n'existent pas.
3. Met à jour `%APPDATA%\TLD\override.cfg` :
   - si le fichier n'existe pas, il est créé avec la section `[autoload_prepend]` et la ligne
     `ModLoader="*user://mod_loader/mod_loader.gd"` ;
   - s'il existe, **tout son contenu est préservé** (sections, clés, commentaires, encodage des
     caractères) et la ligne est ajoutée dans `[autoload_prepend]` (la section est ajoutée à la fin
     si elle est absente) ;
   - avant toute modification, l'ancien fichier est sauvegardé une fois dans `override.cfg.bak` ;
   - le fichier est réécrit en **UTF-8 sans BOM** ;
   - relancer l'installation ne duplique jamais la ligne (opération idempotente).
4. Avec `-WithExamples` : remplace `mods\hello_world` et `mods\hello_menu` par les versions du
   paquet et, si `examples\demo_override` existe, remplace `mods\demo_override`.
5. Affiche un résumé en français : chemins, nombre de mods détectés dans `mods\`, étapes suivantes.

Code de sortie : `0` en cas de succès, `1` en cas d'erreur (message `ERREUR : ...`).

### Alternative : via le gestionnaire graphique

Sans zip ni script : téléchargez l'asset autonome `TLD-Vibe-Loader-Manager.exe`, lancez-le, puis
cliquez sur **« Installer le loader »** (bouton du bandeau orange quand le loader est inactif) et,
s'il n'y a encore aucun mod, sur **« Installer les mods d'exemple »**. Le loader et les mods d'exemple
sont embarqués dans l'exécutable : rien d'autre à télécharger ni à gérer. `install.ps1` reste
disponible pour l'installation scriptée et la désinstallation en ligne de commande (ci-dessus et
[Gestionnaire graphique — TLD Vibe-Loader Manager](#gestionnaire-graphique--tld-vibe-loader-manager)).

### Après l'installation

Lancez le jeu **normalement depuis Steam**. Rien d'autre à faire : TLD Vibe-Loader démarre avec le
jeu. Vérifiez ensuite `%APPDATA%\TLD\logs\mod_loader.log`.

---

## Désinstallation

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\installer\install.ps1" -Uninstall
```

- Retire la ligne `ModLoader` de `override.cfg` (section `[autoload_prepend]`). Si cette section
  devient vide, son en-tête est retiré aussi ; les autres sections, clés et commentaires sont
  préservés. Si `override.cfg` n'a plus aucun contenu, le fichier est supprimé. La sauvegarde
  `override.cfg.bak` n'est jamais touchée.
- Supprime le dossier `%APPDATA%\TLD\mod_loader\`.
- **Conserve** `mods\` et `logs\` (dont `logs\mod_loader.log`).

Pour tout nettoyer, y compris les mods et le journal du loader :

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\installer\install.ps1" -Uninstall -Purge
```

`-Purge` supprime en plus `mods\` et `logs\mod_loader.log`. Les autres journaux du jeu
(`logs\godot.log`, etc.), les réglages et les sauvegardes ne sont **pas** touchés.
`-Purge` seul (sans `-Uninstall`) est refusé avec une erreur (code 1) pour éviter toute suppression
accidentelle.

---

## Gestionnaire graphique — TLD Vibe-Loader Manager

**TLD Vibe-Loader Manager** est une application Windows native écrite en Rust (sources dans `manager\`,
version **0.2.0** ; exécutable fourni dans l'archive de la release `v0.2.0` et son asset :
`dist\TLD-Vibe-Loader-Manager.exe` ; la release `v0.1.0` fournissait le gestionnaire 0.1.0). C'est le
compagnon graphique de TLD Vibe-Loader : il travaille sur le dossier utilisateur `%APPDATA%\TLD` (ou
sur celui passé en `--root`).

L'exécutable est **autonome** : le loader (`mod_loader.gd`, version 0.2.0 dans le gestionnaire 0.2.0)
et les trois mods d'exemple
(`hello_world`, `hello_menu`, `demo_override`) sont embarqués dans l'exe. Aucun `install.ps1` ni
PowerShell n'est requis pour installer, réinstaller ou désinstaller le loader, ni pour installer les
mods d'exemple ; l'exécutable peut être placé n'importe où.

```powershell
.\dist\TLD-Vibe-Loader-Manager.exe
```

`dist\` et `manager\target\` sont des sorties de build **non suivies par git** : l'exécutable est
reconstruit par `manager\build.ps1` ou `cargo build --release --locked` (dans `manager\`), puis copié
dans `dist\`.

Ce qu'il permet :

- **Lister les mods** de `%APPDATA%\TLD\mods` et **activer / désactiver** chacun d'eux : la clé
  `enabled` de son `mod.json` est modifiée (JSON réécrit avec 2 espaces d'indentation, les autres
  clés sont conservées).
- **Régler l'ordre de chargement** avec les boutons `[−]` / `[+]` (clé `load_order` du `mod.json`),
  et afficher l'**ordre effectif calculé** avec les **avertissements de dépendances** et le **statut**
  de chaque mod : `Chargé #N`, `Désactivé`, `Ignoré : raison`.
- **État et installation du loader** : badge `Actif v0.2.0` ou bandeau orange « Loader inactif ».
  - Loader inactif : bouton **« Installer le loader »** toujours disponible (loader embarqué) ;
  - loader actif : ligne « Loader actif (embarqué v0.2.0). » avec les boutons **« Réinstaller le
    loader »** et **« Désinstaller le loader »** (retire la ligne `ModLoader` de `override.cfg`,
    supprime `mod_loader\`, conserve `mods\` et `logs\`) ;
  - rapport texte de l'opération dans le panneau « Sortie de la dernière installation ».
- **Mods d'exemple** : quand aucun mod n'est installé, bouton **« Installer les mods d'exemple »**
  (installe/remplace `mods\hello_world`, `mods\hello_menu`, `mods\demo_override` depuis les
  copies embarquées).
- **Journal** : affiche la fin de `logs\mod_loader.log` ; ouvre les dossiers `mods\` et `logs\`.
- **Lancer le jeu** : bouton principal **« Lancer The Long Drive »** (lancement direct de
  l'exécutable du jeu, détecté via la config `%APPDATA%\TLD\vibe_manager.json`, le chemin Steam par
  défaut, la clé `SteamPath` du registre ou `libraryfolders.vdf`) et bouton optionnel **« Via Steam »**
  (`steam://rungameid/1017180`).

Options en ligne de commande (utiles pour les tests) : `--root <dir>` (utilise un autre dossier que
`%APPDATA%\TLD`), `--install-loader [--with-examples]`, `--uninstall-loader [--purge]`,
`--selftest`, `--launch-game`, `--version`, `--out <fichier>` (écrit aussi la sortie dans un
fichier). Les modes `--selftest`, `--launch-game`, `--install-loader` et `--uninstall-loader` sont
exclusifs entre eux ; `--with-examples` ne s'utilise qu'avec `--install-loader` et `--purge`
qu'avec `--uninstall-loader` (combinaison invalide → code 2).

Reconstruction depuis les sources (Rust stable, toolchain Windows, GNU ou MSVC ;
`cargo build --release --locked` avec le `Cargo.lock` fourni ; dépendances `eframe`, `serde`,
`serde_json`) :

```powershell
cd .\manager
cargo build --release --locked
```

Un script `manager\build.ps1` est également fourni. Détails complets (interface, configuration,
tests) : `docs\manager.md` ; capture : `docs\evidence\manager-windowed.png`.

---

## Arborescence des fichiers

### La racine du dépôt `tld-mod-loader\`

```
tld-mod-loader\
├─ installer\
│  └─ install.ps1              # installation / désinstallation (PowerShell 5.1)
├─ loader\
│  └─ mod_loader.gd            # le loader (autoload ModLoader), copié vers %APPDATA%\TLD\mod_loader\
├─ manager\                    # sources Rust du gestionnaire graphique (TLD Vibe-Loader Manager)
├─ mods\
│  ├─ attach_everything\       # mod PCK fourni : attacher n'importe quel objet (portage Godot du mod de Kuri)
│  │  ├─ mod.json
│  │  ├─ mod.pck
│  │  ├─ README.md
│  │  ├─ src\addons\tld_items\tld_start_items.gd
│  │  ├─ src\addons\tld_items\tld_attach.gd
│  │  └─ src\addons\tld_items\tld_attachable.gd
│  ├─ grip_menu\               # mod fourni : page « Grip & surfaces » du menu Mods (GDScript + PCK)
│  │  ├─ mod.json
│  │  ├─ main.gd
│  │  ├─ mod.pck
│  │  ├─ README.md
│  │  ├─ src\addons\alapok_vehicle\vehicle_surfaces.gd
│  │  └─ src\addons\alapok_vehicle\vehicle.gd
│  ├─ hello_world\             # mod d'exemple en GDScript pur
│  │  ├─ mod.json
│  │  └─ main.gd
│  └─ hello_menu\              # mod d'exemple GDScript pur : « Hello World » dans le menu principal
│     ├─ mod.json
│     ├─ main.gd
│     └─ README.md
├─ examples\
│  └─ demo_override\           # mod d'exemple PCK (surcharge d'un script du jeu)
│     ├─ mod.json
│     ├─ mod.pck
│     └─ src\addons\alapok_human\humans.gd
├─ tools\
│  ├─ pack_mod.ps1             # construction d'un mod PCK (.gd compilés en .gdc + .gd.remap)
│  └─ pck_packer.gd            # helper Godot (PCKPacker)
├─ docs\                       # documentation technique (voir Sources, crédits et remerciements)
│  ├─ manager.md               # TLD Vibe-Loader Manager : interface, configuration, tests
│  ├─ mods-menu.md             # menu « Mods » natif et pages de réglages des mods
│  ├─ releases\                # notes de release (v0.1.0, v0.2.0)
│  └─ ...
├─ CREDITS.md                  # sources, crédits et remerciements
├─ LICENSE                     # licence CC BY-NC-SA 4.0
└─ README.md
```

> **Sorties de build non versionnées** : `dist\` (dont `dist\TLD-Vibe-Loader-Manager.exe`, fourni
> dans l'archive de la release v0.2.0 et son asset : gestionnaire 0.2.0 ; la release `v0.1.0`
> fournissait le gestionnaire 0.1.0) et `manager\target\` ne sont pas suivis par git ; l'exécutable
> se reconstruit avec `manager\build.ps1` ou `cargo build --release --locked` puis se copie dans
> `dist\`.

### Le dossier utilisateur `%APPDATA%\TLD\` (= `user://`)

```
%APPDATA%\TLD\
├─ override.cfg                # ajouté par l'installateur (section [autoload_prepend])
├─ override.cfg.bak            # sauvegarde de l'ancien override.cfg (si le fichier existait déjà)
├─ vibe_manager.json           # config du gestionnaire TLD Vibe-Loader Manager (chemin du jeu, etc.)
├─ mod_loader\
│  └─ mod_loader.gd            # le loader
├─ mods\                       # un sous-dossier par mod ; le nom du dossier = id du mod
│  ├─ hello_world\
│  │  ├─ mod.json
│  │  ├─ main.gd
│  │  └─ loaded_marker.txt     # créé par le mod au lancement (preuve de chargement)
│  └─ demo_override\
│     ├─ mod.json
│     ├─ mod.pck
│     └─ src\...
├─ logs\
│  ├─ mod_loader.log           # journal du loader et des mods (réécrit à chaque lancement)
│  └─ godot.log                # journal du moteur Godot (console, print(), erreurs)
└─ settings.cfg, saves\, ...   # fichiers du jeu : jamais modifiés par TLD Vibe-Loader
```

Le contenu de `override.cfg` après installation :

```ini
[autoload_prepend]
ModLoader="*user://mod_loader/mod_loader.gd"
```

Si `override.cfg` contenait déjà d'autres sections ou clés, elles sont conservées telles quelles et
la ligne est simplement insérée dans `[autoload_prepend]`.

---

## Écrire un mod

Un mod est un **sous-dossier de `%APPDATA%\TLD\mods\`**. Le nom du dossier est l'**id** du mod
(utilisé par `ModLoader.get_mod(id)`, les dépendances et le nom du nœud `Mod_<id>`). Le dossier doit
contenir un `mod.json`.

Un mod en GDScript pur se résume à deux fichiers :

```
%APPDATA%\TLD\mods\mon_super_mod\
├─ mod.json
└─ main.gd
```

### `mod.json`

Toutes les clés sont **optionnelles** (le nom du dossier sert d'id). Les clés inconnues sont ignorées ;
un mauvais type déclenche un avertissement (`WARN`) dans le journal et la valeur par défaut est
utilisée ; un `mod.json` absent ou invalide fait ignorer le mod (message dans le journal).

| Clé | Type | Défaut | Rôle |
|---|---|---|---|
| `name` | chaîne | id du dossier | Nom lisible du mod. |
| `version` | chaîne | `"0.0.0"` | Version du mod. |
| `author` | chaîne | `""` | Auteur. |
| `description` | chaîne | `""` | Description. |
| `enabled` | booléen | `true` | `false` : le mod est ignoré (journalisé). Tout mod qui en dépend est ignoré aussi. |
| `load_order` | nombre | `0` | Ordre de chargement croissant : plus la valeur est grande, plus le mod est chargé tard, et plus ses PCK écrasent ceux chargés avant lui. À valeur égale, tri alphabétique de l'id. |
| `dependencies` | tableau de chaînes | `[]` | Ids de mods qui doivent être chargés **avant** celui-ci. Un mod dont une dépendance est absente, désactivée ou en échec est ignoré (erreur dans le journal). |
| `pck` | chaîne ou tableau de chaînes | absent / vide | Chemins de PCK **relatifs au dossier du mod**, montés dans l'ordre donné. Si la clé est absente ou vide, tous les `*.pck` à la racine du mod sont montés automatiquement, triés par nom. |
| `entry` | chaîne | `"main.gd"` s'il existe | Chemin (relatif au dossier du mod) du script GDScript d'entrée, qui doit `extends Node`. Absent : `main.gd` est utilisé s'il est présent. `""` : aucune entrée (mod de données/PCK seulement). |

Exemple (`mods\hello_world\mod.json`) :

```json
{
  "name": "Hello World",
  "version": "1.0.0",
  "author": "Chris",
  "description": "Mod d'exemple en GDScript pur pour TLD Vibe-Loader (The Long Drive) : il verifie que le loader demarre avant les autoloads du jeu, journalise son chargement et depose un fichier marqueur dans son dossier (loaded_marker.txt).",
  "enabled": true,
  "load_order": 0,
  "entry": "main.gd"
}
```

### `main.gd` minimal

```gdscript
extends Node


func _ready() -> void:
	ModLoader.log("Mon mod demarre avant les autoloads du jeu !")
```

Le loader instancie ce script, nomme le nœud `Mod_<id>` et l'ajoute comme enfant de l'autoload
`ModLoader`. Le monde n'est pas encore chargé dans `_ready()` : contentez-vous d'initialiser, de
journaliser ou d'enregistrer des choses ; pour agir sur la scène du jeu, attendez un signal ou
utilisez `call_deferred()` / `get_tree().process_frame`.

### Hooks et cycle de vie d'un script d'entrée

| Moment | Quand | Accès à `ModLoader` (nom global) | À savoir |
|---|---|---|---|
| `_init()` | À l'instanciation du script par le loader, pendant `ModLoader._init()`. | **Non** | Pas encore dans l'arbre (`get_tree()` vaut `null`). À éviter. |
| `mod_loaded(info: Dictionary)` | Hook **optionnel** : appelé juste après l'ajout du nœud, pendant `ModLoader._init()`, si le script définit cette méthode. | **Non** (l'initialisation du loader n'est pas finie) | `info` est la fiche du mod (mêmes champs que `get_mod(id)`, voir ci-dessous). Utilisez `print()` (visible dans `godot.log`) ou `call_deferred()` ; `hello_world` conserve `info` et la journalise dans `_ready()`. |
| `_enter_tree()` | Quand le nœud entre dans l'arbre. | Oui | Les autoloads du jeu ne sont pas encore prêts. |
| `_ready()` | **Avant** le `_ready()` des autoloads du jeu et avant la scène principale. | Oui | Moment recommandé pour utiliser l'API et écrire/lire des fichiers `user://`. |

### Ajouter une page de réglages au menu Mods

Un mod chargé peut enregistrer une page de réglages qui apparaîtra dans le bouton **Mods** du menu
du jeu (menu principal et menu pause) :

```gdscript
ModLoader.register_mod_page("mon_mod", "Mon mod", Callable(self, "_build_page"), {
	"order": 50,
	"description": "Réglages de mon mod.",
})

func _build_page() -> Control:
	var box := VBoxContainer.new()
	# ... contrôles du jeu (SettingRow, etc.) ou contrôles Godot standard ...
	return box
```

- Seuls les **mods chargés** peuvent enregistrer une page : `mod_id` est l'id du mod (nom de son
  dossier, celui de `get_mods()` / `get_mod(id)`).
- `builder` est appelé **sans argument** à chaque ouverture de la page et doit retourner un
  `Control` ; le hub ajoute lui-même le titre de la page et le bouton **« ← Retour »**. S'il ne
  retourne pas un `Control`, la page affiche « Ce mod n'a pas pu ouvrir sa page de réglages. » et une
  ligne `WARN` est journalisée. Si le `Control` retourné définit `on_shown()`, cette méthode est
  appelée à l'ouverture.
- **Une seule page par mod** : un nouvel appel de `register_mod_page` pour le même id remplace la page
  précédente (titre, description, ordre, builder).
- `options` (facultatif) :
  - `order` : nombre, défaut `50` — ordre d'affichage dans la liste (croissant) ; à ordre égal, tri
    par titre (insensible à la casse) puis par `mod_id` ;
  - `description` : chaîne, défaut la `description` du manifeste — affichée sous le titre dans la
    liste et en infobulle.
- `title` vide → `name` du manifeste (puis l'id à défaut).
- La page est listée dans la page Mods ; un clic sur l'entrée ouvre la page **dans** la page Mods
  (`Menu.current_page()` reste `"mods"`).
- Un mod qui n'enregistre rien n'apparaît pas dans la liste ; la page native « Mods » n'est
  elle-même jamais un mod.
- Pour une page dynamique : `ModLoader.unregister_mod_page(mod_id)` retire la page et le signal
  `ModLoader.mod_pages_changed` permet aux abonnés de réagir. L'enregistrement peut se faire dès le
  `_ready()` du mod ou plus tard : la liste est rafraîchie à chaque émission de `mod_pages_changed`
  et à chaque affichage de la page Mods.
- L'API de registre fonctionne même sans `/root/Menu` (projets de test) : rien n'est affiché, mais
  `register_mod_page` / `has_mod_page` / `get_mod_pages` restent utilisables.
- Exemple complet dans le vrai jeu : `mods\grip_menu\main.gd` (`_register_page`).

Documentation technique : `docs\mods-menu.md`.

### API du singleton `ModLoader`

| Membre | Rôle |
|---|---|
| `ModLoader.LOADER_VERSION` | Version du loader (`"0.2.0"`). |
| `ModLoader.MODS_MENU_ID`, `MODS_MENU_TITLE`, `MODS_MENU_ORDER` | Id (`"mods"`), titre (`"Mods"`) et ordre (`20`) de la page native ajoutée au menu du jeu (menu principal et pause). |
| `ModLoader.log(message: String, level: String = "INFO")` | Écrit une ligne dans `user://logs/mod_loader.log` (format `[HH:MM:SS] [NIVEAU] message`) et l'affiche sur la console (`[TLD Vibe-Loader] ...`). Niveaux : `"INFO"`, `"WARN"`, `"ERROR"`. |
| `ModLoader.get_mods() -> Array` | Liste (copie) des fiches des mods chargés, dans l'ordre de chargement. |
| `ModLoader.get_mod(id: String) -> Dictionary` | Fiche d'un mod chargé, ou `{}` s'il est absent. |
| `ModLoader.is_mod_loaded(id: String) -> bool` | Vrai si le mod est chargé. |
| `ModLoader.get_mod_count() -> int` | Nombre de mods chargés. |
| `ModLoader.register_mod_page(mod_id: String, title: String, builder: Callable, options: Dictionary = {}) -> bool` | Enregistre (ou remplace) la page de réglages de `mod_id` (mod chargé) dans le menu Mods. `options` : `order` (nombre, défaut `50`) et `description` (chaîne, défaut : description du manifeste) ; `title` vide → nom du manifeste. `builder` est appelé sans argument et doit retourner un `Control`. Retourne `false` (avec `WARN`) si l'id est vide, le mod inconnu/non chargé ou le builder invalide. Émet `mod_pages_changed`. |
| `ModLoader.unregister_mod_page(mod_id: String) -> bool` | Retire la page du mod ; `true` si elle existait (émet `mod_pages_changed`), `false` sinon. |
| `ModLoader.has_mod_page(mod_id: String) -> bool` | Vrai si le mod a enregistré une page. |
| `ModLoader.get_mod_pages() -> Array` | Copie de la liste des pages enregistrées, sans le builder : `mod_id`, `title`, `description`, `order`, `mod_name`, `mod_version` ; triée par `order` croissant, puis `title` (insensible à la casse), puis `mod_id`. |
| `signal mods_loaded(mods: Array)` | Émis par `ModLoader` à la fin de son `_ready()`, une fois tous les mods chargés (et après le `_ready()` de leurs scripts d'entrée), **après** l'installation de la page native « Mods » dans le menu du jeu. |
| `signal mod_pages_changed()` | Émis quand une page de réglages est enregistrée, remplacée ou retirée. |

Champs d'une fiche de mod (retour de `get_mod`, argument de `mod_loaded`, éléments de `get_mods`) :

| Champ | Contenu |
|---|---|
| `id` | Id du mod (= nom du dossier). |
| `name`, `version`, `author`, `description` | Valeurs de `mod.json` (avec leurs défauts). |
| `dir` | Dossier du mod, ex. `user://mods/hello_world`. |
| `abs_dir` | Même dossier en chemin absolu. |
| `load_order` | Valeur numérique de `load_order`. |
| `pck` | Tableau des PCK effectivement montés (chemins relatifs au mod). |
| `entry` | Chemin relatif du script d'entrée (`""` si aucun). |
| `order` | Position dans l'ordre de chargement (0 = premier chargé), `-1` tant que le mod n'est pas enregistré. |

### Ordre de chargement et dépendances

- Les mods sont triés par `load_order` **croissant**, puis par **id alphabétique** en cas d'égalité.
- Un mod n'est chargé qu'après **toutes** ses `dependencies` (même si son `load_order` est plus
  petit) ; la résolution est déterministe (à chaque étape, le premier mod prêt dans l'ordre
  `(load_order, id)` est chargé).
- Si une dépendance est **introuvable**, **désactivée** (`enabled: false`) ou **en échec** (manifeste
  invalide, PCK introuvable/illisible…), ou en cas de **cycle**, le mod est ignoré et la raison est
  écrite en `ERROR` dans `mod_loader.log`.
- Les PCK sont montés dans cet ordre : un mod chargé plus tard (plus grand `load_order`) **écrase**
  les fichiers des mods chargés avant lui. `demo_override` utilise `load_order: 10` pour passer
  après les mods à `0`.

### Surcharger un fichier du jeu avec un PCK

Un fichier placé dans un PCK **au même chemin `res://` qu'un fichier du jeu le remplace** (les PCK
sont montés avec `load_resource_pack(chemin, true)`). Pour les scripts `.gd`, l'outil les compile en
`.gdc` et ajoute un `.gd.remap` : c'est ce couple qui remplace le script compilé du jeu (y compris
un script d'autoload), avant son chargement.

1. Recréez l'arborescence `res://` dans un dossier source, par exemple
   `mon_mod\src\addons\alapok_human\humans.gd` pour surcharger
   `res://addons/alapok_human/humans.gd` (le `.gd` source décompilé du jeu sert de base).
2. Construisez le PCK avec `tools\pack_mod.ps1` :

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File ".\tools\pack_mod.ps1" -Src ".\examples\demo_override\src" -Out ".\examples\demo_override\mod.pck"
   ```

   - `-Src` : dossier à emballer (son contenu devient l'arborescence `res://` du PCK).
   - `-Out` : fichier `.pck` à produire (le dossier parent est créé si besoin, l'ancien fichier est
     remplacé).
   - `-NoCompile` : emballe les fichiers tels quels (aucune compilation, aucun `.gd.remap`) pour
     un dossier déjà compilé.
   - `-GodotPath` / `-GdrePath` : chemins de Godot 4.8 console et de GDRE Tools (valeurs par défaut
     `E:\godot\godotengine\Godot_v4.8-stable_win64_console.exe` et
     `E:\godot\tools\gdre\gdre_tools.exe`, ou variables d'environnement `TLD_GODOT` / `TLD_GDRE`).
3. Placez `mod.pck` à la racine du dossier du mod, avec son `mod.json`. Sans clé `pck`, le PCK est
   découvert automatiquement ; vous pouvez aussi écrire `"pck": "mon_fichier.pck"` (ou une liste de
   PCK montés dans l'ordre, ex. `["base.pck", "patch.pck"]`).
4. Relancez le jeu : le PCK est monté au démarrage, avant les autoloads du jeu.

Détails complets (compilation GDRE, bytecode 4.8, remaps, limites) : `docs\pack-tool.md`.

---

## Les mods d'exemple

Installés par `-WithExamples`, via le bouton « Installer les mods d'exemple » du gestionnaire
(`--install-loader --with-examples` en ligne de commande), ou copiez leur dossier à la main dans
`%APPDATA%\TLD\mods\`. Les mods fournis `attach_everything` et `grip_menu` ne sont **pas** copiés
par `-WithExamples` ni par le bouton « Installer les mods d'exemple » : voir
[Mod fourni — attach_everything](#mod-fourni--attach_everything) et
[Mod fourni — Grip Menu](#mod-fourni--grip-menu-grip_menu).

### `hello_world` — mod GDScript pur

Source : `mods\hello_world\` (`mod.json` + `main.gd`, `load_order: 0`).

- Dans `_ready()` : journalise via `ModLoader.log()` que le mod tourne avant les autoloads du jeu ;
  relit sa fiche avec `ModLoader.get_mod("hello_world")` ; écrit
  `%APPDATA%\TLD\mods\hello_world\loaded_marker.txt` (date, version du moteur, nom et version du
  mod) comme preuve de chargement.
- Implémente `mod_loaded(info)` : reçoit la fiche du mod pendant l'initialisation du loader,
  l'écrit avec `print()` (le nom global `ModLoader` n'existe pas encore à ce moment-là) et la
  re-journalise dans `_ready()`.

### hello_menu — mod GDScript pur (affichage dans le menu principal)

Source : `mods\hello_menu\` (`mod.json`, `main.gd`, `README.md`, `load_order: 0`, aucun PCK).

- Affiche **Hello World** dans le menu principal du jeu, sous le titre « The Long Drive » (en haut à
  droite), avec le même style orange que celui-ci, repris de `tld_menu_style.gd` : taille 30
  (`font_size`), couleur `Color(0.92, 0.42, 0.06)`, contour sombre `Color(0.35, 0.12, 0.0, 0.8)` de
  taille 5 (`outline_size`).
- S'accroche à l'autoload `Menu` du jeu : signaux `opened`, `closed` et `page_changed`, avec
  `_process` comme filet de sécurité (le nœud reste actif même quand l'arbre est en pause,
  `PROCESS_MODE_ALWAYS`).
- Ajoute un simple `Label` (nom `VibeHelloWorld`, non interactif : `MOUSE_FILTER_IGNORE`) dans le
  Control `Menu.layout`, et ne l'affiche que dans le menu principal : `Menu.is_open()` et
  `Menu.is_main_menu()` vrais et `Menu.current_page() == ""`. Il est masqué dans les sous-pages
  (Réglages, etc.), en jeu et quand le menu est fermé.
- **Aucun fichier du jeu n'est modifié** : le mod ajoute seulement un `Label`.
- Testé dans le vrai jeu le 28/12/2026 : chargé 1/1.

### `demo_override` — mod PCK (surcharge d'un script du jeu)

Source : `examples\demo_override\` (`mod.json`, `mod.pck`, et `src\addons\alapok_human\humans.gd`
qui a servi à construire le PCK). `load_order: 10`, pas de clé `entry`.

- Le PCK contient `res://addons/alapok_human/humans.gdc` et son `.gd.remap`, compilés depuis la
  version décompilée du script d'autoload `Humans` du jeu, avec une ligne de log en plus.
- Au lancement, le PCK est monté avant le chargement des autoloads : le script du jeu exécute la
  version du mod et affiche `[demo_override] humans.gd surcharge par le mod via PCK` dans la
  console / `godot.log`.

---

## Mod fourni — attach_everything

**Attach Everything** (`mods\attach_everything\`, version 1.3.4, `load_order: 20`) est un **mod PCK**
fourni avec le dépôt, mais **non installé par `-WithExamples`** : pour l'utiliser, copiez le dossier
`mods\attach_everything\` à la main dans `%APPDATA%\TLD\mods\` (ou activez-le depuis le gestionnaire
s'il est déjà copié). C'est le portage Godot, réécrit en GDScript, du mod Unity *Mount Anything
Everywhere* de Kuri (aucun code Unity embarqué).

- **Ce qu'il fait** : rendre **n'importe quel objet** attachable comme la palette (raklap). Son PCK
  surcharge **trois** scripts du jeu (`.gdc` + `.gd.remap`) :
  - `res://addons/tld_items/tld_start_items.gd` : dans `make_prop`, ajoute un nœud `Attachable`
    (`rigid = true`, `sits = true`, `flat = false`) à tout corps d'objet qui n'en a pas déjà un
    (inchangé depuis la v1.0.0) ;
  - `res://addons/tld_items/tld_attach.gd` : une ligne dans `_switch` pour que **RShift+R** propose
    toujours **Flat** en plus de Closest point et Origin, même avec `flat = false` (v1.0/v1.1) ;
    depuis la v1.3.0, l'ancre est résolue par `_opening_of` (si le rayon touche un ouvrant de
    véhicule, l'objet est attaché à l'ouvrant) ; depuis la v1.3.1, `_reset_snap` remet le snap à
    Closest point après chaque attache ; depuis la v1.3.4, **mains vides, G détache l'objet attaché
    le plus proche du centre de l'écran** (`_detach_nearest` / `_detach_from_ray`, portée 2,8 m,
    cône d'environ 15°) ;
  - `res://addons/tld_items/tld_attachable.gd` : copie du script vanilla avec les correctifs
    v1.2.0 (exception de collision avec le véhicule porteur + `_ray_exclude` : `_carrier_vehicle`,
    `_keep_off`, `_touch_again`), v1.3.0 (`VehicleOpening`, `_keep_off_anchor`), v1.3.2
    (`_render_target_xf` / `_anchor_track`, suivi fluide des objets attachés aux ouvrants) et
    v1.3.3 (`_keep_off_tick` / `_ignore_vehicle` : exception véhicule, `_ray_exclude` et gel
    réaffirmés à chaque tick physique ; métas `no_cargo` / `never_parked` posées à l'attache et
    retirées au détachement). Le `_reset_snap` de la v1.3.1 est dans `tld_attach.gd`.

  Les objets déjà attachables (raklap, szelveny, ornements `attachable0x`, tournevis `Stuck`,
  objets de `ATTACH_AT_START`) sont laissés tels quels ; les véhicules et remorques ne passent pas
  par `make_prop` et ne sont donc pas concernés.
- **Point d'accroche et orientation** : avec `flat = false`, le mode de snap par défaut des objets
  du mod est **Closest point** — l'objet **garde l'orientation dans laquelle on le tient**, son
  point le plus proche du rayon de visée venant se poser sur la surface. **RShift+R** fait défiler
  **Closest point → Origin → Flat** (Flat = réaligné sur la surface) pour les objets du mod ; les
  objets natifs à `flat = true` (raklap, szelveny) gardent leur cycle d'origine
  Flat → Closest point → Origin.
- **Historique des versions** :
  - **v1.2.0 — collision avec le véhicule porteur** : un objet attaché à une voiture **n'entre plus
    en collision avec ce véhicule** et **n'est plus vu par les rayons des roues** (raycasts de
    suspension et de pose), même attaché près d'une roue ou sur une pièce (portière, capot, roue…) —
    avant, la roue prenait l'objet pour le sol et la voiture s'envolait. L'objet **conserve ses
    collisions avec tous les autres objets et le monde** (couche `PROPS` inchangée) : seul le
    véhicule porteur l'ignore. Dans `tld_attachable.gd` : le helper `_carrier_vehicle` remonte la
    cible jusqu'au `Vehicle` ancêtre, `_keep_off` ajoute le RID du corps attaché au tableau
    `_ray_exclude` du véhicule et une exception de collision avec la pièce / le véhicule porteur, et
    `_touch_again` retire les deux au détachement ou au changement de lien ; cela s'applique à tous
    les `Attachable` `sits` (palettes, étagères, objets génériques du mod).
  - **v1.3.0 — attache aux ouvrants** : viser une porte, un coffre, un capot, un hayon, un toit
    ouvrant, une trappe… puis **G** attache l'objet à **l'ouvrant lui-même** (`VehicleOpening`,
    helper `_opening_of`) au lieu de la caisse ; l'objet suit l'ouvrant quand il s'ouvre ou se
    referme et l'attache reste sauvegardée (chemin de l'ouvrant).
  - **v1.3.1 — le mode RShift+R ne persiste plus** : pour les objets génériques (`flat = false`), le
    point d'accroche choisi avec RShift+R ne vaut que pour l'attache en cours ; après **G**,
    `_reset_snap` remet `_snap[false]` à **Closest point** (les `flat = true`, raklap, gardent leur
    comportement d'origine).
  - **v1.3.2 — suivi fluide des ouvrants** : un objet attaché à un ouvrant ne saccade plus quand la
    voiture roule ; la transform d'affichage est recomposée (transform interpolée du véhicule ×
    transform locale de l'ouvrant interpolée entre les deux derniers ticks physiques,
    `_render_target_xf` / `_anchor_track`). La physique ne change pas.
  - **v1.3.3 — ceinture et bretelles** : tant qu'un objet est attaché à un véhicule (directement ou
    via un ouvrant), `_keep_off_tick` / `_ignore_vehicle` réaffirment **à chaque tick physique**
    l'exception de collision avec le véhicule porteur, le RID de l'objet dans `_ray_exclude` et le
    gel de l'objet ; l'attache pose aussi les métas `no_cargo` / `never_parked` (retirées au
    détachement) pour que les systèmes cargo et parking du jeu ne reprennent pas l'objet. Vérifié
    en jeu réel par l'auteur : la voiture ne s'envole plus.
  - **v1.3.4 — mains vides, G détache** : mains vides, **G** détache l'objet attaché dont la boîte
    englobante est la plus proche du centre de l'écran (portée 2,8 m, cône d'environ 15°), sans
    viser exactement et même masqué par la carrosserie ; rien ne se passe s'il n'y a aucun objet
    attaché dans le cône. Seul `tld_attach.gd` change (`_detach_nearest`, `_detach_from_ray`).
  - **v1.4.0 — rejetée par l'auteur, archivée** : aim assist sur les objets attachés + action
    `E Detach` (quatrième script `interactor.gd`), retirée ; conservée pour mémoire dans
    `docs\attach-everything.md` (§ v1.4.0) et `docs\evidence\attach_ev\v140\`. La v1.3.3 a été
    sauvegardée côté auteur avant ces essais ; la v1.3.4 (= v1.3.3 + détachement mains vides) est
    la version publiée ici.
- **Utilisation en jeu** : ramassez un objet, visez la cible, puis :
  - **G** : attache l'objet à l'endroit visé (véhicule, mur, sol, autre objet) ; **mains vides + G** :
    détache l'objet attaché le plus proche du centre de l'écran (sans viser exactement, même masqué
    par la carrosserie ; rien si aucun objet attaché dans le cône et la portée) ;
  - **RShift+R** : change le point d'accroche (`Closest point` → `Origin` → `Flat` par défaut) ;
  - **R** : active ou coupe la collision de l'objet tenu.
- **Sauvegarde** : l'attache est **sauvegardée et restaurée** avec la partie (le nœud `Attachable`
  appartient au groupe `saveable` de `tld_attachable.gd`), comme pour la palette.
- **Conflit** : tout autre mod qui surcharge `addons/tld_items/tld_start_items.gd`,
  `addons/tld_items/tld_attach.gd` ou `addons/tld_items/tld_attachable.gd` entre en conflit (selon
  l'ordre de chargement, une seule version du script s'applique).
- **Documentation et tests** : `docs\attach-everything.md`, `docs\attach-everything-test.md` et le
  `README.md` du mod ; preuves en jeu dans `docs\evidence\attach_ev\` : passe v1.0.0 à la racine
  (chargement et inventaire — 142 corps, 0 objet sans `Attachable` —, attache véhicule /
  objet→objet / monde statique et `save_data`/`load_data` : 18/18 vérifications PASS), `v11\`
  (passe v1.1.0), `v12\` (passe v1.2.0 : 24/24 vérifications PASS, en headless et fenêtré), `v13\`
  (passe v1.3.0 : 23/23 vérifications PASS, headless et fenêtré), `v133\` (v1.3.1–v1.3.3 : pack,
  roundtrip et script de test ; les trois correctifs ont été vérifiés en jeu réel par l'auteur —
  la voiture ne s'envole plus), `v134\` (passe v1.3.4 : headless 31/31 PASS, 1 skip — la porte
  `_unhandled_input` n'est pas simulable en headless), `repro\` (repro du bug de pose des objets
  attachés aux ouvrants) et `v140\` (v1.4.0 rejetée, archive). Détails et limites :
  `docs\attach-everything-test.md` et `docs\attach-everything-repro.md`.

---

## Mod fourni — Grip Menu (`grip_menu`)

**Grip Menu** (`mods\grip_menu\`, version 1.1.0, `load_order: 15`) est un **mod GDScript + PCK**
fourni avec le dépôt, mais **non installé par `-WithExamples`** : pour l'utiliser, copiez le dossier
`mods\grip_menu\` à la main dans `%APPDATA%\TLD\mods\` (ou activez-le depuis le gestionnaire s'il
est déjà copié). Il enregistre auprès du loader une page **« Grip & surfaces »** (réglages à chaud du
comportement des surfaces et des véhicules, sans redémarrage), accessible par le bouton **Mods** du
menu du jeu (menu principal ou menu pause).

- **Ce qu'il fait** : le PCK `mod.pck` surcharge **deux** scripts du jeu (`.gdc` + `.gd.remap`) :
  - `res://addons/alapok_vehicle/vehicle_surfaces.gd` : la table d'origine devient `const VANILLA`
    (lecture seule) et une copie mutable `static var KINDS` est remplie au chargement par
    `_static_init()` (`VANILLA.duplicate(true)`) ; `info()`, `at()`, `DEFAULT` et `LAYERS` sont
    inchangés — la table des 12 surfaces est ainsi modifiable à chaud ;
  - `res://addons/alapok_vehicle/vehicle.gd` : **13 constantes passent en `static var`** (mêmes
    noms, mêmes valeurs) : `STAND_GAIN` 0.3, `STAND_GRIP` 0.9, `FIRM_GROUNDS` `["sand"]`,
    `FIRM_FROM` 35 km/h, `FIRM_AT` 100 km/h, `FIRM_AGAIN` 0.3 s, `LOOSE_TAIL` 0.45, `LOOSE_SPRAY`
    0.3, `TAIL_STEER` `(0.5, 0.9)`, `TAIL_GAS` `(0.3, 0.8)`, `TAIL_BUILD` 0.6 s, `TAIL_GONE`
    0.25 s, `BURNOUT_K` 0.55. Aucune autre modification (`worn_loss` et `bare_loss` étaient déjà
    des `static var`).
- **La page** est enregistrée dans le menu **Mods** natif (loader 0.2.0+) par
  `ModLoader.register_mod_page("grip_menu", "Grip & surfaces", builder, {order = 15, description = …})` :
  elle est accessible par **Mods** → **« Grip & surfaces »** depuis le menu principal comme depuis le
  menu pause (ordre 15 dans la liste). Avec un loader 0.1.0 (sans `register_mod_page`), le mod retombe
  sur `Menu.add_page("grip", "Grip & surfaces", builder, 15, Menu.IN_GAME)`, une page directe du menu
  pause. La page comporte **3 onglets** :
  - **Surfaces** : sélecteur des 12 surfaces (Asphalte, Béton, Bois, Métal, Roche, Gravier, Terre,
    Herbe, Sable, Boue, Neige, Glace ; Sable par défaut) et 5 réglages par surface — Grip (0–3),
    Grip latéral (0–3), Grip en patinage (0–1), Résistance au roulement (0–0.3), Projection/spray
    (0–1.5). Le grip est l'adhérence de la surface, le latéral son multiplicateur latéral, le
    patinage la part du grip conservée en wheelspin, le roulement un frein moteur proportionnel à la
    charge, et la projection (spray) la poussière/projection ainsi que le seuil de surface meuble
    (à partir de 0.3) ;
  - **Sable & dérive** : fermeté du sable (début 35 km/h, complète 100 km/h, redevient meuble après
    0.3 s), grip à l'arrêt minimum (0.9), seuil de surface meuble (0.3), dérive au gaz : grip
    latéral en dérive (0.45), braquage mini (0.5), gaz mini (0.3), montée (0.6 s), retour (0.25 s),
    seuil de burnout (0.55) ;
  - **Véhicules & pneus** : multiplicateurs pour tous les véhicules (Grip ×, Grip latéral ×, Frein à
    main ×, Plancher de grip), modes `dig_in_sand` et `power_oversteer` (D'origine / Activé /
    Désactivé), perte de grip pneu usé (0.3) et jante nue (0.6), bornées à 0–0.9 comme dans
    Developer > Tyres et relayées vers les réglages du jeu `dev/tyre_worn_loss` /
    `dev/tyre_bare_loss` (le nœud `Tyres` réécrit sinon `Vehicle.worn_loss` / `bare_loss`).
- **Pied de page** : bouton **« Réinitialiser Grip »** (double clic de confirmation dans les 3 s) et
  mention « Appliqué immédiatement · sauvegardé dans settings.cfg ».
- **Réglages et persistance** : les **79 clés** (60 surfaces = 12 × 5, 11 sable & dérive, 8
  véhicules) sont déclarées dans l'autoload `Settings` (`Settings.define(clé, défaut, {hidden = true,
  page = "Grip", …})`) sous le préfixe `grip/` → section **`[grip]`** de
  `%APPDATA%\TLD\settings.cfg` (ex. `surf/sand/grip=0.85`, `sand/firm_from=60.0`,
  `car/grip_mult=1.5`, `car/dig_mode=2`). Défauts = valeurs d'origine du jeu ; les clés restées par
  défaut ne sont pas écrites dans `settings.cfg` ; la réinitialisation passe par `Settings.reset`.
  Les définitions sont `hidden` (aucun onglet parasite dans la page Réglages) ; les valeurs sont
  réappliquées à chaque démarrage même sans ouvrir le menu.
- **Mécanismes réglés** :
  - le sable (`sand`) devient **ferme à vitesse** (interpolation linéaire de 35 à 100 km/h : le grip
    rejoint 1.0 et le latéral revient de 1.2 à 1.0), sauf si `loose_t` > 0 (0.3 s remis à zéro par
    un patinage `slip > 0.2`, un freinage fort, une roue bloquée ou une glissade latérale
    > 1.5 m/s) ;
  - la **dérive au gaz** (`power_oversteer`, propulsions) réduit la fermeté et multiplie le grip
    latéral par `LOOSE_TAIL` sur les surfaces meubles (`spray` ≥ seuil) ;
  - les **multiplicateurs par véhicule** s'appliquent aux valeurs d'origine mémorisées à la première
    vue de chaque véhicule (méta `grip_menu_base`) : voiture 1.15 / 1.0 / 0.5, moto 1.6 / 2.5 / 0.5
    avec plancher 0.62, chariot élévateur 1.7 / 1.8 ; le bus articulé garde son `side_k` de 0.5 sur
    les roues arrière ; plancher appliqué en `max(base, plancher)` ; application immédiate à chaque
    changement et re-balayage toutes les 0.25 s.
- **Installation** : copiez `mods\grip_menu\` (`mod.json`, `main.gd`, `mod.pck`) dans
  `%APPDATA%\TLD\mods\grip_menu\`, lancez le jeu, puis **Échap → Mods → « Grip & surfaces »** (ou,
  depuis le menu principal : **Mods → « Grip & surfaces »** ; avec un loader 0.1.0 : **Échap →
  « Grip & surfaces »** directement, page du menu pause).
- **Compatibilité et limites** :
  - la page dans le menu Mods demande **TLD Vibe-Loader 0.2.0** ou plus (`register_mod_page`) ; avec
    un loader 0.1.0, repli automatique sur la page directe du menu pause (ordre 15) ;
  - la surcharge de `vehicle.gd` et `vehicle_surfaces.gd` entre en conflit avec tout autre mod qui
    surcharge ces scripts (selon l'ordre de chargement) ; compatible avec `attach_everything`
    (scripts différents, `load_order: 20`) ;
  - la surcharge PCK est calée sur la version de jeu `2026/12/25` : une mise à jour du jeu peut la
    rendre obsolète ;
  - réglages locaux, non synchronisés en multijoueur ;
  - `dig_in_sand` n'agit que sur le visuel et le son (rotation de roue, poussière) ;
  - si `mod.pck` est retiré, le mod se désactive proprement (message d'erreur dans
    `mod_loader.log`, aucune page ajoutée).
- **Documentation et tests** : `docs\grip-menu.md`, le `README.md` du mod, le rapport de test
  `docs\grip-menu-test.md` (28/12/2026 : smoke 18/18, headless 72/72, persistance 16/16, fenêtré
  75/75, sanity 2 mods sur 2) et les preuves dans `docs\evidence\grip_ev\` (27 fichiers, dont 3
  captures 3440×1440 de la page). Ces tests portent sur la version **1.0.0** (page directe du menu
  pause) : la 1.1.0 ne change que l'enregistrement de la page (menu Mods) et `mod.json` ; réglages,
  interface et physique sont inchangés.

---

## Journaux et dépannage

### Où regarder

| Fichier | Contenu |
|---|---|
| `%APPDATA%\TLD\logs\mod_loader.log` | Journal de TLD Vibe-Loader et des mods (via `ModLoader.log`). **Réécrit à chaque démarrage du jeu.** Lignes `[HH:MM:SS] [NIVEAU] message` : bannière et version du loader, dossier des mods, analyse des dossiers, mods trouvés/désactivés/ignorés avec la raison, ordre de chargement résolu, PCK montés, entrées chargées, installation de la page native « Mods » dans le menu du jeu, pages de réglages enregistrées/retirées, résumé final. |
| `%APPDATA%\TLD\logs\godot.log` | Journal du moteur Godot : sortie console (dont les `print()` des mods et les lignes `[TLD Vibe-Loader] ...`), erreurs de script, erreurs de chargement éventuelles du loader. |

### Questions fréquentes

**Un mod n'apparaît pas dans `mod_loader.log` ou n'est pas chargé.**
Vérifiez que son dossier est bien directement sous `%APPDATA%\TLD\mods\` (pas de sous-dossier
supplémentaire), qu'il contient un `mod.json` valide (objet JSON), que `enabled` n'est pas `false`,
que ses `dependencies` existent et sont chargées, et que son `entry` (ou `main.gd`) existe. La
raison exacte est dans `mod_loader.log`.

**Désactiver un mod sans le supprimer.**
Mettez `"enabled": false` dans son `mod.json` (les mods qui dépendent de lui sont ignorés aussi),
ou retirez son dossier de `mods\`.

**Tout désactiver sans désinstaller.**
Retirez (renommez) `%APPDATA%\TLD\override.cfg` : le jeu démarre alors sans aucun mod.
Remettez-le (ou relancez l'installateur) pour réactiver les mods ; `override.cfg` ne contient que
la déclaration de l'autoload, vous pouvez le recréer à l'identique :

```ini
[autoload_prepend]
ModLoader="*user://mod_loader/mod_loader.gd"
```

**Le loader a une erreur (script manquant ou cassé).**
Le jeu démarre quand même, **sans mods** : Godot signale l'erreur dans `godot.log` et continue sans
`ModLoader`. Réinstallez le loader pour restaurer `mod_loader\mod_loader.gd`.

**Revenir à l'`override.cfg` d'avant l'installation.**
`override.cfg.bak` est la copie exacte du fichier tel qu'il était avant la première installation
(s'il existait déjà). Fermez le jeu, copiez-le sur `override.cfg`, puis supprimez `mod_loader\`
pour désinstaller complètement.

**Un mod qui surcharge un script ne semble pas pris en compte.**
Le PCK doit être monté au démarrage ; redémarrez le jeu. Vérifiez dans `mod_loader.log` la ligne
`PCK monté` et l'absence d'erreur, et dans `godot.log` les erreurs au chargement de l'autoload
concerné.

**Le jeu fonctionne mais `mod_loader.log` indique « Aucun mod à charger ».**
C'est normal s'il n'y a aucun sous-dossier de mod valide dans `mods\`. Installez `hello_world`
(`-WithExamples`) pour vérifier le fonctionnement.

---

## Limites connues et suite

- **Menu in-game limité aux réglages des mods** : le bouton **Mods** (menu principal et pause) liste
  les pages de réglages enregistrées par les mods (ex. Grip Menu), mais n'active/désactive pas les
  mods et ne change pas leur ordre de chargement : cela se fait en éditant `mod.json` (`enabled`,
  `load_order`), avec le gestionnaire, ou en déplaçant le dossier du mod ; l'installation et la
  désinstallation passent par `install.ps1` ou le gestionnaire.
- **Surcharges de scènes et de ressources importées non automatisées** : `pack_mod.ps1` compile les
  scripts `.gd` en `.gdc` + `.gd.remap`, mais n'effectue aucune conversion pour les scènes
  (`.tscn`/`.scn` exportés), textures, shaders ou `.import` ; ils sont emballés tels quels. Les
  scènes exportées du jeu demandent en plus un `.tscn.remap` adapté (voir `docs\pack-tool.md`).
- **Pas de chargement à chaud** : un mod qui surcharge un script est pris en compte au démarrage
  suivant ; `mod_loader.log` est réécrit à chaque lancement.
- **Pas de chiffrement de PCK, ni de fusion avec le PCK du jeu**, pas de vérification des chemins en
  double ni de signature/intégrité des mods ; un mod fait confiance à son auteur.
- **Pas de gestionnaire de téléchargement, de versions ou de dépendances externes** : les
  dépendances sont des ids de dossiers locaux présents dans `mods\`.
- **Ordre des hooks** : le nom global `ModLoader` n'est pas utilisable dans `_init()` ni dans
  `mod_loaded()` (utilisez `print()` ou `call_deferred()` à cet endroit).

Pistes pour la suite : menu in-game de gestion des mods, outillage des surcharges de scènes/textures,
métadonnées enrichies dans `mod.json`, journaux par mod.

---

## Sources, crédits et remerciements

- **GodotModLoader** — <https://github.com/GodotModding/godot-mod-loader> (wiki :
  <https://wiki.godotmodding.com/>), licence **CC0 1.0 Universal**, commit
  `2fbf7b0671aec9e1999617055e40c275214d3ae9` du 21/08/2026 (branche `4.x-dev`) : inspiration et
  référence conceptuelle pour un chargeur de mods Godot (manifeste JSON par dossier de mod,
  dépendances, ordre de chargement, script d'entrée). **Aucun code source n'a été copié** : TLD
  Vibe-Loader est une implémentation originale et son format `mod.json` (`enabled`, `load_order`,
  `dependencies`, `entry`, `pck`) lui est propre (GodotModLoader utilise par exemple
  `manifest.json`). Remerciements à GodotModding et aux contributeurs.
- **GDRE Tools (`gdsdecomp`)** — <https://github.com/GDRETools/gdsdecomp>, licence **MIT**
  (Copyright (c) 2019 bruvzg), version **v2.8.0-beta.2** (`gdre_tools.exe`) : outil externe en
  ligne de commande, **non embarqué ni redistribué** dans ce dépôt. Il sert pour la
  rétro-ingénierie documentée dans `docs\reverse-engineering.md` et `docs\game-architecture.md`
  (décompilation des scripts `.gdc` du jeu) et pour la compilation des scripts `.gd` des mods PCK
  en `.gdc` + `.gd.remap` par `tools\pack_mod.ps1` (`--headless --compile=... --bytecode=4.8.0`).
  **Aucun code GDRE n'est présent dans le loader, l'installateur ou le gestionnaire**
  (`tools\pck_packer.gd` n'utilise que `PCKPacker` de Godot). Remerciements aux auteurs de GDRE
  Tools / gdsdecomp.
- **Godot Engine 4.8** — <https://godotengine.org>, licence **MIT** (Copyright (c) 2014-present
  Godot Engine contributors ; Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur) : moteur du
  jeu, du helper `tools\pck_packer.gd` et des tests.
- **Dépendances Rust du gestionnaire** — `manager\Cargo.toml` et `manager\Cargo.lock` (à jour et
  commité, build `--locked`) : `eframe 0.38`, `serde`, `serde_json` (MIT OR Apache-2.0) et
  426 paquets transitifs au total sous licences permissives (MIT, Apache-2.0, Unicode-3.0,
  BSD-2/3-Clause, Zlib, BSL-1.0 pour `clipboard-win` / `error-code`, ISC, 0BSD, Unlicense/MIT,
  OFL-1.1 pour une police embarquée par egui). Liste exhaustive dans `manager\Cargo.lock`.
- **Kuri — *Mount Anything Everywhere*** — mod Unity d'origine (ID `MountAnythingEverywhere`,
  v2.11, assembly `Kuri_AttachEverything.dll`) : idée et conception d'origine du mod
  `attach_everything`, réécrit en GDScript pour Godot 4.8 (aucun code Unity embarqué).
  Remerciements à Kuri ; voir [CREDITS.md](CREDITS.md).
- **The Long Drive** — jeu et scripts décompilés appartiennent à leurs auteurs. TLD Vibe-Loader
  est un projet **non officiel et non affilié**. Les scripts décompilés présents dans
  `examples\demo_override\src\` (ex. `addons\alapok_human\humans.gd`) et décrits dans `docs\`
  restent soumis aux droits de leurs auteurs et ne sont présents dans ce dépôt qu'à des fins
  d'étude et d'interopérabilité.
- **Auteur** — Chris (`ChrisM-Pek`), 2026.

Crédits détaillés (versions, licences et rôle exact de chaque composant) :
[CREDITS.md](CREDITS.md).

### Documentation interne du projet

- [docs/game-architecture.md](docs/game-architecture.md) — architecture du jeu, autoloads, PCK
  embarqué, lecture de `override.cfg`.
- [docs/reverse-engineering.md](docs/reverse-engineering.md) — rétro-ingénierie du binaire et des
  scripts du jeu (décompilation, chargement des scripts).
- [docs/loader-tests.md](docs/loader-tests.md) — rapport de tests du loader (scénarios, résultats).
- [docs/pack-tool.md](docs/pack-tool.md) — outil d'empaquetage PCK (`tools\pack_mod.ps1`),
  compilation GDRE, remaps, limites.
- [docs/test-report.md](docs/test-report.md) — rapport de test global du projet.
- [docs/manager.md](docs/manager.md) — TLD Vibe-Loader Manager : interface, configuration, tests.
- [docs/attach-everything.md](docs/attach-everything.md) — mod fourni `attach_everything` : analyse
  du mod Unity d'origine (Kuri), système d'attache natif, patchs des trois scripts
  (`tld_start_items.gd`, `tld_attach.gd`, `tld_attachable.gd`), correctifs v1.2.0 → v1.3.4, v1.4.0
  rejetée (archivée), preuves.
- [docs/attach-everything-test.md](docs/attach-everything-test.md) — rapport de test en jeu du mod
  `attach_everything` (passes v1.0.0, v1.1.0, v1.2.0, v1.3.0, v1.3.1–v1.3.3 et v1.3.4).
- [docs/attach-everything-repro.md](docs/attach-everything-repro.md) — reproduction du bug de pose
  des objets attachés aux ouvrants (v1.3.0), non-reproduction du décollage à l'arrêt.
- [docs/mods-menu.md](docs/mods-menu.md) — menu « Mods » natif et pages de réglages des mods
  (loader 0.2.0) : page native ajoutée au menu du jeu, API `register_mod_page`,
  `unregister_mod_page`, `has_mod_page`, `get_mod_pages`, signal `mod_pages_changed`, page
  `ModsPage`, intégration Grip Menu 1.1.0, cycle de vie et limites.
- [docs/mods-menu-test.md](docs/mods-menu-test.md) — rapport de test en jeu du menu Mods natif et
  des pages de réglages (28/12/2026 : FULL headless 61/61, FULL fenêtré 64/64, EMPTY headless
  23/23, EMPTY fenêtré 25/25 — 173/173 vérifications PASS ; sanity finale 2 mods sur 2).
- [docs/grip-menu.md](docs/grip-menu.md) — mod fourni `grip_menu` : surcharge `vehicle_surfaces.gd`
  et `vehicle.gd`, page « Grip & surfaces » du menu Mods, mécanique de la physique, 79 clés
  (`[grip]` de `settings.cfg`), relais de l'usure des pneus (`dev/tyre_*`), garde-fou et limites.
- [docs/grip-menu-test.md](docs/grip-menu-test.md) — rapport de test en jeu du mod `grip_menu`
  (28/12/2026 : smoke 18/18, headless 72/72, persistance 16/16, fenêtré 75/75, sanity 2 mods/2 ;
  tests de la version 1.0.0, page directe du menu pause — réglages inchangés en 1.1.0).
- [docs/releases/v0.2.0.md](docs/releases/v0.2.0.md) — notes de la version 0.2.0 (menu Mods natif,
  API `register_mod_page`, Grip Menu 1.1.0, Manager 0.2.0) ; [docs/releases/v0.1.0.md](docs/releases/v0.1.0.md)
  — notes de la release publiée v0.1.0.
- [docs/evidence/](docs/evidence/) — captures et journaux du test d'intégration réel (capture du menu principal : [integration-windowed.png](docs/evidence/integration-windowed.png)).
- [docs/evidence/manager-windowed.png](docs/evidence/manager-windowed.png) — capture du gestionnaire graphique TLD Vibe-Loader Manager.
- [docs/evidence/attach_ev/](docs/evidence/attach_ev/) — preuves du test en jeu du mod
  `attach_everything` (chargement, inventaire, attache, sauvegarde/restauration, nettoyage) :
  passe v1.0.0 à la racine, passes v1.1.0 dans `v11/`, v1.2.0 dans `v12/`, v1.3.0 dans `v13/`,
  v1.3.1–v1.3.3 dans `v133/`, v1.3.4 dans `v134/`, repro dans `repro/`, v1.4.0 rejetée (archive)
  dans `v140/`.
- [docs/evidence/grip_ev/](docs/evidence/grip_ev/) — preuves du test en jeu du mod `grip_menu` :
  sorties de test, journaux, 3 captures 3440×1440 de la page et vérification de nettoyage
  (27 fichiers ; rapport : [docs/grip-menu-test.md](docs/grip-menu-test.md)).
- [docs/evidence/mods_ev/](docs/evidence/mods_ev/) — preuves du test en jeu du menu Mods natif :
  sorties des 4 runs (FULL headless/fenêtré, EMPTY headless/fenêtré), journaux, 5 captures 3440×1440,
  sanity finale, restauration et hashes (`final_hashes.txt`, `state_after.txt`) — 32 fichiers ;
  rapport : [docs/mods-menu-test.md](docs/mods-menu-test.md).

---

## Licence

TLD Vibe-Loader est distribué sous **Creative Commons Attribution — Pas d'Utilisation Commerciale —
Partage dans les Mêmes Conditions 4.0 International (CC BY-NC-SA 4.0)** ; le texte intégral est dans
[LICENSE](LICENSE).

- **Autorisés** : fork, modification et partage, avec attribution de l'auteur et des crédits
  ([CREDITS.md](CREDITS.md)) et mention des modifications.
- **Interdit** : tout **usage commercial**.
- **Forks fermés interdits** : toute œuvre dérivée (fork, modifié ou non) doit être partagée sous la
  même licence — partage dans les mêmes conditions.
- Les **composants tiers** gardent leur propre licence (voir [CREDITS.md](CREDITS.md)).
