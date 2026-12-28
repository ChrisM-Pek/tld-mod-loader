# Reverse-engineering — outils et données

> Référence technique pour **TLD Vibe-Loader** : comment les données statiques du build Godot de *The Long Drive* ont été extraites et décompilées sur cette machine. Tout ce qui est sous `E:\godot\work\` est une **référence en lecture seule** ; seul `game-src` est le miroir de travail décompilé.

## Outils et versions

- **GDRE Tools v2.8.0-beta.2** : `E:\godot\tools\gdre\gdre_tools.exe` (binaire headless ; moteur Godot embarqué `4.8.dev.gh.850c331d6`).
- Jeu : `C:\Program Files (x86)\Steam\steamapps\common\The Long Drive\TheLongDrive.exe` — template d'export **Godot 4.8.stable** avec PCK embarqué (10 532 fichiers). **Ne pas modifier ni lancer cet exécutable** pour le reverse-engineering.
- Version projet : `2026/12/25` (`project.godot:22`).

## Où sont les données

| Chemin | Contenu |
|---|---|
| `E:\godot\work\extract\` | PCK extrait tel quel, **lecture seule** : 3 422 `.res`, 2 044 `.remap`, 1 610 `.import`, 1 008 `.scn`, 774 `.ctex`, 622 `.gdc`, 579 `.oggvorbisstr`, 278 `.cache`, 80 `.json`, 67 `.gdshader`, 2 `.gdextension`, `project.binary`, `project.godot` (décodé), `gdre_export.log`, `build_stamp.txt`, `credits.txt`. |
| `E:\godot\work\tld-files.txt` | Liste des 10 532 chemins `res://` du PCK (`tld-files.err` pour les erreurs). |
| `E:\godot\work\game-src\` | **Scripts décompilés** : 622 `.gd` (204 504 lignes), 622 `.gdc` copiés par GDRE, 622 `.gd.uid` générés, `project.godot` réécrit, `gdre_export.log`, dossiers `.godot/` et `.autoconverted/`. Arborescence = `res://` (`addons/alapok_*`, `addons/tld_items`, `tests`, `tools`). |
| `E:\godot\work\recon_tmp\` | Brouillons de cette reconnaissance : `recover-scripts.log`, copies `settings.gdc`/`settings.gd`, `projectbin/project.godot`, `scenes/` (`.scn` convertis en texte pour `tld_world`, `tld_main_menu`, `tld_house`, `tld_road`, `player`). |

## Commandes GDRE exactes

Toutes les commandes s'exécutent avec `--headless`. Sous PowerShell, passer chaque argument `--option=valeur` entre guillemets (sinon `--bin-to-txt=(...)` est mal interprété).

### 1. Extraction du PCK (déjà faite en amont)

```powershell
& 'E:\godot\tools\gdre\gdre_tools.exe' --headless `
  '--extract=C:\Program Files (x86)\Steam\steamapps\common\The Long Drive\TheLongDrive.exe' `
  '--output=E:\godot\work\extract'
```

`--recover=<exe|pck|dir>` est l'autre commande globale de GDRE ; `--extract` ne fait qu'extraire les fichiers. Le dossier `extract` n'est jamais modifié par les étapes suivantes.

### 2. Décoder `project.binary` en `project.godot`

`project.binary` est la configuration projet binaire (`ConfigFile`). GDRE la convertit en texte :

```powershell
& 'E:\godot\tools\gdre\gdre_tools.exe' --headless `
  '--bin-to-txt=E:\godot\work\extract\project.binary' `
  '--output=E:\godot\work\recon_tmp\projectbin'
```

Sortie vérifiée : `E:\godot\work\recon_tmp\projectbin\project.godot` (3 097 octets), identique pour l'essentiel à `E:\godot\work\extract\project.godot`. C'est ce fichier texte qui révèle les autoloads (`project.godot:35-47`), la scène principale, `menu/start_scene`, `config/custom_user_dir_name="TLD"`, `[physics]`, `[steam]`, etc.

### 3. Récupérer tous les scripts (recommandé, ~4 s)

```powershell
& 'E:\godot\tools\gdre\gdre_tools.exe' --headless `
  '--recover=E:\godot\work\extract' --scripts-only `
  '--output=E:\godot\work\game-src'
```

- `--recover` accepte aussi l'exécutable ou le PCK ; pointer sur `extract` évite de relire le jeu.
- `--scripts-only` n'extrait/décompile que les scripts (pas de conversion massive des scènes/ressources).
- Résultat dans `E:\godot\work\game-src\gdre_export.log` : `Extracted 622 files, no errors detected!`, `Decompiled scripts: 622`, `Scripts not decompiled: 0`, `Failed conversions: 0`, `Recovery finished in 00m04s`. Chaque `addons/tld_items/tld_world.gdc` donne `tld_world.gd` (et GDRE copie le `.gdc` + écrit un `.gd.uid`).
- Deux erreurs apparaissent pendant la reconstruction du cache : `File does not exist: res://tests/_xx/waspb.gd` (script absent du PCK, sans effet sur les 622 fichiers).

### 4. Décompiler un seul script

```powershell
Copy-Item 'E:\godot\work\extract\addons\alapok_core\settings.gdc' 'E:\godot\work\recon_tmp\settings.gdc'
Push-Location 'E:\godot\work\recon_tmp'
& 'E:\godot\tools\gdre\gdre_tools.exe' --headless '--decompile=settings.gdc' '--bytecode=4.8.0'
Pop-Location
```

La sortie est écrite **à côté du `.gdc`** (`E:\godot\work\recon_tmp\settings.gd`) ; ne pas lancer `--decompile` directement sur `extract` sous peine d'y écrire. GDRE logue `Decompiling from bytecode version ebc36a7 (4.5.0-stable)` malgré `--bytecode=4.8.0` (auto-détection par métadonnées). `--output=<dir>` existe aussi pour rediriger la sortie.

### 5. Convertir une scène exportée en texte (ponctuel)

```powershell
Copy-Item 'E:\godot\work\extract\.godot\exported\1208776807\export-f70e0383ecc3d1efc3714d96508e7d82-tld_world.scn' 'E:\godot\work\recon_tmp\scenes\world.scn'
& 'E:\godot\tools\gdre\gdre_tools.exe' --headless '--bin-to-txt=E:\godot\work\recon_tmp\scenes\world.scn' '--output=E:\godot\work\recon_tmp\scenes\out'
```

Produit `recon_tmp\scenes\out\world.scn` au format texte `[gd_resource type="PackedScene" format=3]`. Utilisé pour vérifier que `tld_world.tscn` ne contient que `TldWorld` + `WorldEnvironment` + `Sun` + `Terrain`, que `tld_main_menu.tscn` n'a qu'une racine `TldMainMenu`, et que `player.tscn` assemble `CharacterController`, `PlayerInput`, `CameraRig`, `Interactor`. Le fichier source doit garder l'extension `.scn` (copier un `.scn` vers `.tscn` fait échouer la conversion).

## Bytecode et fichiers `.remap`

- Le PCK ne contient **aucun `.gd` source** : uniquement 622 `.gdc` et leurs `*.gd.remap`. Exemple `addons/tld_items/tld_world.gd.remap` :
  ```ini
  [remap]
  path="res://addons/tld_items/tld_world.gdc"
  ```
- GDRE détecte `Engine Version: 4.5.0` et `Bytecode Revision: 4.5.0-stable (ebc36a7)` ; le projet déclare `config/features=PackedStringArray("4.8", "GL Compatibility")` (`project.godot:27`) et le template est Godot 4.8.stable. Retenir : **bytecode `ebc36a7`**, décompilable par GDRE v2.8.0-beta.2 avec `--bytecode=4.8.0` (ou auto-détection). Le message final « Use Godot editor version 4.5.0 » vient de la révision de bytecode détectée, pas d'une erreur.
- Scènes et ressources sont aussi exportées en binaire et référencées par un `.remap` :
  - `foo.tscn.remap` → `path="res://.godot/exported/1208776807/export-<hash>-foo.scn"` (1 008 `.scn`).
  - `bar.tres.remap` → `export-<hash>-bar.res` ou ressource importée.
  - `baz.png.import` → `importer="texture"`, `type="CompressedTexture2D"`, `uid="uid://..."`, `path="res://.godot/imported/baz.png-<hash>.ctex"`.
- Les `.uid` n'existent pas dans le PCK d'origine (`tld-files.txt` : 0 `.uid`). Les `.gd.uid` de `game-src` (ex. `tld_world.gd.uid` = `uid://brmx1lkmax435`) sont reconstitués par GDRE à partir des UID du cache/`.remap`. Le cache `.godot/global_script_class_cache.cfg` liste 61 `class_name` ; `.godot/extension_list.cfg` liste les deux GDExtensions (`godotsteam`, `webrtc_native`).

## Pièges et remarques

- **Lecture seule** : ne jamais écrire dans `E:\godot\work\extract`, `%APPDATA%\TLD` ni le dossier du jeu. Les essais de décompilation/conversion doivent se faire dans `E:\godot\work\recon_tmp` ; le miroir décompilé est `game-src`.
- `game-src` contient aussi `.gdc` et `.uid` (copies/générés par GDRE) en plus des 622 `.gd` : chercher avec `-Filter *.gd` ou `--glob *.gd` pour éviter les doublons.
- Les numéros de ligne des scripts décompilés sont ceux des `.gd` de `game-src` (fichiers contenant de nombreuses lignes vides ; `Select-String`/`tools.read` donnent les mêmes numéros). Les comptes « lignes » doivent compter toutes les lignes (`(Get-Content f).Count`), pas `Measure-Object -Line` qui sous-compte.
- La récupération `--scripts-only` ne remplace pas une récupération complète : les scènes restent binaires (`.scn`), sauf conversion ponctuelle par `--bin-to-txt`.
- Le log de récupération contient deux erreurs bénignes sur `res://tests/_xx/waspb.gd` (inexistant dans le PCK) ; le bilan final est 622/622.
- `project.godot` de `game-src` est réécrit par GDRE (ajout `[editor_overrides]`) ; pour l'analyse, le texte décodé de référence reste `E:\godot\work\extract\project.godot`.