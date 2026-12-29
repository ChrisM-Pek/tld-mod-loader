# Installateur Linux (`installer/install.sh`)

> Équivalent Linux de `installer/install.ps1` pour **TLD Vibe-Loader** (The Long Drive, Godot 4.8).
> Le chargeur (`loader/mod_loader.gd`), les mods GDScript et les surcharges PCK ne contiennent
> rien de spécifique à Windows : seul l'installateur devait être porté.

## 1. Pourquoi un installateur Linux

Sous Linux, *The Long Drive* est installé via Steam :

- soit le **build Windows** (`TheLongDrive.exe`) est lancé par **Proton** (cas de ce poste :
  `steamapps/common/The Long Drive/TheLongDrive.exe`, préfixe `steamapps/compatdata/1017180`) ;
- soit un **build Linux natif** (binaire `TheLongDrive.x86_64`) est lancé directement.

Le dossier `user://` du jeu est un dossier personnalisé (`config/use_custom_user_dir=true`,
`config/custom_user_dir_name="TLD"` dans `project.godot`) :

| Build | Dossier `user://` (`TLD`) |
|---|---|
| Windows via Proton | `<steamapps>/compatdata/1017180/pfx/drive_c/users/steamuser/AppData/Roaming/TLD` |
| Linux natif | `${XDG_DATA_HOME:-~/.local/share}/TLD` |

`install.ps1` (PowerShell 5.1) et le Manager (Rust/eframe Windows) ne s'exécutent pas sur Linux ;
`install.sh` (bash + coreutils) reproduit `install.ps1` et détecte automatiquement le bon dossier.

## 2. Détection automatique de `user://`

Ordre de résolution :

1. `--root <dossier>` s'il est fourni (prioritaire, jamais de détection).
2. Dossier du jeu :
   - `--game-dir <dossier>` s'il est fourni (ex. `.../steamapps/common/The Long Drive`) ;
   - sinon recherche dans les bibliothèques Steam : `~/.steam/steam`, `~/.steam/root`,
     `${XDG_DATA_HOME:-~/.local/share}/Steam`, Flatpak
     (`~/.var/app/com.valvesoftware.Steam/data/Steam`) et les chemins `"path"` de
     `libraryfolders.vdf` (`steamapps/libraryfolders.vdf` ou `config/libraryfolders.vdf`).
3. Selon le build détecté dans le dossier du jeu :
   - `TheLongDrive.exe` présent (build Windows) → préfixe Proton
     `<steamapps>/compatdata/1017180` (ou `$STEAM_COMPAT_DATA_PATH` s'il est défini et contient
     `pfx`, prioritaire) → `pfx/drive_c/users/steamuser/AppData/Roaming/TLD` (ou le premier
     utilisateur non `Public` du préfixe). Si le préfixe n'existe pas encore, erreur explicite :
     lancer le jeu une fois via Steam/Proton avant d'installer (ou passer `--root`).
   - binaire Linux natif (`TheLongDrive.x86_64`, `TheLongDrive`, `TheLongDrive.sh`,
     `TheLongDrive.x86_64.sh`) → `${XDG_DATA_HOME:-~/.local/share}/TLD`.
4. Jeu introuvable : si un préfixe Proton standard `compatdata/1017180/pfx` existe déjà dans une
   bibliothèque Steam, il est utilisé ; sinon repli sur `${XDG_DATA_HOME:-~/.local/share}/TLD`.

Le dossier `user://` détecté est affiché au début de l'installation (`Dossier utilisateur detecte ...`).

## 3. Options

Prérequis : `bash` ≥ 4.4, coreutils (`realpath`, `cp`, `find`, `sed`, `mktemp`) ; `python3` est
seulement nécessaire pour `installer/test_override_parity.py`.

```bash
./installer/install.sh [options]     # ou : bash installer/install.sh [options]
```

| Option | Effet |
|---|---|
| *(aucune)* | Installe le loader seul. |
| `--with-examples` | Installe aussi les mods d'exemple `hello_world`, `hello_menu` et `demo_override` dans `mods/` (remplace les copies existantes). |
| `--with-bundled` | Installe aussi les mods inclus `grip_menu`, `attach_everything` et `rocket_uzi` dans `mods/` (remplace les copies existantes). Spécifique à `install.sh`. |
| `--root <dossier>` | Dossier utilisateur (`user://`) cible (formes `--root DIR` ou `--root=DIR`). |
| `--game-dir <dossier>` | Dossier d'installation du jeu, utilisé pour localiser le préfixe Proton. |
| `--uninstall` | Désinstalle le loader. |
| `--purge` | Avec `--uninstall` uniquement : supprime aussi `mods/` et `logs/mod_loader.log`. Seul → erreur, code 1. |
| `-h`, `--help` | Affiche l'aide. |

Codes de sortie : `0` succès, `1` erreur (`ERREUR : ...`). Sortie en français, messages `[OK]`,
`[i]`, `[!]` comme `install.ps1`.

## 4. Comportement (parité avec `install.ps1`)

Installation :

- crée `<Root>` s'il manque, copie tout `loader/` dans `<Root>/mod_loader/` (écrase les fichiers
  existants), crée `<Root>/mods/` et `<Root>/logs/` ;
- met à jour `<Root>/override.cfg` : ajoute `ModLoader="*user://mod_loader/mod_loader.gd"` sous
  `[autoload_prepend]` (section créée à la fin du fichier si absente, ligne insérée après la
  dernière ligne non vide de la section sinon), **préserve tout le reste** (autres sections, clés,
  commentaires, style de fin de ligne LF/CRLF), retire un éventuel doublon de cette ligne ;
- si le fichier change : copie l'ancien dans `override.cfg.bak` puis écrit en UTF-8 sans BOM
  (un BOM d'entrée est retiré, comme `ReadAllText` en PowerShell 5.1) ; si la ligne est déjà
  présente, le fichier n'est pas réécrit et `.bak` n'est pas touché (idempotent) ;
- si `override.cfg` est absent : le crée (fins de ligne CRLF comme `install.ps1`) ;
- aucun fichier du dossier du jeu (Steam) n'est modifié ; `saves/`, `settings.cfg` et les autres
  fichiers du jeu ne sont jamais touchés.

Désinstallation :

- retire toutes les lignes `ModLoader` de `[autoload_prepend]` ; supprime l'en-tête de section
  s'il ne reste que des lignes blanches (et les lignes blanches orphelines en fin de fichier) ;
  supprime `override.cfg` s'il ne reste aucun contenu ; `override.cfg.bak` n'est jamais touché ;
- supprime `<Root>/mod_loader/` ; conserve `mods/` et `logs/` (sauf `--purge`) ;
- `--purge` supprime aussi `mods/` et `logs/mod_loader.log` (les autres journaux, dont
  `logs/godot.log`, restent).

La logique de `override.cfg` est une transposition ligne à ligne des fonctions
`Add-ModLoaderToOverrideText` / `Remove-ModLoaderFromOverrideText` de `install.ps1` ; elle a été
vérifiée par comparaison différentielle avec un portage de référence (voir § 6).

## 5. Utilisation sur ce poste

Jeu : `/home/chris/.local/share/Steam/steamapps/common/The Long Drive/` (build Windows, Proton
`proton-cachyos-slr`), données `user://` :
`/home/chris/.local/share/Steam/steamapps/compatdata/1017180/pfx/drive_c/users/steamuser/AppData/Roaming/TLD`
(le lien `~/.steam/steam` pointe vers la même bibliothèque Steam).

```bash
cd /home/chris/TLDvibeloader/tld-mod-loader
./installer/install.sh                 # loader seul (fait sur ce poste)
./installer/install.sh --with-bundled  # + grip_menu, attach_everything, rocket_uzi
./installer/install.sh --with-examples # + hello_world, hello_menu, demo_override
./installer/install.sh --uninstall     # retire le loader (garde mods/ et logs/)
```

Après installation, lancer le jeu depuis Steam puis vérifier
`.../AppData/Roaming/TLD/logs/mod_loader.log` (et `logs/godot.log`). Le menu principal et le menu
pause affichent le bouton **Mods**.

## 6. Tests

### Tests automatiques : `installer/test_install.sh`

```bash
./installer/test_install.sh
```

Tout se passe dans un dossier temporaire (`mktemp -d`), avec `HOME`/`XDG_DATA_HOME` redirigés
pour les tests de détection ; aucun fichier du jeu ni du dossier utilisateur réel n'est touché.
Le script vérifie (76 assertions) :

- installation neuve : loader identique à `loader/mod_loader.gd`, `mods/`, `logs/`,
  `override.cfg` exact (CRLF), pas de `.bak` ;
- réinstallation idempotente (aucune modification, `.bak` intact) ;
- `override.cfg` existant : contenu et CRLF préservés, insertion dans une section existante,
  `.bak` = original, désinstallation restaurant le contenu (section conservée si elle a d'autres
  clés), ligne retirée, section vide supprimée, blancs finaux nettoyés ;
- fichier sans saut de ligne final, doublons de la ligne `ModLoader`, fichier neuf supprimé à la
  désinstallation, `override.cfg` qui est un dossier → erreur ;
- `--with-examples`, `--with-bundled`, remplacement d'un mod existant, `--purge` (et refus de
  `--purge` seul) ;
- chemins avec espaces, `--root=`, `--root /` refusé, option inconnue, désinstallation d'un
  dossier inexistant ;
- détection automatique : Proton (sans argument), `--game-dir`, préfixe Proton absent → erreur
  explicite, build Linux natif → `XDG_DATA_HOME/TLD`, `libraryfolders.vdf` (jeu dans une 2e
  bibliothèque), `STEAM_COMPAT_DATA_PATH` prioritaire.

### Comparaison différentielle avec `install.ps1`

```bash
python3 ./installer/test_override_parity.py    # 300 cas par defaut
```

Le script embarque un portage Python de référence de `Add-ModLoaderToOverrideText` /
`Remove-ModLoaderFromOverrideText` (fonctions de `install.ps1`) et le compare à `install.sh` sur
300 fichiers `override.cfg` générés aléatoirement (sections, clés, commentaires, lignes
`ModLoader` en double ou indentées, lignes blanches, LF/CRLF/CR, saut de ligne final ou non) :
**300/300 identiques** pour l'installation puis la désinstallation (fichier non réécrit quand
`Changed` est faux, comme `install.ps1`).

### Installation réelle sur ce poste (2026-12-29)

- `./installer/install.sh` sans argument : détection
  `Proton (build Windows, prefixe compatdata/1017180)` →
  `.../compatdata/1017180/pfx/drive_c/users/steamuser/AppData/Roaming/TLD` ;
- `mod_loader/mod_loader.gd` installé, identique octet pour octet à `loader/mod_loader.gd` ;
- `override.cfg` créé (66 octets, `[autoload_prepend]` +
  `ModLoader="*user://mod_loader/mod_loader.gd"`, CRLF) ;
- `mods/` créé, `logs/` déjà présent ; `saves/` et `settings.cfg` inchangés par l'installateur ;
- le jeu était ouvert au moment de l'installation (lancé avant la création d'`override.cfg`) :
  il a ensuite réécrit `override.cfg` (LF, ligne vide après l'en-tête) **en conservant** la
  section `[autoload_prepend]` et la ligne `ModLoader` — le chargeur ne sera actif qu'au
  prochain lancement du jeu.

## 7. Limites

- Le **Manager** graphique (Rust/eframe) est désormais portable Linux lui aussi : voir
  `docs/manager.md` § Linux et `manager/build_appimage.sh` (AppImage
  `dist/TLD-Vibe-Loader-Manager-0.2.1-x86_64.AppImage`).
- Le loader et les mods ne sont pas modifiés : ils sont déjà multiplateformes (GDScript,
  `user://`, PCK). Aucun test en jeu sous Proton n'a été ajouté par cette passe ; le mécanisme
  `override.cfg` + `[autoload_prepend]` est celui documenté et testé dans `docs/test-report.md`.
- Les options `--with-examples` / `--with-bundled` remplacent les dossiers de mods portant le même
  identifiant (comme `install.ps1 -WithExamples`).
